@echo off
title FoodSmart PoC Demo Server
cd /d "%~dp0backend"
if not exist ".venv\Scripts\uvicorn.exe" (
    echo [!] Chua tim thay .venv. Vui long chay pip install -r requirements.txt truoc.
    pause
    exit /b 1
)
echo Dang khoi dong Demo Web + API tai http://localhost:8000 ...
start "" http://localhost:8000
".venv\Scripts\uvicorn.exe" app.main:app --host 0.0.0.0 --port 8000
