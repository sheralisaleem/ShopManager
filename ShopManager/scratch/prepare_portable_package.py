import shutil
import os

target = "Publish/NadeemTraders"
os.makedirs(target, exist_ok=True)

# Copy database
if os.path.exists("shopmanager.db"):
    shutil.copy2("shopmanager.db", os.path.join(target, "shopmanager.db"))
    print("Copied shopmanager.db")

# Copy icon
if os.path.exists("nadeem-traders.ico"):
    shutil.copy2("nadeem-traders.ico", os.path.join(target, "nadeem-traders.ico"))
    print("Copied nadeem-traders.ico")

# Copy batch/ps1 utilities
files_to_copy = [
    "Stop-NadeemTraders.bat",
    "Restart-NadeemTraders.bat",
    "Create-DesktopShortcut.bat",
    "Create-DesktopShortcut.ps1",
    "Configure-AutoStart.ps1",
    "Enable-WindowsAutoStart.bat",
    "Disable-WindowsAutoStart.bat"
]
for f in files_to_copy:
    if os.path.exists(f):
        shutil.copy2(f, os.path.join(target, f))
        print(f"Copied {f}")

# Portable Start-NadeemTraders.vbs that runs ShopManager.exe directly (zero dotnet installation required)
portable_vbs = """Option Explicit

Dim oShell, oFSO, sCurDir, sUrl, bRunning, iRetries

Set oShell = CreateObject("WScript.Shell")
Set oFSO = CreateObject("Scripting.FileSystemObject")

sCurDir = oFSO.GetParentFolderName(WScript.ScriptFullName)
oShell.CurrentDirectory = sCurDir
sUrl = "http://localhost:5000"

Function IsServerActive()
    On Error Resume Next
    Dim http
    Set http = CreateObject("MSXML2.ServerXMLHTTP.6.0")
    http.setTimeouts 800, 800, 800, 800
    http.Open "GET", "http://localhost:5000", False
    http.Send
    If Err.Number = 0 And (http.Status = 200 Or http.Status = 302 Or http.Status = 404) Then
        IsServerActive = True
    Else
        IsServerActive = False
    End If
    Set http = Nothing
    On Error GoTo 0
End Function

bRunning = IsServerActive()

If Not bRunning Then
    ' Launch standalone ShopManager.exe silently (0 = vbHide)
    oShell.Run Chr(34) & sCurDir & "\\ShopManager.exe" & Chr(34) & " --urls http://localhost:5000", 0, False

    iRetries = 0
    Do While iRetries < 30
        WScript.Sleep 500
        If IsServerActive() Then
            Exit Do
        End If
        iRetries = iRetries + 1
    Loop
End If

' Open browser directly to POS terminal
oShell.Run sUrl, 1, False

Set oShell = Nothing
Set oFSO = Nothing
"""

with open(os.path.join(target, "Start-NadeemTraders.vbs"), "w", encoding="utf-8") as f:
    f.write(portable_vbs)
print("Generated portable Start-NadeemTraders.vbs")

# Write clean instruction file
readme = """============================================================
   NADEEM TRADERS - STANDALONE PORTABLE INSTALLATION
============================================================

HOW TO RUN ON THIS NEW COMPUTER:

STEP 1: Copy this entire 'NadeemTraders' folder anywhere on
        this computer (for example: C:\\NadeemTraders).

STEP 2: Double-click 'Create-DesktopShortcut.bat'.
        This automatically creates the branded 'Nadeem Traders POS'
        icon on your Windows Desktop!

STEP 3: Double-click the 'Nadeem Traders POS' icon on your Desktop!
        - It starts silently in the background (no black terminal).
        - It automatically opens your browser straight to the Smart POS.

OPTIONAL:
- If you want the app to start automatically when this computer
  turns on in the morning, double-click 'Enable-WindowsAutoStart.bat'.
- To stop the background server at night, double-click 'Stop-NadeemTraders.bat'.

NOTE:
- Everything is 100% self-contained! You do NOT need to install
  .NET, Visual Studio, SDKs, or any developer tools on this PC.
- All your customer ledgers, invoices, products, and Khata
  are safely stored in 'shopmanager.db' in this folder.
============================================================
"""

with open(os.path.join(target, "INSTRUCTIONS.txt"), "w", encoding="utf-8") as f:
    f.write(readme)
print("Generated INSTRUCTIONS.txt")

print("\nStandalone portable bundle successfully prepared in Publish/NadeemTraders!")
