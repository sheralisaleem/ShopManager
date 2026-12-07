@echo off
title Stop Nadeem Traders Server
echo ========================================================
echo   Nadeem Traders - Wholesale Tissue Distribution
echo   Stopping background server...
echo ========================================================
taskkill /F /IM ShopManager.exe >nul 2>&1
echo [OK] Server stopped successfully.
timeout /t 2 >nul
