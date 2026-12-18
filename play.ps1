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

Write-Host "Starting the dedicated server and two clients..."
Start-Godot @("--headless", "--path", $project, "--", "--server")
Start-Sleep -Seconds 2
Start-Godot @("--path", $project, "--", "--client", "--window-x", "40", "--window-y", "40")
Start-Godot @("--path", $project, "--", "--client", "--window-x", "720", "--window-y", "40")
Write-Host ""
Write-Host "Two game windows should open."
Write-Host "WASD moves, E interacts, Tab inventory, the mouse looks, and Esc frees the mouse."
Write-Host "Close both windows when you are done. End Godot in Task Manager if the server keeps running."
