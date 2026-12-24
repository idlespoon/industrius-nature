#Requires -Version 5.1
param(
  [Parameter()][string]$PluginId = "",
  [Parameter()][string]$InstallRole = "core",
  [Parameter()][switch]$SkipDownload,
  [Parameter()][switch]$Force
)
$ErrorActionPreference = "Stop"
$InstallRole = $InstallRole.ToLowerInvariant()
if (@("core", "secondary", "all") -notcontains $InstallRole) {
  throw "InstallRole must be core, secondary, or all"
}

$projectRoot = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path $PSScriptRoot "worldbuilding_plugins.json"
$godot = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"

function Write-Step([string]$msg) { Write-Host "[WB] $msg" }
function Fail([string]$msg) { throw "[WB] ERROR: $msg" }

if (-not (Test-Path -LiteralPath (Join-Path $projectRoot "project.godot"))) {
  Fail "Project root missing project.godot: $projectRoot"
}
if (-not (Test-Path -LiteralPath $manifestPath)) {
  Fail "Manifest not found: $manifestPath"
}
if (-not (Test-Path -LiteralPath $godot)) {
  Fail "Godot console not found: $godot"
}

$manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
$cacheDir = Join-Path $projectRoot $manifest.cache_dir
$addonsRoot = Join-Path $projectRoot $manifest.addons_root
New-Item -ItemType Directory -Force -Path $cacheDir | Out-Null
# Keeps Godot from scanning the unpacked copies, which would register Terrain3D a second time and fail.
New-Item -ItemType File -Force -Path (Join-Path $cacheDir ".gdignore") | Out-Null
New-Item -ItemType Directory -Force -Path $addonsRoot | Out-Null

$licenseRoot = Join-Path $projectRoot "docs\licenses\worldbuilding_plugins"
New-Item -ItemType Directory -Force -Path $licenseRoot | Out-Null

function Get-Sha256([string]$path) {
  return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Find-AddonRoots([string]$extractRoot) {
  $cfgs = Get-ChildItem -LiteralPath $extractRoot -Recurse -Filter "plugin.cfg" -File -ErrorAction SilentlyContinue
  $roots = @()
  foreach ($cfg in $cfgs) {
    $roots += $cfg.Directory.FullName
  }
  return $roots
}

function Copy-Addon([string]$sourceAddonDir, [string]$destAddonDir) {
  if ((Test-Path -LiteralPath $destAddonDir) -and -not $Force) {
    $marker = Join-Path $destAddonDir ".in_wb_install_pin"
    if (Test-Path -LiteralPath $marker) {
      Write-Step "Already installed (pinned): $destAddonDir"
      return "skipped"
    }
    $backup = "$destAddonDir.bak_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
    Write-Step "Preserving existing addon as $backup"
    Rename-Item -LiteralPath $destAddonDir -NewName (Split-Path -Leaf $backup)
  }
  elseif ((Test-Path -LiteralPath $destAddonDir) -and $Force) {
    Remove-Item -LiteralPath $destAddonDir -Recurse -Force
  }
  $parent = Split-Path -Parent $destAddonDir
  New-Item -ItemType Directory -Force -Path $parent | Out-Null
  Copy-Item -LiteralPath $sourceAddonDir -Destination $destAddonDir -Recurse -Force
  $pinPath = Join-Path $destAddonDir ".in_wb_install_pin"
  @"
installed_by=install_worldbuilding_plugins.ps1
installed_utc=$((Get-Date).ToUniversalTime().ToString('o'))
"@ | Set-Content -LiteralPath $pinPath -Encoding UTF8
  return "installed"
}

function Copy-Licenses([string]$sourceAddonDir, [string]$pluginId) {
  $dest = Join-Path $licenseRoot $pluginId
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  Get-ChildItem -LiteralPath $sourceAddonDir -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^(LICENSE|LICENCE|COPYING|NOTICE)' } |
    ForEach-Object {
      Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $dest $_.Name) -Force
    }
}

function Update-PluginStatus([object]$plugin, [string]$installStatus, [string]$validationStatus, [string]$installDir) {
  $plugin.installation_status = $installStatus
  $plugin.validation_status = $validationStatus
  if ($installDir) {
    $rel = $installDir.Substring($projectRoot.Length).TrimStart('\', '/')
    $plugin.install_directory = ($rel -replace '\\', '/')
    $cfg = Join-Path $installDir "plugin.cfg"
    if (Test-Path -LiteralPath $cfg) {
      $plugin.plugin_cfg = (($cfg.Substring($projectRoot.Length).TrimStart('\', '/')) -replace '\\', '/')
    }
  }
}

$selected = @()
foreach ($plugin in $manifest.plugins) {
  if ($PluginId -and $plugin.id -ne $PluginId) { continue }
  if (-not $PluginId) {
    if ($InstallRole -eq "core" -and $plugin.role -ne "core") { continue }
    if ($InstallRole -eq "secondary" -and $plugin.role -ne "secondary") { continue }
  }
  $selected += $plugin
}

if ($selected.Count -eq 0) {
  Fail "No plugins matched filters PluginId='$PluginId' InstallRole='$InstallRole'"
}

$results = @()
foreach ($plugin in $selected) {
  Write-Step "---- $($plugin.name) ($($plugin.version)) ----"
  $safeName = ($plugin.id + "_" + ($plugin.release_tag -replace '[^\w\.-]', '_'))
  $zipPath = Join-Path $cacheDir "$safeName.zip"
  $extractDir = Join-Path $cacheDir "${safeName}_extract"

  try {
    if (-not $SkipDownload -or -not (Test-Path -LiteralPath $zipPath)) {
      Write-Step "Downloading $($plugin.download_url)"
      Invoke-WebRequest -Uri $plugin.download_url -OutFile $zipPath -UseBasicParsing
    }
    else {
      Write-Step "Using cached archive $zipPath"
    }
    if (-not (Test-Path -LiteralPath $zipPath)) {
      Fail "Download missing for $($plugin.id)"
    }

    if ($plugin.sha256 -and $plugin.sha256.Length -gt 0) {
      $actual = Get-Sha256 $zipPath
      if ($actual -ne $plugin.sha256.ToLowerInvariant()) {
        Fail "SHA256 mismatch for $($plugin.id): expected $($plugin.sha256) got $actual"
      }
      Write-Step "SHA256 verified"
    }
    else {
      $actual = Get-Sha256 $zipPath
      Write-Step "SHA256 (recorded locally): $actual"
      $plugin.sha256 = $actual
    }

    if (Test-Path -LiteralPath $extractDir) {
      Remove-Item -LiteralPath $extractDir -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path $extractDir | Out-Null
    Expand-Archive -LiteralPath $zipPath -DestinationPath $extractDir -Force

    $addonRoots = @(Find-AddonRoots $extractDir)
    if ($addonRoots.Count -eq 0) {
      # Some packages nest addons/ without plugin.cfg until one level down, or ship addons as the root child.
      $addonsCandidates = @(Get-ChildItem -LiteralPath $extractDir -Recurse -Directory -Filter "addons" -ErrorAction SilentlyContinue)
      foreach ($addonsDir in $addonsCandidates) {
        foreach ($child in Get-ChildItem -LiteralPath $addonsDir.FullName -Directory) {
          if (Test-Path -LiteralPath (Join-Path $child.FullName "plugin.cfg")) {
            $addonRoots += $child.FullName
          }
        }
      }
    }
    if ($addonRoots.Count -eq 0) {
      Fail "No plugin.cfg found in archive for $($plugin.id)"
    }

    $chosen = $null
    if ($plugin.expected_addon_folder -and $plugin.expected_addon_folder.Length -gt 0) {
      $chosen = @($addonRoots | Where-Object { (Split-Path -Leaf $_) -eq $plugin.expected_addon_folder } | Select-Object -First 1)[0]
    }
    if (-not $chosen) {
      $chosen = [string]$addonRoots[0]
      if ($addonRoots.Count -gt 1) {
        Write-Step "Multiple addons found; using first: $(Split-Path -Leaf $chosen)"
        foreach ($root in $addonRoots) {
          Write-Step "  candidate: $(Split-Path -Leaf $root)"
        }
      }
    }

    $folderName = Split-Path -Leaf $chosen
    $dest = Join-Path $addonsRoot $folderName
    if ($plugin.install_directory -and $plugin.install_directory.Length -gt 0) {
      $dest = Join-Path $projectRoot ($plugin.install_directory -replace '/', '\')
    }

    $status = Copy-Addon $chosen $dest
    Copy-Licenses $chosen $plugin.id
    $plugin.expected_addon_folder = $folderName
    Update-PluginStatus $plugin $status "files_present" $dest

    $missing = @()
    foreach ($dep in $plugin.required_dependencies) {
      if ($dep -match "GDExtension") {
        $bins = Get-ChildItem -LiteralPath $dest -Recurse -Include *.dll, *.so, *.dylib, *.wasm -File -ErrorAction SilentlyContinue
        if (-not $bins -or $bins.Count -eq 0) {
          $missing += $dep
        }
      }
    }
    if ($missing.Count -gt 0) {
      Update-PluginStatus $plugin $status "missing_dependencies" $dest
      Write-Step "WARNING missing dependencies: $($missing -join ', ')"
    }
    else {
      Update-PluginStatus $plugin $status "ok" $dest
    }

    $results += [pscustomobject]@{
      id     = $plugin.id
      status = $status
      path   = $dest
      ok     = $true
    }
    Write-Step "Done $($plugin.id) -> $dest ($status)"
  }
  catch {
    Update-PluginStatus $plugin "failed" "failed" ""
    $results += [pscustomobject]@{
      id     = $plugin.id
      status = "failed"
      path   = ""
      ok     = $false
      error  = $_.Exception.Message
    }
    Write-Host "[WB] FAILED $($plugin.id): $($_.Exception.Message)" -ForegroundColor Red
  }
}

# Persist updated statuses / discovered hashes back to the manifest.
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $manifestPath -Encoding UTF8

Write-Step "==== Summary ===="
foreach ($row in $results) {
  if ($row.ok) {
    Write-Host ("[WB] OK  {0,-16} {1} ({2})" -f $row.id, $row.path, $row.status)
  }
  else {
    Write-Host ("[WB] FAIL {0,-16} {1}" -f $row.id, $row.error) -ForegroundColor Red
  }
}

$failed = @($results | Where-Object { -not $_.ok }).Count
if ($failed -gt 0) {
  exit 1
}
Write-Step "All requested plugins processed."
exit 0
