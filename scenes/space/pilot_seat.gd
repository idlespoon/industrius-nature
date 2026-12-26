extends Node3D

## The pilot's seat: a dark shell with padded cushions, bolsters at the sides, belts and armrests, on a pedestal that
## slides on two rails. Its middle is on the floor, forward is -Z. Art only.

const LEAN := 0.2 ## How far the back leans, in radians.

static var _stuff := {}


func _ready() -> void:
	var shell := _paint("shell")
	var pad := _paint("pad")
	var seam := _paint("seam")
	var metal := _paint("metal")
	var strap := _paint("strap")
	# Rails and pedestal.
	for side in [-1.0, 1.0]:
		_block(Vector3(0.05, 0.035, 1.0), Vector3(side * 0.2, 0.018, 0.05), metal)
	_pillow(Vector3(0.52, 0.07, 0.46), Vector3(0, 0.07, 0.04), 7.0, shell)
	var post := MeshInstance3D.new()
	post.mesh = CylinderMesh.new()
	post.mesh.top_radius = 0.075
	post.mesh.bottom_radius = 0.1
	post.mesh.height = 0.27
	post.position = Vector3(0, 0.22, 0.04)
	post.material_override = metal
	add_child(post)
	# The pan and what one sits on: two halves with a seam, and raised sides.
	_pillow(Vector3(0.58, 0.13, 0.58), Vector3(0, 0.4, 0.0), 6.0, shell)
	for i in 2:
		_pillow(Vector3(0.36, 0.11, 0.25), Vector3(0, 0.485 + 0.012 * (1 - i), -0.135 + 0.255 * i), 3.6, pad, Vector3(0.05, 0, 0))
	for side in [-1.0, 1.0]:
		_pillow(Vector3(0.1, 0.13, 0.5), Vector3(side * 0.225, 0.505, -0.005), 3.4, pad, Vector3(0, 0, side * -0.25))
		_block(Vector3(0.006, 0.012, 0.44), Vector3(side * 0.176, 0.54, 0.0), seam)
	# The back.
	var back := Node3D.new()
	back.position = Vector3(0, 0.46, 0.25)
	back.rotation.x = LEAN
	add_child(back)
	_pillow(Vector3(0.56, 0.84, 0.1), Vector3(0, 0.41, 0.065), 6.0, shell, Vector3.ZERO, back)
	_pillow(Vector3(0.3, 0.5, 0.05), Vector3(0, 0.42, 0.125), 6.0, metal, Vector3.ZERO, back)
	for i in 4:
		_pillow(Vector3(0.33, 0.165, 0.1), Vector3(0, 0.12 + i * 0.17, 0.0 - (0.012 if i == 0 else 0.0)), 3.4, pad, Vector3.ZERO, back)
	for side in [-1.0, 1.0]:
		_pillow(Vector3(0.11, 0.66, 0.15), Vector3(side * 0.22, 0.38, -0.02), 3.4, pad, Vector3(0, side * 0.35, 0), back)
		_pillow(Vector3(0.17, 0.15, 0.1), Vector3(side * 0.18, 0.77, -0.005), 3.2, pad, Vector3(0, side * 0.25, 0), back)
		# Belts over the shoulders, from the slots at the top to the buckle.
		_block(Vector3(0.045, 0.44, 0.006), Vector3(side * 0.08, 0.56, -0.058), strap, Vector3(0, 0, side * -0.13), back)
		_block(Vector3(0.06, 0.03, 0.02), Vector3(side * 0.108, 0.77, -0.055), metal, Vector3.ZERO, back)
	_pillow(Vector3(0.09, 0.08, 0.025), Vector3(0, 0.33, -0.06), 3.0, metal, Vector3.ZERO, back)
	# Head rest between two posts.
	for side in [-1.0, 1.0]:
		_block(Vector3(0.018, 0.14, 0.018), Vector3(side * 0.07, 0.87, 0.05), metal, Vector3.ZERO, back)
	_pillow(Vector3(0.32, 0.2, 0.1), Vector3(0, 0.98, 0.045), 5.0, shell, Vector3.ZERO, back)
	_pillow(Vector3(0.27, 0.16, 0.09), Vector3(0, 0.98, 0.0), 3.2, pad, Vector3.ZERO, back)
	# Arm rests with a lit edge.
	for side in [-1.0, 1.0]:
		_block(Vector3(0.035, 0.2, 0.07), Vector3(side * 0.31, 0.57, 0.12), metal, Vector3(-0.25, 0, 0))
		_pillow(Vector3(0.085, 0.05, 0.38), Vector3(side * 0.315, 0.68, 0.0), 4.0, shell)
		_pillow(Vector3(0.07, 0.03, 0.27), Vector3(side * 0.315, 0.7, 0.03), 3.2, pad)
		_block(Vector3(0.004, 0.008, 0.26), Vector3(side * 0.358, 0.68, 0.0), _paint("light"))


## A rounded body: 2 is an egg, 8 is nearly a box.
func _pillow(size: Vector3, at: Vector3, square: float, paint: Material, turn := Vector3.ZERO, parent: Node3D = self) -> void:
	var key := "%s %s" % [size, square]
	if not _stuff.has(key):
		_stuff[key] = _round(size, square)
	var part := MeshInstance3D.new()
	part.mesh = _stuff[key]
	part.material_override = paint
	part.position = at
	part.rotation = turn
	parent.add_child(part)


static func _round(size: Vector3, square: float) -> ArrayMesh:
	var around := 40
	var up := 20
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var spots := PackedVector2Array()
	var order := PackedInt32Array()
	for j in up + 1:
		var high := lerpf(-PI * 0.5, PI * 0.5, float(j) / up)
		for i in around + 1:
			var side := TAU * i / around
			var way := Vector3(cos(high) * cos(side), sin(high), cos(high) * sin(side))
			var far := pow(pow(absf(way.x), square) + pow(absf(way.y), square) + pow(absf(way.z), square), -1.0 / square)
			var at := way * far
			points.append(at * size * 0.5)
			var out := Vector3(signf(at.x) * pow(absf(at.x), square - 1.0), signf(at.y) * pow(absf(at.y), square - 1.0), signf(at.z) * pow(absf(at.z), square - 1.0)) / size
			normals.append(out.normalized())
			spots.append(Vector2(float(i) / around, float(j) / up))
	for j in up:
		for i in around:
			var a := j * (around + 1) + i
			order.append_array([a, a + 1, a + around + 1, a + 1, a + around + 2, a + around + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = spots
	arrays[Mesh.ARRAY_INDEX] = order
	var out_mesh := ArrayMesh.new()
	out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out_mesh


func _block(size: Vector3, at: Vector3, paint: Material, turn := Vector3.ZERO, parent: Node3D = self) -> void:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.mesh.size = size
	part.material_override = paint
	part.position = at
	part.rotation = turn
	parent.add_child(part)


static func _paint(kind: String) -> StandardMaterial3D:
	if _stuff.has(kind):
		return _stuff[kind]
	var out := StandardMaterial3D.new()
	match kind:
		"shell":
			out.albedo_color = Color(0.075, 0.082, 0.095)
			out.metallic = 0.25
			out.roughness = 0.42
		"pad":
			out.albedo_color = Color(0.17, 0.175, 0.185)
			out.roughness = 0.86
			_grain(out, 0.22, 26.0, 0.55)
		"seam":
			out.albedo_color = Color(0.75, 0.33, 0.08)
			out.roughness = 0.8
		"strap":
			out.albedo_color = Color(0.78, 0.32, 0.06)
			out.roughness = 0.9
			_grain(out, 0.3, 60.0, 0.4)
		"metal":
			out.albedo_color = Color(0.5, 0.52, 0.55)
			out.metallic = 0.9
			out.roughness = 0.35
		"light":
			out.albedo_color = Color.BLACK
			out.emission_enabled = true
			out.emission = Color(0.25, 0.75, 1.0)
			out.emission_energy_multiplier = 1.6
	_stuff[kind] = out
	return out


## Leather and woven belts are never smooth.
static func _grain(out: StandardMaterial3D, often: float, small: float, deep: float) -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = often
	var texture := NoiseTexture2D.new()
	texture.seamless = true
	texture.width = 256
	texture.height = 256
	texture.as_normal_map = true
	texture.bump_strength = 2.0
	texture.noise = noise
	out.normal_enabled = true
	out.normal_scale = deep
	out.normal_texture = texture
	out.uv1_triplanar = true
	out.uv1_scale = Vector3.ONE * small * 0.25
