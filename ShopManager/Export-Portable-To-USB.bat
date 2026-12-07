@echo off
title Export Nadeem Traders Portable Package
echo ========================================================
echo   Nadeem Traders - Export Standalone Portable Package
echo ========================================================
echo Refreshing database and scripts in Publish\NadeemTraders...
copy /Y "%~dp0shopmanager.db" "%~dp0Publish\NadeemTraders\shopmanager.db" >nul
copy /Y "%~dp0nadeem-traders.ico" "%~dp0Publish\NadeemTraders\nadeem-traders.ico" >nul
copy /Y "%~dp0Allow-Firewall-For-Mobile-Sync.bat" "%~dp0Publish\NadeemTraders\Allow-Firewall-For-Mobile-Sync.bat" >nul
echo [OK] Portable package is fully up-to-date!
echo.
echo Location: %~dp0Publish\NadeemTraders
echo.
echo Opening folder so you can copy 'NadeemTraders' to your USB drive...
explorer.exe "%~dp0Publish"
pause
