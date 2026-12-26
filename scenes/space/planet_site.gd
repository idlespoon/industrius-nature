extends Node3D

## A landing site on another world. The ground, rocks and plants come from the site's seed, so the
## server and every client build the same place without sending it.

const Galaxy = preload("res://game/galaxy.gd")
const Art = preload("res://game/art.gd")
const Solids = preload("res://scenes/places/solids.gd")
const RESOURCE := preload("res://scenes/world/resource_node.tscn")
const STORAGE := preload("res://scenes/interact/storage_container.tscn")

const SIZE := 320.0
const STEP := 4.0
const CELLS := 80
const PAD_Z := 26.0
const PAD_GAP := 30.0
const PAD_HEIGHT := 0.5
const FLAT_RADIUS := 62.0

const BIOMES := {
	"moon": {
		"flat": Color(0.4, 0.4, 0.42), "steep": Color(0.24, 0.24, 0.26), "patch": Color(0.5, 0.49, 0.48), "vein": Color.BLACK, "vein_power": 0.0,
		"top": Color(0.01, 0.012, 0.02), "horizon": Color(0.03, 0.035, 0.05), "air": 0.0, "stars": 1.0, "fog": 0.0006, "fog_color": Color(0.05, 0.05, 0.07),
		"sun": 2.1, "ambient": 0.42, "relief": 15.0, "wave": 0.011, "rock_tint": Color(0.52, 0.52, 0.56), "craters": 9,
		"rocks": ["Rock_1", "Rock_2", "Rock_3", "Rock_Large_1"], "plants": [], "resources": {"iron_deposit": 10, "rock": 8, "scrap_pile": 5},
	},
	"desert": {
		"flat": Color(0.6, 0.32, 0.18), "steep": Color(0.38, 0.18, 0.11), "patch": Color(0.72, 0.45, 0.26), "vein": Color.BLACK, "vein_power": 0.0,
		"top": Color(0.42, 0.24, 0.2), "horizon": Color(0.86, 0.56, 0.36), "air": 0.92, "stars": 0.3, "fog": 0.0042, "fog_color": Color(0.8, 0.5, 0.33),
		"sun": 1.7, "ambient": 0.75, "relief": 20.0, "wave": 0.009, "rock_tint": Color(1, 1, 1), "craters": 2,
		"rocks": ["Rock_1", "Rock_4", "Rock_Large_1", "Rock_Large_2", "Rock_Large_3"], "plants": ["Grass_3", "Grass_1", "Tree_Spikes_1", "Tree_Lava_2"], "resources": {"copper_deposit": 10, "rock": 6, "scrap_pile": 8},
	},
	"ocean": {
		"flat": Color(0.05, 0.3, 0.42), "steep": Color(0.3, 0.36, 0.3), "top": Color(0.13, 0.4, 0.75), "horizon": Color(0.68, 0.86, 0.94),
		"air": 1.0, "stars": 0.0, "fog": 0.0012, "fog_color": Color(0.66, 0.84, 0.92), "sun": 1.9, "ambient": 0.75,
	},
	"ice": {
		"flat": Color(0.75, 0.84, 0.9), "steep": Color(0.32, 0.46, 0.58), "patch": Color(0.6, 0.76, 0.86), "vein": Color(0.15, 0.8, 1.0), "vein_power": 0.9,
		"top": Color(0.03, 0.1, 0.16), "horizon": Color(0.24, 0.52, 0.52), "air": 0.7, "stars": 0.8, "fog": 0.0036, "fog_color": Color(0.35, 0.58, 0.62),
		"sun": 1.2, "ambient": 0.6, "relief": 22.0, "wave": 0.012, "rock_tint": Color(0.7, 0.86, 1.0), "craters": 0,
		"rocks": ["Rock_4", "Rock_Large_3", "Rock_3"], "plants": ["Bush_1", "Bush_2", "Tree_Floating_1", "Tree_Floating_3"], "resources": {"iron_deposit": 8, "copper_deposit": 6, "rock": 8},
	},
	"city": {
		"flat": Color(0.075, 0.08, 0.1), "steep": Color(0.06, 0.055, 0.075), "patch": Color(0.11, 0.11, 0.135), "vein": Color.BLACK, "vein_power": 0.0, "rough": 0.3,
		"top": Color(0.012, 0.012, 0.045), "horizon": Color(0.2, 0.085, 0.24), "air": 0.85, "stars": 0.35, "fog": 0.0052, "fog_color": Color(0.17, 0.085, 0.24),
		"level": 118.0, "sun": 0.5, "ambient": 0.95, "relief": 5.0, "wave": 0.012, "rock_tint": Color(0.2, 0.2, 0.24), "craters": 0,
		"rocks": ["Rock_1", "Rock_3", "Rock_4"], "plants": [], "resources": {"scrap_pile": 14, "copper_deposit": 5, "iron_deposit": 4},
	},
	"alien": {
		"flat": Color(0.16, 0.2, 0.24), "steep": Color(0.15, 0.09, 0.2), "patch": Color(0.12, 0.3, 0.27), "vein": Color(0.75, 0.2, 1.0), "vein_power": 1.0,
		"top": Color(0.09, 0.04, 0.2), "horizon": Color(0.45, 0.2, 0.5), "air": 0.8, "stars": 0.7, "fog": 0.0055, "fog_color": Color(0.34, 0.16, 0.42),
		"sun": 1.0, "ambient": 0.7, "relief": 17.0, "wave": 0.013, "rock_tint": Color(0.55, 0.45, 0.75), "craters": 0,
		"rocks": ["Rock_2", "Rock_4", "Rock_Large_2"],
		"plants": ["Tree_Swirl_1", "Tree_Swirl_2", "Tree_Light_1", "Tree_Light_2", "Plant_1", "Plant_2", "Plant_3", "Tree_Spiral_1", "Tree_Blob_1", "Bush_3"],
		"resources": {"iron_deposit": 7, "copper_deposit": 7, "tree": 12, "scrap_pile": 4},
	},
}

var site_id := ""
var spec := {}
var biome := {}
var _heights := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _craters: Array[Vector3] = [] # x, z, radius
var _art: Node3D
var _waiting: Array[Callable] = [] # models that are only made once a player comes here
var _clear: Array[Vector3] = [] # x, z, radius that hand-made places keep free of props


func setup(id: String) -> void:
	site_id = id
	spec = Galaxy.SITES[id]
	biome = BIOMES[str(spec.biome)]
	name = "Site_" + id
	position = spec.at
	_noise.seed = int(spec.seed)
	_noise.frequency = float(biome.wave)
	_noise.fractal_octaves = 4
	_ridge.seed = int(spec.seed) + 5
	_ridge.frequency = float(biome.wave) * 0.6
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.seed) * 7
	for _i in int(biome.craters):
		var way := Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(85.0, 135.0)
		_craters.append(Vector3(way.x, way.y, rng.randf_range(10.0, 26.0)))
	var count := CELLS + 1
	_heights.resize(count * count)
	for z in count:
		for x in count:
			_heights[z * count + x] = _shape(x * STEP - SIZE * 0.5, z * STEP - SIZE * 0.5)


## Rolling ground that is level around the landing pads and climbs to a rim that closes the area.
func _shape(x: float, z: float) -> float:
	var out := Vector2(x, z).length()
	var level := float(biome.get("level", FLAT_RADIUS))
	var wild := smoothstep(level, level + 38.0, out)
	var h := _noise.get_noise_2d(x, z) * float(biome.relief) * wild
	for crater in _craters:
		var d := Vector2(x - crater.x, z - crater.y).length() / crater.z
		if d < 1.5:
			h += (-(1.0 - d * d) * crater.z * 0.28 if d < 1.0 else 0.0) + exp(-pow((d - 1.05) * 5.0, 2.0)) * crater.z * 0.12
	var edge := maxf(absf(x), absf(z))
	h += smoothstep(122.0, 158.0, edge) * (30.0 + _ridge.get_noise_2d(x, z) * 16.0)
	return h


## Height of the ground at a point relative to the site, exactly as the ground mesh has it.
func height(x: float, z: float) -> float:
	var gx := clampf((x + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var gz := clampf((z + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var row := CELLS + 1
	var a := _heights[iz * row + ix]
	var b := _heights[iz * row + ix + 1]
	var c := _heights[(iz + 1) * row + ix]
	var d := _heights[(iz + 1) * row + ix + 1]
	if fx + fz <= 1.0:
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


static func pad_spot(pad: int) -> Vector3:
	return Vector3((pad - 1.5) * PAD_GAP, 0, PAD_Z)


func _ready() -> void:
	_build_ground()
	var places := add_places(self, site_id)
	if places != null:
		for mark in places.find_children("*", "Marker3D", true, false):
			if mark.is_in_group("keep_clear"):
				var at: Vector3 = to_local(mark.global_position)
				_clear.append(Vector3(at.x, at.z, float(mark.get_meta("radius", 10.0))))
	_clear.append_array(preload("res://scenes/world/open_ground.gd").clear_spots(site_id))
	_place_props()


## Hand-made content for a site, if there is any: scenes/places/<site>.tscn.
static func add_places(site: Node3D, id: String) -> Node3D:
	var path := "res://scenes/places/%s.tscn" % id
	if not ResourceLoader.exists(path):
		return null
	var places: Node3D = load(path).instantiate()
	places.name = "Places"
	site.add_child(places)
	return places


func _build_ground() -> void:
	var count := CELLS + 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in count:
		for x in count:
			tool.set_uv(Vector2(x, z) / 8.0)
			tool.add_vertex(Vector3(x * STEP - SIZE * 0.5, _heights[z * count + x], z * STEP - SIZE * 0.5))
	for z in CELLS:
		for x in CELLS:
			var a := z * count + x
			for i in [a, a + 1, a + count, a + 1, a + count + 1, a + count]:
				tool.add_index(i)
	tool.generate_normals()
	tool.generate_tangents()
	var mesh := tool.commit()
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)
	# Nobody walks off the edge.
	for side in 4:
		var wall := CollisionShape3D.new()
		wall.shape = BoxShape3D.new()
		wall.shape.size = Vector3(SIZE, 500, 2)
		wall.transform = Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 200, SIZE * 0.5 - 4.0))
		body.add_child(wall)
	if DisplayServer.get_name() == "headless":
		return
	var ground := MeshInstance3D.new()
	ground.mesh = mesh
	ground.material_override = _ground_material()
	body.add_child(ground)


func _ground_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://scenes/space/shaders/ground.gdshader")
	material.set_shader_parameter("flat_color", biome.flat)
	material.set_shader_parameter("steep_color", biome.steep)
	material.set_shader_parameter("patch_color", biome.patch)
	material.set_shader_parameter("vein_color", biome.vein)
	material.set_shader_parameter("vein", biome.vein_power)
	material.set_shader_parameter("rough", float(biome.get("rough", 0.35 if str(spec.biome) == "ice" else 0.95)))
	for bumps in [false, true]:
		material.set_shader_parameter("detail_normal" if bumps else "noise_tex", _grain(bumps))
	return material


## The fine grain of the ground, the same on every planet.
static func _grain(bumps: bool) -> NoiseTexture2D:
	if not _grains.has(bumps):
		var texture := NoiseTexture2D.new()
		texture.width = 512
		texture.height = 512
		texture.seamless = true
		texture.generate_mipmaps = true
		texture.as_normal_map = bumps
		texture.bump_strength = 6.0
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 5
		load("res://game/late_noise.gd").fill(texture, noise)
		_grains[bumps] = texture
	return _grains[bumps]


func _free_spot(rng: RandomNumberGenerator, from: float, to: float, max_slope := 0.7) -> Vector3:
	for _try in 30:
		var way := Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(from, to)
		if maxf(absf(way.x), absf(way.y)) > 138.0:
			continue
		if way.distance_to(Vector2(0, PAD_Z)) < 62.0 and absf(way.y - PAD_Z) < 20.0:
			continue
		if way.distance_to(Vector2(-63, 25)) < 20.0:
			continue
		if _clear.any(func(c: Vector3) -> bool: return way.distance_to(Vector2(c.x, c.y)) < c.z):
			continue
		var here := height(way.x, way.y)
		if absf(height(way.x + 1.5, way.y) - here) > max_slope or absf(height(way.x, way.y + 1.5) - here) > max_slope:
			continue
		return Vector3(way.x, here, way.y)
	return Vector3.INF


func _place_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.seed) * 13
	# Things to gather. They exist on both sides, with matching names.
	var index := 0
	for id: String in biome.resources:
		for _i in int(biome.resources[id]):
			var spot := _free_spot(rng, 34.0, 132.0)
			var turn := rng.randf_range(0, 360)
			if spot == Vector3.INF:
				continue
			var node := RESOURCE.instantiate()
			node.name = "%s_%d" % [id, index]
			node.entity_id = "%s_%s_%d" % [site_id, id, index]
			node.resource_id = id
			node.position = spot
			node.rotation_degrees.y = turn
			add_child(node)
			index += 1
	for i in 3:
		var spot := _free_spot(rng, 70.0, 130.0)
		if spot == Vector3.INF:
			continue
		var cache := STORAGE.instantiate()
		cache.name = "Cache_%d" % i
		cache.entity_id = "%s_cache_%d" % [site_id, i]
		cache.prompt_text = "Open survey cache"
		if ResourceLoader.exists(Art.ESSENTIALS + "Prop_Chest.gltf"):
			cache.model_path = Art.ESSENTIALS + "Prop_Chest.gltf"
		cache.position = spot
		add_child(cache)
		if multiplayer.multiplayer_peer == null or multiplayer.is_server():
			var goods: Array = [["steel_component", 2], ["circuit_board", 1], ["iron_plate", 4], ["copper_wire", 4], ["ration_pack", 1], ["ammo_ball", 12]]
			for slot in 3:
				var pick: Array = goods[rng.randi() % goods.size()]
				cache.seed_item(str(pick[0]), int(pick[1]), slot * 3, 0)
	var shown := DisplayServer.get_name() != "headless"
	_art = Node3D.new()
	_art.name = "Art"
	add_child(_art)
	var finds: Array = get_children().filter(func(node: Node) -> bool: return node.is_in_group("interactable") or "resource_id" in node)
	for i in 70:
		var spot := _free_spot(rng, 40.0, 150.0, 1.6)
		var piece: String = biome.rocks[rng.randi() % biome.rocks.size()]
		var big := piece.contains("Large")
		var scale := rng.randf_range(0.5, 1.5) if big else rng.randf_range(0.25, 1.1)
		var turn := rng.randf_range(0, 360)
		if spot == Vector3.INF or (big and Vector2(spot.x, spot.z).length() < 78.0):
			continue
		var wide := Solids.reach(piece) * scale
		var flat := Vector2(spot.x, spot.z)
		# A rock leaves places, and things to gather, free. Checked last, so that the other rocks stay where they are.
		if _clear.any(func(c: Vector3) -> bool: return flat.distance_to(Vector2(c.x, c.y)) < c.z + wide * 0.8) \
				or finds.any(func(node: Node3D) -> bool: return flat.distance_to(Vector2(node.position.x, node.position.z)) < wide + 1.0):
			continue
		var rock := StaticBody3D.new()
		rock.collision_layer = 1
		rock.collision_mask = 0
		rock.position = spot
		rock.set_meta("wide", wide * 0.8)
		Solids.add_rock(rock, piece, Art.at(Vector3(0, -0.3, 0), turn, scale))
		if rock.get_child_count() > 0:
			add_child(rock)
		else:
			rock.free()
		if shown:
			_waiting.append(func() -> void: _tinted(Art.place(_art, Art.NATURE + piece + ".gltf", Art.at(spot - Vector3(0, 0.3, 0), turn, scale)), biome.rock_tint))
	if (biome.plants as Array).is_empty():
		return
	for i in 130:
		var spot := _free_spot(rng, 38.0, 145.0, 1.2)
		var piece: String = biome.plants[rng.randi() % biome.plants.size()]
		var tree := piece.begins_with("Tree")
		var scale := rng.randf_range(0.8, 2.0) if tree else rng.randf_range(0.4, 1.0)
		var turn := rng.randf_range(0, 360)
		if spot == Vector3.INF:
			continue
		if tree:
			_rock_body(spot, 0.35 * scale, 3.0)
		if shown:
			_waiting.append(_plant.bind(piece, Art.at(spot - Vector3(0, 0.05, 0), turn, scale), i % 3 == 0))


func _plant(piece: String, at: Transform3D, lit: bool) -> void:
	var plant := Art.place(_art, Art.NATURE + piece + ".gltf", at)
	if lit and piece.begins_with("Tree_Light"):
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.75, 0.3)
		light.omni_range = 9.0
		light.light_energy = 1.5
		light.position.y = 3.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 50.0
		plant.add_child(light)


func _rock_body(at: Vector3, radius: float, tall: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = radius
	shape.shape.height = tall
	body.position = at + Vector3(0, tall * 0.5 - 0.3, 0)
	body.add_child(shape)
	add_child(body)


## Makes the models. Loading every world's art at once would keep players waiting at the start.
func show_art() -> void:
	for make in _waiting:
		make.call()
	_waiting.clear()


static var _tints := {}
static var _grains := {} # with bumps or not -> texture


static func _tinted(node: Node3D, color: Color) -> void:
	if color == Color(1, 1, 1):
		return
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if base == null:
				continue
			var key := "%d %s" % [base.get_instance_id(), color.to_html()]
			if not _tints.has(key):
				var made := base.duplicate() as StandardMaterial3D
				made.albedo_texture = null
				made.albedo_color = color
				made.roughness = 0.9
				_tints[key] = made
			mesh.set_surface_override_material(i, _tints[key])
