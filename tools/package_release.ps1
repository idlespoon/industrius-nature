$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$godot = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
$dist = Join-Path $project "dist"
$version = "0.0.9a"

if (-not (Test-Path -LiteralPath $godot)) {
  throw "Godot console binary was not found: $godot"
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

$clientDir = Join-Path $dist "IndustriusNature_${version}_Windows"
$winServerDir = Join-Path $dist "IndustriusNature_${version}_WindowsServer"
$linuxServerDir = Join-Path $dist "IndustriusNature_${version}_LinuxServer"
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
Write-Host "CLIENT_ZIP=$clientZip SIZE=$((Get-Item -LiteralPath $clientZip).Length)"
Write-Host "WINDOWS_SERVER_ZIP=$winServerZip SIZE=$((Get-Item -LiteralPath $winServerZip).Length)"
Write-Host "LINUX_SERVER_ZIP=$linuxServerZip SIZE=$((Get-Item -LiteralPath $linuxServerZip).Length)"
