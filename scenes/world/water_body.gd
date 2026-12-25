extends Node3D

## A flat square of water. Its surface is at this node's height.

@export var size := Vector2(200, 200)


func _ready() -> void:
	add_to_group("water_body")


func surface_height(at: Vector3) -> float:
	var here := global_position
	if absf(at.x - here.x) > size.x * 0.5 or absf(at.z - here.z) > size.y * 0.5:
		return NAN
	# Far above or below belongs to another world.
	if absf(at.y - here.y) > 400.0:
		return NAN
	return here.y
