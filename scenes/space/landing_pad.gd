extends Node3D

## A raised landing pad with ramps front and back. Its origin is the middle of the deck surface.

const Art = preload("res://game/art.gd")
const WIDTH := 16.0
const RAMP := 5.0

var drop := 1.2


static func make(label: String, at: Vector3, height := 1.2) -> Node3D:
	var pad: Node3D = load("res://scenes/space/landing_pad.gd").new()
	pad.name = label
	pad.position = at
	pad.drop = height
	return pad


func _ready() -> void:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_box(body, Transform3D(Basis.IDENTITY, Vector3(0, -2, 0)), Vector3(WIDTH, 4, WIDTH), Color(0.16, 0.17, 0.2))
	var tilt := atan2(drop, RAMP)
	var length := sqrt(drop * drop + RAMP * RAMP) + 0.6
	for side in [1.0, -1.0]:
		var ramp := Transform3D(Basis(Vector3.RIGHT, side * tilt), Vector3(0, -drop * 0.5, side * (WIDTH * 0.5 + RAMP * 0.5)))
		_box(body, ramp * Transform3D(Basis.IDENTITY, Vector3(0, -0.25, 0)), Vector3(5, 0.5, length), Color(0.2, 0.21, 0.24))
	if DisplayServer.get_name() == "headless":
		return
	for x in 4:
		for z in 4:
			Art.place(self, Art.KIT + ("Platform_X" if (x in [1, 2]) and (z in [1, 2]) else "Platform_Squares") + ".gltf", Art.at(Vector3((x - 1.5) * 4.0, 0.01, (z - 1.5) * 4.0)))
	var glow := Art.tint(Color(1.0, 0.55, 0.15), 2.5)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			_strip(Vector3(x * 7.7, 0.04, z * 5.5), Vector3(0.18, 0.05, 4.2), glow)
			_strip(Vector3(x * 5.5, 0.04, z * 7.7), Vector3(4.2, 0.05, 0.18), glow)
			var light := OmniLight3D.new()
			light.position = Vector3(x * 7.4, 0.7, z * 7.4)
			light.light_color = Color(1.0, 0.6, 0.25)
			light.light_energy = 0.8
			light.omni_range = 6.0
			light.distance_fade_enabled = true
			light.distance_fade_begin = 50.0
			add_child(light)


func _box(body: StaticBody3D, at: Transform3D, size: Vector3, color: Color) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.transform = at
	body.add_child(shape)
	if DisplayServer.get_name() == "headless":
		return
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.transform = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.6
	material.roughness = 0.55
	mesh.material_override = material
	body.add_child(mesh)


func _strip(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)
