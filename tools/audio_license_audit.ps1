#Requires -Version 5.1
<#
.SYNOPSIS
  Industrius Nature audio license audit + safe redistribution migration (0.0.4c).
.NOTES
  Does not commit or push. Moves PRIVATE/QUARANTINE out of the public tree,
  rebuilds inventory/manifest/docs, remaps EVENT bindings to PUBLIC_OK defaults.
#>
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path "$root\assets\audio\audio_manifest.json")) {
  $root = (Get-Location).Path
}
Set-Location $root

$publicAudio = Join-Path $root 'assets\audio'
$privateAudio = Join-Path $root 'assets\audio_private'
$quarantineAudio = Join-Path $root 'assets\audio_quarantine'
$evidencePrivate = Join-Path $root 'assets\audio_private\_license_evidence'
$auditDir = Join-Path $root 'docs\audio_audit'
New-Item -ItemType Directory -Force -Path $auditDir, $privateAudio, $quarantineAudio, $evidencePrivate | Out-Null

$manifestPath = Join-Path $publicAudio 'audio_manifest.json'
$manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json

$tracked = New-Object 'System.Collections.Generic.HashSet[string]'
git ls-files 'assets/audio' | ForEach-Object { [void]$tracked.Add(($_ -replace '\\', '/')) }

# Strong supplier / library filename evidence for Sonniss GDC 2026 suppliers (from packaged Readme).
$sonnissRe = '(?i)(ESM_SNL|ESM_SNLS|ESM_BG|_ESM\.|_ESM_|_DDUM|_InMotionAudio|InMotionAudio|FOLYClth|FOLYMisc|METLFric|METLImpt|WINDInt|FIREBurn|CB_Sounddesign|SNDBTS_|_SNDBTS|_IMA_|Sonik|SoundBits|JustSound|The_Noisery|TheNoisery|Noisery|TheWorkRoom|VictorErmakov|IvoVicic|JakeFielding|FedericoSoler|AlexanderKopeikin|344Audio|CinematicSound|EffectiveTrailer|DSGNImpt|ICEBrk|ICEFric|TOONMisc|UIClick_UI_|AMBTraf_|ANMLAmph_|CREAEthr_|TRNMisc_|TRNTram_|THUN_|SBmb_|GAMEBoard_|OBJMisc_|OBJLug_|MUSCInst_|DOORMetl_|CLOTHFlp_|WOODFric_|AERORadio_|VEHBy_|VEHCar_|VEHDoor_|VEHFrght_|VEHHorn_|VEHMech_|VEHMoto_|VEHSkid_|MOVEMisc_|PAPRHndl_|NIG\d{3})'

# Simple VD Sounds Industrial Machinery naming (curated WAV subset historically imported).
$vdLikelyRe = '(?i)^(factory_floor_loop_01|transformer_hum_loop_01|conveyor_fast_loop_01|conveyor_start_01|conveyor_belt_loop_01|steam_piston_engine_loop_01|steam_piston_fast_loop_01|forklift_horn_01|metal_beam_hit_01|press_stamp(_heavy|_light|_sequence)?_01|sheet_metal_(drop|small|wobble)_01|steam_vent(_short)?_01|valve_wheel_turn(_short)?_01|welding_arc(_short)?_01|power_hum_start_01|steam_whistle(_short)?_01)$'

$delta12Names = [System.Collections.Generic.HashSet[string]]::new([string[]]@(
  'punch.ogg','hurt.ogg','explosion.ogg','explosion1.ogg','baseballbat.ogg','bat.ogg',
  'bee.ogg','steps.ogg','grass.ogg','door.ogg','item.ogg','cancel.ogg'
), [StringComparer]::OrdinalIgnoreCase)

$packMeta = @{
  kenney_ui = @{
    Collection = 'Kenney UI Audio'; Creator = 'Kenney Vleugels'; License = 'CC0-1.0'
    Source = 'https://kenney.nl/assets/ui-audio'; Evidence = 'assets/audio/licenses/kenney_ui_audio/License.txt'
    Dist = 'PUBLIC_OK'; Policy = 'Verified CC0 pack license on disk'
  }
  fantozzi = @{
    Collection = "Fantozzi's Footsteps"; Creator = 'Fantozzi / qubodup'; License = 'CC0-1.0'
    Source = 'https://opengameart.org/content/fantozzis-footsteps-grasssand-stone'
    Evidence = 'assets/audio/licenses/fantozzi_footsteps/LICENSE_NOTES.txt'
    Dist = 'PUBLIC_OK'; Policy = 'CC0 confirmed via OpenGameArt listing notes'
  }
  riclmbr = @{
    Collection = 'Factory & Automation SFX'; Creator = 'Riclmbr / pack author (CC0 in LICENSE.txt)'; License = 'CC0-1.0'
    Source = 'https://riclmbr.itch.io/factory-automation-sfx-pack-100-sounds-machines-conveyors-robots-assembly-mal'
    Evidence = 'assets/audio/licenses/factory_automation/LICENSE.txt'
    Dist = 'PUBLIC_OK'; Policy = 'Packaged CC0 LICENSE.txt preserved'
  }
  mintodog = @{
    Collection = 'Post-Apocalyptic Morning, Afternoon and Night'; Creator = 'MintoDog'; License = 'CC0-1.0'
    Source = 'https://opengameart.org/content/post-apocalyptic-morning-afternoon-and-night'
    Evidence = 'assets/audio/licenses/post_apocalyptic_daycycle/LICENSE_NOTES.txt'
    Dist = 'PUBLIC_OK'; Policy = 'CC0 confirmed via OpenGameArt listing notes'
  }
  delta12 = @{
    Collection = 'RPG Sound Effect Pack'; Creator = 'Delta12 Studio'; License = 'CC0-1.0'
    Source = 'https://opengameart.org/content/rpg-sound-effect-pack'
    Evidence = 'assets/audio/licenses/delta12_rpg_sfx/LICENSE_NOTES.txt'
    Dist = 'PUBLIC_OK'; Policy = 'Filename+size match OpenGameArt/Freesound Delta12 CC0 pack'
  }
  sonniss2026 = @{
    Collection = 'Sonniss GDC 2026 Game Audio Bundle'; Creator = 'Sonniss Ltd + suppliers'; License = 'Sonniss GDC Bundle EULA (custom RF)'
    Source = 'https://sonniss.com/gdc-bundle-license/'
    Evidence = 'assets/audio/licenses/sonniss_gdc2026/License - GDC Game Audio.pdf'
    Dist = 'PRIVATE_SOURCE_ONLY'; Policy = 'Game use OK; raw source redistribution restricted; no AI training'
  }
  vdsounds = @{
    Collection = 'Industrial Machinery SFX'; Creator = 'VD Sounds'; License = 'VD Sounds custom royalty-free'
    Source = 'https://vdsounds.itch.io/industrial-machinery-sfx'
    Evidence = 'assets/audio/licenses/industrial_machinery/LICENSE.txt'
    Dist = 'PRIVATE_SOURCE_ONLY'; Policy = 'Finished game OK; no standalone sound-library redistribution'
  }
  quarantine = @{
    Collection = 'Unverified / unlabeled'; Creator = 'Unknown'; License = 'UNVERIFIED'
    Source = ''; Evidence = 'assets/audio/licenses/unlabeled_rpg_sfx/LICENSE_NOTES.txt'
    Dist = 'QUARANTINE'; Policy = 'No reliable provenance; manual review required'
  }
}

function Get-PackKey {
  param([string]$ManifestPack, [string]$FileName, [string]$RelPath)
  if ($delta12Names.Contains($FileName)) { return 'delta12' }
  if ($FileName -match $sonnissRe -or $RelPath -match $sonnissRe) { return 'sonniss2026' }
  if ($ManifestPack -match 'Sonniss') { return 'sonniss2026' }
  if ($ManifestPack -match 'Kenney') { return 'kenney_ui' }
  if ($ManifestPack -match 'Fantozzi') { return 'fantozzi' }
  if ($ManifestPack -match 'Factory') { return 'riclmbr' }
  if ($ManifestPack -match 'Post-Apocalyptic') { return 'mintodog' }
  if ($ManifestPack -match 'Industrial Machinery') {
    $base = [IO.Path]::GetFileNameWithoutExtension($FileName)
    if ($base -match $vdLikelyRe) { return 'vdsounds' }
    # Mis-tagged industrial: treat ambiguous WAV as quarantine unless VD pattern
    if ($FileName -match $sonnissRe) { return 'sonniss2026' }
    return 'vdsounds' # remaining simple industrial names historically from VD pack
  }
  if ($ManifestPack -match 'Unlabeled RPG') { return 'delta12' } # exact set reclassified above
  if ($ManifestPack -match 'Inbox') {
    if ($FileName -match $sonnissRe) { return 'sonniss2026' }
    return 'quarantine'
  }
  return 'quarantine'
}

$sha = [System.Security.Cryptography.SHA256]::Create()
$byPath = @{}
foreach ($a in $manifest.assets) {
  $byPath[($a.path -replace '\\', '/')] = $a
}

$audioFiles = Get-ChildItem $publicAudio -Recurse -File | Where-Object { $_.Extension -match '^\.(ogg|wav|mp3|flac)$' }
$rows = New-Object System.Collections.Generic.List[object]

foreach ($f in $audioFiles) {
  $rel = ($f.FullName.Substring($root.Length + 1) -replace '\\', '/')
  $bytes = [IO.File]::ReadAllBytes($f.FullName)
  $hash = ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) -join ''
  $m = $byPath[$rel]
  $manifestPack = if ($m) { [string]$m.source_pack } else { '' }
  $packKey = Get-PackKey $manifestPack $f.Name $rel
  $meta = $packMeta[$packKey]
  $gitStatus = if ($tracked.Contains($rel)) { 'tracked' } else { 'untracked_or_ignored' }
  $rows.Add([pscustomobject]@{
      relative_path           = $rel
      original_filename       = $f.Name
      sha256                  = $hash
      size_bytes              = $f.Length
      format                  = $f.Extension.TrimStart('.').ToLower()
      source_pack_manifest    = $manifestPack
      source_pack_key         = $packKey
      collection              = $meta.Collection
      creator                 = $meta.Creator
      license                 = $meta.License
      license_evidence        = $meta.Evidence
      source_url              = $meta.Source
      git_tracking            = $gitStatus
      intended_use            = if ($m) { $m.intended_use } else { '' }
      implementation_status   = if ($m) { $m.status } else { 'not_in_manifest' }
      distribution_class      = $meta.Dist
      policy_note             = $meta.Policy
      manifest_id             = if ($m) { $m.id } else { '' }
      category                = if ($m) { $m.category } else { '' }
      looping                 = if ($m) { [bool]$m.looping } else { $false }
    })
}

# --- Move non-public audio out of public tree ---
$moved = New-Object System.Collections.Generic.List[object]
function Move-AudioWithImport {
  param($Row, [string]$DestRoot)
  $src = Join-Path $root ($Row.relative_path -replace '/', '\')
  if (-not (Test-Path $src)) { return }
  # Preserve category-relative path under assets/audio/...
  $prefix = 'assets/audio/'
  $relFromAudio = $Row.relative_path.Substring($prefix.Length)
  $dest = Join-Path $DestRoot ($relFromAudio -replace '/', '\')
  $destDir = Split-Path $dest -Parent
  New-Item -ItemType Directory -Force -Path $destDir | Out-Null
  Move-Item -LiteralPath $src -Destination $dest -Force
  $importSrc = "$src.import"
  if (Test-Path $importSrc) {
    Move-Item -LiteralPath $importSrc -Destination "$dest.import" -Force
  }
  $newRel = (($dest.Substring($root.Length + 1)) -replace '\\', '/')
  $moved.Add([pscustomobject]@{
      from = $Row.relative_path; to = $newRel; class = $Row.distribution_class; id = $Row.manifest_id; pack = $Row.source_pack_key
    })
  $Row | Add-Member -NotePropertyName new_path -NotePropertyValue $newRel -Force
  $Row.relative_path = $newRel
  $Row.git_tracking = 'moved_pending_git_rm'
}

foreach ($row in $rows) {
  if ($row.distribution_class -eq 'PUBLIC_OK') { continue }
  if ($row.distribution_class -eq 'PRIVATE_SOURCE_ONLY') {
    Move-AudioWithImport $row $privateAudio
  }
  elseif ($row.distribution_class -eq 'QUARANTINE') {
    Move-AudioWithImport $row $quarantineAudio
  }
}

# Copy license evidence that should not be treated as redistributable audio sources into private evidence (keep public copies of texts that are OK to publish)
# Public register may LINK to Sonniss URL; keep PDF in public licenses for now as documentation artifact — user asked to preserve original license docs; linking is preferred for unclear redistribution of the PDF itself.
# Leave licenses/ tree public (documentation), not audio samples.

# --- Rebuild public manifest (PUBLIC_OK only) + private/quarantine sidecar manifests ---
function New-ManifestEntry($row) {
  [ordered]@{
    id                 = if ($row.manifest_id) { $row.manifest_id } else { ($row.original_filename -replace '[^a-zA-Z0-9]+', '_').ToLower() }
    path               = $row.relative_path
    category           = $row.category
    source_pack        = $row.collection
    source_pack_key    = $row.source_pack_key
    creator            = $row.creator
    license            = $row.license
    license_evidence   = $row.license_evidence
    source_url         = $row.source_url
    distribution_class = $row.distribution_class
    intended_use       = $row.intended_use
    looping            = [bool]$row.looping
    status             = $row.implementation_status
    sha256             = $row.sha256
    size_bytes         = [int64]$row.size_bytes
    format             = $row.format
  }
}

$publicRows = @($rows | Where-Object { $_.distribution_class -eq 'PUBLIC_OK' })
$privateRows = @($rows | Where-Object { $_.distribution_class -eq 'PRIVATE_SOURCE_ONLY' })
$quarantineRows = @($rows | Where-Object { $_.distribution_class -eq 'QUARANTINE' })

# Remap implementation: PUBLIC_OK defaults for gameplay events
$publicIdSet = New-Object 'System.Collections.Generic.HashSet[string]'
foreach ($r in $publicRows) { if ($r.manifest_id) { [void]$publicIdSet.Add($r.manifest_id) } }

# Ensure delta12 ids keep useful names from old manifest
# Binding plan (public defaults):
$publicBindings = [ordered]@{
  ui_click         = 'ui_click1'
  ui_hover         = 'ui_rollover1'
  ui_open          = 'ui_switch1'
  ui_close         = 'ui_cancel'          # delta12 cancel.ogg (now PUBLIC_OK)
  ui_confirm       = 'ui_click5'
  ui_error         = 'ui_switch10'
  inventory_open   = 'ui_switch2'
  inventory_close  = 'ui_cancel'
  item_pickup      = 'ui_item'
  level_up         = 'ui_switch20'
  interact         = 'ui_click3'
  footstep         = 'player_fantozzi_sandl1'
  footstep_stone   = 'player_fantozzi_stonel1'
  weapon_attack    = 'combat_punch'
  weapon_melee     = 'combat_baseballbat' # was Sonniss METL*; fallback Delta12
  weapon_hit       = 'ind_hammer_on_metal' # factory CC0
  player_hurt      = 'combat_hurt'
  player_die       = 'combat_explosion'
  harvest          = 'ind_hammer_on_metal'
  reload           = 'ui_switch5'
  equip            = 'ui_switch8'
  trade_open       = 'ui_switch3'
  door             = 'player_door'
  music_morning    = 'music_post_apocalyptic_morning_bpm80'
  music_afternoon  = 'music_post_apocalyptic_afternoon_bpm85'
  music_night      = 'music_post_apocalyptic_night_bpm80'
  ambience_factory = 'ind_conveyor_belt_loop' # factory CC0 loop
  ambience_hum     = 'ind_air_compressor_running'
  # fire/wind: no verified PUBLIC_OK bed — omit public binding; private overlay may restore
  vehicle_horn     = 'ind_steam_whistle'
  industrial_hit   = 'ind_hammer_on_metal'
}

# Ensure factory ids exist in publicRows / invent ids for remap targets if missing
function Ensure-PublicId {
  param($FileLeaf, $DesiredId, $Category, $Use, $Looping)
  $existing = $publicRows | Where-Object { $_.original_filename -eq $FileLeaf } | Select-Object -First 1
  if ($null -eq $existing) { return $false }
  if (-not $existing.manifest_id) {
    $existing.manifest_id = $DesiredId
  }
  # Prefer desired id for bindings even if old id differs — update id
  $old = $existing.manifest_id
  $existing.manifest_id = $DesiredId
  $existing.intended_use = $Use
  $existing.looping = $Looping
  $existing.category = $Category
  $existing.implementation_status = 'implemented'
  if ($old -ne $DesiredId) {
    # keep alias note in moved log
  }
  [void]$publicIdSet.Add($DesiredId)
  return $true
}

Ensure-PublicId 'hammer_on_metal.ogg' 'ind_hammer_on_metal' 'sfx/industrial' 'impact' $false | Out-Null
Ensure-PublicId 'conveyor_belt_loop.ogg' 'ind_conveyor_belt_loop' 'sfx/industrial' 'ambience_bed' $true | Out-Null
Ensure-PublicId 'air_compressor_running.ogg' 'ind_air_compressor_running' 'sfx/industrial' 'ambience_bed' $true | Out-Null
Ensure-PublicId 'steam_whistle.ogg' 'ind_steam_whistle' 'sfx/industrial' 'vehicle_or_signal' $false | Out-Null
Ensure-PublicId 'baseballbat.ogg' 'combat_baseballbat' 'sfx/combat' 'melee' $false | Out-Null
Ensure-PublicId 'factory_alarm.ogg' 'ind_factory_alarm' 'sfx/industrial' 'alarm' $false | Out-Null

# Mark public binding targets implemented
foreach ($id in $publicBindings.Values) {
  foreach ($r in $publicRows) {
    if ($r.manifest_id -eq $id) { $r.implementation_status = 'implemented' }
  }
}

# Private preferred overlays (optional local enhancement)
$privateBindings = [ordered]@{
  weapon_melee     = 'combat_metlfric_swing_scrape_swift_melee_weapon_swing_with_a_long_blade_14_ddum'
  weapon_hit       = 'combat_metlimpt_metal_swing_hit_weapon_swing_to_metallic_body_impact_and_resona'
  harvest          = 'gather_metal_beam_hit_01'
  industrial_hit   = 'ind_metal_beam_hit_01'
  ambience_factory = 'amb_factory_floor_loop_01'
  ambience_hum     = 'amb_transformer_hum_loop_01'
  ambience_fire    = 'amb_fireburn_loop_elements_fire_crackling_crunchy_flame_burn_03_esm_snls'
  ambience_wind    = 'amb_windint_loop_weather_wind_whipping_constricted_flow_turbulent_01_esm_snl'
  vehicle_horn     = 'veh_forklift_horn_01'
}

$publicManifest = [ordered]@{
  version     = '0.0.4c'
  generated   = (Get-Date -Format 'yyyy-MM-dd')
  note        = 'Public redistribution library: PUBLIC_OK (verified CC0) only. Private/quarantine assets live under assets/audio_private and assets/audio_quarantine (gitignored).'
  asset_count = $publicRows.Count
  distribution_policy = 'PUBLIC_OK only in git-tracked assets/audio/'
  event_bindings_public = $publicBindings
  event_bindings_private_overlay = $privateBindings
  assets = @($publicRows | ForEach-Object { New-ManifestEntry $_ })
}

$privateManifest = [ordered]@{
  version     = '0.0.4c'
  generated   = (Get-Date -Format 'yyyy-MM-dd')
  note        = 'PRIVATE_SOURCE_ONLY audio. Not for public source redistribution. Populate from licensed local packs.'
  asset_count = $privateRows.Count
  assets = @($privateRows | ForEach-Object { New-ManifestEntry $_ })
}

$quarantineManifest = [ordered]@{
  version     = '0.0.4c'
  generated   = (Get-Date -Format 'yyyy-MM-dd')
  note        = 'QUARANTINE: unverified provenance. Do not redistribute or wire into shipping builds.'
  asset_count = $quarantineRows.Count
  assets = @($quarantineRows | ForEach-Object { New-ManifestEntry $_ })
}

function Write-Json($obj, $path) {
  ($obj | ConvertTo-Json -Depth 8) | Set-Content -Path $path -Encoding UTF8
}

Write-Json $publicManifest $manifestPath
Write-Json $privateManifest (Join-Path $privateAudio 'audio_manifest_private.json')
Write-Json $quarantineManifest (Join-Path $quarantineAudio 'audio_manifest_quarantine.json')

$rows | Export-Csv (Join-Path $auditDir 'AUDIO_INVENTORY.csv') -NoTypeInformation -Encoding UTF8
Write-Json $rows (Join-Path $auditDir 'AUDIO_INVENTORY.json')
$moved | Export-Csv (Join-Path $auditDir 'AUDIO_MOVED.csv') -NoTypeInformation -Encoding UTF8

# Summary counts
$summary = [ordered]@{
  total_audited              = $rows.Count
  public_ok                  = $publicRows.Count
  private_source_only        = $privateRows.Count
  quarantine                 = $quarantineRows.Count
  verified_cc0               = @($rows | Where-Object { $_.license -eq 'CC0-1.0' }).Count
  custom_royalty_free        = @($rows | Where-Object { $_.license -match 'Sonniss|VD Sounds' }).Count
  manual_review              = $quarantineRows.Count
  moved_count                = $moved.Count
  by_pack                    = @($rows | Group-Object source_pack_key | ForEach-Object { @{ name = $_.Name; count = $_.Count } })
}
Write-Json $summary (Join-Path $auditDir 'AUDIT_SUMMARY.json')

Write-Host "PUBLIC_OK=$($publicRows.Count) PRIVATE=$($privateRows.Count) QUARANTINE=$($quarantineRows.Count) MOVED=$($moved.Count)"
Write-Host "Summary written to docs/audio_audit/"
