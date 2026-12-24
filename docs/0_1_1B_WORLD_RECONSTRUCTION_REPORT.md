# Industrius Nature — 0.1.1b World Reconstruction Report

**Date:** 2026-12-21  
**Engine:** Godot 4.8 Forward+  
**Branch:** `prototype/0.1.1b`  
**Checkpoint:** `checkpoint/pre-0.1.1b` @ `28aadce`  
**Version / protocol:** `0.1.1b` / **13**  
**Godot:** `C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe`

Reconstructs the default play world into a cohesive industrial frontier while preserving `scenes/world/test_range.tscn` for regressions.

---

## 1. Baseline

| Item | Value |
| --- | --- |
| Prior milestone | 0.1.1a worldbuilding toolchain |
| Working tree | Dirty (0.1.0b/c + 0.1.1a/b preserved) |
| Commit / push | **Not performed** — owner review |
| Live ports left alone | UDP 7820 (editor); smoke used 7834 / 7835 |

Docs read: `COPILOT_HANDOFF.md`, `COPILOT_0_1_0_SERIES.md`, `0_1_1A_WORLDBUILDING_REPORT.md`, `WORLD_DESIGN_STANDARDS.md`, `README.md` — all present.

---

## 2–3. World design / zones

Plan: `docs/0_1_1b/WORLD_SPATIAL_PLAN.md`

| Zone | Content |
| --- | --- |
| A Settlement | Spawns, Mara/Bram/Iris, vault, supply crate, furnace/workbench, settlement pad |
| B Industrial | Fabricator, generator project, shipping, scrap piles, yard machinery/platforms |
| C Wilderness | Harvest nodes + decorative trees/rocks/bushes (non-harvestable) |
| D Research | Lab floor/walls/doorway, stairs, interior platform, machine, exterior service clutter |
| E Elevated | Hill + ≤45° slope, path ramp, overlook platform + landmark |
| F Boundary | Rim rocks/trees for soft world edge |

Default boot world: `scenes/world/industrial_frontier.tscn`  
Override: `--world frontier` / `test_range` / `worldbuilding`

---

## 4. Terrain

- MapBuilder pads, roads, slopes, and hills provide **authoritative** walk surfaces (server + headless safe).
- Terrain3D instantiates only on non-headless, non-dedicated-server clients for sculpt tooling; not required for authority.
- Max walkable slope unchanged (45°). No climb routes.

Layout builder: `scenes/world/frontier_layout.gd`

---

## 5. Asset usage

Existing Quaternius / project `res://art/...` meshes via MapBuilder / WorldModels. Catalogs from 0.1.1a remain reference indexes. Decorative solids are **not** `resource_node` / harvest interactables.

---

## 6. Building / facility

Zone D research facility uses doorway collision (`doorway_model`), sunk floors, stairs, and interior platform — same patterns as 0.1.1a prototype and world standards. Not an instance; lives in the shared world.

---

## 7. Collision validation

`tests/run_0_1_1b_tests.gd`: spawn ground, lab wall block, elevated path ramp, overlook platform rays — **PASS**.

---

## 8. NPC placement

| NPC | Zone | Notes |
| --- | --- | --- |
| Mara | A | Quartermaster dialogue preserved |
| Bram | A | Surveyor pages preserved |
| Iris | A | Banker + vault nearby |

Enemies relocated to wilderness fringe; kinds unchanged.

---

## 9. Construction

Settlement pad retained south of plaza. Build probe positions updated for frontier. Ownership / costs / free-build cheats unchanged.

---

## 10. Multiplayer

| Test | Port | Result |
| --- | ---: | --- |
| Headless net probe | 7834 | **OK** |
| Exported client×2 + server | 7835 | **OK** LISTENING; both clients stayed alive (`--allow-dev-auth`) |

Protocol **13**. Static environment is local scene geometry.

---

## 11. Persistence

- Saves are **not** deleted.
- `Persist` meta `world_id` follows active scene (`industrial_frontier` / `test_range` / …).
- Spawner `_sanitize_spawn_origin` remaps out-of-bounds / absurd Y positions to the current spawn marker (covers old test_range coordinates). Inventory, bank, quests, and other blob fields remain.

---

## 12. Performance

No invented FPS/memory figures. Observed:

- Frontier scene + collision suite loads in a few seconds headless.
- Prop count is intentional clusters (not a full grass grid like old `MapBuilder.dress`).
- Dedicated server skips Terrain3D node construction.
- Measure client FPS after artist Terrain3D sculpt before denser scatter.

---

## 13. Automated tests

| Suite | Result |
| --- | --- |
| `run_0_1_1b_tests.gd` | OK |
| `run_0_1_1b_net_probe.gd` | OK |
| r4, character, 0.1.0c, construction, distribution, core, survival, persist, production | OK |
| `run_0_1_0b_tests.gd` | FAIL 1 — pre-existing recipe “Missing 2” |
| `run_0_1_1a_tests.gd` | OK (version check relaxed to 0.1.1 series) |

---

## 14. Export

`dist/0.1.1b/`

| Binary | Verified |
| --- | --- |
| `IndustriusNature.exe` | Launch + join |
| `IndustriusNatureServer.exe` | LISTENING 0.1.1b / protocol 13 |
| Terrain3D Windows DLL | Present beside exports |

Did not overwrite `dist/0.1.1a/` or `dist/0.1.0c.R3/`.

---

## 15. Screenshots

Capture in editor / windowed client for owner approval:

1. Settlement plaza (Zone A)  
2. Industrial yard (Zone B)  
3. Research doorway interior (Zone D)  
4. Overlook (Zone E)  

Store under `docs/0_1_1b/` when approving.

---

## 16. Known limitations

- Terrain3D sculpt regions not artist-authored; pads define walk mesh for 0.1.1b.
- ProtonScatter / World Brush still disabled.
- Pre-existing 0.1.0b UI fail remains.
- Large uncommitted historical surface still on branch.
- Export templates need playtest join or `--allow-dev-auth` for CLI characters.

---

## 17. Recommended 0.1.1c

- Environmental expansion / denser Wilderness with validated ProtonScatter
- Editor Terrain3D sculpt + measured perf
- Optional wayfinding props (still no minimap)
- Do **not** start 0.1.1d instances, Sky3D, weather, day/night, vehicles, climbing without approval

---

## Completion checklist

- [x] Six zones present and loadable  
- [x] Terrain/pads traversable; slopes ≤45°  
- [x] Research facility accessible  
- [x] Resources / NPCs / craft / bank / construction present  
- [x] Decorative ≠ harvestable  
- [x] Spawn migration fallback  
- [x] Multiplayer + export verified  
- [x] Regressions (known 0.1.0b fail)  
- [ ] Owner in-game screenshots / approval  

**STOP after 0.1.1b.**
