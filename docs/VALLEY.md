# The valley

The arrival outpost, the hill and the research facility in one world, joined by a road through a mountain pass.

- **Play:** start the server and the clients with `--world valley`.
- **Test:** `godot --headless --path . --script res://tests/run_valley_walk.gd` walks a player from the outpost gate into the facility's lab with a second player watching.

`tools/world/build_valley.gd` makes this world from the saved outpost and facility worlds, cuts the pass and adds the road. Edit those two worlds and run it again with `-- --force` to carry changes over. That replaces the valley, so hand edits made in `scenes/world/valley.tscn` or its ground are lost.

Buildings come from the same scene files in every world, so a change to a building shows up everywhere.

`scenes/world/valley.gd` stops drawing the insides of buildings that are more than 95 m from the camera.
