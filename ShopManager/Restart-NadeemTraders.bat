@echo off
title Restart Nadeem Traders Server
echo ========================================================
echo   Nadeem Traders - Restarting POS & Wholesale System...
echo ========================================================
taskkill /F /IM ShopManager.exe >nul 2>&1
timeout /t 1 >nul
start "" wscript.exe "%~dp0Start-NadeemTraders.vbs"
echo [OK] Launch initiated.
timeout /t 2 >nul
