# Flask App Azure App Service Deploy Script

このスクリプトは、FlaskアプリケーションをAzure App Serviceに自動デプロイするPowerShellスクリプトです。WSL（Windows Subsystem for Linux）環境を使用して、Linuxベースのwheelファイルを生成し、Azure CLIでデプロイを実行します。

## 📋 必要な前提条件

### 1. Windows環境
- Windows 10/11 with WSL2
- PowerShell 5.1 以上

### 2. WSL環境
- Ubuntu 22.04 LTS (推奨)
- Azure CLI がインストール済み

### 3. Azure環境
- Azureサブスクリプション
- リソースグループが作成済み
- Linux App Service Plan
- App Service (Python runtime)

## 🚀 セットアップ手順

### Step 1: WSL Ubuntu のインストール
```powershell
wsl --install -d Ubuntu-22.04
```

### Step 2: WSL環境でのAzure CLI インストール
```bash
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
```

### Step 3: Azureリソースの準備
#### オプション1: Azure Portal での手動作成
Azure Portalで以下を作成：
- リソースグループ
- Linux App Service Plan
- App Service (Python 3.10 runtime)

#### オプション2: Azure CLI での自動作成（推奨）
WSLでAzure CLIを使用してリソースを作成：

```bash
# Azureにログイン
az login

# リソースグループを作成
az group create --name my-flask-rg --location japaneast

# Linux App Service Planを作成
az appservice plan create --name my-flask-plan --resource-group my-flask-rg --location japaneast --sku B1 --is-linux

# Python 3.10 ランタイムでApp Serviceを作成
az webapp create --resource-group my-flask-rg --plan my-flask-plan --name my-flask-app --runtime 'PYTHON:3.10'
```

**注意**: `my-flask-app` の部分は全世界でユニークな名前に変更してください。

## 📁 プロジェクト構成

Flaskアプリケーションのディレクトリは以下の構成である必要があります：

```
your-flask-app/
├── app.py              # メインのFlaskアプリケーション
├── requirements.txt    # Pythonの依存関係
└── (その他のアプリファイル)
```

### 最小限の app.py 例
```python
from flask import Flask

app = Flask(__name__)

@app.route('/')
def hello_world():
    return 'Hello, World!'

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8000)
```

### requirements.txt 例
```
Flask==2.3.3
gunicorn==21.2.0
```

## 🎯 使用方法

### 基本的な使用方法

#### 方法1: パラメータ指定
```powershell
PowerShell.exe -ExecutionPolicy Bypass -File ".\deploy-closed-app-sample.ps1" -ProjectPath "C:\path\to\your\flask-app" -ResourceGroup "your-resource-group" -AppServiceName "your-app-service"
```

#### 方法2: 設定ファイル使用（推奨）
```powershell
# 設定ファイルを使用
PowerShell.exe -ExecutionPolicy Bypass -File ".\deploy-closed-app-sample.ps1" -ConfigFile ".\deploy-config.json"

# 開発環境用設定ファイル
PowerShell.exe -ExecutionPolicy Bypass -File ".\deploy-closed-app-sample.ps1" -ConfigFile ".\deploy-config-dev.json"

# 本番環境用設定ファイル
PowerShell.exe -ExecutionPolicy Bypass -File ".\deploy-closed-app-sample.ps1" -ConfigFile ".\deploy-config-prod.json"
```

#### 方法3: 設定ファイルとパラメータの組み合わせ
```powershell
# 設定ファイルをベースに、一部パラメータを上書き
PowerShell.exe -ExecutionPolicy Bypass -File ".\deploy-closed-app-sample.ps1" -ConfigFile ".\deploy-config.json" -ProjectPath "C:\different\path"
```

### 設定ファイル（deploy-config.json）

設定ファイルはJSON形式で作成します：

```json
{
    "ResourceGroup": "my-flask-rg",
    "AppServiceName": "my-flask-app",
    "ProjectPath": "D:\\Factory\\nisca\\Flask_Test_App",
    "PythonVersion": "3.10",
    "WSLDistro": "Ubuntu-22.04"
}
```

### パラメータ説明

| パラメータ | 説明 | デフォルト値 | 必須 |
|-----------|------|-------------|------|
| `ProjectPath` | Flaskアプリのパス | - | ✅ |
| `ResourceGroup` | Azureリソースグループ名 | - | ✅ |
| `AppServiceName` | Azure App Service名 | - | ✅ |
| `PythonVersion` | Pythonバージョン | `3.10` | ❌ |
| `WSLDistro` | WSLディストリビューション名 | `Ubuntu-22.04` | ❌ |
| `ConfigFile` | 設定ファイルのパス | - | ❌ |

### 実行例

```powershell
# 設定ファイルを使用してデプロイ（推奨）
PowerShell.exe -ExecutionPolicy Bypass -File ".\deploy-closed-app-sample.ps1" -ConfigFile ".\deploy-config.json"

# パラメータを直接指定してテスト用のFlaskアプリをデプロイ
PowerShell.exe -ExecutionPolicy Bypass -File ".\deploy-closed-app-sample.ps1" -ProjectPath "D:\Factory\nisca\Flask_Test_App" -ResourceGroup "my-flask-rg" -AppServiceName "my-flask-app"
```

## 🎯 動作確認

デプロイ完了後、以下のURLでFlaskアプリにアクセスできます：

- **メインページ**: https://my-flask-app.azurewebsites.net/
- **ヘルスチェック**: https://my-flask-app.azurewebsites.net/health

**注意**: 初回アクセス時は起動に30秒～1分程度時間がかかる場合があります。

## 🔄 デプロイプロセス

スクリプトは以下の手順でデプロイを実行します：

1. **Step 0**: WSL環境でのPython 3.10セットアップ
2. **Step 1**: 仮想環境作成とLinux wheelファイル生成
3. **Step 2**: startup.shスクリプト自動生成
4. **Step 3**: startup.shに実行権限付与
5. **Step 4**: 不要ファイル削除（__pycache__, .pytest_cache等）
6. **Step 5**: ZIPファイル作成
7. **Step 5.5**: Azure CLIログイン状態確認・ログイン
8. **Step 6**: Azure App ServiceへのZIPデプロイ
9. **Step 7**: App Serviceスタートアップコマンド設定

## 🛠️ トラブルシューティング

### よくあるエラーと解決方法

#### 1. PowerShell実行ポリシーエラー
```
スクリプトの実行が無効になっています
```
**解決方法**: `-ExecutionPolicy Bypass` を使用してスクリプトを実行

#### 2. WSLディストリビューション未インストール
```
WSL distribution not found
```
**解決方法**: Ubuntu-22.04をインストール
```powershell
wsl --install -d Ubuntu-22.04
```

#### 3. Azure CLI未ログイン
```
Please run 'az login' to access your accounts
```
**解決方法**: スクリプトが自動的にログインプロセスを開始します

#### 4. Azureリソース未存在
```
Resource group 'xxx' not found
```
**解決方法**: Azure Portalで該当リソースを作成するか、正しい名前を指定

### 5. Python仮想環境エラー
```
python3-venv package required
```
**解決方法**: WSL環境で以下を実行
```bash
sudo apt install python3.10-venv
```

## 📝 生成されるファイル

デプロイ処理中に以下のファイルが自動生成されます：

- `startup.sh`: App Service起動スクリプト
- `wheelhouse/`: Linux互換のPythonパッケージ
- `app.zip`: デプロイ用ZIPファイル
- `.venv/`: Python仮想環境

## 🔒 セキュリティ考慮事項

- Azure CLIの認証情報は安全に保管されます
- 機密情報を含むファイルはデプロイ対象から除外してください
- 本番環境では適切なアクセス制御を設定してください

## 📞 サポート

問題が発生した場合：

1. エラーメッセージを確認
2. 前提条件が満たされているか確認
3. WSL環境とAzure CLIの動作確認
4. Azureリソースの存在確認

## 🎉 成功時の出力例

```
=== Step 0: WSL Python 3.10 install ===
Python 3.10.12

=== Step 1: WSL generate Linux wheel ===
Successfully installed pip-25.2

=== Step 2: startup.sh auto generation ===
startup.sh created successfully

=== Step 3: add access role for startup.sh ===
Permissions set successfully

=== Step 4: delete unnecessary files ===
Cleanup completed

=== Step 5: ZIP ===
ZIP created at /mnt/d/Factory/nisca/Flask_Test_App/app.zip (Windows side)

=== Step 5.5: Azure CLI Login Check ===
Already logged in to Azure CLI.
ME-MngEnvMCAP626873-yukichiba-1

=== Step 6: Azure CLI ZIP deploy ===
Checking if resource group 'my-flask-rg' exists...
Checking if app service 'my-flask-app' exists...
Starting deployment...
Deployment completed successfully!
You can visit your app at: http://my-flask-app.azurewebsites.net

=== Step 7: App Service Set start up command ===
Setting startup command...
Startup command set successfully!

====================================================
Complete deploy to App Service
====================================================
```

---

**更新日**: 2025-09-25  
**バージョン**: 1.0  
**作成者**: Deploy Script Team