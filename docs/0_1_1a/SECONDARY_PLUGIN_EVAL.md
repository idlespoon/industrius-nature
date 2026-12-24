# 0.1.1a secondary plugin evaluation

**Date:** 2026-12-21  
**Core tools enabled:** Asset Placer, Cyclops Level Builder, Terrain3D  
**Secondaries installed, not enabled in `project.godot`**

## World Brush `v0.1.0`

| Criterion | Finding |
| --- | --- |
| Placement workflow | Viewport scene painting; overlaps Asset Placer brush / collection flow |
| Terrain compatibility | Not required for 0.1.1a prototype; Asset Placer already documents Terrain3D snap |
| Scene organization | Editor-only; no runtime dependency |
| Undo / redo | Editor undo path; not exercised in headless CI |
| Collision / export | No runtime export requirement |
| Decision | **Keep installed, leave disabled.** Asset Placer covers manual + brush placement. Revisit only if a unique painting workflow is needed. |

Asset Store lists a newer `v0.3.4` without a matching official GitHub release. This milestone pins the official repo `v0.1.0` only.

## ProtonScatter tag `4.0`

| Criterion | Finding |
| --- | --- |
| Placement / density | Procedural scatter with MultiMesh / scene modes; better for large decorative areas than hand placement |
| Terrain compatibility | Intended for surfaces / shapes; validate in editor against Terrain3D before production use |
| Object density / responsiveness | Not load-tested on a large sculpt in this milestone |
| Collision | MultiMesh mode is visual-only unless instancing is disabled — matches world standards |
| Export | Addon can ship baked transforms; folder must remain `addons/proton_scatter` |
| Godot 4.8 | Tag is the 2023 Godot 4 rewrite; no newer GitHub release. Installed for evaluation; **not enabled** until an editor session confirms docks/load without script errors |
| Decision | **Keep installed, leave disabled** for 0.1.1a. Prefer for wilderness decoration in 0.1.1b+ after editor validation. |

## Overlap policy

Do not enable both World Brush and Asset Placer brush for the same artist workflow. Prefer Asset Placer as the default placement tool; enable ProtonScatter only when procedural density is required.
