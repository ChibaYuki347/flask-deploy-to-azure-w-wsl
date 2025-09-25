param(  
    [string]$ResourceGroup = "",  
    [string]$AppServiceName = "",  
    [string]$ProjectPath = "",  
    [string]$PythonVersion = "3.10",  
    [string]$WSLDistro = "Ubuntu-22.04",
    [string]$ConfigFile = ""
)  

# 設定ファイルが指定されている場合は読み込み
if ($ConfigFile -and (Test-Path $ConfigFile)) {
    Write-Host "Loading configuration from: $ConfigFile"
    $config = Get-Content $ConfigFile | ConvertFrom-Json
    
    if ([string]::IsNullOrEmpty($ResourceGroup) -and $config.ResourceGroup) { $ResourceGroup = $config.ResourceGroup }
    if ([string]::IsNullOrEmpty($AppServiceName) -and $config.AppServiceName) { $AppServiceName = $config.AppServiceName }
    if ([string]::IsNullOrEmpty($ProjectPath) -and $config.ProjectPath) { $ProjectPath = $config.ProjectPath }
    if ($config.PythonVersion) { $PythonVersion = $config.PythonVersion }
    if ($config.WSLDistro) { $WSLDistro = $config.WSLDistro }
}

# デフォルト値の設定（後方互換性のため）
if ([string]::IsNullOrEmpty($ResourceGroup)) { $ResourceGroup = "mayama-test-resources" }
if ([string]::IsNullOrEmpty($AppServiceName)) { $AppServiceName = "mayama-test-webapps" }
if ([string]::IsNullOrEmpty($ProjectPath)) { $ProjectPath = "C:\Users\mayamaguchi\Desktop\サンプルコード\Flask_Close_env" }

# 必須パラメータの確認
if ([string]::IsNullOrEmpty($ResourceGroup) -or [string]::IsNullOrEmpty($AppServiceName) -or [string]::IsNullOrEmpty($ProjectPath)) {
    Write-Host "Error: Required parameters are missing." -ForegroundColor Red
    Write-Host "Please specify ResourceGroup, AppServiceName, and ProjectPath either as parameters or in a config file." -ForegroundColor Red
    Write-Host ""
    Write-Host "Usage examples:" -ForegroundColor Yellow
    Write-Host "  .\deploy-closed-app-sample.ps1 -ResourceGroup 'my-rg' -AppServiceName 'my-app' -ProjectPath 'C:\MyApp'" -ForegroundColor Yellow
    Write-Host "  .\deploy-closed-app-sample.ps1 -ConfigFile '.\deploy-config.json'" -ForegroundColor Yellow
    exit 1
}

Write-Host "Configuration:"
Write-Host "  Resource Group: $ResourceGroup"
Write-Host "  App Service: $AppServiceName"
Write-Host "  Project Path: $ProjectPath"
Write-Host "  Python Version: $PythonVersion"
Write-Host "  WSL Distro: $WSLDistro"
Write-Host ""  
  
$zipName = "app.zip"  
  
# WSLパス作成（CR除去）  
$wslProjectPath = "/mnt/" + $ProjectPath[0].ToString().ToLower() + ($ProjectPath.Substring(2) -replace '\\','/')  
$wslProjectPath = $wslProjectPath -replace "`r",""  
  
Write-Host "=== Step 0: WSL Python $PythonVersion install ==="  
$pyPackage    = "python$PythonVersion"  
$pyDevPackage = "$pyPackage-dev"  
$pyVenvPackage = "$pyPackage-venv"  
  
$installCommand = @"  
sudo apt update  
sudo apt install -y $pyPackage $pyDevPackage $pyVenvPackage python3-pip zip  
# Python 3.10の場合、update-alternativesは不要（既にデフォルト）
if ! python3 --version | grep -q "$PythonVersion"; then
    sudo update-alternatives --install /usr/bin/python3 python3 /usr/bin/$pyPackage 1  
    sudo update-alternatives --set python3 /usr/bin/$pyPackage  
fi
python3 --version  
"@ -replace "`r",""  
  
wsl -d $WSLDistro bash -c "$installCommand"  
  
Write-Host "=== Step 1: WSL generate Linux wheel ==="  
$wheelCommand = @"  
cd \"$wslProjectPath\"  
if [ ! -d ".venv" ]; then  
    python3 -m venv .venv  
fi  
source .venv/bin/activate  
python3 -m pip install --upgrade pip  
pip3 download -r requirements.txt -d wheelhouse  
"@ -replace "`r",""  
  
wsl -d $WSLDistro bash -c "$wheelCommand"  
  
Write-Host "=== Step 2: startup.sh auto generation ==="  
$startupScript = @"  
#!/bin/bash  
echo 'Activating virtual environment...'  
source /home/site/wwwroot/.venv/bin/activate  
echo 'Installing dependencies from wheelhouse...'  
pip install --no-index --find-links=/home/site/wwwroot/wheelhouse -r /home/site/wwwroot/requirements.txt  
echo 'Starting app...'  
gunicorn --bind=0.0.0.0 --timeout 600 app:app  
"@ -replace "`r",""  
  
$startupPath = Join-Path $ProjectPath "startup.sh"  

# BOMなしUTF-8で保存（PowerShell 5.x対応）  
[System.IO.File]::WriteAllText($startupPath, $startupScript, (New-Object System.Text.UTF8Encoding $false))  

Write-Host "=== Step 3: add access role for startup.sh ==="  
function ToSingleQuoted($text) {  
    return "'" + ($text -replace "'", "'\\''") + "'"  
}  
  
$wslStartupPath = "/mnt/" + $startupPath[0].ToString().ToLower() + ($startupPath.Substring(2) -replace '\\','/')  
$wslStartupPath = $wslStartupPath -replace "`r",""  
$quotedStartupPath = ToSingleQuoted($wslStartupPath)  
  
wsl -d $WSLDistro bash -c "chmod +x $quotedStartupPath"  


Write-Host "=== Step 4: delete unnecessary files ==="  
Remove-Item -Recurse -Force "$ProjectPath\__pycache__" -ErrorAction SilentlyContinue  
Remove-Item -Recurse -Force "$ProjectPath\.pytest_cache" -ErrorAction SilentlyContinue  
if (Test-Path (Join-Path $ProjectPath $zipName)) {  
    Remove-Item (Join-Path $ProjectPath $zipName)  
}  
  
Write-Host "=== Step 5: ZIP ==="  
  
# Windows側のZIP出力先をWSLパス形式に変換  
$wslZipPath = "/mnt/" + $ProjectPath[0].ToString().ToLower() + ($ProjectPath.Substring(2) -replace '\\','/') + "/$zipName"  
$wslZipPath = $wslZipPath -replace "`r",""  
  
# ZIPコマンドを作成（WSL内で実行）  
$zipCommand = @"  
cd "$wslProjectPath"  
rm -f "$wslZipPath"  
zip -r "$wslZipPath" .  
"@ -replace "`r",""  
  
# 実行  
wsl -d $WSLDistro bash -c "$zipCommand"  
  
Write-Host "ZIP created at $wslZipPath (Windows side)"  


Write-Host "=== Step 5.5: Azure CLI Login Check ==="
# Azure CLIのログイン状態を確認
$loginCheckCommand = @"
if ! az account show >/dev/null 2>&1; then
    echo "Not logged in to Azure CLI. Starting login process..."
    az login
    if [ `$? -ne 0 ]; then
        echo "Azure login failed. Please run 'az login' manually and try again."
        exit 1
    fi
else
    echo "Already logged in to Azure CLI."
    az account show --query "name" -o tsv
fi
"@ -replace "`r",""

wsl -d $WSLDistro bash -c "$loginCheckCommand"

Write-Host "=== Step 6: Azure CLI ZIP deploy ==="  
$zipPath = Join-Path $ProjectPath $zipName  
# WindowsパスをWSLパスに変換  
$wslZipPathForDeploy = "/mnt/" + $zipPath[0].ToString().ToLower() + ($zipPath.Substring(2) -replace '\\','/')  
$wslZipPathForDeploy = $wslZipPathForDeploy -replace "`r",""  

# Azure リソースの存在確認とデプロイ
$deployCommand = @"
echo "Checking if resource group '$ResourceGroup' exists..."
if ! az group show --name '$ResourceGroup' >/dev/null 2>&1; then
    echo "ERROR: Resource group '$ResourceGroup' not found."
    echo "Please create the resource group first or check the name."
    exit 1
fi

echo "Checking if app service '$AppServiceName' exists..."
if ! az webapp show --resource-group '$ResourceGroup' --name '$AppServiceName' >/dev/null 2>&1; then
    echo "ERROR: App Service '$AppServiceName' not found in resource group '$ResourceGroup'."
    echo "Please create the App Service first or check the name."
    exit 1
fi

echo "Starting deployment..."
az webapp deploy --resource-group '$ResourceGroup' --name '$AppServiceName' --src-path '$wslZipPathForDeploy' --type zip
if [ \$? -eq 0 ]; then
    echo "Deployment completed successfully!"
else
    echo "Deployment failed!"
    exit 1
fi
"@ -replace "`r",""

wsl -d $WSLDistro bash -c "$deployCommand"  
  
Write-Host "=== Step 7: App Service Set start up command ==="  
$configCommand = @"
echo "Setting startup command..."
az webapp config set --resource-group '$ResourceGroup' --name '$AppServiceName' --startup-file 'bash startup.sh'
if [ \$? -eq 0 ]; then
    echo "Startup command set successfully!"
else
    echo "Failed to set startup command!"
    exit 1
fi
"@ -replace "`r",""

wsl -d $WSLDistro bash -c "$configCommand"  
  
Write-Host "===================================================="  
Write-Host "Complete deploy to App Service"  
Write-Host "===================================================="  