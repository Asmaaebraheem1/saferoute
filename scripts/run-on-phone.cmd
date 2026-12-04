@echo off
rem Build, install and hot-reload the app on a USB-connected Android phone.
rem The phone reaches the local backend through `adb reverse`, so no Wi-Fi setup is needed.
rem
rem   scripts\run-on-phone.cmd            (first connected device)
rem   scripts\run-on-phone.cmd R9YR90K1KNX
setlocal
set DEVICE=%1
set ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe
if not exist "%ADB%" set ADB=adb

echo [1/3] checking device...
"%ADB%" devices
if errorlevel 1 goto :fail

echo [2/3] forwarding tcp:5000 to the backend...
"%ADB%" reverse tcp:5000 tcp:5000
if errorlevel 1 goto :fail

echo [3/3] building and running (Ctrl+C stops hot reload)...
cd /d "%~dp0..\mobile"
if "%DEVICE%"=="" (
  flutter run --dart-define=API_BASE_URL=http://127.0.0.1:5000/api/v1
) else (
  flutter run -d %DEVICE% --dart-define=API_BASE_URL=http://127.0.0.1:5000/api/v1
)
goto :eof

:fail
echo.
echo FAILED - is the phone connected and "Allow USB debugging" tapped?
exit /b 1
