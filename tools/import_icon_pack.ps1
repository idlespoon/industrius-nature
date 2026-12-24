#Requires -Version 5.1
<#
.SYNOPSIS
  Import polyperfect Low Poly Icon Pack into assets/ui/icons (local only).
  Source PNGs are Unity Asset Store licensed — do NOT commit them to public git.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

Add-Type -AssemblyName System.Drawing

$packRoot = Join-Path $root 'assets\Low Poly Icon Pack'
$iconsRoot = Join-Path $root 'assets\ui\icons'
$manifestPath = Join-Path $iconsRoot 'icon_manifest.json'
$size = 512

if (-not (Test-Path -LiteralPath $packRoot)) {
  Write-Error "Missing source pack: $packRoot"
}

$categoryMap = @{
  'Tools' = 'tools'
  'Weapons' = 'weapons'
  'Survival' = 'items'
  'Resources Items' = 'materials'
  'Resources Nature' = 'resources'
  'Food' = 'items'
  'Fruits' = 'items'
  'Drinks' = 'items'
  'Barrels' = 'industrial'
  'Building Parts' = 'buildings'
  'Places' = 'locations'
  'Scifi' = 'industrial'
  'Electronics' = 'industrial'
  'UI' = 'general'
  'Common' = 'general'
  'Magic' = 'abilities'
  'Fantasy Items' = 'skills'
  'Fantasy' = 'skills'
  'Fantasy Creatures' = 'abilities'
  'Clothes Fantasy' = 'armor'
  'Clothes City' = 'armor'
  'Nature' = 'resources'
  'Vehicles' = 'navigation'
  'War' = 'weapons'
  'Coins' = 'general'
  'Money' = 'general'
  'Farm' = 'locations'
  'Hands' = 'status'
  'Body Parts' = 'status'
  'Avatars' = 'general'
  'Animations' = 'general'
  'Space' = 'industrial'
  'Sport' = 'general'
  'Music' = 'general'
  'Flags' = 'navigation'
  'Animals' = 'general'
  'Animals Freshwater Fishes' = 'general'
  'Dinosaurs' = 'general'
  'Coffee' = 'items'
  'Easter' = 'general'
  'Valentine' = 'general'
  'Winter' = 'status'
}

function New-FallbackIcon([string]$path) {
  $bmp = New-Object System.Drawing.Bitmap 64, 64
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
  $brush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255, 90, 96, 110))
  $g.FillRectangle($brush, 4, 4, 56, 56)
  $pen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255, 200, 205, 220), 3)
  $g.DrawRectangle($pen, 8, 8, 48, 48)
  $font = New-Object System.Drawing.Font('Segoe UI', 18, [System.Drawing.FontStyle]::Bold)
  $g.DrawString('?', $font, [System.Drawing.Brushes]::WhiteSmoke, 18, 14)
  $dir = Split-Path $path -Parent
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose(); $brush.Dispose(); $pen.Dispose(); $font.Dispose()
}

function Resize-Copy([string]$src, [string]$dest, [int]$dim) {
  $dir = Split-Path $dest -Parent
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $img = [System.Drawing.Image]::FromFile($src)
  try {
    $bmp = New-Object System.Drawing.Bitmap $dim, $dim
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.DrawImage($img, 0, 0, $dim, $dim)
    $bmp.Save($dest, [System.Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $bmp.Dispose()
  } finally {
    $img.Dispose()
  }
}

function Make-Id([string]$fileName) {
  $base = [IO.Path]::GetFileNameWithoutExtension($fileName)
  $base = $base -replace '^Icon_', '' -replace '_LP$', '' -replace '_+', '_'
  $slug = ($base.ToLower() -replace '[^a-z0-9]+', '_').Trim('_')
  return $slug
}

# Ensure dirs + fallback (committed separately; regenerate if missing)
$fallback = Join-Path $iconsRoot 'general\fallback.png'
New-FallbackIcon $fallback

$assets = New-Object System.Collections.Generic.List[object]
$seenHash = @{}
$imported = 0
$skippedDup = 0

$pngs = Get-ChildItem -LiteralPath (Join-Path $packRoot 'Images\Icons') -Recurse -Filter *.png
foreach ($png in $pngs) {
  $packCat = $png.Directory.Name
  $uiCat = if ($categoryMap.ContainsKey($packCat)) { $categoryMap[$packCat] } else { 'general' }
  $bytes = [IO.File]::ReadAllBytes($png.FullName)
  $sha = [BitConverter]::ToString([Security.Cryptography.SHA256]::Create().ComputeHash($bytes)).Replace('-', '').ToLower()
  if ($seenHash.ContainsKey($sha)) {
    $skippedDup++
    continue
  }
  $seenHash[$sha] = $true
  $leaf = $png.Name
  $idLeaf = Make-Id $leaf
  $iconId = "$uiCat.$idLeaf"
  $relPath = ('assets/ui/icons/{0}/{1}' -f $uiCat, $leaf)
  $dest = Join-Path $root ($relPath.Replace('/', '\'))
  Resize-Copy $png.FullName $dest $size
  $imported++
  $use = switch ($uiCat) {
    'tools' { 'tool' }
    'weapons' { 'weapon' }
    'armor' { 'equipment' }
    'resources' { 'resource' }
    'materials' { 'material' }
    'abilities' { 'ability' }
    'skills' { 'skill' }
    'status' { 'status' }
    'locations' { 'location' }
    'buildings' { 'building' }
    'industrial' { 'industrial' }
    'navigation' { 'map_marker' }
    default { 'ui' }
  }
  $assets.Add([ordered]@{
      id = $iconId
      path = $relPath
      category = $uiCat
      source_pack = 'polyperfect_low_poly_icon_pack'
      original_filename = $leaf
      original_category = $packCat
      intended_use = $use
      status = 'library'
      sha256 = $sha
      size_px = $size
    })
}

# Explicit gameplay mappings (stable IDs used by ItemDef.icon_id)
$gameMaps = @{
  'item.scrap_metal' = @{ cat = 'resources'; match = 'Icon_Resource_Iron_LP.png' }
  'item.wood_plank' = @{ cat = 'resources'; match = 'Icon_Wood_LP.png' }
  'item.ration_pack' = @{ cat = 'items'; match = 'Icon_Can_Pack_Small_LP.png' }
  'item.wrench' = @{ cat = 'tools'; match = 'Icon_Wrench_LP.png' }
  'item.wood' = @{ cat = 'resources'; match = 'Icon_Wood_Birch_LP.png' }
  'item.stone' = @{ cat = 'resources'; match = 'Icon_Stone_LP.png' }
  'item.iron_ore' = @{ cat = 'resources'; match = 'Icon_Iron_Ore_LP.png' }
  'item.copper_ore' = @{ cat = 'resources'; match = 'Icon_Clay_LP.png' }
  'item.charcoal' = @{ cat = 'resources'; match = 'Icon_Resource_Carbon_LP.png' }
  'item.iron_ingot' = @{ cat = 'materials'; match = 'Icon_Bars_Silver_LP.png' }
  'item.copper_ingot' = @{ cat = 'materials'; match = 'Icon_Bars_Iron_LP.png' }
  'item.stone_brick' = @{ cat = 'materials'; match = 'Icon_Bricks_LP.png' }
  'item.concrete' = @{ cat = 'materials'; match = 'Icon_Bricks_LP.png' }
  'item.steel_component' = @{ cat = 'materials'; match = 'Icon_Superalloy_LP.png' }
  'item.iron_plate' = @{ cat = 'materials'; match = 'Icon_Superalloy_LP.png' }
  'item.copper_wire' = @{ cat = 'materials'; match = 'Icon_Conductive_Wire_LP.png' }
  'item.iron_gear' = @{ cat = 'materials'; match = 'Icon_Gear_Wheel_LP.png' }
  'item.fastener' = @{ cat = 'tools'; match = 'Icon_Nails_LP.png' }
  'item.circuit_board' = @{ cat = 'materials'; match = 'Icon_Printed_Circuit_LP.png' }
  'item.tool_handle' = @{ cat = 'resources'; match = 'Icon_Stick_Wood_LP.png' }
  'item.repair_kit' = @{ cat = 'materials'; match = 'Icon_Tools_Steel_LP.png' }
  'item.reinforced_plank' = @{ cat = 'items'; match = 'Icon_Barricade_Window_LP.png' }
  'item.machine_frame' = @{ cat = 'industrial'; match = 'Icon_Scifi_Buggy_Chassis_LP.png' }
  'item.copper_coil' = @{ cat = 'materials'; match = 'Icon_Conductive_Wire_LP.png' }
  'item.generator_housing' = @{ cat = 'industrial'; match = 'Icon_Scifi_Door_Metal_LP.png' }
  'item.industrial_generator' = @{ cat = 'items'; match = 'Icon_Generator_LP.png' }
  'tool.primitive_axe' = @{ cat = 'tools'; match = 'Icon_Axe_LP.png' }
  'tool.primitive_pickaxe' = @{ cat = 'tools'; match = 'Icon_Pickaxe_LP.png' }
  'weapon.basic_melee' = @{ cat = 'weapons'; match = 'Icon_Sword_LP.png' }
  'weapon.basic_firearm' = @{ cat = 'weapons'; match = 'Icon_Pistol_LP.png' }
  'tool.iron_axe' = @{ cat = 'tools'; match = 'Icon_Axe_LP.png' }
  'tool.steel_axe' = @{ cat = 'tools'; match = 'Icon_Axe_LP.png' }
  'tool.iron_pickaxe' = @{ cat = 'tools'; match = 'Icon_Pickaxe_LP.png' }
  'tool.steel_pickaxe' = @{ cat = 'tools'; match = 'Icon_Pickaxe_LP.png' }
  'tool.iron_hammer' = @{ cat = 'tools'; match = 'Icon_Hammer_LP.png' }
  'weapon.combat_knife' = @{ cat = 'weapons'; match = 'Icon_Knife_LP.png' }
  'weapon.iron_blade' = @{ cat = 'weapons'; match = 'Icon_Sword_Pirate_LP.png' }
  'weapon.nail_bat' = @{ cat = 'weapons'; match = 'Icon_Baseball_Bat_Nails_LP.png' }
  'weapon.hunting_bow' = @{ cat = 'weapons'; match = 'Icon_Bow_LP.png' }
  'weapon.hunting_rifle' = @{ cat = 'weapons'; match = 'Icon_Rifle_Old_LP.png' }
  'weapon.pump_shotgun' = @{ cat = 'weapons'; match = 'Icon_Shotgun_Old_LP.png' }
  'item.arrow' = @{ cat = 'weapons'; match = 'Icon_Arrow_LP.png' }
  'item.ammo_rifle' = @{ cat = 'weapons'; match = 'Icon_Ammo_Box_LP.png' }
  'item.ammo_shell' = @{ cat = 'weapons'; match = 'Icon_Shotgun_Shells_LP.png' }
  'item.ammo_ball' = @{ cat = 'weapons'; match = 'Icon_Pistol_Bullets_LP.png' }
  'item.wildlife_hide' = @{ cat = 'materials'; match = 'Icon_Leather_LP.png' }
  'item.scavenger_parts' = @{ cat = 'materials'; match = 'Icon_Bolts_LP.png' }
  'building.furnace' = @{ cat = 'tools'; match = 'Icon_Anvil_LP.png' }
  'industrial.solar_panel' = @{ cat = 'industrial'; match = 'Icon_Solar_Panel_LP.png' }
  'industrial.wind_turbine' = @{ cat = 'industrial'; match = 'Icon_Scifi_Wind_Turbine_LP.png' }
  'location.cabin' = @{ cat = 'locations'; match = 'Icon_Building_Cabin_Small_LP.png' }
  'ability.melee_attack' = @{ cat = 'weapons'; match = 'Icon_Knife_LP.png' }
  'status.fire' = @{ cat = 'resources'; match = 'Icon_Fire_LP.png' }
  'general.fallback' = @{ cat = 'general'; match = 'fallback.png'; local = $true }
}

foreach ($key in $gameMaps.Keys) {
  $spec = $gameMaps[$key]
  $srcName = $spec.match
  if ($spec.local) {
    $rel = "assets/ui/icons/$($spec.cat)/$srcName"
    $assets.Add([ordered]@{
        id = $key
        path = $rel
        category = $spec.cat
        source_pack = 'industrius_nature'
        original_filename = $srcName
        original_category = 'fallback'
        intended_use = 'fallback'
        status = 'implemented'
        size_px = 64
      })
    continue
  }
  $found = $assets | Where-Object { $_.original_filename -eq $srcName } | Select-Object -First 1
  if ($null -eq $found) { Write-Warning "Missing mapped file $srcName for $key"; continue }
  # Alias entry pointing at same path
  $assets.Add([ordered]@{
      id = $key
      path = $found.path
      category = $found.category
      source_pack = $found.source_pack
      original_filename = $found.original_filename
      original_category = $found.original_category
      intended_use = 'gameplay_binding'
      status = 'implemented'
      alias_of = $found.id
      size_px = $size
    })
}

$manifest = [ordered]@{
  version = '0.0.5a'
  generated = (Get-Date -Format 'yyyy-MM-dd')
  note = 'PNG binaries are local/gitignored (Unity Asset Store EULA). Manifest + IconRegistry ship in git.'
  source_pack = 'polyperfect Low Poly Icon Pack'
  source_url = 'https://assetstore.unity.com/packages/2d/gui/icons/low-poly-icon-pack-183824'
  icon_size_px = $size
  fallback_id = 'general.fallback'
  asset_count = $assets.Count
  imported_files = $imported
  skipped_duplicates = $skippedDup
  assets = @($assets)
}

New-Item -ItemType Directory -Force -Path $iconsRoot | Out-Null
($manifest | ConvertTo-Json -Depth 6) | Set-Content -Path $manifestPath -Encoding UTF8
Write-Host "Imported=$imported skipped_dup=$skippedDup manifest_entries=$($assets.Count)"
Write-Host "Wrote $manifestPath"
Write-Host "Categories:"; Get-ChildItem $iconsRoot -Directory | ForEach-Object { "$($_.Name)=$((Get-ChildItem $_.FullName -Filter *.png | Measure-Object).Count)" }
