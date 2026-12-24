#Requires -Version 5.1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root
$icons = Join-Path $root 'assets\ui\icons'
$assets = New-Object System.Collections.Generic.List[hashtable]

Get-ChildItem $icons -Directory | ForEach-Object {
  $cat = $_.Name
  Get-ChildItem $_.FullName -Filter '*.png' | ForEach-Object {
    $leaf = $_.Name
    $base = [IO.Path]::GetFileNameWithoutExtension($leaf)
    $base = $base.Replace('Icon_', '').Replace('_LP', '')
    $slug = ($base.ToLower() -replace '[^a-z0-9]+', '_').Trim('_')
    if ($leaf -eq 'fallback.png') {
      $id = 'general.fallback'
      $status = 'implemented'
      $pack = 'industrius_nature'
      $use = 'fallback'
    }
    else {
      $id = "$cat.$slug"
      $status = 'library'
      $pack = 'polyperfect_low_poly_icon_pack'
      $use = $cat
    }
    $assets.Add(@{
        id                 = $id
        path               = "assets/ui/icons/$cat/$leaf"
        category           = $cat
        source_pack        = $pack
        original_filename  = $leaf
        intended_use       = $use
        status             = $status
        size_px            = 512
      })
  }
}

$maps = @{
  'item.scrap_metal'          = 'resources/Icon_Resource_Iron_LP.png'
  'item.wood_plank'           = 'resources/Icon_Wood_LP.png'
  'item.ration_pack'          = 'items/Icon_Can_Pack_Small_LP.png'
  'item.wrench'               = 'tools/Icon_Wrench_LP.png'
  'item.wood'                 = 'resources/Icon_Wood_Birch_LP.png'
  'item.stone'                = 'resources/Icon_Stone_LP.png'
  'item.iron_ore'             = 'resources/Icon_Iron_Ore_LP.png'
  'item.copper_ore'           = 'resources/Icon_Clay_LP.png'
  'item.charcoal'             = 'resources/Icon_Resource_Carbon_LP.png'
  'item.iron_ingot'           = 'materials/Icon_Bars_Silver_LP.png'
  'item.copper_ingot'         = 'materials/Icon_Bars_Iron_LP.png'
  'item.stone_brick'          = 'materials/Icon_Bricks_LP.png'
  'item.concrete'             = 'materials/Icon_Bricks_LP.png'
  'item.steel_component'      = 'materials/Icon_Superalloy_LP.png'
  'item.iron_plate'           = 'materials/Icon_Superalloy_LP.png'
  'item.copper_wire'          = 'materials/Icon_Conductive_Wire_LP.png'
  'item.iron_gear'            = 'materials/Icon_Gear_Wheel_LP.png'
  'item.fastener'             = 'tools/Icon_Nails_LP.png'
  'item.circuit_board'        = 'materials/Icon_Printed_Circuit_LP.png'
  'item.tool_handle'          = 'resources/Icon_Stick_Wood_LP.png'
  'item.repair_kit'           = 'materials/Icon_Tools_Steel_LP.png'
  'item.reinforced_plank'     = 'items/Icon_Barricade_Window_LP.png'
  'item.machine_frame'        = 'industrial/Icon_Scifi_Buggy_Chassis_LP.png'
  'item.copper_coil'          = 'materials/Icon_Conductive_Wire_LP.png'
  'item.generator_housing'    = 'industrial/Icon_Scifi_Door_Metal_LP.png'
  'item.industrial_generator' = 'items/Icon_Generator_LP.png'
  'tool.primitive_axe'        = 'tools/Icon_Axe_LP.png'
  'tool.primitive_pickaxe'    = 'tools/Icon_Pickaxe_LP.png'
  'weapon.basic_melee'        = 'weapons/Icon_Sword_LP.png'
  'weapon.basic_firearm'      = 'weapons/Icon_Pistol_LP.png'
  'tool.iron_axe'             = 'tools/Icon_Axe_LP.png'
  'tool.steel_axe'            = 'tools/Icon_Axe_LP.png'
  'tool.iron_pickaxe'         = 'tools/Icon_Pickaxe_LP.png'
  'tool.steel_pickaxe'        = 'tools/Icon_Pickaxe_LP.png'
  'tool.iron_hammer'          = 'tools/Icon_Hammer_LP.png'
  'weapon.combat_knife'       = 'weapons/Icon_Knife_LP.png'
  'weapon.iron_blade'         = 'weapons/Icon_Sword_Pirate_LP.png'
  'weapon.nail_bat'           = 'weapons/Icon_Baseball_Bat_Nails_LP.png'
  'weapon.hunting_bow'        = 'weapons/Icon_Bow_LP.png'
  'weapon.hunting_rifle'      = 'weapons/Icon_Rifle_Old_LP.png'
  'weapon.pump_shotgun'       = 'weapons/Icon_Shotgun_Old_LP.png'
  'item.arrow'                = 'weapons/Icon_Arrow_LP.png'
  'item.ammo_rifle'           = 'weapons/Icon_Ammo_Box_LP.png'
  'item.ammo_shell'           = 'weapons/Icon_Shotgun_Shells_LP.png'
  'item.ammo_ball'            = 'weapons/Icon_Pistol_Bullets_LP.png'
  'item.wildlife_hide'        = 'materials/Icon_Leather_LP.png'
  'item.scavenger_parts'      = 'materials/Icon_Bolts_LP.png'
  'building.furnace'          = 'tools/Icon_Anvil_LP.png'
  'industrial.solar_panel'    = 'industrial/Icon_Solar_Panel_LP.png'
  'industrial.wind_turbine'   = 'industrial/Icon_Scifi_Wind_Turbine_LP.png'
  'location.cabin'            = 'locations/Icon_Building_Cabin_Small_LP.png'
  'ability.melee_attack'      = 'weapons/Icon_Knife_LP.png'
  'status.fire'               = 'resources/Icon_Fire_LP.png'
}

foreach ($k in $maps.Keys) {
  $rel = 'assets/ui/icons/' + $maps[$k]
  $full = Join-Path $root ($rel.Replace('/', '\'))
  if (-not (Test-Path -LiteralPath $full)) { continue }
  $cat = ($maps[$k].Split('/'))[0]
  $assets.Add(@{
      id                = $k
      path              = $rel
      category          = $cat
      source_pack       = 'polyperfect_low_poly_icon_pack'
      original_filename = [IO.Path]::GetFileName($maps[$k])
      intended_use      = 'gameplay_binding'
      status            = 'implemented'
      size_px           = 512
    })
}

$manifest = @{
  version       = '0.0.5a'
  generated     = (Get-Date -Format 'yyyy-MM-dd')
  note          = 'PNG binaries are local/gitignored (Unity Asset Store EULA). Manifest + IconRegistry ship in git.'
  source_pack   = 'polyperfect Low Poly Icon Pack'
  source_url    = 'https://assetstore.unity.com/packages/2d/gui/icons/low-poly-icon-pack-183824'
  icon_size_px  = 512
  fallback_id   = 'general.fallback'
  asset_count   = $assets.Count
  assets        = $assets
}

$out = Join-Path $icons 'icon_manifest.json'
$manifest | ConvertTo-Json -Depth 6 | Set-Content -Path $out -Encoding UTF8
Write-Host "Wrote $out entries=$($assets.Count)"
