# Opens a launcher in the given folder on a COPIED save, looks at the menu window, closes it again.
param([string]$p, [string]$file = "Play_Galaxy.ps1", [string]$Saves = "msave_check")
$log="$p\play_data\server_galaxy.log"
$h = Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$p\$file`" -Saves $Saves" -PassThru
$end=(Get-Date).AddSeconds(200); $c=$null
while((Get-Date) -lt $end -and -not $c){ Start-Sleep 2; $c=Get-CimInstance Win32_Process -Filter "ParentProcessId=$($h.Id) and Name like 'Godot%'" | ? { $_.CommandLine -match '--menu' } }
if($c){
  "client up"; Start-Sleep 25; Get-Process -Id $c.ProcessId | select MainWindowTitle,Responding | ft -auto
  Stop-Process -Id $c.ProcessId; [void]$h.WaitForExit(60000)
} else { "no client" }
"launcher exited: $($h.HasExited)"
Get-Content $log -Tail 3
