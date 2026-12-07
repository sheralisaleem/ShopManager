@echo off
title Enable Nadeem Traders Windows Auto-Start
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Configure-AutoStart.ps1" enable
echo.
pause
