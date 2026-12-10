param([Parameter(ValueFromRemainingArguments=$true)][string[]]$Cmds)
$c=New-Object Net.Sockets.TcpClient('127.0.0.1',47391)
$s=$c.GetStream(); $r=New-Object IO.StreamReader($s); $w=New-Object IO.StreamWriter($s); $w.AutoFlush=$true
foreach($cmd in $Cmds){
  if($cmd -like 'sleep *'){ Start-Sleep -Milliseconds ([int]([double]($cmd.Split(' ')[1])*1000)); continue }
  $w.WriteLine($cmd); $line=$r.ReadLine(); "$cmd -> $line"
}
$c.Close()
