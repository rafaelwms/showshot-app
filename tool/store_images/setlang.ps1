param([string]$Lang)
Get-Process shoshot -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 1
$f="$env:APPDATA\Rafael WMS\Show Shot\shared_preferences.json"
$t=[IO.File]::ReadAllText($f)
$m=[regex]::Match($t,'\\"language\\":\\"([a-zA-Z]+)\\"')
"antes: $($m.Groups[1].Value)"
if($Lang){ $t=[regex]::Replace($t,'\\"language\\":\\"[a-zA-Z]+\\"','\"language\":\"'+$Lang+'\"'); [IO.File]::WriteAllText($f,$t,(New-Object Text.UTF8Encoding($false))); $m2=[regex]::Match($t,'\\"language\\":\\"([a-zA-Z]+)\\"'); "depois: $($m2.Groups[1].Value)" }
