# Builds one zip for an invited playtester: a single game that can play alone, host, or join.
# Needs the local licensed art, the Terrain3D addon, and the Godot 4.8 export templates.
param(
  [string]$Godot = "C:\Users\$env:USERNAME\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
)
$ErrorActionPreference = "Stop"
$project = Split-Path -Parent $PSScriptRoot
$info = Get-Content -LiteralPath (Join-Path $project "game\build_info.gd") -Raw
if ($info -notmatch 'VERSION := "([^"]+)"') { throw "Build version was not found" }
$version = $Matches[1]

foreach ($needed in @("assets\quaternius_runtime", "assets\wildlife_runtime", "assets\ui\icons\tools", "addons\terrain_3d", "world\outpost\data")) {
  if (-not (Test-Path -LiteralPath (Join-Path $project $needed))) { throw "Missing $needed. The package would be incomplete." }
}
if (-not (Test-Path -LiteralPath $Godot)) { throw "Godot console binary was not found: $Godot" }

$dist = Join-Path $project "dist\playtest"
$folder = Join-Path $dist "IndustriusNature_${version}"
$zip = "$folder.zip"
if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force }
if (Test-Path -LiteralPath $zip) { Remove-Item -LiteralPath $zip -Force }
New-Item -ItemType Directory -Force -Path $folder | Out-Null

$exe = Join-Path $folder "IndustriusNature.exe"
& $Godot --headless --path $project --export-release "Windows Client" $exe
if ($LASTEXITCODE -ne 0) { throw "Export failed with exit $LASTEXITCODE" }
if (-not (Test-Path -LiteralPath $exe)) { throw "Export did not create $exe" }
if (-not (Get-ChildItem -LiteralPath $folder -Filter "*terrain*.dll")) { throw "The Terrain3D library is missing next to the game" }

Copy-Item -LiteralPath (Join-Path $project "docs\distribution\PLAYTEST_README.txt") -Destination (Join-Path $folder "README.txt")
Copy-Item -LiteralPath (Join-Path $project "docs\distribution\LICENSES.txt") -Destination $folder

# The zip keeps one top folder, so extracting it does not scatter files.
Compress-Archive -LiteralPath $folder -DestinationPath $zip
Write-Host "ZIP=$zip SIZE=$((Get-Item -LiteralPath $zip).Length) SHA256=$((Get-FileHash -LiteralPath $zip).Hash)"
