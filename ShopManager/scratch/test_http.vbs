On Error Resume Next
Dim http
Set http = CreateObject("MSXML2.ServerXMLHTTP.6.0")
http.setTimeouts 800, 800, 800, 800
http.Open "GET", "http://localhost:5000", False
http.Send
WScript.Echo "Err.Number: " & Err.Number & " Desc: " & Err.Description
WScript.Echo "Status: " & http.Status
