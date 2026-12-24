# Industrius Nature — Copilot Handoff

**Date:** 2026-12-21  
**Engine:** Godot 4.8 Forward+  
**Repo:** https://github.com/idlespoon/industrius-nature  
**Branch:** `prototype/0.1.1b.R1`  
**Current build:** 0.1.1b.R1, protocol 13 (`game/build_info.gd`)  
**Checkpoint before R1:** `checkpoint/pre-0.1.1b.R1` @ `28aadce`  
**Last shared commit baseline:** `28aadce` — substantial uncommitted work remains  
**Godot:** `C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe`  
**Project:** `D:\Program Files (x86)\Grok\Projects\IN`

World reconstruction: `docs/0_1_1B_WORLD_RECONSTRUCTION_REPORT.md`.  
R1 stabilization: `docs/0_1_1B_R1_STABILIZATION_REPORT.md`.

Do not start 0.1.1c, Sky3D, day/night, weather, climbing, vehicles, or new quests without explicit owner approval. Do not commit unless asked.

---

## Current play loop

Dedicated server-authoritative ENet multiplayer.

**Default world:** `scenes/world/industrial_frontier.tscn`.  
**Preserved:** `scenes/world/test_range.tscn`.  
**Movement course:** `scenes/development/movement_stability.tscn` (`--world movement`).

Loop: join → gather → craft → generator → Industrial Outpost → bank / quests / systems UI.

---

## What 0.1.1b.R1 changed

- Local prediction is kept across delayed snapshots; idle corrections stay tight, moving corrections allow speed×RTT lag
- Remote players interpolate toward snapshots
- F3 overlay shows prediction / snapshot diagnostics
- Character soles align from mesh min instead of a blind 6 cm drop
- Shipping/bank column cells reduced from 36 to 29; grid size unchanged (15×56 / 8×48)
- Tests: `tests/run_0_1_1b_r1_tests.gd`, `tests/run_0_1_1b_r1_net_probe.gd`
- Exports: `dist/0.1.1b.R1/`

---

## Architecture to preserve

- Server authority; client predicts with `Movement.step`
- No bone replication
- Climbing off; protocol 13
- Do not overwrite protected persist dirs
- Smoke: free UDP port, persist path without spaces

---

## Key files

| Area | Path |
| --- | --- |
| Version | `game/build_info.gd` |
| Movement / prediction | `scenes/player/player.gd`, `net/movement.gd` |
| Sole alignment | `scenes/player/character_visual.gd` `align_soles` |
| Inventory cells | `scenes/ui/inventory_panel.gd` |
| Icon fit | `scenes/ui/item_icon_renderer.gd` |
| Default world | `scenes/world/industrial_frontier.tscn` |

---

## Export

- `dist/0.1.1b.R1/IndustriusNature.exe` + `IndustriusNatureServer.exe` — verified on UDP 7837  
- Prior: `dist/0.1.1b/`  
- Exported CLI spawn needs playtest join or `--allow-dev-auth`

---

## Tests

```powershell
$console = "C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe"
$project = "D:\Program Files (x86)\Grok\Projects\IN"

& $console --headless --path $project --script res://tests/run_0_1_1b_r1_tests.gd
& $console --headless --path $project --script res://tests/run_0_1_1b_r1_net_probe.gd
& $console --headless --path $project --script res://tests/run_r4_tests.gd
& $console --headless --path $project --script res://tests/run_character_tests.gd
& $console --headless --path $project --script res://tests/run_0_1_0c_tests.gd
& $console --headless --path $project --script res://tests/run_construction_tests.gd
```

Known pre-existing: `run_0_1_0b_tests.gd` recipe missing-quantity display.

---

## Suggested next step

**STOP.** Wait for Michael’s in-game approval of 0.1.1b.R1.  
Suggested commit when asked: `build-0.1.1b.R1: stabilize movement grounding and inventory`  
Do not begin 0.1.1c or later milestones.
