Dim sh, fso, curDir
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
curDir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.CurrentDirectory = "C:\CODING\DotNet\ShopManager\ShopManager"
sh.Run "cmd.exe /c dotnet run --urls http://localhost:5000 > """ & curDir & "\vbs_dotnet_output.log"" 2>&1", 0, True
