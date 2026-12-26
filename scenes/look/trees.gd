extends RefCounted

## Trees and bushes of the nature pack with our own leaves, bark and wind. Without the pack mesh() gives null and
## whoever asks keeps what stood there before.

const Look = preload("res://scenes/look/look.gd")
const NATURE := "res://assets/scifi_runtime/nature/"
const LEAVES := "res://scenes/look/tex/%s.png"

## Which leaves a family wears.
const WEARS := {"Pine": "needles", "GiantPine": "round", "CommonTree": "broad", "Birch": "round", "TwistedTree": "round", "TallThick": "broad", "CherryBlossom": "round", "Bush": "broad"}

static var _meshes := {}
static var _barks := {}


static func here() -> bool:
	return ResourceLoader.exists(NATURE + "CommonTree_1.gltf")


static func family(label: String) -> String:
	return label.get_slice("_", 0)


## The tree as one mesh. colors: leaf, leaf_two, bark (a tint), and what else the leaf shader should know.
static func mesh(label: String, colors := {}) -> ArrayMesh:
	var key := "%s %s" % [label, colors]
	if _meshes.has(key):
		return _meshes[key]
	if label.begins_with("Palm"):
		_meshes[key] = load("res://scenes/look/palms.gd").mesh(int(label), colors, Look.weather())
		return _meshes[key]
	if not ResourceLoader.exists(NATURE + label + ".gltf"):
		return null
	var scene: Node = (load(NATURE + label + ".gltf") as PackedScene).instantiate()
	var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
	var made := (found[0] as MeshInstance3D).mesh.duplicate() as ArrayMesh
	scene.free()
	for i in made.get_surface_count():
		var base := made.surface_get_material(i) as BaseMaterial3D
		if base == null:
			continue
		if base.resource_name.begins_with("Bark"):
			made.surface_set_material(i, _bark(base, colors, family(label)))
		else:
			made.surface_set_material(i, _leaf(base, made.surface_get_arrays(i)[Mesh.ARRAY_VERTEX], family(label), colors))
	_meshes[key] = made
	return made


static func _bark(base: BaseMaterial3D, colors: Dictionary, kind: String) -> ShaderMaterial:
	var tint: Color = colors.get("bark", Color(0.72, 0.68, 0.64))
	var key := "%s %s %s" % [base.resource_name, tint.to_html(), kind]
	if not _barks.has(key):
		var material := ShaderMaterial.new()
		material.shader = load("res://scenes/look/shaders/bark.gdshader")
		material.set_shader_parameter("bark_tex", base.albedo_texture)
		material.set_shader_parameter("bark_normal", base.normal_texture)
		material.set_shader_parameter("tint", tint)
		material.set_shader_parameter("moss", (colors.get("leaf", Color(0.2, 0.26, 0.08)) as Color).darkened(0.25))
		material.set_shader_parameter("wind_noise", Look.weather())
		if kind == "Pine":
			material.set_shader_parameter("give", 0.0018) # as much as its crown
		_barks[key] = material
	return _barks[key]


static func _leaf(base: BaseMaterial3D, points: PackedVector3Array, kind: String, colors: Dictionary) -> ShaderMaterial:
	var low := INF
	var high := -INF
	var wide := 0.0
	for p in points:
		low = minf(low, p.y)
		high = maxf(high, p.y)
		wide = maxf(wide, Vector2(p.x, p.z).length())
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/look/shaders/leaves.gdshader")
	if WEARS.has(kind):
		material.set_shader_parameter("leaf_tex", load(LEAVES % WEARS[kind]))
	else:
		material.set_shader_parameter("leaf_tex", base.albedo_texture)
		material.set_shader_parameter("painted", 1.0)
	material.set_shader_parameter("wind_noise", Look.weather())
	material.set_shader_parameter("crown_low", low)
	material.set_shader_parameter("crown_high", high)
	material.set_shader_parameter("crown_wide", wide * 0.85)
	if kind == "Pine":
		material.set_shader_parameter("give", 0.0018)
		material.set_shader_parameter("flutter", 0.012)
		material.set_shader_parameter("through", 0.25)
	if kind == "Bush":
		material.set_shader_parameter("give", 0.02)
	material.set_shader_parameter("color", colors.get("leaf", Color(0.2, 0.33, 0.08)))
	material.set_shader_parameter("color_two", colors.get("leaf_two", Color(0.32, 0.42, 0.1)))
	for name: String in colors.get("set", {}):
		material.set_shader_parameter(name, colors.set[name])
	return material


## Draws many of them. where holds [label, colors, Transform3D]. Each square of land is one batch, so what lies
## behind the eye costs nothing.
static func plant(parent: Node3D, where: Array, square := 24.0) -> Node3D:
	var grove := Node3D.new()
	grove.name = "Grove"
	parent.add_child(grove)
	var batches := {}
	for one: Array in where:
		var at: Transform3D = one[2]
		var key := "%s %s %d %d" % [one[0], one[1], roundi(at.origin.x / square), roundi(at.origin.z / square)]
		if not batches.has(key):
			batches[key] = [mesh(one[0], one[1]), [], one[0], one[1]]
		batches[key][1].append(at)
	for key: String in batches:
		if batches[key][0] == null:
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = batches[key][0]
		many.instance_count = batches[key][1].size()
		for i in many.instance_count:
			many.set_instance_transform(i, batches[key][1][i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.extra_cull_margin = 1.0
		grove.add_child(node)
		_thin(node, batches[key][2], batches[key][3])
	return grove


## From forty metres on a batch is drawn with a quarter of its leaves, each of them larger.
static func _thin(node: MultiMeshInstance3D, label: String, colors: Dictionary) -> void:
	var mid := far(label, colors, 260) if not label.begins_with("Palm") else null
	if mid == null or mid == node.multimesh.mesh:
		return
	var many := node.multimesh.duplicate() as MultiMesh
	many.mesh = mid
	var other := MultiMeshInstance3D.new()
	other.multimesh = many
	other.extra_cull_margin = 1.0
	other.visibility_range_begin = 42.0
	node.visibility_range_end = 42.0
	node.get_parent().add_child(other)


## The same tree for the far hills: some ninety larger leaves and a plain trunk in place of thousands of points.
static func far(label: String, colors := {}, cards := 90) -> ArrayMesh:
	var key := "far %d %s %s" % [cards, label, colors]
	if _meshes.has(key):
		return _meshes[key]
	var full := mesh(label, colors)
	if full == null:
		return null
	var made := ArrayMesh.new()
	for i in full.get_surface_count():
		var material := full.surface_get_material(i) as ShaderMaterial
		if material == null or not material.shader.resource_path.ends_with("leaves.gdshader"):
			if full.get_surface_count() == 1: # a bare tree is all trunk
				_meshes[key] = full
				return full
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _trunk(full.get_aabb()) if cards < 200 else full.surface_get_arrays(i))
		else:
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _fewer(full.surface_get_arrays(i), cards))
		made.surface_set_material(made.get_surface_count() - 1, material)
	_meshes[key] = made
	return made


static func _fewer(arrays: Array, most: int) -> Array:
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var cards := []
	var i := 0
	while i + 5 < index.size(): # a leaf is two triangles that lie one after the other
		var corners := {}
		for k in 6:
			corners[index[i + k]] = true
		if corners.size() == 4:
			cards.append(i)
			i += 6
		else:
			i += 3
	var every := maxi(1, cards.size() / most)
	var grow := clampf(sqrt(float(every)) * 0.88, 1.0, 2.6)
	var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var points := PackedVector3Array()
	var turned := PackedVector3Array()
	var spots := PackedVector2Array()
	for c in range(0, cards.size(), every):
		var middle := Vector3.ZERO
		for k in 6:
			middle += from[index[cards[c] + k]] / 6.0
		for k in 6:
			var at := index[cards[c] + k]
			points.append(middle + (from[at] - middle) * grow)
			turned.append(normals[at])
			spots.append(uvs[at])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = turned
	out[Mesh.ARRAY_TEX_UV] = spots
	return out


static func _trunk(box: AABB) -> Array:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var wide := box.end.y * 0.022
	for i in 5:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 5.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 5.0)
		var top := Vector3(0, box.end.y * 0.75, 0)
		for p: Vector3 in [a * wide, top, b * wide]:
			points.append(p)
			normals.append((a + b).normalized())
			uvs.append(Vector2(p.x + p.z, p.y))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = points
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_TEX_UV] = uvs
	return out
