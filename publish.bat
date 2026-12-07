@echo off
title Publish Nadeem Traders Release Package
echo ========================================================
echo   Nadeem Traders - Building ^& Publishing Release Package
echo ========================================================
echo.
echo Stopping running instances if any...
taskkill /F /IM ShopManager.exe >nul 2>&1
timeout /t 1 >nul

echo.
echo Publishing self-contained win-x64 release build...
dotnet publish "%~dp0ShopManager\ShopManager.csproj" -c Release -r win-x64 --self-contained true -o "%~dp0ShopManager\Publish\NadeemTraders"

if %ERRORLEVEL% EQU 0 (
    echo.
    echo ========================================================
    echo   [SUCCESS] Publish completed successfully!
    echo   Output folder: %~dp0ShopManager\Publish\NadeemTraders
    echo ========================================================
) else (
    echo.
    echo [ERROR] Publish failed with error code %ERRORLEVEL%.
)
echo.
pause
