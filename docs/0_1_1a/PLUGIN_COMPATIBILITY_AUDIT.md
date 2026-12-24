# 0.1.1a plugin compatibility audit

**Date:** 2026-12-21  
**Engine target:** Godot 4.8 Forward+  
**Branch:** `prototype/0.1.1a`  
**Checkpoint:** `checkpoint/pre-0.1.1a` @ `28aadce`

## Summary

| Plugin | Pin | License | Godot 4.8 | Role | Install decision |
| --- | --- | --- | --- | --- | --- |
| Godot Asset Placer | `1.7.2` | MIT | Yes (4.4+) | Editor placement / brush / MultiMesh | **Core — install** |
| Cyclops Level Builder | `v1.5.3` | MIT | Packaged for 4.7; expect 4.8 editor use | CSG / blockout | **Core — install** |
| Terrain3D | `v1.1.0-stable` | MIT | Explicit 4.5–4.8+ | Terrain GDExtension | **Core — install** |
| World Brush | GitHub `v0.1.0` | MIT | 4.x / store claims 4.6.3+ | Viewport scene painting | **Secondary / optional** — overlaps Asset Placer brush |
| ProtonScatter | tag `4.0` | MIT | Untested on 4.8; last release 2023 for Godot 4.x | Procedural scatter | **Secondary — evaluate** |

## Godot Asset Placer

- **Repo:** https://github.com/levinzonr/godot-asset-placer  
- **Pin:** release tag `1.7.2` (`f6963cd` per release notes)  
- **Download:** GitHub zipball `1.7.2` (release has no attached asset zip)  
- **Install path:** `addons/asset_placer/`  
- **License:** MIT  
- **Dependencies:** none beyond Godot editor  
- **Editor-only:** yes  
- **Runtime / export:** no  
- **Native extension:** no  
- **Notes:** Requires Godot 4.4+. Supports Terrain3D snap mode, MultiMesh batching, collections. Preferred manual + brush placement tool.

## Cyclops Level Builder

- **Repo:** https://github.com/blackears/cyclopsLevelBuilder  
- **Pin:** `v1.5.3`  
- **Download:** `cyclops_level_builder_1.5.3_for_Godot_4.7.zip` (sha256 `aa9cba46e84b52012020e29b420f831663ddb2d997d2b9fc5a0ca41a1ea0f2b6`)  
- **Install path:** locate `addons/...` inside the archive (do not assume name)  
- **License:** MIT (`addons/cyclops_level_builder/LICENSE.md`)  
- **Dependencies:** none known beyond editor  
- **Editor-only:** yes (level blockout)  
- **Runtime:** exported meshes/collision become ordinary scene content  
- **Native extension:** inspect after extract  
- **Notes:** Latest official package targets Godot 4.7. Install and validate under 4.8; document any editor errors.

## Terrain3D

- **Repo:** https://github.com/TokisanGames/Terrain3D  
- **Pin:** `v1.1.0-stable`  
- **Download:** `Terrain3D_v1.1.0-stable.zip` (sha256 `51b78bc758f5759cbc8eaaab14e5cf4e8661717e265fdd760f5abf945f15b243`)  
- **Install path:** typically `addons/terrain_3d/` with platform binaries  
- **License:** MIT  
- **Dependencies:** GDExtension binaries for Windows (and others)  
- **Editor:** yes (sculpt / paint / dock)  
- **Runtime:** yes — terrain collision and rendering require the GDExtension in client exports  
- **Dedicated server:** do not assume editor plugin runs headless; validate whether Terrain3D GDExtension loads in server builds or whether prototype keeps terrain client-only with matching collision baked for authority  
- **Notes:** Release body states Godot 4.5–4.8+. Separate editor tooling from runtime data where practical.

## World Brush

- **Repo (Asset Library / Store linked):** https://github.com/shadialsahli/godot-world-brush  
- **Pin:** GitHub release `v0.1.0` / asset `world_brush_release_0.1.0.zip` (sha256 `9de3b2f0eb5806d8a956813200835a90baefa0677f981f011fde76424fc14599`)  
- **Install path:** `addons/world_brush/`  
- **License:** MIT  
- **Editor-only:** yes  
- **Runtime / export:** no  
- **Native extension:** no  
- **Notes:** Godot Asset Store lists `v0.3.4` (4.6.3+) but that version is **not** published as a GitHub release/tag. Pin the official repo release only. Functionality largely overlaps Asset Placer brush painting — keep optional unless evaluation shows unique value.

## ProtonScatter

- **Repo:** https://github.com/HungryProton/scatter (mirror of codeberg hungryproton/proton_scatter)  
- **Pin:** release/tag `4.0` (commit `ca624412c657d469147b4ce464cee290df738a40`)  
- **Download:** GitHub zipball `4.0`  
- **Install path:** `addons/proton_scatter/` (folder name must not be renamed)  
- **License:** MIT  
- **Editor + runtime:** scatter can bake/cache transforms; MultiMesh mode is visual-only unless instancing is disabled  
- **Native extension:** no  
- **Notes:** Tag `4.0` is the Godot 4 rewrite (published 2023-10). No newer GitHub release. Compatibility with Godot 4.8 must be proven after install. Prefer for large decorative distributions if it loads cleanly.

## Baseline regressions (Phase 0)

| Suite | Exit |
| --- | ---: |
| `run_r4_tests.gd` | 0 |
| `run_character_tests.gd` | 0 |
| `run_0_1_0b_tests.gd` | 1 — pre-existing: `FAIL recipe requirement display includes the missing quantity` |
| `run_0_1_0c_tests.gd` | 0 |
| `run_construction_tests.gd` | 0 |

Live Godot (7820) and IndustriusNatureServer (7777) left running.
