$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$godot = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
$dist = Join-Path $project "dist"
$version = "0.1.0a"

if (-not (Test-Path -LiteralPath $godot)) {
  throw "Godot console binary was not found: $godot"
}

& $godot --headless --path $project --script res://prototypes/animation/bake_playtest_libraries.gd
if ($LASTEXITCODE -ne 0) {
  throw "Animation library bake failed with exit $LASTEXITCODE"
}

function Invoke-Export([string]$preset, [string]$outPath) {
  $dir = Split-Path -Parent $outPath
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  & $godot --headless --path $project --export-release $preset $outPath
  if ($LASTEXITCODE -ne 0) {
    throw "Export failed for $preset with exit $LASTEXITCODE"
  }
  if (-not (Test-Path -LiteralPath $outPath)) {
    throw "Export did not create $outPath"
  }
}

$releaseDir = Join-Path $dist $version
New-Item -ItemType Directory -Force -Path $releaseDir | Out-Null
$clientDir = Join-Path $releaseDir "IndustriusNature_${version}_Windows"
$winServerDir = Join-Path $releaseDir "IndustriusNature_${version}_WindowsServer"
$linuxServerDir = Join-Path $releaseDir "IndustriusNature_${version}_LinuxServer"
foreach ($dir in @($clientDir, $winServerDir, $linuxServerDir)) {
  if (Test-Path -LiteralPath $dir) {
    Remove-Item -LiteralPath $dir -Recurse -Force
  }
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
}

Invoke-Export "Windows Client" (Join-Path $clientDir "IndustriusNature.exe")
Invoke-Export "Windows Server" (Join-Path $winServerDir "IndustriusNatureServer.exe")
Invoke-Export "Linux Server" (Join-Path $linuxServerDir "IndustriusNatureServer.x86_64")

Copy-Item (Join-Path $project "docs\distribution\README.txt") (Join-Path $clientDir "README.txt")
Copy-Item (Join-Path $project "docs\distribution\LICENSES.txt") (Join-Path $clientDir "LICENSES.txt")
Copy-Item (Join-Path $project "docs\distribution\SERVER_README.txt") (Join-Path $winServerDir "README.txt")
Copy-Item (Join-Path $project "docs\distribution\LICENSES.txt") (Join-Path $winServerDir "LICENSES.txt")
Copy-Item (Join-Path $project "docs\distribution\SERVER_README.txt") (Join-Path $linuxServerDir "README.txt")
Copy-Item (Join-Path $project "docs\distribution\LICENSES.txt") (Join-Path $linuxServerDir "LICENSES.txt")

function New-Zip([string]$folder) {
  $zip = "$folder.zip"
  if (Test-Path -LiteralPath $zip) {
    Remove-Item -LiteralPath $zip -Force
  }
  Compress-Archive -Path (Join-Path $folder "*") -DestinationPath $zip
  return $zip
}

$clientZip = New-Zip $clientDir
$winServerZip = New-Zip $winServerDir
$linuxServerZip = New-Zip $linuxServerDir

$playtest = @"
Industrius Nature 0.1.0a local playtest

1. Start the Windows server:
   IndustriusNature_${version}_WindowsServer\IndustriusNatureServer.exe --server --port 7777 --persist-dir .\persist
2. Start the Windows client:
   IndustriusNature_${version}_Windows\IndustriusNature.exe
3. Connect to 127.0.0.1 port 7777 and enter a character name.

This playtest keeps server-authoritative movement. Idle, walk, jog, sprint, jump, and crouch use the blended locomotion set. Prone still uses the crouch pose, and climb still uses the walk pose.
"@
Set-Content -LiteralPath (Join-Path $releaseDir "PLAYTEST.txt") -Value $playtest -Encoding utf8

$launcher = @"
@echo off
cd /d "%~dp0"
start "Industrius Nature Server" "IndustriusNature_${version}_WindowsServer\IndustriusNatureServer.exe" --server --port 7777 --persist-dir "%~dp0persist"
timeout /t 2 /nobreak >nul
start "Industrius Nature" "IndustriusNature_${version}_Windows\IndustriusNature.exe"
"@
Set-Content -LiteralPath (Join-Path $releaseDir "Play 0.1.0a.bat") -Value $launcher -Encoding ascii

Write-Host "CLIENT_ZIP=$clientZip SIZE=$((Get-Item -LiteralPath $clientZip).Length)"
Write-Host "WINDOWS_SERVER_ZIP=$winServerZip SIZE=$((Get-Item -LiteralPath $winServerZip).Length)"
Write-Host "LINUX_SERVER_ZIP=$linuxServerZip SIZE=$((Get-Item -LiteralPath $linuxServerZip).Length)"
Write-Host "RELEASE_DIR=$releaseDir"
