# Industrius Nature — 0.1.1b.R1 Stabilization Report

**Date:** 2026-12-21  
**Engine:** Godot 4.8 Forward+  
**Branch:** `prototype/0.1.1b.R1`  
**Checkpoint:** `checkpoint/pre-0.1.1b.R1` @ `28aadce`  
**Version / protocol:** `0.1.1b.R1` / **13**  
**Godot:** `C:\Users\Michael\AppData\Local\Godot\4.8\Godot_v4.8-stable_win64_console.exe`

Targeted fixes for idle/move stutter, foot sinking, and oversized shipping-container cells. World content was not expanded.

---

## 1. Git baseline

| Item | Value |
| --- | --- |
| Prior branch | `prototype/0.1.1b` (dirty tree preserved) |
| Working branch | `prototype/0.1.1b.R1` |
| HEAD | `28aadce` (uncommitted multi-milestone work remains) |
| Commit / push | **Not performed** |
| Live editor | UDP 7820 left running |

Docs read: `COPILOT_HANDOFF.md`, `0_1_1B_WORLD_RECONSTRUCTION_REPORT.md`.

---

## 2. Confirmed movement root cause

Two cooperating defects:

1. **Local pose keep threshold too small for delayed snapshots.**  
   `_keep_local_pose` restored prediction only when the replicated server pose was within **0.15 m**. A sprinting client at 9.6 m/s is already ~0.48 m ahead of a 50 ms delayed snapshot, so the client accepted the lagging server pose and hitched.

2. **Replication vs render order.**  
   `MultiplayerSynchronizer` writes `position` and `Visual:rotation` onto the local owner. Keep ran in physics/process, but a late snapshot could still land before render. Idle Y/floor noise could also fight the 0.15 m gate.

Remote players snapped to each snapshot with no interpolation.

Local offline idle on a flat floor after settle: **90 samples, max delta 0.0, Y span 0.0** (`tools/measure_idle_stability.gd`). That isolates the live stutter to client/server pose fighting, not local physics.

---

## 3. Movement changes

- Idle corrections stay tight (`IDLE_CORRECT_M = 0.06`).
- Moving clients keep prediction unless error exceeds `MOVE_CORRECT_M = 0.90`, or speed × RTT + 0.12 m.
- Large errors still accept the authoritative pose (no ignored teleports).
- `process_priority = 100` so keep runs late in the frame.
- Remote clients interpolate toward the latest snapshot (`_smooth_remote`).
- F3 overlay now shows FPS, frame ms, RTT, prediction error, correction count/distance, snapshot interval/jitter, and visual sole Y.
- Server authority, `Movement.step`, and speeds are unchanged.

Course for owner checks: `scenes/development/movement_stability.tscn` (`--world movement`).

---

## 4. Grounding root cause

Measured on flat ground **before** the fix (`tools/measure_grounding.gd`):

| Measure | Value |
| --- | ---: |
| Body Y | ~0.000 |
| `FOOT_SOLE_DROP` | 0.06 |
| Mesh min Y | **-0.066** |
| Foot bones | ~-0.009 |
| Ball bones | ~-0.091 |

The R3 6 cm visual drop pushed the soles through the walk surface. Collision capsule bottom was already on the floor.

---

## 5. Grounding changes

- `CharacterVisual.align_soles()` lifts/lowers **Visual only** so mesh min sits ~2 mm above the body origin.
- Collision capsule, speeds, and stance shapes are unchanged.
- Players and town NPCs use the same alignment; stance changes re-align.

After the fix: Visual Y ≈ **0.008**, mesh min Y ≈ **0.002**. Foot bones sit ~6 cm above the floor (ankle height). Ball-bone pivots remain slightly below the sole plane; the mesh sole is the alignment target.

---

## 6. Inventory UI changes

- Shipping / bank column cells: **36 → 29** (~19% smaller).
- Other large storage readable cells: **34 → 28**.
- Shipping grid remains **15×56**. Bank remains **8×48**.
- Icon padding scales with cell size; aspect-fit drawing unchanged.
- Bag/storage separation increased.
- Drag preview still uses the same `cell_size` as the grid.

---

## 7. Before/after measurements

| Measurement | Before | After |
| --- | --- | --- |
| Mesh min Y on flat ground | -0.066 | 0.002 |
| Local idle max delta (90 frames) | (not previously recorded) | 0.0 |
| Column cell size | 36 | 29 |
| Visible shipping rows in the same viewport | baseline | ~24% more rows (36/29) |

No invented FPS. Headless probes do not represent client frame time.

---

## 8. Multiplayer

| Test | Port | Result |
| --- | ---: | --- |
| Headless server + 2 clients + reconnect | 7836 | **OK** |
| Exported server + 2 windowed clients | 7837 | **OK** LISTENING, both clients stayed up; build 0.1.1b.R1 protocol 13 |

Live walk/sprint smoothness still needs Michael’s in-game pass. Export smoke confirmed launch and join, not a full traversal checklist.

---

## 9. Inventory transactions

`run_0_1_1b_r1_tests.gd` covered deposit stack, withdraw one, split, merge, rotate, sort, and quantity conservation on a 15×56 grid. Server inventory code was not changed.

Disconnect-while-open and reconnect contents were covered at the session level by the net probe reconnect, not a full UI drag session.

---

## 10. Automated tests

| Suite | Result |
| --- | --- |
| `run_0_1_1b_r1_tests.gd` | OK |
| `run_0_1_1b_r1_net_probe.gd` | OK |
| r4, character, 0.1.0c, construction, distribution, 0.1.1b, core, inventory UI, persist, production, survival | OK |
| `run_0_1_0b_tests.gd` | FAIL 1 — pre-existing recipe “Missing 2” |

R4 sole check now asserts mesh min vs the walk surface instead of requiring a negative Visual drop.

---

## 11. Export

`dist/0.1.1b.R1/`

| Binary | Status |
| --- | --- |
| `IndustriusNature.exe` | Exported; joined 7837 |
| `IndustriusNatureServer.exe` | LISTENING 0.1.1b.R1 / 13 |
| Terrain3D Windows DLL | Present |

`dist/0.1.1b/` was not overwritten. Persist used a temp path with no spaces.

---

## 12. Screenshots

Owner capture still needed:

1. Idle character on plaza / foundation  
2. Shipping container inventory at 1280×720  
3. F3 overlay while moving  

Store under `docs/0_1_1b_r1/` when approving.

---

## 13. Known limitations

- In-game walk/sprint/remote smoothness is not signed off until playtest.
- Remote interpolation is client presentation; authority stays on the server.
- Ball-bone pivots sit slightly below the mesh sole; alignment uses mesh min.
- Pre-existing 0.1.0b UI fail remains.
- F3 diagnostics are available in playtest builds when toggled.

---

## 14. Recommended next steps

- Owner playtest: idle, sprint, ramp, stairs, shipping UI at 960 / 1280 / 1920.
- If residual hitch remains, add input-sequence reconciliation rather than raising thresholds again.
- Do **not** start 0.1.1c, Sky3D, weather, day/night, vehicles, or new quests without approval.

**STOP after 0.1.1b.R1.**
