@echo off
setlocal
set "ROOT=%~dp0.."
cd /d "%ROOT%\backend" 2>nul
if errorlevel 1 (
  echo FAIL: backend folder not found
  exit /b 1
)
if not exist ".venv\Scripts\python.exe" (
  echo FAIL: backend\.venv missing - run the steps in docs\01-installation.md first
  exit /b 1
)
if not exist "instance\saferoute.sqlite3" (
  echo Seeding the database first ...
  ".venv\Scripts\python.exe" -m flask --app run.py db upgrade
  ".venv\Scripts\python.exe" -m flask --app run.py seed
)
echo Starting the backend on http://127.0.0.1:5000 ...
start "saferoute-backend" ".venv\Scripts\python.exe" run.py
timeout /t 4 >nul
start "" "http://127.0.0.1:5000/admin/login"
echo.
echo Admin panel : http://127.0.0.1:5000/admin/login
echo API docs    : http://127.0.0.1:5000/api/
echo Logins      : docs\demo-script.md
echo Stop with   : taskkill /FI "WINDOWTITLE eq saferoute-backend*" /F
exit /b 0
