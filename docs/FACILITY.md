# Abandoned research facility

A test valley with one large building: reception, main lab, control room and service area. The locker in the control room and the workbench in the service area can be used.

- **Play:** start the server and the clients with `--world facility`.
- **Edit the building:** open `scenes/world/facility/research_facility.tscn`. Each room is a node made of 4 m kit pieces that can be moved or swapped. `Shell` is the concrete outside.
- **Restyle it:** the materials in `world/materials/facility` are shared by every kit piece. `grime` sets how dirty a surface is and `tint` its colour.
- **Test:** `godot --headless --path . --script res://tests/run_facility_walk.gd` walks a player through every room with a second player watching.

## How it was made

`tools/world/build_facility.gd` made the first version and refuses to overwrite it. The valley covers the 128 m north of the terrain hill, so the two can be joined later.

The pieces are from Quaternius' Modular SciFi MegaKit (CC0, see `docs/licenses/quaternius_modular_scifi_megakit_CC0.txt`). To add more, copy the `.gltf` and `.bin` files into `art/world/scifi`, let Godot import them, run `tools/world/import_scifi_kit.py`, and import again.
