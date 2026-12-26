extends Node3D

## The ocean world Tidewater: a main island with a harbor, islets, and open sea to the edges. It is made from
## numbers, the same on every computer, and needs nothing around it, so it can stand alone or be placed
## anywhere in a larger world. The sea is at this node's height. The flat landing spot is at LANDING.

const WaterBody = preload("res://scenes/world/water_body.gd")
const WaterFx = preload("res://scenes/world/water_fx.gd")
const Pad = preload("res://scenes/vehicles/vehicle_pad.gd")
const SIZE := 800.0
const CELL := 4.0
const CHUNK := 40
const SEA_FLOOR := -24.0
## Centre of a flat 24 x 24 m spot for a starship.
const LANDING := Vector3(0, 4, 0)
## Level spots: middle, radius, height, and how far the ground takes to blend in.
const LEVELS: Array[Array] = [
	[Vector2(0, 118), 36.0, -9.0, 14.0],
	[Vector2(0, 58), 20.0, 1.8, 14.0],
	[Vector2(0, 0), 24.0, 4.0, 18.0],
	[Vector2(38, 14), 14.0, 4.0, 12.0],
	[Vector2(-40, 6), 17.0, 4.0, 14.0],
	[Vector2(0, 32), 12.0, 3.2, 12.0],
	[Vector2(-130, 215), 26.0, -44.0, 28.0],
	[Vector2(24, -90), 11.0, 40.0, 16.0],
	[Vector2(-60, 275), 12.0, 4.0, 14.0],
	[Vector2(-255, -165), 26.0, 22.0, 22.0],
	[Vector2(265, -70), 18.0, 5.0, 14.0],
]
## Islets: middle, radius, height.
const ISLETS: Array[Array] = [
	[Vector2(-235, 150), 62.0, 7.0], [Vector2(215, 215), 74.0, 11.0], [Vector2(265, -70), 48.0, 5.0],
	[Vector2(-255, -165), 85.0, 24.0], [Vector2(70, -290), 60.0, 14.0], [Vector2(-60, 275), 40.0, 4.0],
]
const Places = preload("res://scenes/world/tidewater/tidewater_places.gd")
const OPEN_ART := "res://art/vehicles/tidewater/"
const LOCAL_ART := "res://assets/scifi_runtime/tidewater/"

var _noise := FastNoiseLite.new()
var _heights := PackedFloat32Array()
var _count := int(SIZE / CELL) + 1
## ALL_ART: a test wants the models without a window.
var _draws := DisplayServer.get_name() != "headless" or OS.has_environment("ALL_ART")


func _ready() -> void:
	_noise.seed = 4711
	_noise.frequency = 0.012
	_noise.fractal_octaves = 4
	_heights.resize(_count * _count)
	for z in _count:
		for x in _count:
			_heights[z * _count + x] = shape(Vector2(x, z) * CELL - Vector2.ONE * SIZE * 0.5)
	_build_ground()
	_build_sea()
	_build_edges()
	_build_harbor()
	_build_pads()
	if _draws:
		_paint_landing()
	_dress()
	var places := Places.new()
	places.name = "Landmarks"
	add_child(places)


## Height of the land before it is cut into cells.
func shape(at: Vector2) -> float:
	var rough := _noise.get_noise_2dv(at)
	var land := 1.0 - smoothstep(85.0, 175.0, at.length() + rough * 55.0)
	var height := lerpf(SEA_FLOOR + rough * 7.0, 5.5 + rough * 5.0, land)
	# A ridge on the north side of the main island.
	var ridge := (1.0 - smoothstep(10.0, 62.0, at.distance_to(Vector2(20, -88)) + rough * 20.0))
	height += ridge * ridge * (30.0 + _noise.get_noise_2dv(at * 3.0) * 16.0)
	for islet in ISLETS:
		var rise := 1.0 - smoothstep(float(islet[1]) * 0.25, float(islet[1]), at.distance_to(islet[0]) + rough * 18.0)
		height = maxf(height, lerpf(SEA_FLOOR, float(islet[2]) + rough * 5.0, rise))
	for level in LEVELS:
		var away := maxf(0.0, at.distance_to(level[0]) - float(level[1]))
		height = lerpf(float(level[2]), height, smoothstep(0.0, float(level[3]), away))
	return height


## Height of the drawn and solid ground, in this node's space.
func ground_at(at: Vector2) -> float:
	var grid := (at + Vector2.ONE * SIZE * 0.5) / CELL
	var x := clampi(floori(grid.x), 0, _count - 2)
	var z := clampi(floori(grid.y), 0, _count - 2)
	var u := clampf(grid.x - x, 0.0, 1.0)
	var v := clampf(grid.y - z, 0.0, 1.0)
	var a := _heights[z * _count + x]
	var b := _heights[z * _count + x + 1]
	var c := _heights[(z + 1) * _count + x]
	var d := _heights[(z + 1) * _count + x + 1]
	return a + (b - a) * u + (c - a) * v if u + v <= 1.0 else d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


func _corner(x: int, z: int) -> Vector3:
	return Vector3(x * CELL - SIZE * 0.5, _heights[z * _count + x], z * CELL - SIZE * 0.5)


func _build_ground() -> void:
	var paint: Material = _soil() if _draws else null
	var body := StaticBody3D.new()
	body.name = "Ground"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var shown := _draws
	for cz in range(0, _count - 1, CHUNK):
		for cx in range(0, _count - 1, CHUNK):
			var points := PackedVector3Array()
			var normals := PackedVector3Array()
			for z in range(cz, mini(cz + CHUNK, _count - 1)):
				for x in range(cx, mini(cx + CHUNK, _count - 1)):
					var a := _corner(x, z)
					var b := _corner(x + 1, z)
					var c := _corner(x, z + 1)
					var d := _corner(x + 1, z + 1)
					for three: Array in [[a, b, c], [b, d, c]]:
						points.append_array(PackedVector3Array(three))
						if shown:
							for corner: Vector3 in three:
								normals.append(_upright(corner))
			var solid := ConcavePolygonShape3D.new()
			solid.set_faces(points)
			var shape_node := CollisionShape3D.new()
			shape_node.shape = solid
			body.add_child(shape_node)
			if shown:
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = points
				arrays[Mesh.ARRAY_NORMAL] = normals
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				mesh.surface_set_material(0, paint)
				var drawn := MeshInstance3D.new()
				drawn.mesh = mesh
				add_child(drawn)


## Which way the ground faces at one of its points.
func _upright(at: Vector3) -> Vector3:
	var x := roundi((at.x + SIZE * 0.5) / CELL)
	var z := roundi((at.z + SIZE * 0.5) / CELL)
	var high := func(gx: int, gz: int) -> float: return _heights[clampi(gz, 0, _count - 1) * _count + clampi(gx, 0, _count - 1)]
	return Vector3(high.call(x - 1, z) - high.call(x + 1, z), CELL * 2.0, high.call(x, z - 1) - high.call(x, z + 1)).normalized()


## Green hills on pale sand and dark island rock.
func _soil() -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scenes/space/shaders/ground.gdshader")
	for bumps in [false, true]:
		paint.set_shader_parameter("detail_normal" if bumps else "noise_tex", load("res://scenes/space/planet_site.gd")._grain(bumps))
	load("res://scenes/look/ground.gd").paint(paint, "ocean", {"sea": global_position.y, "patch": Color.WHITE})
	for row: Array in [["flat_color", Color(0.24, 0.33, 0.11)], ["patch_color", Color(0.42, 0.40, 0.2)], ["steep_color", Color(0.33, 0.3, 0.27)], ["shore_color", Color(0.93, 0.82, 0.6)], ["shore_wide", 4.6]]:
		paint.set_shader_parameter(row[0], row[1])
	return paint


## Grass on the hills and stones on the beach, clear of the harbor and the pads.
func _meadow() -> void:
	var ground: Script = load("res://scenes/look/ground.gd")
	var data := PackedFloat32Array()
	data.resize(_count * _count * 3)
	for z in _count:
		for x in _count:
			var i := z * _count + x
			var at := Vector2(x, z) * CELL - Vector2.ONE * SIZE * 0.5
			var high := _heights[i]
			data[i * 3] = high + global_position.y
			if high > 0.5 and not _on_level(at) and not Places.near_lane(at, 5.0):
				data[i * 3 + 1] = smoothstep(2.4, 4.4, high)
				data[i * 3 + 2] = 1.0
	var image := Image.create_from_data(_count, _count, false, Image.FORMAT_RGBF, data.to_byte_array())
	var spec := {"grass": 1.0, "tall": 1.0, "stones": 0.4, "tip": Color(0.36, 0.46, 0.13), "dry": Color(0.54, 0.5, 0.22), "flowers": ["Flower_3_Group", "Fern_1"]}
	var from := Vector2(global_position.x, global_position.z) - Vector2.ONE * SIZE * 0.5
	add_child(load("res://scenes/look/meadow.gd").make(image, from, CELL, ground.layers(spec, Color(0.15, 0.22, 0.06), Color(0.3, 0.3, 0.13), Color(0.4, 0.37, 0.33), global_position.y, 0.4)))


func _build_sea() -> void:
	var water := WaterBody.new()
	water.name = "Sea"
	water.size = Vector2(SIZE, SIZE)
	add_child(water)
	if not _draws:
		return
	var paint := ShaderMaterial.new()
	paint.shader = load("res://scenes/world/tidewater/water.gdshader")
	var waves := NoiseTexture2D.new()
	waves.seamless = true
	waves.as_normal_map = true
	waves.bump_strength = 5.0
	var swell := FastNoiseLite.new()
	swell.frequency = 0.018
	load("res://game/late_noise.gd").fill(waves, swell)
	paint.set_shader_parameter("ripples", waves)
	WaterFx.follow(paint, waves)
	var drawn := MeshInstance3D.new()
	# Finest around the camera, which it follows, and reaching far past the edge to the horizon.
	drawn.mesh = WaterFx.sheet(SIZE * 2.5)
	drawn.material_override = paint
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.add_child(drawn)
	water.drawn = drawn


## Unseen walls keep people from leaving the sea.
func _build_edges() -> void:
	var walls := StaticBody3D.new()
	walls.name = "Edges"
	walls.collision_layer = 1
	walls.collision_mask = 0
	add_child(walls)
	for turn in 4:
		var box := BoxShape3D.new()
		box.size = Vector3(SIZE, 420.0, 4.0)
		var part := CollisionShape3D.new()
		part.shape = box
		part.transform = Transform3D(Basis(Vector3.UP, turn * PI * 0.5), Basis(Vector3.UP, turn * PI * 0.5) * Vector3(0, 170, -SIZE * 0.5 + 5.0))
		walls.add_child(part)


func _build_harbor() -> void:
	_slab("Pier", Vector3(0, 0.75, 87), Vector3(6, 0.5, 40), Color(0.30, 0.34, 0.40))
	_slab("PierHead", Vector3(0, 0.75, 110), Vector3(9, 0.5, 6), Color(0.30, 0.34, 0.40))
	for z in range(70, 108, 9):
		for side: float in [-2.7, 2.7]:
			_slab("Post", Vector3(side, -3.2, z), Vector3(0.45, 7.6, 0.45), Color(0.20, 0.22, 0.27))
			_glow(Vector3(side, 0.75, z), Vector3(0.5, 0.18, 0.5), Color(0.3, 1.0, 0.9))


func _slab(label: String, at: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = at
	var part := CollisionShape3D.new()
	part.shape = BoxShape3D.new()
	(part.shape as BoxShape3D).size = size
	body.add_child(part)
	add_child(body, true)
	if _draws:
		body.add_child(_box(size, color, false))


func _box(size: Vector3, color: Color, lit: bool) -> MeshInstance3D:
	var drawn := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.metallic = 0.5
	paint.roughness = 0.5
	if lit:
		paint.emission_enabled = true
		paint.emission = color
		paint.emission_energy_multiplier = 2.5
	box.material = paint
	drawn.mesh = box
	return drawn


func _glow(at: Vector3, size: Vector3, color: Color) -> void:
	if _draws:
		var drawn := _box(size, color, true)
		drawn.position = at
		add_child(drawn)


## Boats lie close enough to board from the pier, with their noses turned away from it.
func _build_pads() -> void:
	for spec: Array in [
		["RoverPad", "scout_rover", Vector3(32, 4, 8), PI * 0.5], ["HaulerPad", "hauler", Vector3(43, 4, 17), PI * 0.5],
		["BikePad", "hover_bike", Vector3(12, 1.8, 52), 0.0], ["JetPad", "hover_jet", Vector3(-34, 4, -3), 0.0],
		["ShuttlePad", "shuttle", Vector3(-46, 4, 14), 0.0], ["RunnerPad", "wave_runner", Vector3(5.6, 0, 90), PI + 0.3],
		["DiverPad", "deep_diver", Vector3(-6.4, 0, 92), PI - 0.3], ["CutterPad", "cutter", Vector3(-8, 0, 117.2), PI * 0.5],
	]:
		var pad := Pad.new()
		pad.name = spec[0]
		pad.set_meta("kind", spec[1])
		pad.position = spec[2]
		pad.rotation.y = spec[3]
		add_child(pad)


func _paint_landing() -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 9.4
	torus.outer_radius = 10.0
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(1.0, 0.7, 0.25)
	paint.emission_enabled = true
	paint.emission = Color(1.0, 0.6, 0.2)
	torus.material = paint
	ring.mesh = torus
	ring.scale.y = 0.15
	ring.position = LANDING + Vector3.UP * 0.03
	add_child(ring)


## Plants, rocks and crystals. Solid ones get a simple cylinder on every computer, drawn or not.
func _dress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	var plants := ["Tree_Spiral_1", "Tree_Spiral_2", "Tree_Swirl_1", "Tree_Floating_1", "Tree_Light_1", "Tree_Blob_1", "Plant_1", "Plant_2", "Bush_1"]
	var stones := ["rock_crystals", "rock_crystalsLargeA", "rock_crystalsLargeB", "rock_largeA", "rock_largeB"]
	var solids := StaticBody3D.new()
	solids.name = "Solids"
	solids.collision_layer = 1
	solids.collision_mask = 0
	add_child(solids)
	var spots: Array[Vector3] = [Vector3(0, 0, 165)]
	for islet in ISLETS:
		spots.append(Vector3(islet[0].x, islet[0].y, islet[1]))
	var batches := {}
	var woods := []
	var trees: Script = load("res://scenes/look/trees.gd")
	for i in 520:
		var spot := spots[0] if rng.randf() < 0.6 else spots[rng.randi_range(1, spots.size() - 1)]
		var at := Vector2(spot.x, spot.y) + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * spot.z
		var turn := rng.randf() * TAU
		var tall := rng.randf()
		var pick := rng.randi()
		var ground := ground_at(at)
		var slope := absf(ground_at(at + Vector2(2, 0)) - ground) + absf(ground_at(at + Vector2(0, 2)) - ground)
		var stony := ground < 2.6 or slope > 1.1 or pick % 5 == 0
		if ground > -0.5 and ground < 1.2 or _on_level(at):
			continue
		if Places.near_lane(at, 11.0):
			continue
		if stony and (slope > 2.6 or ground < -1.0 and i % 2 == 0):
			continue
		var file: String = OPEN_ART + stones[pick % stones.size()] + ".glb" if stony else LOCAL_ART + plants[pick % plants.size()] + ".gltf"
		var size := lerpf(1.6, 5.0, tall * tall) if stony else (lerpf(4.0, 9.0, tall) if pick % plants.size() < 6 else lerpf(0.8, 1.6, tall))
		if stony or pick % plants.size() < 6:
			var part := CollisionShape3D.new()
			var post := CylinderShape3D.new()
			post.radius = size * 0.38 if stony else 0.35
			post.height = size
			part.shape = post
			part.position = Vector3(at.x, ground + size * 0.4, at.y)
			solids.add_child(part)
		if not stony and _draws and trees.here():
			woods.append([trees, pick, size, Transform3D(Basis(Vector3.UP, turn), Vector3(at.x, ground - 0.12, at.y)), slope])
			continue
		var list: Array = batches.get_or_add(file, [])
		list.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), Vector3(at.x, ground - 0.12, at.y)))
	if not _draws:
		return
	var scatter := func() -> void:
		for file: String in batches:
			_scatter(file, batches[file])
	var grown := []
	if Session.building:
		# The models of the trees take longest. Sorted by kind, each step reads a few of them.
		woods.sort_custom(func(a: Array, b: Array) -> bool: return Vector2i(int(a[1]) % 9, int(a[1]) / 9 % 5) < Vector2i(int(b[1]) % 9, int(b[1]) / 9 % 5))
		var part := ceili(woods.size() / 8.0)
		for i in range(0, woods.size(), maxi(1, part)):
			Session.later.append(func() -> void:
				for one: Array in woods.slice(i, i + part):
					grown.append(_tree.callv(one)))
		Session.later.append_array([func() -> void: trees.plant(self, grown), _meadow, scatter])
		return
	for one: Array in woods:
		grown.append(_tree.callv(one))
	trees.plant(self, grown)
	_meadow()
	scatter.call()


## Palms by the water, broad trees up the hill, bushes and ferns between them.
func _tree(trees: Script, pick: int, size: float, at: Transform3D, slope: float) -> Array:
	var label := "Bush_Common" if pick % 2 == 0 else "Fern_%d" % (1 + pick / 9 % 2)
	var colors := {"leaf": Color(0.12, 0.25, 0.05), "leaf_two": Color(0.27, 0.38, 0.09)}
	if pick % 9 < 6:
		if at.origin.y < 9.0 and pick % 9 < 5:
			label = "Palm_%d" % (1 + pick / 9 % 5)
		else:
			label = "TwistedTree_%d" % (1 + pick / 9 % 5)
		size *= 1.15
	var mesh: Mesh = trees.mesh(label, colors)
	return [label, colors, at.scaled_local(Vector3.ONE * size / maxf(0.3, mesh.get_aabb().end.y))]


func _on_level(at: Vector2) -> bool:
	for level in LEVELS:
		if at.distance_to(level[0]) < float(level[1]) + 4.0:
			return true
	return false


## The rock models are orange. Here the stone is dark grey and only the crystals keep their colour, lit from inside.
func _violet_stone(mesh: Mesh) -> Mesh:
	var out := mesh.duplicate() as Mesh
	for i in out.get_surface_count():
		var paint := (out.surface_get_material(i) as StandardMaterial3D).duplicate() as StandardMaterial3D
		if paint.albedo_color.r > paint.albedo_color.g:
			paint.albedo_color = Color(0.36, 0.34, 0.32)
		else:
			paint.emission_enabled = true
			paint.emission = paint.albedo_color
			paint.emission_energy_multiplier = 0.8
		out.surface_set_material(i, paint)
	return out


## Draws many copies of one model, each one metre tall before its own scale.
func _scatter(file: String, places: Array) -> void:
	if not ResourceLoader.exists(file):
		return
	var art := (load(file) as PackedScene).instantiate() as Node3D
	var box: AABB = preload("res://scenes/vehicles/vehicle_look.gd").bounds(art, art)
	var fit := 1.0 / maxf(0.01, maxf(box.size.y, box.size.x * 0.5))
	for part: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false) + ([art] if art is MeshInstance3D else []):
		var step := Transform3D.IDENTITY
		var walk: Node = part
		while walk != art:
			step = (walk as Node3D).transform * step
			walk = walk.get_parent()
		var seat := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * fit), Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * fit)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _violet_stone(part.mesh) if "/rock_" in file else part.mesh
		many.instance_count = places.size()
		for i in places.size():
			many.set_instance_transform(i, places[i] * seat * step)
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = many
		drawn.material_override = part.material_override
		add_child(drawn)
	art.free()
