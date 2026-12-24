extends "res://tests/run_terrain_hill_walk.gd"

## The same server and two-client check for the research facility: walks in through the entrance,
## through every room and out at the back.
## Run: godot --headless --path . --script res://tests/run_facility_walk.gd


func _initialize() -> void:
	port = "7844"
	world_name = "facility"
	scene_path = "res://scenes/world/facility.tscn"
	standing = ["Trees", "Facility", "ResearchLocker", "ServiceWorkbench"]
	checked = Rect2i(-54, -184, 110, 112)
	end_height = -0.05
	super()
