# Face "HdR Map Mod.exe" din codul aflat in "HdR Map Mod.cmd", cu compilatorul C# inclus in Windows.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$code = [IO.File]::ReadAllText("$root\HdR Map Mod.cmd")
$source = Join-Path ([IO.Path]::GetTempPath()) 'HdRMapMod.cs'
[IO.File]::WriteAllText($source, $code.Substring($code.IndexOf('//CSSTART')))
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /platform:anycpu /optimize+ `
    "/out:$root\HdR Map Mod.exe" "/win32icon:$PSScriptRoot\exe\icon.ico" "/win32manifest:$PSScriptRoot\exe\app.manifest" `
    /r:System.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll "$PSScriptRoot\exe\Main.cs" $source
if ($LASTEXITCODE) { throw 'The build failed' }
Remove-Item $source
