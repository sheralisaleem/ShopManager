@echo off
title Disable Nadeem Traders Windows Auto-Start
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Configure-AutoStart.ps1" disable
echo.
pause
