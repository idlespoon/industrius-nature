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
	set_meta("half", 8.3 if drop > 0.9 else 11.9)
	add_to_group("bare_ground") # no grass grows through it, see meadow.gd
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
		_box(body, ramp * Transform3D(Basis.IDENTITY, Vector3(0, -0.25, 0)), Vector3(5, 0.5, length), Color(0.34, 0.35, 0.39))
		if DisplayServer.get_name() != "headless":
			_light_ramp(ramp, length)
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
	_dress()


## Glowing edges and a light over the slope, so that the way up is seen at night.
func _light_ramp(ramp: Transform3D, length: float) -> void:
	var glow := Art.tint(Color(1.0, 0.72, 0.4), 2.2)
	for x in [-1.0, 1.0]:
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.mesh.size = Vector3(0.1, 0.04, length - 0.5)
		mesh.material_override = glow
		mesh.transform = ramp * Transform3D(Basis.IDENTITY, Vector3(x * 2.38, 0.015, 0))
		mesh.visibility_range_end = 220.0
		add_child(mesh)
	var lamp := OmniLight3D.new()
	lamp.position = ramp.origin + Vector3(0, 2.4, 0)
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.light_energy = 1.1
	lamp.omni_range = 6.5
	lamp.light_specular = 0.2
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 40.0
	add_child(lamp)


## Ribs along the sides, a paved apron where the deck meets the ground, and low lamps at its corners.
func _dress() -> void:
	var steel := _metal(Color(0.34, 0.36, 0.4), 0.45)
	var edge := WIDTH * 0.5
	for i in 9:
		var along := (i - 4) * 1.9
		for side in [-1.0, 1.0]:
			_strip(Vector3(side * (edge + 0.05), -drop * 0.5, along), Vector3(0.14, drop + 0.3, 0.22), steel)
			if absf(along) > 2.8:
				_strip(Vector3(along, -drop * 0.5, side * (edge + 0.05)), Vector3(0.22, drop + 0.3, 0.14), steel)
	for side in [-1.0, 1.0]: # a lip under the deck, so that its edge catches the light
		_strip(Vector3(side * (edge + 0.04), -0.07, 0), Vector3(0.16, 0.14, WIDTH + 0.24), steel)
		_strip(Vector3(side * (edge * 0.5 + 1.33), -0.07, edge + 0.04), Vector3(edge - 2.6, 0.14, 0.16), steel)
		_strip(Vector3(side * (edge * 0.5 + 1.33), -0.07, -edge - 0.04), Vector3(edge - 2.6, 0.14, 0.16), steel)
	if drop > 0.9: # on a frame, not on the ground
		return
	var stone := _metal(Color(0.3, 0.3, 0.31), 0.95)
	stone.metallic = 0.0
	var glow := Art.tint(Color(1.0, 0.72, 0.4), 3.0)
	for x in 5: # slabs with a gap between them, each a little higher or lower than the next
		for z in 5:
			if x in [0, 4] or z in [0, 4]:
				var high := 0.05 + 0.02 * ((x * 7 + z * 3) % 3)
				_strip(Vector3((x - 2) * 4.7, high - drop - 0.2, (z - 2) * 4.7), Vector3(4.62, 0.4, 4.62), stone)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			var foot := Vector3(x * 11.0, -drop, z * 11.0)
			_strip(foot + Vector3(0, 0.45, 0), Vector3(0.24, 1.1, 0.24), steel)
			_strip(foot + Vector3(0, 0.86, 0), Vector3(0.27, 0.14, 0.27), glow)
			var lamp := OmniLight3D.new()
			lamp.position = foot + Vector3(0, 1.3, 0)
			lamp.light_color = Color(1.0, 0.76, 0.48)
			lamp.light_energy = 1.4
			lamp.omni_range = 10.0
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 60.0
			add_child(lamp)


func _metal(color: Color, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.5
	material.roughness = rough
	return material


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
	mesh.visibility_range_end = 220.0 if size.x + size.y + size.z < 9.0 else 420.0
	add_child(mesh)
