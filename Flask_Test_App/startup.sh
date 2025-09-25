#!/bin/bash  
echo 'Activating virtual environment...'  
source /home/site/wwwroot/.venv/bin/activate  
echo 'Installing dependencies from wheelhouse...'  
pip install --no-index --find-links=/home/site/wwwroot/wheelhouse -r /home/site/wwwroot/requirements.txt  
echo 'Starting app...'  
gunicorn --bind=0.0.0.0 --timeout 600 app:app  