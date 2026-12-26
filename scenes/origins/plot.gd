extends "res://scenes/places/place.gd"

## The yard of a class in a world that was not made with place.gd: Tidewater and Industria Valley. The parent is a
## PlotSite, which knows the ground there.


func _ready() -> void:
	site = get_parent() as Node3D
	headless = DisplayServer.get_name() == "headless" and not OS.has_environment("ALL_ART") and not has_meta("draw")
	_solids = StaticBody3D.new()
	_solids.name = "Solids"
	_solids.collision_layer = 1
	_solids.collision_mask = 0
	add_child(_solids)
	load("res://scenes/origins/ground.gd").dress(self)
	set_process(not headless)
