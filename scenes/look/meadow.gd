extends Node3D

## What covers the ground close by: grass, pebbles, flowers. Squares of it follow whoever looks, and the shader sets
## every blade on the ground, so that walking costs the processor next to nothing and nothing pops up.

const Art = preload("res://game/art.gd")
const Look = preload("res://scenes/look/look.gd")
const SHADER := preload("res://scenes/look/shaders/meadow.gdshader")
const NATURE := "res://assets/scifi_runtime/nature/"
const TILE := 8.0

## Each: mesh, how many in a square metre, how far, and what the shader wants to know.
var _layers: Array[Dictionary] = []
var _land: ImageTexture
var _from := Vector2.ZERO
var _step := 1.0
var _image: Image
var _bare := {} # square -> whether nothing at all grows or lies there
var _next_look := 0.0
var _built := 0
static var _meshes := {}
static var _many := {}


## heights and masks as Image.FORMAT_RGBF: height, how much grows (0 to 1), whether loose stones may lie (0 or 1).
## from is the world position of the first point.
static func make(image: Image, from: Vector2, step: float, layers: Array) -> Node3D:
	var node: Node3D = load("res://scenes/look/meadow.gd").new()
	node.name = "Meadow"
	node.top_level = true
	node._image = image
	node._land = ImageTexture.create_from_image(image)
	node._from = from
	node._step = step
	for layer: Dictionary in layers:
		node._add(layer)
	return node


func _add(layer: Dictionary) -> void:
	var mesh: Mesh = _mesh(str(layer.mesh))
	if mesh == null:
		return
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("land_tex", _land)
	material.set_shader_parameter("land_from", _from)
	material.set_shader_parameter("land_step", _step)
	material.set_shader_parameter("patch_noise", Look.weather())
	material.set_shader_parameter("wind_noise", Look.weather())
	var reach: float = layer.get("reach", 40.0)
	material.set_shader_parameter("gone_at", reach)
	material.set_shader_parameter("gone_from", reach * 0.55)
	if mesh.has_meta("picture_two"):
		material.set_shader_parameter("picture_two", mesh.get_meta("picture_two"))
		material.set_shader_parameter("paired", 1.0)
	if mesh.has_meta("picture"):
		material.set_shader_parameter("picture", mesh.get_meta("picture"))
		material.set_shader_parameter("textured", 1.0)
	for key: String in layer.get("set", {}):
		material.set_shader_parameter(key, layer.set[key])
	var each := maxi(1, roundi(float(layer.density) * TILE * TILE))
	var key := "%s %d" % [layer.mesh, each]
	if not _many.has(key):
		_many[key] = _pattern(mesh, each)
	var around := ceili(reach / TILE)
	var hole := float(layer.get("hole", 0.0))
	var nodes: Array[MultiMeshInstance3D] = []
	var side := around * 2 + 1
	for i in side * side:
		var node := MultiMeshInstance3D.new()
		node.multimesh = _many[key]
		node.material_override = material
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if layer.get("shadow", false) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-TILE * 0.5 - 1.0, -16, -TILE * 0.5 - 1.0), Vector3(TILE + 2.0, 32, TILE + 2.0))
		node.visible = false
		add_child(node)
		nodes.append(node)
	_layers.append({"nodes": nodes, "material": material, "loose": float(layer.get("set", {}).get("stone", 0.0)) > 0.5, "around": around, "reach": reach, "hole": hole, "at": Vector2i(1 << 20, 0)})


static func _pattern(mesh: Mesh, each: int) -> MultiMesh:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = each
	var rng := RandomNumberGenerator.new()
	rng.seed = each * 31 + 7
	var side := ceili(sqrt(each))
	for i in each: # shaken squares: no bald spots and no rows
		var cell := Vector2(i % side, i / side)
		var way := (cell + Vector2(rng.randf(), rng.randf())) / side * TILE - Vector2.ONE * TILE * 0.5
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(way.x, 0, way.y)))
	return many


## Nothing grows where players have built. bare_ground.gd knows the places; without it the grass stands everywhere.
func _clear_built(eye: Vector3) -> void:
	var near: Array = []
	for pad: Node3D in get_tree().get_nodes_in_group("bare_ground"):
		var spot := pad.global_position
		if spot.distance_to(eye) < 95.0:
			near.append({"middle": Vector2(spot.x, spot.z), "half": Vector2.ONE * float(pad.get_meta("half")), "turn": pad.global_rotation.y})
	var file := "res://scenes/structures/bare_ground.gd"
	var fleet := get_node_or_null("/root/Fleet")
	if fleet != null and "structures" in fleet and fleet.structures != null and ResourceLoader.exists(file):
		near.append_array(load(file).areas(fleet.structures, eye, 80.0))
	near = near.slice(0, 64)
	if near.hash() == _built:
		return
	_built = near.hash()
	var places := PackedVector4Array()
	var turns := PackedVector2Array()
	for one: Dictionary in near:
		places.append(Vector4(one.middle.x, one.middle.y, one.half.x, one.half.y))
		turns.append(Vector2(cos(one.turn), sin(one.turn)))
	places.resize(64)
	turns.resize(64)
	for layer in _layers:
		layer.material.set_shader_parameter("built", places)
		layer.material.set_shader_parameter("built_turn", turns)
		layer.material.set_shader_parameter("built_count", mini(near.size(), 64))


## Whether a square has nothing to show, such as one that lies on a road or in the water: it need not be drawn.
func _empty(cell: Vector2i, there: Vector2, loose: bool) -> bool:
	var key := Vector3i(cell.x, cell.y, int(loose))
	if not _bare.has(key):
		var low := ((there - Vector2.ONE * TILE * 0.5 - _from) / _step).floor()
		var high := ((there + Vector2.ONE * TILE * 0.5 - _from) / _step).ceil()
		var bare := true
		for z in range(maxi(int(low.y), 0), mini(int(high.y), _image.get_height() - 1) + 1):
			for x in range(maxi(int(low.x), 0), mini(int(high.x), _image.get_width() - 1) + 1):
				var here := _image.get_pixel(x, z)
				if (here.b if loose else here.g) > 0.02:
					bare = false
					break
			if not bare:
				break
		_bare[key] = bare
	return _bare[key]


func _process(delta: float) -> void:
	var camera := Art.eye(self)
	if camera == null or not (get_parent() as Node3D).is_visible_in_tree():
		visible = false
		return
	visible = true
	var eye := camera.global_position
	_next_look -= delta
	if _next_look <= 0.0:
		_next_look = 0.3
		_clear_built(eye)
	var here := Vector2i((Vector2(eye.x, eye.z) / TILE).round())
	for layer in _layers:
		if layer.at == here:
			continue
		layer.at = here
		var around: int = layer.around
		var side := around * 2 + 1
		for i in side * side:
			# Every square has its fixed node, so only those that fall behind move.
			var slot := Vector2i(i % side, i / side)
			var cell := Vector2i(here.x + posmod(slot.x - here.x + around, side) - around, here.y + posmod(slot.y - here.y + around, side) - around)
			var node: MultiMeshInstance3D = layer.nodes[i]
			var away := (Vector2(cell - here)).length() * TILE
			var there := Vector2(cell) * TILE
			var spot := (there - _from) / _step
			var inside := spot.x >= 0.0 and spot.y >= 0.0 and spot.x < _image.get_width() - 1 and spot.y < _image.get_height() - 1
			node.visible = inside and away < float(layer.reach) + TILE and away > float(layer.hole) - TILE * 1.6 and not _empty(cell, there, bool(layer.loose))
			if node.visible:
				node.position = Vector3(there.x, _image.get_pixel(int(spot.x), int(spot.y)).r, there.y)


# --- what stands on the squares -------------------------------------------------------------------

static func _mesh(label: String) -> Mesh:
	if _meshes.has(label):
		return _meshes[label]
	var made: Mesh
	match label:
		"grass": made = blades(13, 0.46, 0.017, 0.26, 3)
		"grass_far": made = blades(8, 0.5, 0.045, 0.42, 2)
		"tuft": made = blades(16, 0.55, 0.014, 0.1, 3)
		"tuft_far": made = blades(8, 0.55, 0.035, 0.12, 2)
		"moss": made = blades(12, 0.1, 0.02, 0.2, 2)
		"pebble": made = pebbles()
		"pebble_small": made = pebbles(7, 3)
		_: made = _taken(label)
	_meshes[label] = made
	return made


static func blades(count: int, tall: float, wide: float, spread: float, joints: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = count * 101 + joints
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var twos := PackedVector2Array()
	var index := PackedInt32Array()
	for i in count:
		var way := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spread
		var turn := rng.randf() * TAU
		var side := Vector3(cos(turn), 0, sin(turn))
		var lean := Vector3(-sin(turn), 0, cos(turn)) * rng.randf_range(0.15, 0.75) * (1.0 if rng.randf() < 0.5 else -1.0) + Vector3(way.x, 0, way.y) * 1.2
		var high := tall * rng.randf_range(0.55, 1.1)
		var first := points.size()
		for j in joints + 1:
			var t := float(j) / joints
			var at := Vector3(way.x, 0, way.y) + lean * high * t * t * 0.8 + Vector3(0, high * (t - 0.18 * t * t) - 0.05, 0)
			var bend := (lean * 1.6 * t + Vector3(0, 1.0, 0)).normalized()
			var face := side.cross(bend).normalized()
			if face.y < 0.0:
				face = -face
			if j == joints:
				points.append(at)
				normals.append(face)
				twos.append(Vector2(0.5, t))
			else:
				var half := side * wide * (0.6 + 1.3 * t - 1.75 * t * t)
				for s: float in [-1.0, 1.0]:
					points.append(at + half * s)
					normals.append((face + side * s * 0.45).normalized())
					twos.append(Vector2(s, t))
		for j in joints:
			var a := first + j * 2
			if j == joints - 1:
				index.append_array([a, a + 1, a + 2])
			else:
				index.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	return _build(points, normals, PackedVector2Array(), twos, index)


static func _build(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array, twos: PackedVector2Array, index: PackedInt32Array, colors := PackedColorArray()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = twos
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Three stones of different sizes, half sunk into the ground.
static func pebbles(round := 11, rings := 6) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var noise := FastNoiseLite.new()
	noise.frequency = 0.9
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var twos := PackedVector2Array()
	var index := PackedInt32Array()
	for stone: Array in [[Vector3.ZERO, 0.075], [Vector3(0.24, 0, 0.12), 0.04], [Vector3(-0.17, 0, 0.21), 0.027]]:
		var ball := SphereMesh.new()
		ball.radial_segments = round
		ball.rings = rings
		ball.radius = 1.0
		ball.height = 2.0
		var part := ball.get_mesh_arrays()
		var first := points.size()
		var squash := Vector3(rng.randf_range(0.9, 1.4), rng.randf_range(0.5, 0.75), rng.randf_range(0.7, 1.0))
		var cuts: Array[Vector3] = []
		for i in 7:
			cuts.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized())
		for p: Vector3 in part[Mesh.ARRAY_VERTEX]:
			var q := p
			for cut in cuts:
				q *= minf(1.0, 0.72 / maxf(q.dot(cut), 0.01))
			var bump := 1.0 + noise.get_noise_3dv(p * 0.9 + stone[0] * 40.0) * 0.14
			points.append(stone[0] + q * bump * squash * float(stone[1]) + Vector3(0, float(stone[1]) * 0.15, 0))
			normals.append(Vector3.ZERO)
			twos.append(Vector2(0, clampf(p.y * 0.5 + 0.75, 0.3, 1.0)))
		for i: int in part[Mesh.ARRAY_INDEX]:
			index.append(first + i)
		# Worn edges: every point faces the way the stone really turns there.
		var turned: PackedInt32Array = part[Mesh.ARRAY_INDEX]
		for i in range(0, turned.size(), 3):
			var a := first + turned[i]
			var b := first + turned[i + 1]
			var c := first + turned[i + 2]
			var face := (points[c] - points[a]).cross(points[b] - points[a])
			for k in [a, b, c]:
				normals[k] += face
		for k in range(first, points.size()):
			var out := points[k] - (stone[0] as Vector3)
			normals[k] = normals[k].normalized() if normals[k].length_squared() > 1e-14 else out.normalized()
	return _build(points, normals, PackedVector2Array(), twos, index)


## A small model of the nature pack, all in one piece.
static func _taken(label: String) -> Mesh:
	var file := NATURE + label + ".gltf"
	if not ResourceLoader.exists(file):
		return null
	var scene: Node = (load(file) as PackedScene).instantiate()
	var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (found[0] as MeshInstance3D).mesh
	scene.free()
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var twos := PackedVector2Array()
	var index := PackedInt32Array()
	var box := mesh.get_aabb()
	var colors := PackedColorArray()
	var pictures: Array[Texture2D] = []
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var first := points.size()
		points.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		uvs.append_array(arrays[Mesh.ARRAY_TEX_UV])
		for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			twos.append(Vector2(0, clampf((p.y - maxf(box.position.y, 0.0)) / maxf(box.end.y, 0.01), 0.0, 1.0)))
		for k: int in arrays[Mesh.ARRAY_INDEX]:
			index.append(first + k)
		var material := mesh.surface_get_material(i) as BaseMaterial3D
		if material != null and material.albedo_texture != null and not pictures.has(material.albedo_texture):
			pictures.append(material.albedo_texture)
		var second := material != null and pictures.find(material.albedo_texture) == 1
		for k in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			colors.append(Color(1, 0, 0) if second else Color(0, 0, 0)) # petals have a picture of their own
	var many := pictures.size() > 1
	var made := _build(points, normals, uvs, twos, index, colors if many else PackedColorArray())
	if not pictures.is_empty():
		made.set_meta("picture", pictures[0])
	if many:
		made.set_meta("picture_two", pictures[1])
	return made
