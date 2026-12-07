@echo off
title Build Nadeem Traders Mobile APK
cd /d %~dp0
call flutter build apk --release
echo.
echo APK generated at: build\app\outputs\flutter-apk\app-release.apk
pause
