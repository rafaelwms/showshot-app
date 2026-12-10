# restart the debug app inside the interactive session (DPI-unaware, so the window can be 1440x900 logical) and wait for its server
$exe='C:\projects\show-shot-app\build\windows\arm64\runner\Debug\shoshot.exe'
@"
@echo off
set __COMPAT_LAYER=DPIUNAWARE
start "" "$exe"
"@ | Set-Content C:\Users\rafaelwms\store\run_dbg.cmd -Encoding ASCII
try { $c=New-Object Net.Sockets.TcpClient('127.0.0.1',47391); $s=$c.GetStream(); $w=New-Object IO.StreamWriter($s); $w.AutoFlush=$true; $w.WriteLine('quit'); $c.Close() } catch {}
Start-Sleep 2; Get-Process shoshot -EA SilentlyContinue | Stop-Process -Force; Start-Sleep 1
$u="$env:COMPUTERNAME\$env:USERNAME"
schtasks /Create /TN ssdbg /TR "C:\Users\rafaelwms\store\run_dbg.cmd" /SC ONCE /ST 00:00 /RU $u /IT /RL LIMITED /F | Out-Null
schtasks /Run /TN ssdbg | Out-Null
$ok=$false
for($i=0;$i -lt 30;$i++){ Start-Sleep 1; try{ $c=New-Object Net.Sockets.TcpClient('127.0.0.1',47391); $c.Close(); $ok=$true; break }catch{} }
schtasks /Delete /TN ssdbg /F | Out-Null
Start-Sleep 2
if($ok){'fresh-ok'}else{'SEM SERVIDOR'}
