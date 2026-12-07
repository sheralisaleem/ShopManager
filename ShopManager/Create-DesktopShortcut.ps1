# Create-DesktopShortcut.ps1
# Creates a dedicated Windows Desktop Shortcut with the Nadeem Traders emblem
$ErrorActionPreference = "Stop"

$currentDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $currentDir) {
    $currentDir = (Get-Location).Path
}

$desktopPath = [Environment]::GetFolderPath("Desktop")
$shortcutPath = Join-Path $desktopPath "Nadeem Traders POS.lnk"

$vbsLauncher = Join-Path $currentDir "Start-NadeemTraders.vbs"
$icoPath = Join-Path $currentDir "nadeem-traders.ico"

$wshShell = New-Object -ComObject WScript.Shell
$shortcut = $wshShell.CreateShortcut($shortcutPath)
$shortcut.TargetPath = "wscript.exe"
$shortcut.Arguments = "`"$vbsLauncher`""
$shortcut.WorkingDirectory = $currentDir
$shortcut.WindowStyle = 1
$shortcut.Description = "Nadeem Traders - Smart POS & Wholesale Ledger"

if (Test-Path $icoPath) {
    $shortcut.IconLocation = "$icoPath,0"
}

$shortcut.Save()

Write-Output "[SUCCESS] Desktop shortcut created at: $shortcutPath"
