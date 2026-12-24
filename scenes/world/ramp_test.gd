extends Node3D

## Dedicated ramp course. Angles are rise/run. 45 degrees is the walk limit.

const CollisionShapes = preload("res://game/collision_shapes.gd")

const RAMPS := [
	{"name": "Ramp15", "angle": 15.0, "at": Vector3(-8, 0, 0)},
	{"name": "Ramp25", "angle": 25.0, "at": Vector3(-4, 0, 0)},
	{"name": "Ramp35", "angle": 35.0, "at": Vector3(0, 0, 0)},
	{"name": "Ramp45", "angle": 45.0, "at": Vector3(4, 0, 0)},
	{"name": "Ramp55", "angle": 55.0, "at": Vector3(8, 0, 0)},
]


func _ready() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	var ground_shape := CollisionShape3D.new()
	var ground_box := BoxShape3D.new()
	ground_box.size = Vector3(28, 1, 16)
	ground_shape.shape = ground_box
	ground_shape.position = Vector3(0, -0.5, 0)
	ground.add_child(ground_shape)
	add_child(ground)
	for ramp in RAMPS:
		_add_ramp(str(ramp.name), float(ramp.angle), ramp.at)


func _add_ramp(node_name: String, angle_deg: float, at: Vector3) -> void:
	var run := 4.0
	var rise := run * tan(deg_to_rad(angle_deg))
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	CollisionShapes.add_wedge(body, Vector3(2.4, rise, run), 0.0)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(2.4, 0.08, run)
	mesh.mesh = box
	mesh.rotation_degrees.x = -angle_deg
	mesh.position = Vector3(0.0, rise * 0.5, 0.0)
	body.add_child(mesh)
	add_child(body)
	var entry := StaticBody3D.new()
	entry.name = node_name + "Pad"
	entry.collision_layer = 1
	entry.position = at + Vector3(0, 0, -run * 0.5 - 0.8)
	var pad_shape := CollisionShape3D.new()
	var pad := BoxShape3D.new()
	pad.size = Vector3(2.4, 0.1, 1.4)
	pad_shape.shape = pad
	pad_shape.position = Vector3(0, 0.05, 0)
	entry.add_child(pad_shape)
	add_child(entry)
