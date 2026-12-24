# PRE-0.1.0a stabilization and animation prototype

**Date:** 2026-12-20  
**Branch:** `prototype/0.1.0a-animation`  
**Baseline:** local `2fbf9e2`, build 0.0.9a, protocol 10  
**Engine:** Godot 4.8.stable.official `6b1d9928d`  
**Status:** prototype complete. Production player controller, movement, voice, and environment were not changed. The next phase waits for approval.

Reviewed inputs:

- `docs/ASSET_COMPATIBILITY_REPORT.md`
- the audit-workspace handoff that described the stale 0.0.8 production docs

## 1. Stabilization

### Local 0.0.9a commits

| Commit | Parent | Subject |
| --- | --- | --- |
| `5eb09c3ff12277daef30c3420203959b389ed3b5` | `6054331` | build-0.0.9a: improve locomotion, social play, and the test range |
| `2fbf9e25e8a194db661254230ba6471367136ee1` | `5eb09c3` | build-0.0.9a: fit world models, hand-held gear, and client fixes |

`HEAD` reports `VERSION` 0.0.9a and `PROTOCOL` 10. Local `master` remains ahead of `origin/master` `6054331`. Nothing was committed or pushed in this pass.

### Automated tests

The README headless list was run on the 0.0.9a baseline before the prototype. All 15 scripts exited successfully:

- `run_tests.gd`
- `run_inventory_acceptance.gd`
- `run_survival_tests.gd`
- `run_persist_tests.gd`
- `run_icon_tests.gd`
- `run_inventory_ui_tests.gd`
- `run_production_tests.gd`
- `run_inventory_net_probe.gd`
- `run_net_probe.gd`
- `run_persist_reconnect_probe.gd`
- `run_production_net_probe.gd`
- `run_distribution_tests.gd`
- `run_distribution_net_probe.gd`
- `run_construction_tests.gd`
- `run_construction_net_probe.gd`

Logs are under `tests/results/pre_0_1_0a_baseline/`.

### Untracked MegaKit protection

`assets/Modular SciFi MegaKit/` is ignored by Git and contains a `.gdignore` so Godot does not import the pack. `git check-ignore` confirms the folder is ignored. Raw UAL files used by the prototype live in `prototypes/animation/local_assets/`, which is also ignored. Those raw files were not staged.

## 2. Animation retargeting results

The prototype retargets Quaternius UAL Standard onto `art/characters/character-medium.glb` only.

| Check | Result |
| --- | --- |
| Kenney medium bones | 45 |
| UAL bones | 53 |
| UAL clips | 46 |
| Direct bone-name overlap | 0 |
| Explicit deform map | 32 bones, all present on both rigs |
| Kenney rest | T-pose. Hips global `(0.000, 1.242, 0.031)`. Head span 1.456. |
| UAL rest | Hips global `(0.000, 0.917, -0.050)`. Head span 0.654. Hips rest euler X is about 1.82 rad. |
| Pelvis translation scale | 1.355, from Kenney hips height divided by UAL hips height |
| Head-span ratio | 2.226. This ratio over-sank crouch and is not used for pelvis translation. |
| Required clips | `Idle`, `Walk`, `Jog_Fwd`, `Sprint`, `Jump`, `Crouch_Idle`, `Crouch_Fwd` present |
| Baked prototype clips | Those seven, plus `Jump_Start` and `Jump_Land` |
| Baked tracks | 33 per clip. 297 resolved. 0 missing. |
| Idle pose sample | Hips y 1.186, head y 2.624, both feet above y 0.19 |
| Crouch idle pose sample | Hips y 0.638, head y 1.578, both feet above y 0.13 |

Mapped Kenney bones: `Hips`, `Spine`, `Chest`, `UpperChest`, `Neck`, `Head`, both shoulders, arms, forearms, hands, index and thumb chains, thighs, shins, feet, and toes.

Left unmapped on purpose:

- UAL `root`, middle, ring, and pinky fingers, and `thumb.03`
- Kenney `HipsCtrl` and the foot, knee, and IK control bones

Retarget method:

1. Sample the UAL clip on its own skeleton.
2. Transfer each mapped bone's global rotation delta from the UAL rest pose onto the Kenney rest pose.
3. Keep child bones attached to their animated parents.
4. Apply scaled UAL pelvis translation to Kenney `Hips`.
5. Write Kenney rotation tracks, plus one `Hips` position track, at 30 fps.

The first bake pinned child bones to rest-world origins and scaled pelvis motion by the head-span ratio. Idle and walk still read, but crouch collapsed through the floor. The passing check and screenshots use the corrected bake.

Headless verification:

```powershell
& $console --headless --path $project --script res://prototypes/animation/run_retarget_check.gd
```

That check exited 0 with `RETARGET_CHECK_FAILURES 0`.

## 3. Visual validation

The isolated scene `prototypes/animation/ual_preview.tscn` bakes the clips, builds an `AnimationTree`, and writes stills. It does not load the production player.

`AnimationTree` layout:

- State machine with `Locomotion`, `Crouch`, and `Jump`
- `Locomotion` is a `BlendSpace1D`: idle 0.0, walk 0.34, jog 0.67, sprint 1.0
- `Crouch` is a `BlendSpace1D`: crouch idle 0.0, crouch forward 1.0
- `Jump` plays the baked `Jump` clip
- Crossfade time is 0.12 s

Screenshots, three-quarter front, full body:

| State | File | Observation |
| --- | --- | --- |
| Rest | `docs/pre_0_1_0a/screenshots/rest.png` | Kenney T-pose, upright, feet on the floor |
| Idle | `docs/pre_0_1_0a/screenshots/idle.png` | Arms down, standing idle, feet planted |
| Walk | `docs/pre_0_1_0a/screenshots/walk.png` | Walk stride and arm swing |
| Jog | `docs/pre_0_1_0a/screenshots/jog.png` | Jog stride with a lifted leg |
| Sprint | `docs/pre_0_1_0a/screenshots/sprint.png` | Forward lean and longer stride |
| Jump | `docs/pre_0_1_0a/screenshots/jump.png` | Arms out, one knee raised |
| Crouch idle | `docs/pre_0_1_0a/screenshots/crouch_idle.png` | Lowered crouch, knees bent, feet on the floor |
| Crouch forward | `docs/pre_0_1_0a/screenshots/crouch_fwd.png` | Crouched step |
| Walk/jog blend | `docs/pre_0_1_0a/screenshots/blend_walk_jog.png` | BlendSpace sample between walk and jog |

These stills show that the corrected retarget and the prototype tree can pose the medium body. They are not a gameplay playtest.

## 4. Multiplayer compatibility assessment

The prototype is compatible with the current multiplayer model because it stays on the presentation side.

Current authority, unchanged:

- `net/movement.gd` remains the shared movement step.
- The dedicated server simulates players.
- Player nodes keep multiplayer authority 1.
- The local owner predicts with the same `Movement.step`.
- `player.tscn` already replicates `locomotion` and `stance`.

Locomotion ids already cover the prototype states: idle 0, jog 1, air 2, sprint 3, walk 4, crouch 5. Prone is 6 and climb is 7.

A later integration can drive the same `AnimationTree` on every peer from the replicated locomotion and stance values. Bone poses do not need to be replicated. The headless server does not need to evaluate the tree. Protocol 10 can stay unchanged if no new movement state is added.

The prototype did not run a dedicated server or two clients. Production `character_visual.gd` still swaps Kenney clips. Remote players therefore still see the 0.0.9a placeholder presentation until a later approved integration.

Held-item attachment and the current character IK live in `character_visual.gd`. The prototype does not exercise them. An integration must keep those paths working, or replace the IK deliberately.

## 5. Missing animation requirements

UAL Standard clip-name search found no matches for `prone`, `crawl`, `climb`, `mantle`, `hang`, or `ledge`.

Required before prone and climb can stop using placeholders:

| Need | Current production stand-in | UAL Standard |
| --- | --- | --- |
| Prone idle | Crouch clip | Missing |
| Prone crawl | Crouch clip | Missing |
| Climb | Walk clip | Missing |
| Mantle, hang, ledge | No movement state | Missing |

Also still outside this prototype:

- Directional walk, jog, and sprint, including backward and strafe
- Crouch directional set beyond `Crouch_Idle` and `Crouch_Fwd`
- Jump start, air, and land as a sequenced tree, even though `Jump_Start` and `Jump_Land` baked successfully
- Combat, interact, carry, and death replacements
- The same retarget on Kenney small, large, and feminine bodies

## 6. Recommended integration changes

These are recommendations only. They were not applied.

1. Keep `net/movement.gd`, `player.gd`, and server authority unchanged.
2. After approval, integrate presentation in `character_visual.gd` only.
3. Drive an `AnimationTree` from replicated `locomotion` and `stance`.
4. Keep the current Kenney action clips until replacement clips exist.
5. Use the 32-bone map, parent-following origins, and hips-height translation scale from this prototype.
6. Leave Kenney control and IK bones available for the existing foot and hand setup.
7. Source prone and climb clips before treating those states as finished.
8. Retarget the other Kenney bodies only after a separate rest-pose and screenshot check.
9. Commit a generated or curated animation library only after the Quaternius raw-file license review. Keep the raw UAL GLB out of the public repository.
10. Do not integrate the audited third-party TPS controllers.

## 7. Known limitations

- Only the Kenney medium body was retargeted.
- The preview uses the unskinned medium mesh.
- The retarget is rotation transfer plus scaled pelvis translation. It has no foot IK or hand IK.
- Kenney hands have index and thumb bones only, so UAL finger motion cannot fully transfer.
- Still frames do not measure foot sliding, loop seams, or blend continuity over a full cycle.
- The prototype jump state uses the combined `Jump` clip.
- No two-client session played the prototype tree.
- Production players still hard-swap Kenney clips, and prone still reuses crouch while climb reuses walk.
- Raw UAL files stay in a local ignored folder. The prototype cannot run from a clean public clone until an approved clip library is added.
- The Quaternius pack `License.txt` says CC0, and the site license updated 2026-08-28 restricts raw redistribution. That conflict is still open.
- Voice and environment work were intentionally left untouched.

## 8. Stop

This prototype stops here. Do not start player-controller integration, TPS controller work, voice changes, or environment changes without approval.
