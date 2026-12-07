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

WScript.Echo "IsServerActive: " & IsServerActive()
