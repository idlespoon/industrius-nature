# Sort new audio from local staging into assets/audio and refresh audio_manifest.json.
# Drop files under assets/sounds/inbox/ and assets/music/inbox/ (folders are gitignored).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/sort_audio_inbox.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/sort_audio_inbox.ps1 -DryRun

param(
    [switch]$DryRun,
    [switch]$IncludeLooseRoot
)

$ErrorActionPreference = "Stop"
$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
if (Test-Path (Join-Path (Split-Path $PSScriptRoot -Parent) "project.godot")) {
    $root = Split-Path $PSScriptRoot -Parent
}

$stagingSounds = Join-Path $root "assets\sounds"
$stagingMusic = Join-Path $root "assets\music"
$audioRoot = Join-Path $root "assets\audio"
$reportPath = Join-Path $root "tools\sort_audio_last_run.txt"

$audioDirs = @(
    "sfx\ui", "sfx\player", "sfx\combat", "sfx\gathering", "sfx\industrial", "sfx\vehicles",
    "ambience", "music"
)
foreach ($d in $audioDirs) {
    New-Item -ItemType Directory -Force -Path (Join-Path $audioRoot $d) | Out-Null
}
foreach ($inbox in @(
    (Join-Path $stagingSounds "inbox"),
    (Join-Path $stagingMusic "inbox"),
    (Join-Path $stagingSounds "inbox\_needs_review")
)) {
    New-Item -ItemType Directory -Force -Path $inbox | Out-Null
}

$extAudio = @(".ogg", ".wav", ".mp3", ".flac")
$copied = 0
$skipped = 0
$review = 0
$lines = New-Object System.Collections.Generic.List[string]

function Log([string]$msg) {
    $lines.Add($msg)
    Write-Host $msg
}

function Slug([string]$name) {
    return ([IO.Path]::GetFileNameWithoutExtension($name).ToLower() -replace '[^a-z0-9]+', '_')
}

function Detect-Pack([string]$fullPath) {
    $p = $fullPath.ToLower()
    if ($p -match 'kenney_ui|ui-audio') { return "Kenney UI Audio" }
    if ($p -match 'fantozzi') { return "Fantozzi's Footsteps" }
    if ($p -match 'factory_automation|factory & automation') { return "Factory & Automation SFX" }
    if ($p -match 'industrial-machinery|industrial_machinery') { return "Industrial Machinery SFX" }
    if ($p -match 'post-apocalyptic|post_apocalyptic') { return "Post-Apocalyptic Morning, Afternoon and Night" }
    if ($p -match 'sonniss|gdc.*gameaudio|344 audio') { return "Sonniss GDC 2026 Game Audio Bundle (curated)" }
    return "Inbox import (verify license)"
}

function Detect-Category([string]$fileName, [string]$fullPath) {
    $n = $fileName.ToLower()
    $p = $fullPath.ToLower()

    if ($p -match '\\music\\|/music/|\\inbox\\music|bpm\d+|post-apocalyptic') { return "music" }
    if ($p -match 'kenney_ui|ui-audio' -or $n -match '^(click|switch|rollover|mouse|cancel|item)\d*\.') { return "sfx/ui" }
    if ($p -match 'fantozzi' -or $n -match 'fantozzi|footstep|foot_step|(^|_)step') { return "sfx/player" }
    if ($n -match '^(door|grass|sand|stone|walk|run)_|carabiner|climbing') { return "sfx/player" }

    if ($n -match 'forklift|veh_|vehicle|car_|truck_|horn|headlight|fan_speed') { return "sfx/vehicles" }
    if ($n -match 'ambience|ambient|amb_|crickets|birds|wind|eye_of_the_storm|factory_floor.*loop|hum_loop') { return "ambience" }
    if ($n -match 'loop' -and $n -match 'conveyor|factory|transformer|steam_piston|engine_loop|floor') { return "ambience" }

    if ($n -match 'punch|hurt|explosion|weapon|sword|gun|shoot|hit|attack|combat|bee|bat|baseball') { return "sfx/combat" }
    if ($n -match 'chop|mine|harvest|gather|wood|rock|plank|stamp_light|metal_beam|sheet_metal_drop|wooden_hit') { return "sfx/gathering" }

    if ($n -match 'conveyor|factory|machine|press|motor|generator|steam|weld|hydraulic|robot|servo|lathe|drill|furnace|valve|gear|metal_cut|compressor|alarm|buzzer|klaxon|malfunction|industrial') {
        return "sfx/industrial"
    }

    if ($n -match '\.ogg$' -and $n -match '^(click|switch)') { return "sfx/ui" }
    return $null
}

function Intended-Use([string]$category) {
    switch ($category) {
        "sfx/ui" { return "ui_feedback" }
        "sfx/player" { return "footsteps_or_foley" }
        "sfx/combat" { return "combat_feedback" }
        "sfx/gathering" { return "resource_gathering" }
        "sfx/industrial" { return "factory_machinery" }
        "sfx/vehicles" { return "vehicle_feedback" }
        "ambience" { return "environmental_ambience" }
        "music" { return "day_cycle_soundtrack" }
        default { return "unassigned" }
    }
}

function Should-Loop([string]$fileName, [string]$category) {
    $n = $fileName.ToLower()
    if ($category -eq "music" -or $category -eq "ambience") { return $true }
    return $n -match 'loop|idle|hum|running|ambience'
}

function Collect-InboxFiles {
    $files = @()
    $inboxSound = Join-Path $stagingSounds "inbox"
    $inboxMusic = Join-Path $stagingMusic "inbox"
    foreach ($dir in @($inboxSound, $inboxMusic)) {
        if (Test-Path $dir) {
            $files += Get-ChildItem -LiteralPath $dir -Recurse -File -ErrorAction SilentlyContinue |
                Where-Object { $extAudio -contains $_.Extension.ToLower() -and $_.FullName -notmatch '\\_needs_review\\' }
        }
    }
    if ($IncludeLooseRoot -and (Test-Path $stagingSounds)) {
        $files += Get-ChildItem -LiteralPath $stagingSounds -File -ErrorAction SilentlyContinue |
            Where-Object { $extAudio -contains $_.Extension.ToLower() }
    }
    if ($IncludeLooseRoot -and (Test-Path $stagingMusic)) {
        $files += Get-ChildItem -LiteralPath $stagingMusic -File -ErrorAction SilentlyContinue |
            Where-Object { $extAudio -contains $_.Extension.ToLower() }
    }
    return $files | Sort-Object FullName -Unique
}

function Copy-AudioFile($file, [string]$category) {
    $destDir = Join-Path $audioRoot ($category -replace '/', '\')
    $dest = Join-Path $destDir $file.Name
  if ((Test-Path -LiteralPath $dest) -and ((Get-Item -LiteralPath $dest).Length -eq $file.Length)) {
        $script:skipped++
        Log "SKIP exists $($file.Name) -> $category"
        return $false
    }
    if ($DryRun) {
        Log "DRY COPY $($file.FullName) -> assets/audio/$category/$($file.Name)"
        $script:copied++
        return $true
    }
    Copy-Item -LiteralPath $file.FullName -Destination $dest -Force
    $script:copied++
    Log "COPY $($file.Name) -> assets/audio/$category/"
    return $true
}

Log "=== sort_audio_inbox $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ==="
Log "root: $root"
if ($DryRun) { Log "mode: DRY RUN" }

$incoming = Collect-InboxFiles
Log "inbox files: $($incoming.Count)"

foreach ($f in $incoming) {
    $cat = Detect-Category $f.Name $f.FullName
    if (-not $cat) {
        $review++
        $reviewDir = Join-Path $stagingSounds "inbox\_needs_review"
        if (-not $DryRun) {
            $target = Join-Path $reviewDir $f.Name
            if (-not (Test-Path -LiteralPath $target)) {
                Move-Item -LiteralPath $f.FullName -Destination $target -Force
            }
        }
        Log "REVIEW uncategorized: $($f.Name)"
        continue
    }
    if (Copy-AudioFile $f $cat) {
        if (-not $DryRun -and $f.FullName -match '\\inbox\\') {
            Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
        }
    }
}

# Rebuild manifest from assets/audio
function Resolve-PackManifest($file, [string]$category) {
    $n = $file.Name
    if ($n -match '^player_carabiner|^ind_metal_whoosh|^veh_|^combat_metal_slide') { return "Sonniss GDC 2026 Game Audio Bundle (curated)" }
    if ($n -match 'Fantozzi') { return "Fantozzi's Footsteps" }
    if ($category -eq 'music') { return "Post-Apocalyptic Morning, Afternoon and Night" }
    if ($n -match '^(punch|hurt|explosion\d*|bat|bee|baseballbat|steps|grass|door|item|cancel)\.ogg$') {
        return "Unlabeled RPG-style SFX (manual review)"
    }
    if ($category -eq 'sfx/ui' -and $n -notmatch '^(item|cancel)\.ogg$') { return "Kenney UI Audio" }
    if ($file.Extension -eq '.ogg' -and $category -match 'industrial|gathering') { return "Factory & Automation SFX" }
    if ($file.Extension -eq '.wav' -and $category -match 'industrial|gathering|ambience|vehicles' -and $n -notmatch '^veh_|^ind_metal_whoosh') {
        return "Industrial Machinery SFX"
    }
    return Detect-Pack $file.FullName
}

$entries = [System.Collections.Generic.List[object]]::new()
$seen = @{}
$prefixMap = @{
    "sfx/ui" = "ui"; "sfx/player" = "player"; "sfx/combat" = "combat"; "sfx/gathering" = "gather"
    "sfx/industrial" = "ind"; "sfx/vehicles" = "veh"; "ambience" = "amb"; "music" = "music"
}

Get-ChildItem $audioRoot -Recurse -File | Where-Object { $extAudio -contains $_.Extension.ToLower() } | ForEach-Object {
    $relFromAudio = $_.FullName.Substring($audioRoot.Length + 1) -replace '\\', '/'
    $parts = $relFromAudio -split '/'
    if ($parts.Count -lt 2) { return }
    $category = ($parts[0..($parts.Count - 2)] -join '/')
    if (-not $prefixMap.ContainsKey($category)) { return }
    $rel = ("assets/audio/" + $relFromAudio)
    $pack = Resolve-PackManifest $_ $category
    $base = Slug $_.Name
    $prefix = $prefixMap[$category]
    $id = "${prefix}_$base"
    $n = 2
    while ($seen.ContainsKey($id)) { $id = "${prefix}_${base}_$n"; $n++ }
    $seen[$id] = $true
    $entries.Add([ordered]@{
        id = $id
        path = ($rel -replace '\\', '/')
        category = $category
        source_pack = $pack
        intended_use = (Intended-Use $category)
        looping = (Should-Loop $_.Name $category)
        status = "not_implemented"
    })
}

$manifest = [ordered]@{
    version = "0.0.3a"
    generated = (Get-Date -Format "yyyy-MM-dd")
    note = "Maintained by tools/sort_audio_inbox.ps1. All assets status=not_implemented until Build 0.0.3b playback."
    asset_count = $entries.Count
    assets = @($entries | Sort-Object id)
}
$json = $manifest | ConvertTo-Json -Depth 6
if (-not $DryRun) {
    [IO.File]::WriteAllText((Join-Path $audioRoot "audio_manifest.json"), $json, [Text.UTF8Encoding]::new($false))
}

Log "manifest assets: $($entries.Count)"
Log "summary: copied=$copied skipped=$skipped needs_review=$review dry_run=$([bool]$DryRun)"
$lines.Add("") | Out-Null
if (-not $DryRun) {
    [IO.File]::WriteAllLines($reportPath, $lines)
    Log "report: $reportPath"
}