@echo off
:: BatchGotAdmin
:-------------------------------------
IF "%PROCESSOR_ARCHITECTURE%" EQU "amd64" (
>nul 2>&1 "%SYSTEMROOT%\SysWOW64\cacls.exe" "%SYSTEMROOT%\SysWOW64\config\system"
) ELSE (
>nul 2>&1 "%SYSTEMROOT%\system32\cacls.exe" "%SYSTEMROOT%\system32\config\system"
)

if '%errorlevel%' NEQ '0' (
    echo Requesting administrative privileges...
    goto UACPrompt
) else ( goto gotAdmin )

:UACPrompt
    echo Set UAC = CreateObject^("Shell.Application"^) > "%temp%\getadmin.vbs"
    set params = %*:"=""
    echo UAC.ShellExecute "cmd.exe", "/c ""%~s0"" %params%", "", "runas", 1 >> "%temp%\getadmin.vbs"
    "%temp%\getadmin.vbs"
    del "%temp%\getadmin.vbs"
    exit /B

:gotAdmin
    pushd "%CD%"
    CD /D "%~dp0"
:--------------------------------------

echo ========================================================
echo   Nadeem Traders - Enabling Port 5000 in Windows Firewall
echo ========================================================
echo.

netsh advfirewall firewall delete rule name="Nadeem Traders POS Sync (Port 5000)" >nul 2>&1
netsh advfirewall firewall add rule name="Nadeem Traders POS Sync (Port 5000)" dir=in action=allow protocol=TCP localport=5000 profile=any

echo.
echo ========================================================
echo   SUCCESS: Port 5000 is now OPEN in Windows Firewall!
echo   Your mobile phone on Wi-Fi can now sync seamlessly.
echo ========================================================
echo.
pause
