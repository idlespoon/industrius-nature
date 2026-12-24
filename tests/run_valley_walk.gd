extends "res://tests/run_terrain_hill_walk.gd"

## The same server and two-client check for the joined world: walks by road from the outpost, past the
## hill and through the pass into the research facility.
## Run: godot --headless --path . --script res://tests/run_valley_walk.gd


func _initialize() -> void:
	port = "7845"
	world_name = "valley"
	scene_path = "res://scenes/world/valley.tscn"
	standing = ["Trees", "NorthTrees", "Rocks", "Summit", "Outpost", "Production", "SupplyCrate", "ShippingContainer", "BankVault", "Settlement", "TownNpcs", "Resources", "Enemies", "Facility", "ResearchLocker", "ServiceWorkbench", "Signs"]
	checked = Rect2i(-54, -184, 110, 298)
	end_height = -0.05
	patience = 120
	super()
