@echo off
setlocal
cd /d "%~dp0.."
if "%BASE_URL%"=="" set "BASE_URL=http://127.0.0.1:5000/api/v1"
echo Smoke test against %BASE_URL%
if exist "backend\.venv\Scripts\python.exe" (
  "backend\.venv\Scripts\python.exe" scripts\smoke.py
) else (
  python scripts\smoke.py
)
exit /b %errorlevel%
