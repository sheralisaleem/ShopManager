# Configure-AutoStart.ps1
# Enables or disables automatic startup of Nadeem Traders when the shop PC powers on
param(
    [ValidateSet("enable", "disable", "status")]
    [string]$Action = "status"
)

$ErrorActionPreference = "Stop"

$currentDir = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not $currentDir) {
    $currentDir = (Get-Location).Path
}

$startupPath = [Environment]::GetFolderPath("Startup")
$startupShortcut = Join-Path $startupPath "Nadeem Traders POS.lnk"
$vbsLauncher = Join-Path $currentDir "Start-NadeemTraders.vbs"
$icoPath = Join-Path $currentDir "nadeem-traders.ico"

if ($Action -eq "enable") {
    $wshShell = New-Object -ComObject WScript.Shell
    $shortcut = $wshShell.CreateShortcut($startupShortcut)
    $shortcut.TargetPath = "wscript.exe"
    $shortcut.Arguments = "`"$vbsLauncher`""
    $shortcut.WorkingDirectory = $currentDir
    $shortcut.WindowStyle = 1
    $shortcut.Description = "Nadeem Traders - Smart POS & Wholesale Ledger"

    if (Test-Path $icoPath) {
        $shortcut.IconLocation = "$icoPath,0"
    }

    $shortcut.Save()
    Write-Output "[SUCCESS] Windows auto-start enabled: $startupShortcut"
}
elseif ($Action -eq "disable") {
    if (Test-Path $startupShortcut) {
        Remove-Item $startupShortcut -Force
        Write-Output "[SUCCESS] Windows auto-start disabled (shortcut removed)."
    } else {
        Write-Output "[INFO] Windows auto-start was not enabled."
    }
}
else {
    $isEnabled = Test-Path $startupShortcut
    Write-Output "Auto-start status: $(if ($isEnabled) { 'ENABLED' } else { 'DISABLED' })"
}
