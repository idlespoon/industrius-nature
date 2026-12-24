# Arrival outpost

The start of the new test world: a 128 × 192 m valley with an outpost at the south end, a road north, and the terrain hill at the far end.

- **Play:** start the server and the clients with `--world outpost`.
- **Edit:** open `scenes/world/outpost.tscn`. Buildings, props, characters, stations and resources are ordinary nodes that can be moved. Sculpt the ground by selecting `Terrain3D`. Buildings are separate scenes in `scenes/world/outpost/`.
- **Test:** `godot --headless --path . --script res://tests/run_outpost_walk.gd` starts a server and two clients, walks one through the workshop, office and store, and builds a foundation.

## Rules of the place

- The outpost and its building field are level at height 0, because foundations only fit ground at 0 (`game/construction_rules.gd`).
- Only `Resources` can be harvested. `Trees` and `Rocks` are scenery.
- `play_bounds` on the scene root is the area in which saved player positions are kept.
- `zone_center` and `zone_half` on `Settlement/OutpostProject` mark the land that counts for the settlement project.

## How it was made

`tools/world/build_outpost.gd` made the first version and refuses to overwrite it. `tools/world/building_maker.gd` assembles buildings with thick walls, real openings and matching collision. Wall and gravel textures are original, from `tools/terrain/make_building_textures.py`. Props are Kenney models (CC0, see `docs/licenses/kenney_kits_CC0.txt`); `tools/terrain/grade_kit_palettes.py` toned down their colours.
