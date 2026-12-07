Option Explicit

Dim oShell, oFSO, sCurDir, sUrl, bRunning, iRetries, sExePath, sCmd

Set oShell = CreateObject("WScript.Shell")
Set oFSO = CreateObject("Scripting.FileSystemObject")

' Determine current directory from script location
sCurDir = oFSO.GetParentFolderName(WScript.ScriptFullName)
oShell.CurrentDirectory = sCurDir
sUrl = "http://localhost:5000"

Function IsServerActive()
    IsServerActive = False
    On Error Resume Next
    Dim http
    Set http = CreateObject("MSXML2.ServerXMLHTTP.6.0")
    http.setTimeouts 500, 500, 500, 500
    http.Open "GET", "http://localhost:5000", False
    http.Send
    If Err.Number = 0 Then
        If http.Status = 200 Or http.Status = 302 Or http.Status = 404 Then
            IsServerActive = True
        End If
    End If
    Set http = Nothing
    Err.Clear
    On Error GoTo 0
End Function

' 1. Check if server is already running
bRunning = IsServerActive()

If Not bRunning Then
    ' Determine executable path: prefer direct binary for sub-second startup
    If oFSO.FileExists(sCurDir & "\bin\Debug\net8.0\ShopManager.exe") Then
        sExePath = sCurDir & "\bin\Debug\net8.0\ShopManager.exe"
        sCmd = Chr(34) & sExePath & Chr(34) & " --urls http://0.0.0.0:5000"
    ElseIf oFSO.FileExists(sCurDir & "\ShopManager.exe") Then
        sExePath = sCurDir & "\ShopManager.exe"
        sCmd = Chr(34) & sExePath & Chr(34) & " --urls http://0.0.0.0:5000"
    Else
        sCmd = "dotnet run --urls http://0.0.0.0:5000"
    End If

    ' Launch silently in background (0 = vbHide, False = non-blocking)
    oShell.Run sCmd, 0, False

    ' Wait for server to become responsive (up to 20 seconds, polling every 300ms)
    iRetries = 0
    Do While iRetries < 60
        WScript.Sleep 300
        If IsServerActive() Then
            Exit Do
        End If
        iRetries = iRetries + 1
    Loop
End If

' 2. Ensure server is active before opening browser
If IsServerActive() Then
    oShell.Run "cmd /c start " & sUrl, 0, False
Else
    MsgBox "Nadeem Traders server could not be reached." & vbCrLf & _
           "Please verify no other application is blocking port 5000.", _
           vbExclamation, "Nadeem Traders POS"
End If

Set oShell = Nothing
Set oFSO = Nothing
