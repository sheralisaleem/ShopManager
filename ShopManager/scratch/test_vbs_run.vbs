Dim sh, fso, curDir
Set sh = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
curDir = fso.GetParentFolderName(WScript.ScriptFullName)
sh.CurrentDirectory = "C:\CODING\DotNet\ShopManager\ShopManager"
sh.Run "cmd.exe /c cd > """ & curDir & "\vbs_cwd_output.txt""", 0, True
