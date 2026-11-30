@echo off
setlocal
title Smart POS - Wi-Fi Print Bridge
cd /d "%~dp0"

if not exist "%~dp0wifi-print-bridge.ps1" (
    echo.
    echo  This file must run from the extracted folder.
    echo.
    echo  Right-click wifi-print-bridge.zip ^> Extract All,
    echo  then run start-wifi-print-bridge.bat from the extracted folder.
    echo.
    pause
    exit /b 1
)

echo Starting the Smart POS Wi-Fi print bridge...
echo Keep the window open while the web app is printing.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0wifi-print-bridge.ps1"
echo.
echo The bridge has stopped.
pause
