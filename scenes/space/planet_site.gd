extends Node3D

## A landing site on another world. The ground, rocks and plants come from the site's seed, so the
## server and every client build the same place without sending it.

const Galaxy = preload("res://game/galaxy.gd")
const Art = preload("res://game/art.gd")
const Solids = preload("res://scenes/places/solids.gd")
const RESOURCE := preload("res://scenes/world/resource_node.tscn")
const STORAGE := preload("res://scenes/interact/storage_container.tscn")

const SIZE := 320.0 ## A world without a "size" in its BIOMES entry is a square this wide.
const STEP := 4.0
const PAD_Z := 26.0
const PAD_GAP := 30.0
const PAD_HEIGHT := 0.5
const FLAT_RADIUS := 62.0

static var BIOMES := {
	"moon": {
		"flat": Color(0.4, 0.4, 0.42), "steep": Color(0.24, 0.24, 0.26), "patch": Color(0.5, 0.49, 0.48), "vein": Color.BLACK, "vein_power": 0.0,
		"top": Color(0.01, 0.012, 0.02), "horizon": Color(0.03, 0.035, 0.05), "air": 0.0, "stars": 1.0, "fog": 0.0006, "fog_color": Color(0.05, 0.05, 0.07),
		"sun": 2.1, "ambient": 0.42, "relief": 15.0, "wave": 0.011, "rock_tint": Color(0.52, 0.52, 0.56), "craters": 9,
		"rocks": ["Rock_1", "Rock_2", "Rock_3", "Rock_Large_1"], "plants": [], "resources": {"iron_deposit": 10, "rock": 8, "scrap_pile": 5},
	},
	"desert": {
		"flat": Color(0.56, 0.36, 0.24), "steep": Color(0.44, 0.25, 0.17), "patch": Color(0.66, 0.48, 0.34), "vein": Color.BLACK, "vein_power": 0.0,
		"top": Color(0.23, 0.34, 0.5), "horizon": Color(0.85, 0.74, 0.62), "air": 0.92, "stars": 0.15, "fog": 0.0042, "fog_color": Color(0.78, 0.66, 0.56),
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
		"flat": Color(0.15, 0.155, 0.19), "steep": Color(0.06, 0.055, 0.075), "patch": Color(0.2, 0.2, 0.24), "vein": Color.BLACK, "vein_power": 0.0, "rough": 0.3,
		"top": Color(0.012, 0.012, 0.045), "horizon": Color(0.2, 0.085, 0.24), "air": 0.85, "stars": 0.35, "fog": 0.0052, "fog_color": Color(0.17, 0.085, 0.24),
		"level": 118.0, "sun": 0.5, "ambient": 0.95, "relief": 5.0, "wave": 0.012, "rock_tint": Color(0.2, 0.2, 0.24), "craters": 0,
		"rocks": ["Rock_1", "Rock_3", "Rock_4"], "plants": [], "resources": {"scrap_pile": 14, "copper_deposit": 5, "iron_deposit": 4},
	},
	"cloud": {
		"flat": Color(0.2, 0.36, 0.13), "steep": Color(0.42, 0.33, 0.27), "patch": Color(0.34, 0.42, 0.16), "vein": Color.BLACK, "vein_power": 0.0,
		"top": Color(0.1, 0.3, 0.68), "horizon": Color(0.95, 0.74, 0.58), "air": 0.95, "stars": 0.0, "fog": 0.0011, "fog_color": Color(0.9, 0.76, 0.66),
		"low_at": -6.0, "low_color": Color(0.1, 0.13, 0.15), "mesa": 73.0, "floor": -15.0,
		"sun": 1.9, "ambient": 0.72, "relief": 5.0, "wave": 0.02, "rock_tint": Color(0.62, 0.52, 0.46), "craters": 0,
		"rocks": ["Rock_1", "Rock_4", "Rock_Large_2"], "plants": ["Tree_Spikes_1", "Tree_Spikes_2", "Bush_3"], "resources": {"iron_deposit": 7, "copper_deposit": 6, "scrap_pile": 9, "tree": 6},
	},
	"alien": {
		"flat": Color(0.16, 0.2, 0.24), "steep": Color(0.15, 0.09, 0.2), "patch": Color(0.12, 0.3, 0.27), "vein": Color(0.75, 0.2, 1.0), "vein_power": 1.0,
		"top": Color(0.09, 0.04, 0.2), "horizon": Color(0.45, 0.2, 0.5), "air": 0.8, "stars": 0.7, "fog": 0.0055, "fog_color": Color(0.34, 0.16, 0.42),
		"sun": 1.0, "ambient": 0.7, "relief": 17.0, "wave": 0.013, "rock_tint": Color(0.55, 0.45, 0.75), "craters": 0,
		"rocks": ["Rock_2", "Rock_4", "Rock_Large_2"],
		"plants": ["Tree_Swirl_1", "Tree_Swirl_2", "Tree_Light_1", "Tree_Light_2", "Plant_1", "Plant_2", "Plant_3", "Tree_Spiral_1", "Tree_Blob_1", "Bush_3"],
		"resources": {"iron_deposit": 7, "copper_deposit": 7, "tree": 12, "scrap_pile": 4},
	},
	"steppe": {
		"flat": Color(0.46, 0.39, 0.2), "steep": Color(0.38, 0.29, 0.21), "patch": Color(0.55, 0.48, 0.3), "vein": Color.BLACK, "vein_power": 0.0,
		"top": Color(0.13, 0.33, 0.58), "horizon": Color(0.74, 0.8, 0.8), "air": 0.95, "stars": 0.05, "fog": 0.0009, "fog_color": Color(0.64, 0.71, 0.75),
		"size": 4096.0, "sun": 1.9, "ambient": 0.75, "relief": 15.0, "wave": 0.0065, "rock_tint": Color(0.46, 0.4, 0.34), "craters": 0,
		"rocks": ["Rock_1", "Rock_3", "Rock_4", "Rock_Large_1", "Rock_Large_3"], "plants": ["Grass_1", "Grass_3", "Grass_1", "Grass_3", "Bush_1", "Bush_2", "Tree_Spikes_1"],
		"resources": {"iron_deposit": 10, "copper_deposit": 10, "rock": 6, "scrap_pile": 10},
	},
}

static func _static_init() -> void:
	for id: String in Galaxy.SITES:
		if Galaxy.is_wild(id):
			BIOMES[id] = Galaxy.Frontier.biome(Galaxy.SITES[id])


signal finished ## An uncharted world is built over many frames, so that nobody elsewhere notices.

const BUDGET_MS := 5
const SQUARE := 31 ## Cells along the side of one piece of solid ground on an uncharted world.

var site_id := ""
var spec := {}
var biome := {}
var size := SIZE ## Width in metres. Worlds wider than SIZE are round: hills close them in at 0.48 of it from the middle.
var step := STEP ## Between two points of the ground mesh.
var cells := 80
var _heights := PackedFloat32Array()
var _noise := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _craters: Array[Vector3] = [] # x, z, radius
var _plots: Array[Vector4] = [] # x, z, radius, height: level ground on an uncharted world
var _art: Node3D
var _waiting: Array[Callable] = [] # models that are only made once a player comes here
var _clear: Array[Vector3] = [] # x, z, radius that hand-made places keep free of props
var lawns: Array[Vector3] = [] # those of them where grass grows between the houses
var built := false
var _shown := false
var _cover: Node3D
var _slice := 0


func setup(id: String) -> void:
	site_id = id
	spec = Galaxy.SITES[id]
	biome = BIOMES[str(spec.biome)]
	size = float(biome.get("size", SIZE))
	step = float(biome.get("step", STEP))
	cells = roundi(size / step)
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
	var wide := size > SIZE
	for _i in int(biome.craters) * (5 if wide else 1):
		var way := Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(85.0 if not biome.has("form") else 106.0, rim() - 60.0 if wide else 135.0)
		var broad := rng.randf_range(10.0, 48.0 if wide else 26.0)
		if Galaxy.is_wild(id): # its wall stays off the landing pads
			way = way.normalized() * maxf(way.length(), 72.0 + broad * 1.6)
		_craters.append(Vector3(way.x, way.y, broad))
	if Galaxy.is_wild(id):
		var found: Array[Vector4] = []
		for plot in Galaxy.Frontier.plots(id): # level ground to build on, dry and at the height of the land there
			found.append(Vector4(plot.x, plot.y, plot.z, maxf(ground_at(plot.x, plot.y), float(biome.get("sea", -INF)) + 1.4)))
		var yards: Array[Vector3] = Galaxy.Frontier.yards(id)
		for i in yards.size(): # and room to land beside it, at the same height
			found.append(Vector4(yards[i].x, yards[i].y, yards[i].z, found[i].w))
		_plots = found
	else:
		_measure()


func _measure() -> void:
	var count := cells + 1
	_heights.resize(count * count)
	for z in count:
		for x in count:
			_heights[z * count + x] = ground_at(x * step - size * 0.5, z * step - size * 0.5)


## How far from the middle a wide, round world ends.
func rim() -> float:
	return size * 0.48


## The height of the ground at any point, from the seed alone. It needs no mesh and no neighbours, so any piece of a
## world can be made on its own, in any order and on any thread. height() below is what the mesh made of it.
## Rolling ground that is level around the landing pads and climbs to a rim that closes the area.
func ground_at(x: float, z: float) -> float:
	if biome.has("mesa"):
		return _mesa(x, z)
	var out := Vector2(x, z).length()
	var level := float(biome.get("level", FLAT_RADIUS))
	var wild := smoothstep(level, level + 38.0, out)
	var h := _form(x, z) * float(biome.relief) * wild
	if size > SIZE: # broad hills and basins, for the long way
		h += (_noise.get_noise_2d(x * 0.22 + 900.0, z * 0.22) + 0.12) * float(biome.relief) * 2.4 * smoothstep(120.0, 270.0, out)
	for crater in _craters:
		var d := Vector2(x - crater.x, z - crater.y).length() / crater.z
		if d < 1.5:
			h += (-(1.0 - d * d) * crater.z * 0.28 if d < 1.0 else 0.0) + exp(-pow((d - 1.05) * 5.0, 2.0)) * crater.z * 0.12
	for plot in _plots:
		var d := Vector2(x - plot.x, z - plot.y).length() / plot.z
		if d < 1.9:
			h = lerpf(plot.w, h, smoothstep(1.0, 1.9, d))
	if size > SIZE:
		return h + smoothstep(rim() - 62.0, rim() + 6.0, out) * (46.0 + _ridge.get_noise_2d(x, z) * 20.0)
	var edge := maxf(absf(x), absf(z))
	h += smoothstep(122.0, 158.0, edge) * (30.0 + _ridge.get_noise_2d(x, z) * 16.0)
	return h


## The lie of the land, from about -1 to 1.
func _form(x: float, z: float) -> float:
	var n := _noise.get_noise_2d(x, z)
	match str(biome.get("form", "")):
		"dunes": # long waves, steep on one side
			var wave := fposmod(x * 0.021 + z * 0.012 + n * 1.3, 1.0)
			return (smoothstep(0.0, 0.72, wave) - smoothstep(0.72, 1.0, wave)) * 0.8 + n * 0.5 - 0.1
		"terraces":
			var high := (n + 0.6) * 5.0
			return (floorf(high) + smoothstep(0.7, 1.0, high - floorf(high))) / 5.0 - 0.45
		"ridges":
			return _ridge.get_noise_2d(x * 1.4, z * 1.4) * 0.75 + n * 0.4 - 0.1
		"pools":
			return n * 0.8 - smoothstep(0.02, 0.3, _noise.get_noise_2d(x * 1.7 + 500.0, z * 1.7)) * 0.65
	return n


## A flat top with cliffs round it, low land under the clouds, and mountains that shut everything in.
func _mesa(x: float, z: float) -> float:
	var out := Vector2(x * 0.82, z - 4.0).length() + _noise.get_noise_2d(x * 1.4, z * 1.4) * 9.0
	var down := smoothstep(float(biome.mesa), float(biome.mesa) + 8.0, out)
	var low := float(biome.floor) + _noise.get_noise_2d(x + 300.0, z) * float(biome.relief)
	var edge := maxf(absf(x), absf(z))
	return lerpf(0.0, low, down) + smoothstep(128.0, 158.0, edge) * (34.0 + _ridge.get_noise_2d(x, z) * 14.0)


## Height of the ground at a point relative to the site, exactly as the ground mesh has it.
func height(x: float, z: float) -> float:
	var gx := clampf((x + size * 0.5) / step, 0.0, cells - 0.001)
	var gz := clampf((z + size * 0.5) / step, 0.0, cells - 0.001)
	var ix := int(gx)
	var iz := int(gz)
	var fx := gx - ix
	var fz := gz - iz
	var row := cells + 1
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
	var slowly := _heights.is_empty()
	if slowly:
		_task = WorkerThreadPool.add_task(func() -> void:
			_measure()
			_ground_mesh())
		while _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
			await get_tree().process_frame
			if not is_inside_tree():
				await _never
		_end_task()
	else:
		_ground_mesh()
	var began := Time.get_ticks_msec()
	_build_ground()
	_tell_time("the ground", began)
	if not _squares.is_empty():
		await _add_squares()
	await breathe()
	var places := add_places(self, site_id)
	if slowly:
		await places.finished
	if places != null:
		for mark in places.find_children("*", "Marker3D", true, false):
			if mark.is_in_group("keep_clear"):
				var at: Vector3 = to_local(mark.global_position)
				_clear.append(Vector3(at.x, at.z, float(mark.get_meta("radius", 10.0))))
				if mark.has_meta("lawn"):
					lawns.append(_clear[-1])
	var open: Array[Vector3] = preload("res://scenes/world/open_ground.gd").clear_spots(site_id)
	_clear.append_array(open)
	lawns.append_array(open) # grass does not stop a vehicle
	await _place_props()
	built = true
	if _shown:
		show_art()
	finished.emit()


func _tell_time(what: String, began: int) -> void:
	if OS.has_environment("WILD_TIMES") and Time.get_ticks_msec() - began > 40:
		print("at a long step of %d ms: %s of %s" % [Time.get_ticks_msec() - began, what, site_id])


signal _never ## A world that is closed while it is still being made waits for this, and ends when it is freed.

var _task := -1 ## The work on the shape of the ground, on another thread. The world must not be freed before it ends.


func _end_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Frees a world that has been taken out of the game, as soon as nothing works on it any more.
func let_go() -> void:
	while _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		await (Engine.get_main_loop() as SceneTree).process_frame
	_end_task()
	queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: # the whole game world goes, for example when a player leaves
		_end_task()


## Lets a frame go by when an uncharted world has worked long enough in this one.
func breathe() -> void:
	if not Galaxy.is_wild(site_id):
		return
	if Time.get_ticks_msec() - _slice > BUDGET_MS:
		if OS.has_environment("WILD_TIMES") and Time.get_ticks_msec() - _slice > 40:
			print("at a long step of %d ms, after %s" % [Time.get_ticks_msec() - _slice, get_node("Places").get_children().back() if has_node("Places") else "the ground"])
		await get_tree().process_frame
		if not is_inside_tree():
			await _never
		_slice = Time.get_ticks_msec()


## Hand-made content for a site, if there is any: scenes/places/<site>.tscn.
static func add_places(site: Node3D, id: String) -> Node3D:
	var path := "res://scenes/places/%s.tscn" % ("wild" if Galaxy.is_wild(id) else id)
	if not ResourceLoader.exists(path):
		return null
	var places: Node3D = load(path).instantiate()
	places.name = "Places"
	site.add_child(places)
	return places


var _mesh: ArrayMesh
var _mesh_shape: ConcavePolygonShape3D
var _squares: Array[PackedVector3Array] = []


func _ground_mesh() -> void:
	var count := cells + 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in count:
		for x in count:
			tool.set_uv(Vector2(x, z) / 8.0)
			tool.add_vertex(Vector3(x * step - size * 0.5, _heights[z * count + x], z * step - size * 0.5))
	for z in cells:
		for x in cells:
			var a := z * count + x
			for i in [a, a + 1, a + count, a + 1, a + count + 1, a + count]:
				tool.add_index(i)
	tool.generate_normals()
	tool.generate_tangents()
	_mesh = tool.commit()
	if Galaxy.is_wild(site_id):
		_cut_faces()
	else:
		_mesh_shape = _mesh.create_trimesh_shape()


## The solid ground of a wide world in squares. The physics needs a while to sort a large mesh, and everybody on the
## server would wait for it: squares are handed over one by one, see _add_squares().
func _cut_faces() -> void:
	var row := cells + 1
	var many := ceili(float(cells) / SQUARE)
	for tz in many:
		for tx in many:
			var faces := PackedVector3Array()
			for z in range(tz * SQUARE, mini((tz + 1) * SQUARE, cells)):
				for x in range(tx * SQUARE, mini((tx + 1) * SQUARE, cells)):
					var a := Vector3(x * step - size * 0.5, _heights[z * row + x], z * step - size * 0.5)
					var b := Vector3(a.x + step, _heights[z * row + x + 1], a.z)
					var c := Vector3(a.x, _heights[(z + 1) * row + x], a.z + step)
					var d := Vector3(a.x + step, _heights[(z + 1) * row + x + 1], a.z + step)
					faces.append_array([a, b, c, b, d, c])
			_squares.append(faces)


func _add_squares() -> void:
	var body: Node = get_node("Ground")
	for faces in _squares:
		var shape := CollisionShape3D.new()
		shape.shape = ConcavePolygonShape3D.new()
		var began := Time.get_ticks_msec()
		shape.shape.set_faces(faces)
		body.add_child(shape)
		_tell_time("a square of ground", began)
		await get_tree().physics_frame
		if not is_inside_tree():
			await _never
	_squares.clear()


func _build_ground() -> void:
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.collision_mask = 0
	if _mesh_shape != null:
		var shape := CollisionShape3D.new()
		shape.shape = _mesh_shape
		body.add_child(shape)
	add_child(body)
	# Nobody walks off the edge.
	var circle := size > SIZE
	var sides := 24 if circle else 4
	for side in sides:
		var wall := CollisionShape3D.new()
		wall.shape = BoxShape3D.new()
		wall.shape.size = Vector3(rim() * 0.28 if circle else size, 500, 2)
		wall.transform = Transform3D(Basis(Vector3.UP, TAU * side / sides), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 200, rim() if circle else size * 0.5 - 4.0))
		body.add_child(wall)
	if DisplayServer.get_name() == "headless":
		return
	var ground := MeshInstance3D.new()
	ground.mesh = _mesh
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
	if biome.has("low_at"):
		material.set_shader_parameter("low_at", biome.low_at)
		material.set_shader_parameter("low_color", biome.low_color)
	material.set_shader_parameter("rough", float(biome.get("rough", 0.35 if str(spec.biome) == "ice" else 0.95)))
	load("res://scenes/look/ground.gd").paint(material, str(spec.biome), biome)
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
		if maxf(absf(way.x), absf(way.y)) > 138.0 if size <= SIZE else way.length() > rim() - 40.0:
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
	var wide := size > SIZE
	# Things to gather. They exist on both sides, with matching names.
	var index := 0
	for id: String in biome.resources:
		for i in int(biome.resources[id]) * (3 if wide else 1):
			var spot := _free_spot(rng, 34.0, 132.0) if i % 3 == 0 or not wide else _free_spot(rng, 130.0, rim() - 50.0)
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
			await breathe()
	for i in 7 if wide else 3:
		var spot := _free_spot(rng, 70.0, 130.0 if not wide else rim() - 50.0)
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
	if Galaxy.is_wild(site_id):
		return # scenes/places/wild.gd strews the rocks and plants, tile by tile
	var shown := DisplayServer.get_name() != "headless"
	_art = Node3D.new()
	_art.name = "Art"
	add_child(_art)
	var finds: Array = get_children().filter(func(node: Node) -> bool: return node.is_in_group("interactable") or "resource_id" in node)
	for i in 70:
		await breathe()
		var spot := _free_spot(rng, 40.0, 150.0, 1.6)
		var piece: String = biome.rocks[rng.randi() % biome.rocks.size()]
		var big := piece.contains("Large")
		var scale := rng.randf_range(0.5, 1.5) if big else rng.randf_range(0.25, 1.1)
		var turn := rng.randf_range(0, 360)
		if spot == Vector3.INF or (big and Vector2(spot.x, spot.z).length() < 78.0):
			continue
		var reach := Solids.reach(piece) * scale
		var flat := Vector2(spot.x, spot.z)
		# A rock leaves places, and things to gather, free. Checked last, so that the other rocks stay where they are.
		if _clear.any(func(c: Vector3) -> bool: return flat.distance_to(Vector2(c.x, c.y)) < c.z + reach * 0.8) \
				or finds.any(func(node: Node3D) -> bool: return flat.distance_to(Vector2(node.position.x, node.position.z)) < reach + 1.0):
			continue
		var rock := StaticBody3D.new()
		rock.collision_layer = 1
		rock.collision_mask = 0
		rock.position = spot
		rock.set_meta("wide", reach * 0.8)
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
		await breathe()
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
	var flora: Script = load("res://scenes/look/flora.gd")
	if flora.has(str(spec.biome)) and not piece.begins_with("Grass"):
		var tree := piece.begins_with("Tree")
		for one: Array in flora.grow(str(spec.biome), absi(hash(piece)), at.origin, at.basis.get_scale().x * (0.7 if tree else 1.2), at.basis.get_euler().y, Color(0.2, 0.3, 0.1), Color(0.3, 0.4, 0.12), tree):
			var node := MeshInstance3D.new()
			node.mesh = one[0]
			node.transform = one[1]
			node.position.y = height(node.position.x, node.position.z) - 0.05
			_art.add_child(node)
		return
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
	_shown = true
	if built and _cover == null and DisplayServer.get_name() != "headless":
		var ground: Script = load("res://scenes/look/ground.gd")
		_cover = ground.cover(str(spec.biome), biome, ground.land_of(self), Vector2(global_position.x, global_position.z) - Vector2.ONE * size * 0.5, step)
		add_child(_cover)
		var beyond: Node3D = ground.beyond(self)
		if beyond != null:
			add_child(beyond)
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
