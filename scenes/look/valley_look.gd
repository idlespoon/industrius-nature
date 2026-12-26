extends Node3D

## The home valley as a living place: a real forest where the old trees stand, a meadow underfoot, and mountains
## behind the hills. What stops a player does not change.

const Look = preload("res://scenes/look/look.gd")
const Trees = preload("res://scenes/look/trees.gd")
const Meadow = preload("res://scenes/look/meadow.gd")
const Ground = preload("res://scenes/look/ground.gd")
const Vista = preload("res://scenes/look/vista.gd")

const FIR := {"leaf": Color(0.07, 0.16, 0.085), "leaf_two": Color(0.13, 0.24, 0.10), "bark": Color(0.75, 0.66, 0.6)}
const LEAF := {"leaf": Color(0.13, 0.25, 0.045), "leaf_two": Color(0.27, 0.36, 0.075), "bark": Color(0.9, 0.85, 0.8)}
const AMBER := {"leaf": Color(0.42, 0.17, 0.035), "leaf_two": Color(0.62, 0.31, 0.05), "bark": Color(0.8, 0.7, 0.66)}

var world: Node3D
var _terrain: Node
var _from := Vector2(-64, -192)
var _size := Vector2i(128, 320)
var _count := 0


static func dress(of: Node3D) -> void:
	var node: Node3D = load("res://scenes/look/valley_look.gd").new()
	node.name = "ValleyLook"
	node.world = of
	of.add_child(node)
	if "_valley" in of:
		of._valley.append(node)


func _ready() -> void:
	_terrain = world.get_node_or_null("Terrain3D")
	if _terrain == null:
		return
	_bounds()
	_soil()
	_far_land()
	# The first physics frames build the shapes that show where houses and pads stand.
	for i in 4:
		await get_tree().physics_frame
	_tint()
	if Trees.here():
		_forest()
	_meadow()


## The valley's own ground: finer and calmer pictures, the colours of the land around it, and rock that is not
## stretched where it stands upright.
func _soil() -> void:
	var material: Resource = _terrain.material
	for name in ["projection_enabled", "dual_scaling_enabled", "macro_variation_enabled"]:
		if name in material:
			material.set(name, true)
	for row: Array in [["dual_scale_texture", 1], ["dual_scale_near", 25.0], ["dual_scale_far", 90.0], ["dual_scale_reduction", 0.3],
		["macro_variation1", Color(0.80, 0.86, 0.78)], ["macro_variation2", Color(1.0, 0.95, 0.86)]]:
		material.set_shader_param(row[0], row[1])


## The terrain drops its list of pictures once they are on the graphics card, so their size and colour are set there.
func _tint() -> void:
	var looks := [[0.40, Color(1.1, 0.92, 0.72)], [0.22, Color(1.05, 1.08, 1.12)], [0.38, Color(1.0, 1.0, 1.0)], [0.55, Color(1.0, 1.0, 1.0)]]
	var wide := PackedFloat32Array()
	var tint := PackedColorArray()
	wide.resize(32)
	tint.resize(32)
	wide.fill(1.0)
	tint.fill(Color.WHITE)
	for i in looks.size():
		wide[i] = looks[i][0]
		tint[i] = looks[i][1]
	var paint: RID = _terrain.material.get_material_rid()
	RenderingServer.material_set_param(paint, "_texture_uv_scale_array", wide)
	RenderingServer.material_set_param(paint, "_texture_color_array", tint)


func _bounds() -> void:
	var size: int = _terrain.region_size
	var low := Vector2i(1 << 20, 1 << 20)
	var high := -low
	for at: Vector2i in _terrain.data.get_region_locations():
		low = low.min(at)
		high = high.max(at + Vector2i.ONE)
	_from = Vector2(low * size)
	_size = (high - low) * size


func _high(x: float, z: float) -> float:
	var h: float = _terrain.data.get_height(Vector3(clampf(x, _from.x + 0.01, _from.x + _size.x - 1.01), 0, clampf(z, _from.y + 0.01, _from.y + _size.y - 1.01)))
	return 0.0 if is_nan(h) else h


## Every tree keeps its place, its trunk and about its height.
func _forest() -> void:
	var where := []
	for host: String in ["Trees", "NorthTrees"]:
		var parent := world.get_node_or_null(host)
		if parent == null:
			continue
		for tree: Node3D in parent.get_children():
			var model := tree.get_node_or_null("Model") as Node3D
			if model == null:
				continue
			var tall := 5.5
			for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
				tall = maxf(1.0, mesh.mesh.get_aabb().size.y * model.scale.y)
			model.visible = false
			if not tree.visible:
				continue
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(tree.position)
			where.append(_tree(rng, tree.global_position, tall * 1.45, 0.55))
	_count = where.size()
	Trees.plant(self, where)


func _tree(rng: RandomNumberGenerator, at: Vector3, tall: float, firs: float) -> Array:
	var label := ""
	var colors := {}
	# Kinds keep together, as they do where seeds fall.
	var stand := sin(at.x * 0.031 + 1.7) * cos(at.z * 0.027) * 0.5 + 0.5
	if rng.randf() < clampf(firs + (stand - 0.5) * 0.9, 0.0, 1.0):
		label = "Pine_%d" % rng.randi_range(1, 5)
		colors = FIR
	elif rng.randf() < 0.14:
		label = "CommonTree_%d" % rng.randi_range(1, 5)
		colors = AMBER
	else:
		label = "CommonTree_%d" % rng.randi_range(1, 5)
		colors = LEAF
	var mesh: Mesh = Trees.mesh(label, colors)
	var size := tall / maxf(1.0, mesh.get_aabb().size.y) * rng.randf_range(0.9, 1.15)
	return [label, colors, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.95, 1.1), size)), at - Vector3(0, 0.12, 0))]


func _far_land() -> void:
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/space/shaders/ground.gdshader")
	for bumps in [false, true]:
		material.set_shader_parameter("detail_normal" if bumps else "noise_tex", load("res://scenes/space/planet_site.gd")._grain(bumps))
	Ground.paint(material, "verdant", {})
	material.set_shader_parameter("flat_color", Color(0.24, 0.29, 0.1))
	material.set_shader_parameter("patch_color", Color(0.17, 0.25, 0.1))
	material.set_shader_parameter("steep_color", Color(0.33, 0.315, 0.30))
	material.set_shader_parameter("cliff", 0.70)
	material.set_shader_parameter("strata", 0.25)
	material.set_shader_parameter("snow_at", 165.0)
	var middle := _from + Vector2(_size) * 0.5
	var half := Vector2(_size) * 0.5 - Vector2.ONE * 1.5
	var rim := func(way: Vector2) -> float: return minf(half.x / maxf(absf(way.x), 0.0001), half.y / maxf(absf(way.y), 0.0001))
	var high := func(x: float, z: float) -> float: return _high(x + middle.x, z + middle.y)
	var form := {"seed": 23, "relief": 150.0, "wave": 820.0, "base": 6.0, "far": 3500.0, "join": 220.0}
	if Trees.here():
		form["woods"] = {"seed": 404, "count": 24000, "reach": 1300.0, "low": 1.0, "top": 165.0,
			"kinds": [["Pine_1", FIR, 13.0], ["Pine_4", FIR, 15.0], ["Pine_1", FIR, 11.0], ["CommonTree_3", LEAF, 11.0]]}
		material.set_shader_parameter("wooded", 1.0)
		material.set_shader_parameter("wood_color", Color(0.06, 0.11, 0.055))
	var land: MeshInstance3D = Vista.make(material, rim, high, form)
	land.position = Vector3(middle.x, 0, middle.y)
	add_child(land)
	if Trees.here():
		land.set_meta("then", Vista.woods.bind(land, form.woods))


func _meadow() -> void:
	var data := PackedFloat32Array()
	data.resize(_size.x * _size.y * 3)
	var space := world.get_world_3d().direct_space_state
	var ask := PhysicsRayQueryParameters3D.new()
	ask.collision_mask = 1
	var last := Time.get_ticks_msec()
	for z in _size.y:
		for x in _size.x:
			var at := Vector3(_from.x + x, 0, _from.y + z)
			var h: float = _terrain.data.get_height(at)
			var i := (z * _size.x + x) * 3
			if is_nan(h):
				data[i] = -200.0
				continue
			data[i] = h
			var soil: Vector3 = _terrain.data.get_texture_id(at)
			var grass := (1.0 - soil.z if int(soil.x) == 0 else 0.0) + (soil.z if int(soil.y) == 0 else 0.0)
			ask.from = Vector3(at.x, h + 7.0, at.z)
			ask.to = Vector3(at.x, h + 0.12, at.z)
			var free := space.intersect_ray(ask).is_empty()
			data[i + 1] = smoothstep(0.3, 0.6, grass) if free else 0.0
			data[i + 2] = 1.0 if free else 0.0
		if Time.get_ticks_msec() - last > 8:
			await get_tree().process_frame
			last = Time.get_ticks_msec()
	var image := Image.create_from_data(_size.x, _size.y, false, Image.FORMAT_RGBF, data.to_byte_array())
	var spec := {"grass": 1.0, "tall": 1.0, "stones": 0.5, "tip": Color(0.30, 0.41, 0.11), "dry": Color(0.45, 0.45, 0.17), "flowers": ["Flower_3_Group", "Flower_4_Group", "Fern_1", "Clover_1"]}
	var cover := Meadow.make(image, _from, 1.0, Ground.layers(spec, Color(0.13, 0.17, 0.05), Color(0.3, 0.28, 0.12), Color(0.4, 0.38, 0.35), -10000.0, 0.2))
	add_child(cover)
	if _terrain.get("instancer") != null: # the old, thin grass
		for i in _terrain.assets.get_mesh_count():
			_terrain.assets.get_mesh_asset(i).enabled = false
