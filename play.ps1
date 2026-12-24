$godot = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

if (-not (Test-Path -LiteralPath $godot)) {
  Write-Host "Godot was not found:"
  Write-Host $godot
  Read-Host "Press Enter"
  exit 1
}
if (-not (Test-Path -LiteralPath (Join-Path $project "project.godot"))) {
  Write-Host "The game project was not found:"
  Write-Host $project
  Read-Host "Press Enter"
  exit 1
}

function Start-Godot([string[]]$gameArgs) {
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $godot
  $psi.UseShellExecute = $true
  $quoted = foreach ($arg in $gameArgs) {
    if ($arg -match '[\s"]') { '"' + $arg + '"' } else { $arg }
  }
  $psi.Arguments = $quoted -join ' '
  [void][System.Diagnostics.Process]::Start($psi)
}

$serverLog = Join-Path $project "tests\results\server_playtest.log"
Write-Host "Starting the dedicated server and two clients..."
Write-Host "Server console exports every few seconds to:"
Write-Host $serverLog
$persist = Join-Path $project "tests\results\persist_play"
Write-Host "Persist dir: $persist"
Start-Godot @("--headless", "--path", $project, "--", "--server", "--dev-cheats", "--persist-dir", $persist, "--autosave-sec", "15")
Start-Sleep -Seconds 2
Start-Godot @("--path", $project, "--", "--client", "--character", "alpha", "--dev-token", "dev-alpha", "--window-x", "40", "--window-y", "40")
Start-Godot @("--path", $project, "--", "--client", "--character", "bravo", "--dev-token", "dev-bravo", "--window-x", "720", "--window-y", "40")
Write-Host ""
Write-Host "Two game windows should open (characters alpha / bravo)."
Write-Host "WASD move, LMB attack, R reload, 1-5 equip (blade/gun/axe/pick), E use, Tab inventory, Esc frees mouse."
Write-Host "Progress is saved under tests\results\persist_play (reconnect / restart keeps character state)."
Write-Host "Close both windows when you are done. End Godot in Task Manager if the server keeps running."
