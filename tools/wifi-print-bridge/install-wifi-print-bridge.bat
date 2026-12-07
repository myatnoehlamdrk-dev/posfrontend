@echo off
setlocal
title Smart POS - Install Wi-Fi Print Bridge
cd /d "%~dp0"

if not exist "%~dp0install-wifi-print-bridge.ps1" (
    echo.
    echo  This file must run from the extracted folder.
    echo.
    echo  Right-click wifi-print-bridge.zip ^> Extract All,
    echo  then run install-wifi-print-bridge.bat from the extracted folder.
    echo.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install-wifi-print-bridge.ps1"
echo.
pause
