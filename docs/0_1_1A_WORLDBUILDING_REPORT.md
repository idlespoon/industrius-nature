# Industrius Nature — 0.1.1a Worldbuilding Toolchain Report

**Date:** 2026-12-21  
**Engine:** Godot 4.8 Forward+  
**Branch:** `prototype/0.1.1a`  
**Checkpoint:** `checkpoint/pre-0.1.1a` @ `28aadce`  
**Version / protocol:** `0.1.1a` / **13** (`game/build_info.gd`)  
**Godot:** `C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe`

This milestone establishes a reusable worldbuilding pipeline and one isolated prototype. It does **not** replace `scenes/world/test_range.tscn`.

---

## 1. Git baseline

| Item | Value |
| --- | --- |
| Pre-milestone checkpoint | `checkpoint/pre-0.1.1a` @ `28aadce` |
| Working branch | `prototype/0.1.1a` |
| Protocol | 13 (unchanged) |
| Working tree | Dirty — preserves uncommitted 0.1.0b / 0.1.0c work plus 0.1.1a additions |
| Commit / push | **Not performed** — awaiting owner review |

Live processes left alone: Godot editor UDP **7820** (PID 14360), `IndustriusNatureServer` UDP **7777** (PID 6240). Smoke used **7831** / **7832**.

Phase 0 baseline notes: `docs/0_1_1a/PHASE0_BASELINE.md`.

---

## 2–5. Plugins evaluated / installed

Full audit: `docs/0_1_1a/PLUGIN_COMPATIBILITY_AUDIT.md`  
Pinned manifest: `tools/worldbuilding_plugins.json`  
Installer: `tools/install_worldbuilding_plugins.ps1`

| Plugin | Pin | License | Role | Enabled | Notes |
| --- | --- | --- | --- | --- | --- |
| Godot Asset Placer | `1.7.2` | MIT | Core editor | Yes | Placement / brush / MultiMesh |
| Cyclops Level Builder | `v1.5.3` | MIT | Core editor | Yes | Packaged for 4.7; loads under 4.8 |
| Terrain3D | `v1.1.0-stable` | MIT | Core + runtime GDExtension | Yes | Windows release DLL shipped |
| World Brush | `v0.1.0` | MIT | Secondary | **No** | Overlaps Asset Placer |
| ProtonScatter | tag `4.0` | MIT | Secondary | **No** | Evaluate in editor before enable |

Secondary evaluation: `docs/0_1_1a/SECONDARY_PLUGIN_EVAL.md`.

### Compatibility findings

- Terrain3D binaries are present (`addons/terrain_3d/bin/libterrain.windows.release.x86_64.dll`). Exported server logs show a Terrain3D node when ClassDB loads.
- Headless `--script` runs often **do not** register Terrain3D classes; the prototype falls back to a walkable `StaticBody3D` slab so authority and tests still pass.
- Dedicated server must not assume editor-only plugin UI. Authoritative walk surfaces in the prototype also use MapBuilder static collision (ramps, hills, lab).
- Export exit prints Terrain3D “unregister unexisting extension class” noise; exports still completed and binaries launched.
- World Brush Asset Store `v0.3.4` was **not** used (no matching official GitHub release).

---

## 6. Asset library structure

Category indexes (references only; no duplicated Quaternius archives):

```
art/worldbuilding/
  wilderness/catalog.txt
  industrial/catalog.txt
  settlement/catalog.txt
  scifi/catalog.txt
  combat/catalog.txt
  exploration/catalog.txt
```

Licensing: Quaternius runtime remains gitignored; catalogs point at existing `res://art/...` paths.

---

## 7. World design standards

`docs/WORLD_DESIGN_STANDARDS.md` — capsule sizes, 45° slope, doorway clearance, layers 1/2/3, seating, naming, optimization, tool roles. Derived from `player.gd` / `movement.gd` / construction rules.

---

## 8. Prototype scene

| Path | Purpose |
| --- | --- |
| `scenes/development/worldbuilding_test.tscn` | Isolated playable prototype |
| `scenes/development/worldbuilding_test.gd` | Builds terrain host, outpost, props, gameplay |

**Theme:** Abandoned Industrial Research Outpost

Includes: Terrain3D-or-fallback ground, approach ramp / hills, lab floor + doorway + stairs + platform + machine, trees/rocks/vegetation/debris/landmark, workbench, supply crate, scrap resource, quartermaster NPC, spawn markers, spawner / world items. Default boot world remains `test_range`. Override with `--world worldbuilding`.

---

## 9. Collision validation

Automated rays in `tests/run_0_1_1a_tests.gd`:

- Ground ray hits world layer
- Lab west wall blocks
- Approach ramp collision present
- Doorway / stairs / platform nodes exist after `_ready`

Authoritative movement remains `net/movement.gd`. No client-only collision path added.

---

## 10. Multiplayer test results

| Test | Port | Persist | Result |
| --- | --- | --- | --- |
| Headless Godot net probe (`tests/run_0_1_1a_net_probe.gd`) | 7831 | `tests/results/persist_0_1_1a_wb` | **OK** — server LISTENING; two clients stayed alive |
| Exported client + server | 7832 | `%TEMP%\in_wb_0_1_1a_export2` (no spaces) | **OK** — LISTENING; two `IndustriusNature.exe` clients stayed alive with `--allow-dev-auth` on the server |

Notes:

- Exported templates disable development spawn unless the server passes `--allow-dev-auth`, or clients use the playtest join flow (`--name` / credential).
- Static environment is local scene geometry (no unnecessary replication).
- Protocol stayed **13**.

---

## 11. Performance

No invented FPS / memory numbers. Observations only:

- Prototype prop count is small (handful of trees/rocks + one lab).
- Fallback slab + MapBuilder statics are comparable to small test_range sections.
- Terrain3D sculpt density was not artist-authored in this pass; measure editor responsiveness and client FPS after sculpting before optimizing.
- Prefer MultiMesh / scatter for decoration; keep interactables as unique bodies.

---

## 12. Automated test results

| Suite | Result |
| --- | --- |
| `run_r4_tests.gd` | OK |
| `run_character_tests.gd` | OK |
| `run_0_1_0b_tests.gd` | FAIL 1 — pre-existing `recipe requirement display includes the missing quantity` |
| `run_0_1_0c_tests.gd` | OK |
| `run_construction_tests.gd` | OK |
| `run_0_1_1a_tests.gd` | OK |
| `run_0_1_1a_net_probe.gd` | OK |
| `run_tests.gd` | OK |
| `run_survival_tests.gd` | OK |
| `run_persist_tests.gd` | OK |
| `run_production_tests.gd` | OK |
| `run_distribution_tests.gd` | OK (version expectation updated to `0.1.1a`) |

Logs: `docs/0_1_1a/regression_post.txt`, `tests/results/run_0_1_1a.txt`, `tests/results/run_0_1_1a_net.txt`.

---

## 13. Export status

Destination: `dist/0.1.1a/` (does not overwrite `dist/0.1.0c.R3/`)

| Binary | Status |
| --- | --- |
| `IndustriusNature.exe` | Exported; launch verified |
| `IndustriusNatureServer.exe` | Exported; LISTENING verified on 7832 |
| `libterrain.windows.release.x86_64.dll` | Present beside exports |

Live 7777 / 7820 processes were not terminated. R3 persist was not touched.

---

## 14. Screenshots

Headless / Dummy renderer cannot produce meaningful Forward+ shots of the prototype. Capture in the Godot editor or a windowed client:

1. Open `scenes/development/worldbuilding_test.tscn`
2. Or launch with `--world worldbuilding`
3. Store shots under `docs/0_1_1a/` when approving the milestone

---

## 15. Known limitations

- World Brush and ProtonScatter installed but **disabled**
- Terrain3D class often missing under bare `--script`; fallback ground keeps tests green
- Prototype Terrain3D node has no sculpted regions yet — artists sculpt in editor
- Export template spawn needs `--allow-dev-auth` or playtest join
- Pre-existing 0.1.0b recipe “Missing 2” UI failure remains
- Large uncommitted 0.1.0b/c surface still present; do not mix into a narrow 0.1.1a commit without review

---

## 16. Recommended 0.1.1b improvements

- Sculpt Terrain3D hills/paths for the outpost and bake collision checks
- Editor-validate ProtonScatter on Terrain3D; enable only if clean
- Begin controlled reconstruction of locations **without** deleting test_range until approved
- Capture editor screenshots and a short traversal checklist (door / ramp / stairs)
- Optional: World Brush only if Asset Placer gaps appear
- Do **not** start Sky3D, day/night, vehicles, climbing, or new quests without approval

---

## Completion criteria checklist

- [x] Compatible core plugins installed and pinned  
- [x] Automated installer + manifest  
- [x] Asset category catalogs  
- [x] World design standards documented  
- [x] Prototype scene opens; collision rays pass  
- [x] Existing gameplay systems still used (station, storage, NPC, resources)  
- [x] Dedicated-server / multiplayer smoke on free ports  
- [x] Regression suites (with known pre-existing 0.1.0b fail)  
- [x] Windows exports launch and connect  
- [ ] Owner in-game approval / screenshots  

**STOP after 0.1.1a.** Await Michael’s approval before 0.1.1b.
