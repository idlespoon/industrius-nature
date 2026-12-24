# World design standards

**Build:** 0.1.1a  
**Reference controller:** `scenes/player/player.gd`, `net/movement.gd`  
**Physics layers:** world=1, players=2, interact=3 (`project.godot`)

These standards keep environments consistent with the server-authoritative player capsule and existing construction rules. Measure before inventing new sizes.

## Character and clearance

| Measure | Value | Source |
| --- | ---: | --- |
| Standing capsule height | 1.8 m | `player.gd` stance shape |
| Standing capsule radius | 0.32 m (clearance probe) / ~0.35 m body | clearance probe / NPC body |
| Crouch capsule height | 1.15 m | stance shape |
| Prone capsule height | 0.7 m | stance shape |
| Visual sole drop | 0.06 m | `FOOT_SOLE_DROP` |
| Max walkable slope | 45° | `floor_max_angle` |
| Floor snap length | 0.4 m (player) / 0.2 m noted in R4 ramps | player / R4 report |
| Walk / jog / sprint | 3.2 / 5.0 / 8.2 m/s | `movement.gd` |
| Crouch / prone speed | 2.5 / 1.3 m/s | `movement.gd` |

Doorway openings must clear a standing capsule: target clear height ≥ 1.8 m and clear width ≥ 0.9 m. Existing map doorways use post + lintel collision; keep the opening free of solid boxes.

## Construction grid (player building)

| Piece | Size | Notes |
| --- | --- | --- |
| Foundation | 2 × 0.25 × 2 m | Center y = 0.125; top = 0.25 |
| Wall / doorway modules | ~2 m grid | Snap to foundation tops |
| Stairs / ramps | wedge collision | Visual slope must match collision |
| Stations on foundations | seat AABB bottom on foundation top | `construction_rules.gd` |

## Terrain and outdoor walk surfaces

- Visible ground and collision tops must agree within a few centimeters.
- Grass / cover may sit slightly above collision (current grass tile visual ≈ y=0).
- Supported outdoor slopes stay ≤ 45°. Steeper faces are blockers or slides, not intended walk paths.
- Terrain3D collision must be enabled for gameplay scenes that use it. Dedicated-server builds must load the same collision representation the clients walk on.
- Prefer Terrain3D for large landscapes. Prefer Cyclops for interior blockouts that export to ordinary meshes. Prefer Asset Placer / ProtonScatter for props.

## Collision layers

| Layer | Use |
| --- | --- |
| 1 world | Static terrain, buildings, ramps, walls |
| 2 players | Character bodies |
| 3 interact | Interactable volumes / some NPC bodies |

Do not put decorative MultiMesh foliage on the world collision layer unless it is meant to block movement. Scatter MultiMesh copies are visual-only by default.

## Resource and interaction placement

- Resource nodes and stations must have reachable interact ranges (existing defaults ~3–3.2 m).
- Seat prop AABB bottoms on the walk surface via `WorldModels.ground` / `show_fitted`.
- Keep interact prompts above the object focus point, not buried in the mesh.

## NPC navigation

- Town NPCs are stationary dialogue props for 0.1.1a; place soles with the same 0.06 m visual drop as players.
- Scavenger / wildlife AI uses existing server movement; keep chase areas on walkable collision.
- Do not introduce client-only blockers that the server does not simulate.

## Scene naming and folders

| Path | Purpose |
| --- | --- |
| `scenes/world/test_range.tscn` | Primary playtest world (do not replace) |
| `scenes/development/` | Toolchain prototypes and editor experiments |
| `art/worldbuilding/` | Category indexes and reusable PackedScenes for placement |
| `addons/` | Pinned editor/runtime plugins via `tools/install_worldbuilding_plugins.ps1` |

Name development scenes `worldbuilding_<theme>.tscn`. Keep runtime gameplay scripts under `scenes/` / `game/` / `net/`.

## Optimization

- Measure before optimizing.
- Use MultiMesh / Asset Placer MultiMesh for dense static decoration without per-instance collision.
- Use ProtonScatter cache when scatter counts are high.
- Keep unique StaticBody3D counts modest; prefer shared collision shapes on large Terrain3D regions.
- Visibility ranges and LODs belong on decorative meshes, not on authoritative interactables.

## Tool roles

| Tool | Use |
| --- | --- |
| Asset Placer | Primary manual + brush placement of PackedScenes / meshes |
| Cyclops | Blockout interiors and modular solids, then convert to game collision |
| Terrain3D | Outdoor heightfields, paths, hills |
| ProtonScatter | Large procedural decoration passes (evaluate before enabling) |
| World Brush | Optional; overlaps Asset Placer brush — leave disabled unless needed |
