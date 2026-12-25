extends "res://scenes/development/terrain_hill.gd"

## Tidewater on its own, for playing and testing without the rest of the galaxy.

@export var play_bounds := AABB(Vector3(-400, -40, -400), Vector3(800, 300, 800))


func _terrain_ready() -> bool:
	return has_node("Zone/Ground")


func _prepare_world() -> void:
	Persist.load_world_into_scene(self)
