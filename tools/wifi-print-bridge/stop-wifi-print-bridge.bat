@echo off
setlocal
title Smart POS - Stop Wi-Fi Print Bridge
cd /d "%~dp0"

if not exist "%~dp0stop-wifi-print-bridge.ps1" (
    echo.
    echo  This file must run from the extracted folder.
    echo.
    pause
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0stop-wifi-print-bridge.ps1"
echo.
pause
