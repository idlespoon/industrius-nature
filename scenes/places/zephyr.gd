extends "res://scenes/places/place.gd"

## Zephyr Isles: a village on a flat mountain that stands in a sea of clouds, and islands round it that nothing holds
## up. Winds rise from the land below; they lift whoever walks into them, and the air is thick enough to glide on
## (game/winds.gd). Falling is not the end: under the clouds lies the Underland, dark and full of storms, where the
## winds begin.

const City = preload("res://scenes/places/nocturne.gd")
const SEA := -6.0 ## Where the clouds are.
const RAY := 1.5 ## How big the rays are.
const HEART := Vector3(104, -46, 100)

const ORCHARD := Vector3(62, 15, -88)
const HARP := Vector3(-4, 26, -112)
const MILLS := Vector3(-98, 9, -38)
const REST := Vector3(106, 32, -8)
const HOLD := Vector3(-78, 38, -106)
const NEEDLE := Vector3(98, 58, 70)
const FALLS := Vector3(-100, 20, 58)

var plaster: Material
var timber: Material
var brass: Material
var stone: Material
var sails: Array[Material] = []
static var _mats := {}


func _build() -> void:
	plaster = weathered(Color(0.82, 0.77, 0.68), Color(0.64, 0.55, 0.46), 0.0, 0.9, 0.14)
	timber = weathered(Color(0.36, 0.23, 0.14), Color(0.22, 0.14, 0.09), 0.0, 0.85, 0.3)
	brass = paint(Color(0.72, 0.5, 0.22), 0.0, 0.85, 0.32)
	stone = weathered(Color(0.45, 0.4, 0.36), Color(0.3, 0.28, 0.27), 0.0, 0.9, 0.12)
	sails = [paint(Color(0.86, 0.32, 0.16), 0.0, 0.0, 0.9), paint(Color(0.95, 0.88, 0.74), 0.0, 0.0, 0.9), paint(Color(0.16, 0.46, 0.55), 0.0, 0.0, 0.9), paint(Color(0.95, 0.66, 0.2), 0.0, 0.0, 0.9)]
	clear(0, -10, 74.0, true)
	clear(0, 40, 50.0, true)
	_sea()
	_haven()
	_edge()
	_winds()
	_orchard()
	_harp()
	_mills()
	_rest()
	_hold()
	_needle()
	_falls()
	_underland()
	_heart()
	_life()


# --- what the isles are made of ---------------------------------------------------------------------

## An island: flat on top, a root of rock below. The top of it is at middle.y.
func isle(label: String, middle: Vector3, radius: float, seed_value: int, root := 1.0) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.9
	noise.fractal_octaves = 3
	var sides := 30
	var rings := [[0.0, 0.0], [0.6, 0.0], [0.93, 0.0], [1.0, -0.05], [0.97, -0.16], [0.8, -0.34], [0.58, -0.6], [0.4, -0.84], [0.2, -1.1], [0.0, -1.32]]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spot := func(i: int, k: int) -> Vector3:
		var way := TAU * (k % sides) / sides
		var out := Vector3(cos(way), 0, sin(way))
		var part: float = rings[i][0]
		var wobble := 1.0 + noise.get_noise_3d(out.x, 0.0, out.z) * 0.3 + (noise.get_noise_3d(out.x * 3.0, i * 1.3, out.z * 3.0) * 0.32 if i > 3 else 0.0)
		var y: float = rings[i][1] * radius * root
		if i > 4:
			y *= 1.0 + noise.get_noise_3d(out.x * 4.0, i * 2.0, out.z * 4.0) * 0.4
		return out * part * radius * wobble + Vector3(0, y, 0)
	for i in rings.size() - 1:
		for k in sides:
			var a: Vector3 = spot.call(i, k)
			var b: Vector3 = spot.call(i, k + 1)
			var c: Vector3 = spot.call(i + 1, k)
			var d: Vector3 = spot.call(i + 1, k + 1)
			for p in [a, b, c, b, d, c]:
				tool.add_vertex(p)
	tool.index()
	tool.generate_normals()
	var mesh := tool.commit()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	(shape.shape as ConcavePolygonShape3D).backface_collision = true
	shape.position = middle
	_solids.add_child(shape)
	zone("Isle" + label, middle, 520.0)
	job(func(data: Dictionary) -> void:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.position = middle
		if not _mats.has("isle"):
			_mats["isle"] = site._ground_material()
		node.material_override = _mats["isle"]
		data.node.add_child(node))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	zone(label, middle, 170.0)
	for i in int(radius * 2.4):
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.3, 0.8) * radius
		if (middle + Vector3(way.x, 0, way.y)).distance_to(FALLS + Vector3(-3.6, 0, 6.4)) < 3.5:
			continue # Sister Alba stands here
		art(["Grass_1", "Grass_2", "Grass_3", "Bush_1"][i % 4], pose(middle + Vector3(way.x, -0.03, way.y), rng.randf() * 360.0, rng.randf_range(0.3, 0.65)), Color.WHITE, 0.0, false)


## A wind that rises from the ground to a height (counted from the middle of the site).
func wind(label: String, x: float, z: float, top: float, radius := 4.0, speed := 13.0) -> void:
	var foot := on(x, z)
	var node := Node3D.new()
	node.name = "Wind_" + label
	node.position = foot
	node.set_meta("radius", radius)
	node.set_meta("top", top - foot.y)
	node.set_meta("speed", speed)
	node.add_to_group("wind")
	add_child(node)
	clear(x, z, radius + 3.0)
	zone("Wind" + label, Vector3(x, top * 0.5, z), 380.0)
	var tall := top - foot.y
	job(func(data: Dictionary) -> void:
		for k in 2:
			var tubes := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = radius * (0.95 - k * 0.4)
			mesh.bottom_radius = radius * (0.7 - k * 0.3)
			mesh.height = tall
			mesh.cap_top = false
			mesh.cap_bottom = false
			mesh.radial_segments = 32
			tubes.mesh = mesh
			tubes.position = foot + Vector3(0, tall * 0.5, 0)
			tubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not _mats.has("wind"):
				_mats["wind"] = ShaderMaterial.new()
				_mats["wind"].shader = load("res://scenes/places/shaders/wind.gdshader")
			tubes.material_override = _mats["wind"]
			data.node.add_child(tubes))
	motes(foot + Vector3(0, tall * 0.4, 0), Vector3(radius * 1.2, tall * 0.7, radius * 1.2), int(tall * 2.0), Color(1.0, 1.0, 0.95, 0.8), 0.12, 11.0, 0.3, 1.5, 2.4)
	for i in 7: # stones that somebody set round it
		var way := TAU * i / 7.0
		var at := on(x + cos(way) * (radius + 0.9), z + sin(way) * (radius + 0.9))
		block(at + Vector3(0, 0.7, 0), Vector3(0.6, 2.2 + (i % 3) * 0.4, 0.45), stone, 90.0 - rad_to_deg(way), true, Vector3(4, 0, 3))
		block(at + Vector3(0, 1.5, 0) - Vector3(cos(way), 0, sin(way)) * 0.25, Vector3(0.2, 0.5, 0.05), paint(Color(0.5, 0.95, 1.0), 2.4), 90.0 - rad_to_deg(way), false)


## A house with rounded corners under a cloth roof that breathes with the wind.
func home(x: float, z: float, radius: float, yaw: float, cloth: int) -> void:
	var foot := on(x, z)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	tube(foot - Vector3(0, 0.6, 0), radius + 0.25, 0.9, stone, 0.96, true, 20)
	tube(foot, radius, 3.1, plaster, 0.94, true, 20)
	ring(foot + Vector3(0, 3.05, 0), radius + 0.12, 0.14, timber)
	tube(foot + Vector3(0, 3.0, 0), radius + 0.9, 2.6, sails[cloth], 0.06, false, 10)
	tube(foot + Vector3(0, 3.02, 0), radius + 0.94, 0.7, sails[(cloth + 1) % 4], 0.74, false, 10)
	tube(foot + Vector3(0, 5.4, 0), 0.07, 2.6, timber, 0.5, false, 6)
	flag(foot + Vector3(0, 7.8, 0), 1.6, sails[(cloth + 2) % 4], x * 7.0)
	block(foot + turn * Vector3(0, 1.2, radius - 0.08), Vector3(1.25, 2.4, 0.3), timber, yaw, false)
	block(foot + turn * Vector3(0, 2.5, radius + 0.35), Vector3(1.9, 0.1, 0.9), sails[(cloth + 1) % 4], yaw, false, Vector3(14, 0, 0))
	for side in [-62.0, 62.0, 180.0]:
		var way := Basis(Vector3.UP, deg_to_rad(yaw + side))
		var at := foot + way * Vector3(0, 1.75, radius - 0.02)
		block(at, Vector3(0.9, 0.9, 0.12), timber, yaw + side, false)
		var pane := paint(Color(1.0, 0.78, 0.45), 0.7)
		block(at + way * Vector3(0, 0, 0.05), Vector3(0.7, 0.7, 0.08), pane, yaw + side, false)
	light(foot + turn * Vector3(0.9, 2.3, radius + 0.7), Color(1.0, 0.7, 0.4), 1.3, 7.0, false, true)


## Cloth on a pole that turns into the wind.
func flag(at: Vector3, long: float, cloth: Material, late := 0.0) -> void:
	job(func(data: Dictionary) -> void:
		var hinge := Node3D.new()
		hinge.position = at
		hinge.rotation_degrees.y = -30.0
		data.node.add_child(hinge)
		var last := hinge
		for i in 4:
			var piece := MeshInstance3D.new()
			piece.mesh = BoxMesh.new()
			piece.mesh.size = Vector3(long / 4.0 + 0.03, long * (0.42 - i * 0.06), 0.03)
			piece.position = Vector3(long / 8.0 if i == 0 else long / 4.0, 0, 0)
			piece.material_override = cloth
			last.add_child(piece)
			var swing := piece.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			swing.tween_property(piece, "rotation:y", 0.3, 0.5 + fmod(late, 0.3)).set_delay(0.0)
			swing.tween_property(piece, "rotation:y", -0.3, 0.55 + fmod(late, 0.3))
			last = piece)


## A bridge of planks between two points, with ropes to hold on to.
func bridge(from: Vector3, to: Vector3, wide := 2.0) -> void:
	var along := to - from
	var flat := Vector2(along.x, along.z).length()
	var yaw := rad_to_deg(atan2(along.x, along.z))
	var tilt := -rad_to_deg(atan2(along.y, flat))
	var long := along.length()
	solid((from + to) * 0.5 - Vector3(0, 0.12, 0), Vector3(wide, 0.24, long + 0.6), yaw, Vector3(tilt, 0, 0))
	var count := int(long / 0.55)
	for i in count + 1:
		var at := from.lerp(to, float(i) / count) - Vector3(0, 0.07, 0)
		block(at, Vector3(wide * (0.96 + 0.06 * sin(i * 2.3)), 0.12, 0.44), timber, yaw + sin(i * 1.7) * 2.0, false, Vector3(tilt, 0, 0))
	var side_way := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(wide * 0.5, 0, 0)
	for side in [-1.0, 1.0]:
		solid((from + to) * 0.5 + side_way * side + Vector3(0, 0.6, 0), Vector3(0.12, 1.3, long), yaw, Vector3(tilt, 0, 0))
		var posts := maxi(2, int(long / 4.0))
		for i in posts + 1:
			var at: Vector3 = from.lerp(to, float(i) / posts) + side_way * side
			bar(at - Vector3(0, 0.3, 0), at + Vector3(0, 1.15, 0), 0.12, timber)
			if i < posts:
				cable(at + Vector3(0, 1.1, 0), from.lerp(to, float(i + 1) / posts) + side_way * side + Vector3(0, 1.1, 0), 0.18, 0.05, Color(0.55, 0.42, 0.26))


# --- the sea --------------------------------------------------------------------------------------

func _sea() -> void:
	zone("Sea", Vector3.ZERO, 900.0)
	job(func(data: Dictionary) -> void:
		var node := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1500, 1500)
		plane.subdivide_width = 220
		plane.subdivide_depth = 220
		node.mesh = plane
		node.position = Vector3(0, SEA, 0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := ShaderMaterial.new()
		look.shader = load("res://scenes/places/shaders/cloud_sea.gdshader")
		look.set_shader_parameter("noise_tex", site._grain(false))
		node.material_override = look
		data.node.add_child(node))
	# Mountains that nobody has climbed, and isles too far to reach.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 11:
		var way := TAU * i / 11.0 + rng.randf_range(-0.2, 0.2)
		var at := Vector3(cos(way), 0, sin(way)) * rng.randf_range(260.0, 420.0) + Vector3(0, rng.randf_range(12.0, 95.0), 0)
		far_isle(at, rng.randf_range(16.0, 44.0), i)
	# Sky whales, on their long round.
	for one: Array in [[Vector3(0, 44, -20), 150.0, 240.0, 1.5, 0.0], [Vector3(10, 38, -10), 163.0, 240.0, 0.62, 0.045], [Vector3(-10, 72, 20), 210.0, 330.0, 2.1, 0.5]]:
		job(func(data: Dictionary) -> void:
			var round := Node3D.new()
			round.position = one[0]
			data.node.add_child(round)
			var whale := MeshInstance3D.new()
			whale.mesh = City._whale()
			if not _mats.has("whale"):
				_mats["whale"] = ShaderMaterial.new()
				_mats["whale"].shader = load("res://scenes/places/shaders/sky_whale.gdshader")
			whale.material_override = _mats["whale"]
			whale.position = Vector3(one[1], 0, 0)
			whale.scale = Vector3.ONE * float(one[3])
			whale.rotation_degrees = Vector3(0, 0, -8)
			whale.extra_cull_margin = 12.0
			round.add_child(whale)
			var part: float = float(OS.get_environment("LIFE_PASS")) if OS.has_environment("LIFE_PASS") else fmod(Time.get_unix_time_from_system(), one[2]) / float(one[2])
			round.rotation.y = TAU * (part + float(one[4]))
			sway(round, one[2], 6.0, 30.0))
	# Rays that dive in and out of the clouds, below the isles.
	if not ResourceLoader.exists(WORLDS + "creatures/Manta.fbx"):
		return
	for one: Array in [[126.0, 0.0, 1.0], [130.0, 0.02, 0.75], [124.0, 0.034, 0.65], [127.0, 0.52, 1.1]]: # how far out, how far round, how big
		job(func(data: Dictionary) -> void:
			var round := Node3D.new()
			round.position = Vector3(0, SEA + 0.8, 0)
			data.node.add_child(round)
			var body: Node3D = Art.place(round, WORLDS + "creatures/Manta.fbx", Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * RAY * float(one[2])), Vector3(one[0], 0, 0)))
			for player: AnimationPlayer in body.find_children("*", "AnimationPlayer", true, false):
				var swim := player.get_animation_list()[-1]
				player.get_animation(swim).loop_mode = Animation.LOOP_LINEAR
				player.play(swim, -1, 0.7)
			var part: float = float(OS.get_environment("LIFE_PASS")) if OS.has_environment("LIFE_PASS") else fmod(Time.get_unix_time_from_system(), 150.0) / 150.0
			round.rotation.y = TAU * (part + float(one[1]))
			sway(round, 150.0, 7.0, 19.0 + float(one[2]) * 4.0))


func far_isle(at: Vector3, radius: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rockface := paint(Color(0.45, 0.37, 0.34), 0.0, 0.0, 1.0)
	tube(at - Vector3(0, radius * 0.12, 0), radius, radius * 0.12, paint(Color(0.3, 0.42, 0.2), 0.0, 0.0, 1.0), 0.96, false, 11)
	tube(at - Vector3(0, radius * 0.5, 0), radius * 0.72, radius * 0.39, rockface, 1.38, false, 11)
	tube(at - Vector3(0, radius * 1.3, 0), radius * 0.22, radius * 0.82, rockface, 3.2, false, 9)
	for i in 5:
		var way := Vector2.from_angle(rng.randf() * TAU) * radius * rng.randf_range(0.2, 0.7)
		ball(at + Vector3(way.x, radius * 0.1, way.y), radius * rng.randf_range(0.1, 0.2), paint([Color(0.85, 0.42, 0.24), Color(0.36, 0.5, 0.2)][i % 2], 0.0, 0.0, 1.0))


# --- the village ----------------------------------------------------------------------------------

func _haven() -> void:
	zone("Haven", Vector3(0, 4, -18), 200.0)
	var c := on(0, -20)
	tube(c - Vector3(0, 0.4, 0), 11.0, 0.46, stone, 1.0, false, 40)
	for i in 8:
		var way := TAU * i / 8.0
		block(c + Vector3(cos(way) * 7.0, 0.07, sin(way) * 7.0), Vector3(0.35, 0.04, 6.0), brass, 90.0 - rad_to_deg(way), false)
	# The mast of the first ship that came down here, with new sails every spring.
	tube(c, 1.3, 1.1, stone, 0.9, true, 16)
	tube(c, 0.5, 26.0, timber, 0.45, true, 12)
	job(func(data: Dictionary) -> void:
		var hub := Node3D.new()
		hub.position = c + Vector3(0, 16.0, 0)
		data.node.add_child(hub)
		for i in 6:
			var arm := Node3D.new()
			arm.rotation.y = TAU * i / 6.0
			hub.add_child(arm)
			for part: Array in [[Vector3(3.4, 5.0, 0), Vector3(6.6, 0.14, 0.14), timber, 0.0], [Vector3(3.4, -4.4, 0), Vector3(6.6, 0.14, 0.14), timber, 0.0], [Vector3(6.4, 0.3, 0), Vector3(0.14, 9.6, 0.14), timber, 0.0], [Vector3(4.4, 0.3, 0.5), Vector3(4.2, 8.8, 0.05), sails[i % 4], 14.0]]:
				var piece := MeshInstance3D.new()
				piece.mesh = BoxMesh.new()
				piece.mesh.size = part[1]
				piece.position = part[0]
				piece.rotation_degrees.y = part[3]
				piece.material_override = part[2]
				arm.add_child(piece)
		sway(hub, 40.0))
	flag(c + Vector3(0, 25.6, 0), 3.4, sails[0])
	# Strings of flags from the mast to the houses.
	var homes := [[-17, -10, 3.6, 70, 0], [-22, -22, 4.2, 90, 1], [-16, -35, 3.4, 130, 2], [17, -10, 3.4, -70, 3], [23, -21, 4.4, -90, 2], [16, -36, 3.8, -140, 0], [-33, -33, 3.4, 100, 3], [35, -34, 3.6, -100, 1], [-38, -14, 3.8, 80, 2]]
	for one: Array in homes:
		home(one[0], one[1], one[2], one[3], one[4])
	for i in 6:
		var to := Vector3(homes[i][0], 6.4, homes[i][1])
		var from := c + Vector3(0, 10.0, 0)
		cable(from, to, 1.2, 0.04, Color(0.5, 0.4, 0.28))
		for k in 9:
			var t := (k + 1) / 10.0
			block(from.lerp(to, t) - Vector3(0, 1.2 * 4.0 * t * (1.0 - t) + 0.32, 0), Vector3(0.5, 0.55, 0.03), sails[(k + i) % 4], i * 60.0 + 30.0, false)
	stall(-6.5, -9.5, 0, Color(0.86, 0.32, 0.16), Color(0.95, 0.88, 0.74), [["Pickup_Jar", 0.45, 0.27], ["Plant_1", 0.25, 0.0], ["Pickup_Jar", 0.4, 0.24], ["Bush_3", 0.2, 0.0]])
	stall(6.5, -9.5, 0, Color(0.16, 0.46, 0.55), Color(0.95, 0.88, 0.74), [["Prop_Clamp", 0.8, 0.0], ["Prop_Fan_Small", 0.35, 0.0], ["Prop_Mug", 1.3, 0.0], ["Prop_Fan_Small", 0.3, 0.0]])
	for x in [-10.0, 10.0]:
		for z in [2.0, -44.0]:
			lamp(x, z, Color(1.0, 0.78, 0.5), 4.4)
	for spot in [[-28, -4], [30, -5], [-5, -48], [28, -47], [-45, -26], [47, -24], [-52, 0], [52, 2]]:
		stand(["Tree_Blob_1", "Tree_Blob_3", "Tree_Swirl_1"][absi(spot[0]) % 3], spot[0], spot[1], spot[0] * 9.0, 1.5)
		solid_round(on(spot[0], spot[1]), 0.45, 4.0)
	board("HAVEN  -  MIND THE EDGE", -16.0, 5.0, 0, Color(1.0, 0.75, 0.4), 7.0)
	person("Marit Sandoval", "F_Adventurer", on(4.4, -13.6), 160, "Wind reader", {"lines": [
		"First time? Then listen. Walk into a wind and it takes you up. Crouch and it lets you be.",
		"When you fall, hold jump and open your arms. The air here is thick as soup. You will not fall, you will only arrive somewhere else.",
		"And if you miss everything, you land in the Underland. It is dark, and it is wet, and every wind in the world begins there. So look for the stones that glow."]}, "Idle_Neutral")
	person("Teodor Bask", "M_Worker", on(-6.5, -11.4), 180, "Honey and jam", {"lines": [
		"Cloud honey. The bees go out in the morning, and they come back wet and very pleased with themselves.",
		"My brother went to the Harp to tune it. That was in spring. He sends down notes. One note, mostly. It is a B."]}, "Idle")
	person("Ines Farrow", "F_Worker", on(6.5, -11.4), 180, "Mends wings", {"lines": [
		"Everybody jumps the first day. Everybody screams. The whales do not mind.",
		"The pirates up on the Hold cut the ropes of our old bridge. Now they have the best view on Zephyr, and no jam."]}, "Idle")
	anchor("giver", on(-3.6, -12.0), 180)
	anchor("board", on(11.5, -27.5), 90)
	anchor("vendor", on(-11.0, -29.5), 270)


func _edge() -> void:
	# The jumping board at the north end, over nothing at all.
	zone("Edge", Vector3(0, 2, -62), 130.0)
	var from := on(0, -56, 0.12)
	bridge(from, Vector3(0, 1.4, -78), 2.6)
	block(Vector3(0, 1.28, -81.5), Vector3(7.0, 0.24, 7.0), timber)
	for corner in [Vector3(-3.2, 0, -84.7), Vector3(3.2, 0, -84.7), Vector3(-3.2, 0, -78.3), Vector3(3.2, 0, -78.3)]:
		bar(corner + Vector3(0, -16, 0), corner + Vector3(0, 1.4, 0), 0.4, timber)
	for x in [-3.3, 3.3]:
		bar(Vector3(x, 1.4, -78.3), Vector3(x, 5.2, -78.3), 0.2, timber)
		flag(Vector3(x, 5.0, -78.3), 1.5, sails[0 if x < 0.0 else 2], x)
	bar(Vector3(-3.3, 4.6, -78.3), Vector3(3.3, 4.6, -78.3), 0.16, timber)
	block(Vector3(0, 4.0, -78.3), Vector3(5.4, 0.9, 0.12), timber, 0, false)
	sign_text("HOLD JUMP TO GLIDE", Vector3(0, 4.0, -78.2), 0, 0.46, Color(1.0, 0.8, 0.45))
	light(Vector3(0, 3.4, -80), Color(1.0, 0.75, 0.45), 1.6, 8.0, false, true)


# --- the winds ------------------------------------------------------------------------------------

func _winds() -> void:
	wind("Porch", 0, -92, 40, 5.0) # off the jumping board: to the Harp, the Orchard and, for the brave, the Hold
	wind("Mill", -84, -14, 26)
	wind("East", 84, -28, 46)
	wind("Rest", 101, 22, 76) # from the Rest to the Needle
	wind("Falls", -80, 62, 34)
	wind("Harp", -30, -118, 56) # from the Harp to the Hold
	wind("Home", 24, 86, 14, 5.0) # the way back up to the pads
	wind("Return", 66, 56, 13)


# --- isles --------------------------------------------------------------------------------------

func _orchard() -> void:
	isle("Orchard", ORCHARD, 18.0, 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9:
		var way := TAU * i / 9.0
		var at := ORCHARD + Vector3(cos(way), 0, sin(way)) * (8.0 + (i % 2) * 3.4)
		tube(at, 0.28, 2.6, timber, 0.6, true, 8)
		for k in 6:
			puff(at + Vector3(rng.randf_range(-1.2, 1.2), 3.1 + rng.randf_range(-0.5, 0.9), rng.randf_range(-1.2, 1.2)), rng.randf_range(0.8, 1.25), paint(Color(0.3, 0.5, 0.16).lerp(Color(0.5, 0.58, 0.2), rng.randf()), 0.0, 0.0, 0.95))
		for k in 7:
			puff(at + Vector3(rng.randf_range(-1.8, 1.8), rng.randf_range(2.0, 4.2), rng.randf_range(-1.8, 1.8)), 0.17, paint(Color(1.0, 0.62, 0.15), 0.9))
	for i in 5: # beehives
		var at := ORCHARD + Vector3(-3.6 + i * 1.8, 0, 2.6 - absf(i - 2.0) * 0.6)
		tube(at, 0.1, 0.6, timber, 1.0, false, 6)
		tube(at + Vector3(0, 0.6, 0), 0.5, 0.8, paint(Color(0.86, 0.62, 0.26), 0.0, 0.0, 0.9), 0.55, false, 12)
		solid_round(at, 0.5, 1.3)
	motes(ORCHARD + Vector3(0, 1.8, 1.0), Vector3(12, 2.4, 9), 60, Color(1.0, 0.8, 0.2, 1.0), 0.05, 0.2, 1.6, 1.4, 5.0)
	person("Halla Bask", "F_Casual", ORCHARD + Vector3(2.8, 0, -2.4), 20, "Keeps the bees", {"lines": [
		"They fly down through the clouds. They come back with pollen from something that glows. I have never dared to ask what.",
		"An isle has a root, like a tooth. Put your ear on the ground. That is not the wind. That is something turning."]}, "Idle")
	cache("HoneyStore", ORCHARD + Vector3(-6.0, 0, -5.2), 40, "Open the honey store", [["ration_pack", 7], ["repair_kit", 1], ["wood_plank", 8]])
	anchor("zep_orchard", ORCHARD + Vector3(0, 0, 6.6), 0)


func _harp() -> void:
	isle("Harp", HARP, 21.0, 8)
	# Two horns of brass with strings between them that the wind plays.
	for side in [-1.0, 1.0]:
		var last := HARP + Vector3(side * 7.0, -0.5, -3.0)
		for i in 9:
			var t := (i + 1) / 9.0
			var next := HARP + Vector3(side * (7.0 + 5.0 * sin(t * PI * 0.8)), 23.0 * t, -3.0 - 2.0 * t)
			bar(last, next, 1.5 * (1.0 - t * 0.7), brass)
			last = next
		solid_round(HARP + Vector3(side * 7.3, 0, -3.0), 1.1, 6.0)
	bar(HARP + Vector3(-9.8, 21.5, -4.9), HARP + Vector3(9.8, 21.5, -4.9), 0.5, brass)
	block(HARP + Vector3(0, 0.35, -3.0), Vector3(14.0, 0.7, 2.2), stone)
	for i in 13:
		var x := -6.0 + i
		bar(HARP + Vector3(x, 0.7, -3.0), HARP + Vector3(x * 1.4, 21.4, -4.9), 0.05, paint(Color(1.0, 0.9, 0.6), 1.8))
	light(HARP + Vector3(0, 5.0, -1.0), Color(1.0, 0.82, 0.5), 2.0, 16.0)
	hum("spaceEngineSmall_002", HARP + Vector3(0, 5, -3), -14.0, 40.0, 1.6)
	for i in 10: # a ring of seats
		var way := PI * (i + 0.5) / 10.0
		var at := HARP + Vector3(cos(way) * 12.0, 0, -1.0 + sin(way) * 11.0)
		if i in [4, 5]:
			continue
		block(at + Vector3(0, 0.28, 0), Vector3(2.4, 0.56, 0.8), stone, 90.0 - rad_to_deg(way))
	person("Lorne Bask", "M_Farmer", HARP + Vector3(3.2, 0, 1.4), 200, "Tuning the Harp", {"lines": [
		"She plays by herself. I only loosen what she tightens.",
		"There is a pattern in it. Thirteen strings, and one of them never sounds. I took it down and weighed it. It is not brass. It is not anything.",
		"Whoever built this did not build it for music. It is a gauge. It tells you if the isles are sinking. They are, by the way. A finger every hundred years."]}, "Interact")
	cache("TunersCase", HARP + Vector3(-9.6, 0, 6.0), 130, "Open the tuner's case", [["copper_wire", 14], ["copper_coil", 4], ["circuit_board", 3]])
	anchor("zep_harp", HARP + Vector3(0, 0, 8.0), 0)


func _mills() -> void:
	isle("Mills", MILLS, 16.0, 13)
	for one: Array in [[-6.0, -5.0, 13.0, 6.0, 5.0], [5.0, -7.0, 10.0, 5.0, 3.6], [-2.0, 7.0, 15.0, 7.0, 6.5]]:
		mill(MILLS + Vector3(one[0], 0, one[1]), one[2], one[3], 100.0, one[4])
	bar(MILLS + Vector3(-6, 0.6, -5), MILLS + Vector3(5, 0.6, -7), 0.24, brass)
	prop("Prop_Crate", MILLS + Vector3(5.4, 0, 2.4), 20)
	prop("Prop_Barrel1", MILLS + Vector3(7.0, 0, 1.0), 0)
	person("Oren", "M_Punk", MILLS + Vector3(4.0, 0, 0.4), 60, "Oils the mills", {"lines": [
		"Three mills, and none of them grinds anything. They turn, and somewhere below us something else turns with them. I just keep them happy.",
		"I dropped a spanner off the edge once. I counted. I never heard it land. An hour later it came up again, on the wind."]}, "Idle")
	cache("OilStore", MILLS + Vector3(-8.6, 0, 2.6), 90, "Open the oil store", [["steel_component", 5], ["fastener", 12], ["repair_kit", 1]])
	anchor("zep_mills", MILLS + Vector3(6.4, 0, -1.6), 90)


func mill(foot: Vector3, tall: float, reach: float, yaw: float, seconds: float) -> void:
	tube(foot - Vector3(0, 0.5, 0), 1.9, tall + 0.5, plaster, 0.55, true, 14)
	tube(foot + Vector3(0, tall, 0), 1.4, 1.5, sails[0], 0.05, false, 12)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	job(func(data: Dictionary) -> void:
		var hub := Node3D.new()
		hub.transform = Transform3D(turn, foot + Vector3(0, tall - 0.8, 0) + turn * Vector3(0, 0, 1.7))
		data.node.add_child(hub)
		var spin := Node3D.new()
		hub.add_child(spin)
		for i in 5:
			var arm := Node3D.new()
			arm.rotation.z = TAU * i / 5.0
			spin.add_child(arm)
			for part: Array in [[Vector3(0, reach * 0.5, 0), Vector3(0.14, reach, 0.14), timber], [Vector3(0.6, reach * 0.6, 0), Vector3(1.1, reach * 0.72, 0.05), sails[1 + i % 3]]]:
				var piece := MeshInstance3D.new()
				piece.mesh = BoxMesh.new()
				piece.mesh.size = part[1]
				piece.position = part[0]
				piece.material_override = part[2]
				arm.add_child(piece)
		spin.create_tween().set_loops().tween_property(spin, "rotation:z", TAU, seconds).as_relative())


func _rest() -> void:
	isle("Rest", REST, 14.0, 21)
	# A platform for people who watch the whales.
	tube(REST + Vector3(0, 0, -4), 4.6, 0.3, timber, 1.0, true, 20)
	home_tent(REST + Vector3(-5.0, 0, 5.0), 200)
	for i in 3:
		block(REST + Vector3(-2.4 + i * 2.4, 0.55, -3.2), Vector3(1.8, 0.1, 0.6), timber)
		block(REST + Vector3(-2.4 + i * 2.4, 0.42, -3.2), Vector3(1.4, 0.25, 0.3), stone, 0, false)
	bar(REST + Vector3(3.4, 0.3, -6.4), REST + Vector3(3.4, 1.5, -6.4), 0.12, brass)
	bar(REST + Vector3(3.2, 1.4, -6.0), REST + Vector3(3.8, 1.9, -7.2), 0.2, brass)
	person("Captain Isaura Quill", "F_Soldier", REST + Vector3(0.6, 0.3, -5.6), 0, "Watches the whales", {"lines": [
		"The big one is called Tuesday. She comes round every four minutes, and she is never late. The little one is always late.",
		"I hunted them once. Then I heard one sing the name of my ship. I sold the harpoon and bought the chair.",
		"From here the wind goes up to the Needle. There is a nest on it. I have not been. My knees have, in dreams."]}, "Idle_Neutral")
	cache("CaptainsLocker", REST + Vector3(4.8, 0, 4.4), -130, "Open the captain's locker", [["ammo_rifle", 50], ["steel_component", 4], ["ration_pack", 3]])
	anchor("zep_rest", REST + Vector3(-1.4, 0, 2.0), 0)


func home_tent(at: Vector3, yaw: float) -> void:
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	for side in [-1.0, 1.0]:
		block(at + turn * Vector3(side * 1.0, 1.05, 0), Vector3(0.05, 2.7, 3.6), sails[1 if side < 0.0 else 3], yaw, false, Vector3(0, 0, side * 42.0))
	bar(at + turn * Vector3(0, 2.0, -2.0), at + turn * Vector3(0, 2.0, 2.0), 0.1, timber)
	solid(at + Vector3(0, 0.7, 0), Vector3(2.0, 1.4, 3.2), yaw)
	light(at + turn * Vector3(0, 1.0, 2.6), Color(1.0, 0.7, 0.4), 1.6, 7.0)


func _hold() -> void:
	isle("Hold", HOLD, 17.0, 34)
	# A pirate ship that ran out of sky.
	art("Imperial", pose(HOLD + Vector3(-4.0, 3.2, -7.0), 62, 1.6, Vector3(0, 0, 9)), Color(0.55, 0.42, 0.4))
	solid(HOLD + Vector3(-4.0, 2.4, -7.0), Vector3(6.0, 5.0, 11.0), 62)
	for i in 9:
		var way := TAU * i / 9.0 + 0.4
		if i in [2, 3]:
			continue
		block(HOLD + Vector3(cos(way) * 12.6, 1.0, sin(way) * 12.6), Vector3(5.0, 2.2, 0.4), timber, 90.0 - rad_to_deg(way), true, Vector3(0, 0, (i % 3 - 1) * 4.0))
	bar(HOLD + Vector3(6, 0, -6), HOLD + Vector3(6, 9, -6), 0.3, timber)
	flag(HOLD + Vector3(6, 8.4, -6), 3.6, paint(Color(0.09, 0.07, 0.08), 0.0, 0.0, 0.9))
	tube(HOLD + Vector3(1.5, 0, 1.0), 0.6, 0.5, stone, 1.0, true, 10)
	light(HOLD + Vector3(1.5, 1.4, 1.0), Color(1.0, 0.5, 0.2), 2.6, 11.0)
	motes(HOLD + Vector3(1.5, 0.9, 1.0), Vector3(0.5, 0.4, 0.5), 18, Color(1.0, 0.5, 0.15, 1.0), 0.09, 1.2, 0.4, 5.0, 1.3)
	camp("SkyHold", HOLD + Vector3(1.0, 0.4, 1.5), ["raider", "raider_gunner", "raider_gunner", "raider:elite"], 10, 6.0)
	cache("StolenJam", HOLD + Vector3(7.4, 0, -3.0), -60, "Open the crate of stolen jam", [["ration_pack", 9], ["steel_component", 7], ["circuit_board", 5], ["ammo_rifle", 60]])
	anchor("zep_hold", HOLD + Vector3(7.6, 0, 7.6), 200)


func _needle() -> void:
	isle("Needle", NEEDLE, 9.0, 55, 2.6)
	# A nest as wide as a room.
	for i in 40:
		var way := TAU * i / 20.0
		var out := 3.6 + (i % 3) * 0.3
		var at := NEEDLE + Vector3(cos(way) * out, 0.3 + (i / 20) * 0.42, sin(way) * out)
		bar(at + Vector3(sin(way) * -1.3, 0.1, cos(way) * 1.3), at + Vector3(sin(way) * 1.3, 0.15 * sin(i * 3.0), -cos(way) * 1.3), 0.2, timber)
	for i in 12:
		var way := TAU * i / 12.0
		if i == 5:
			continue
		solid(NEEDLE + Vector3(cos(way) * 3.8, 0.4, sin(way) * 3.8), Vector3(2.0, 0.9, 0.7), 90.0 - rad_to_deg(way))
	for i in 3:
		var at := NEEDLE + Vector3([-1.0, 0.9, 0.1][i], 0.55, [0.2, 0.5, -1.0][i])
		job(func(data: Dictionary) -> void: _shape(data, "ball", paint([Color(0.55, 0.75, 0.85), Color(0.6, 0.8, 0.85), Color(0.95, 0.75, 0.45)][i], [0.12, 0.12, 0.9][i], 0.0, 0.35), pose(at, i * 40.0, 1.0, Vector3(12, 0, 8)) * Transform3D(Basis.from_scale(Vector3(0.55, 0.75, 0.55)), Vector3.ZERO)))
		solid_round(at - Vector3(0, 0.5, 0), 0.5, 1.1)
	light(NEEDLE + Vector3(0.1, 1.2, -1.0), Color(1.0, 0.75, 0.4), 1.6, 6.0)
	cache("NestTreasure", NEEDLE + Vector3(1.9, 0, -1.4), -50, "Look at what the bird has collected", [["circuit_board", 8], ["copper_coil", 6], ["machine_frame", 1], ["repair_kit", 3]])
	anchor("zep_needle", NEEDLE + Vector3(-1.8, 0, 1.9), 0)


func _falls() -> void:
	isle("Falls", FALLS, 17.0, 89)
	water(FALLS + Vector3(2.0, 0.06, 1.0), 6.2, Color(0.16, 0.42, 0.46), 0.08)
	ring(FALLS + Vector3(2.0, 0.04, 1.0), 6.4, 0.5, stone)
	for i in 7:
		_pave_water(FALLS + Vector3(8.0 + i * 1.4, 0.05, 1.0 + sin(i * 0.9) * 0.6))
	# The stream goes over the edge and never gets to the ground.
	motes(FALLS + Vector3(18.2, -9.0, 1.0), Vector3(1.6, 14.0, 2.6), 260, Color(0.9, 0.97, 1.0, 0.75), 0.34, -9.0, 0.2, 0.0, 1.8)
	motes(FALLS + Vector3(18.4, -20.0, 1.0), Vector3(4.0, 8.0, 5.0), 60, Color(0.95, 0.97, 1.0, 0.35), 1.6, -3.0, 0.5, 0.0, 3.0)
	hum("spaceEngineSmall_002", FALLS + Vector3(17, 0, 1), -16.0, 26.0, 2.4)
	for i in 6:
		var way := TAU * i / 6.0 + 1.0
		var at := FALLS + Vector3(cos(way), 0, sin(way)) * 11.5
		if at.x > FALLS.x + 7.0:
			continue
		art(["Tree_Swirl_1", "Tree_Swirl_2", "Tree_Spiral_1"][i % 3], pose(at, i * 70.0, 1.3))
		solid_round(at, 0.45, 4.0)
	# Somebody lived here before anybody lived here.
	for i in 5:
		var way := PI * 0.75 + i * 0.26
		var at := FALLS + Vector3(cos(way) * 8.6, 0, sin(way) * 8.6)
		tube(at, 0.55, 3.8 - (i % 2) * 1.6, stone, 0.86, true, 10)
	block(FALLS + Vector3(-7.4, 0.6, 1.0), Vector3(1.6, 1.2, 2.6), stone, 12)
	block(FALLS + Vector3(-7.4, 1.24, 1.0), Vector3(1.2, 0.05, 2.0), paint(Color(0.5, 0.95, 1.0), 1.8), 12, false)
	light(FALLS + Vector3(-7.0, 2.0, 1.0), Color(0.5, 0.95, 1.0), 1.4, 7.0)
	sign_text("| | | | | | | | | | | | .", FALLS + Vector3(-6.59, 0.62, 0.83), 102, 0.22, Color(0.5, 0.95, 1.0))
	person("Sister Alba", "F_SciFi", FALLS + Vector3(-3.6, 0, 6.4), 150, "Counts the drops", {"lines": [
		"The water comes out of the stone. The stone gets it from the clouds. The clouds get it from the water. I have been trying to find the beginning for nine years.",
		"Twelve marks and a dot. It is on every isle, if you dig. Twelve that hold, one that listens. You have been to the Harp? Then you know which one is quiet."]}, "Idle_Neutral")
	cache("PilgrimsBowl", FALLS + Vector3(-9.4, 0, -4.2), 60, "Look into the pilgrim's box", [["ration_pack", 3], ["cobalt_ore", 6], ["copper_coil", 3]])
	anchor("zep_falls", FALLS + Vector3(-3.0, 0, -5.4), 300)


func _pave_water(at: Vector3) -> void:
	water(at, 1.2, Color(0.16, 0.42, 0.46), 0.08)


# --- under the clouds -------------------------------------------------------------------------------

func _underland() -> void:
	zone("Underland", Vector3(0, -12, 0), 260.0)
	# Rods that somebody put up to feed on the lightning.
	var glow := Color(0.45, 0.75, 1.0)
	for spot in [[-60, -92], [44, -112], [96, -60], [-104, 14], [-52, 88], [56, 96], [104, 40]]:
		var foot := on(spot[0], spot[1])
		tube(foot - Vector3(0, 0.5, 0), 1.1, 1.3, stone, 0.8, true, 10)
		bar(foot, foot + Vector3(0, 7.4, 0), 0.26, brass)
		for i in 4:
			ring(foot + Vector3(0, 2.4 + i * 1.3, 0), 0.75 - i * 0.1, 0.1, paint(glow, 3.0))
		light(foot + Vector3(0, 4.4, 0), glow, 3.4, 20.0)
		clear(spot[0], spot[1], 4.0)
	# Things that glow for the bees.
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for i in 46:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(84.0, 122.0)
		var foot := on(way.x, way.y)
		if foot.y > -9.0:
			continue
		var color: Color = [Color(1.0, 0.55, 0.2), Color(0.35, 1.0, 0.75), Color(0.85, 0.5, 1.0)][i % 3]
		for k in 3:
			var at := foot + Vector3(rng.randf_range(-1.1, 1.1), 0, rng.randf_range(-1.1, 1.1))
			var tall := rng.randf_range(0.6, 2.4)
			tube(at - Vector3(0, 0.2, 0), 0.07, tall + 0.2, paint(Color(0.5, 0.48, 0.42)), 0.7, false, 6)
			tube(at + Vector3(0, tall - 0.1, 0), 0.2 + tall * 0.22, 0.3, paint(color, 1.7), 0.25, false, 10)
		if i % 3 == 0:
			light(foot + Vector3(0, 1.6, 0), color, 2.0, 9.0)
	# A liner that came down in the first storm anybody wrote about.
	var ship := on(-14, 106)
	var skinned := weathered(Color(0.32, 0.33, 0.36), Color(0.3, 0.18, 0.12), 0.5, 0.6, 0.1)
	skin(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.09), ship + Vector3(0, 1.2, 0)), [[-22.0, 0.6, 0.8, 2.0], [-17.0, 2.8, 3.2, 1.0], [-8.0, 4.4, 5.0, 0.4], [4.0, 4.6, 5.4, 0.0], [14.0, 3.6, 4.2, -0.3], [21.0, 1.8, 2.4, -0.6]], -10, 190, 18, skinned, 0.22, 12)
	light(ship + Vector3(0, 2.4, 0), Color(1.0, 0.45, 0.2), 3.0, 14.0)
	motes(ship + Vector3(0, 2.0, 0), Vector3(14, 3, 8), 30, Color(1.0, 0.7, 0.4, 0.7), 0.05, 0.1, 0.3, 1.2, 7.0)
	clear(-14, 106, 24.0)
	cache("PursersSafe", ship + Vector3(1.5, 0.1, 0.4), 60, "Open the purser's safe", [["circuit_board", 6], ["steel_component", 6], ["copper_coil", 5], ["ammo_rifle", 50]])
	anchor("zep_liner", on(6, 112, 0.05), 60)
	clear(96, -96, 14.0)
	camp("StormBrood", on(-84, -78, 0.4), ["gnasher", "drifter_moth", "gnasher"], 9, 7.0)
	camp("Undertow", on(94, -92, 0.4), ["drifter_moth", "drifter_moth", "gnasher:elite"], 10, 8.0)
	for spot in [[-96, -84], [86, -84], [-70, 96]]:
		resource("copper_deposit", on(spot[0], spot[1]), spot[0])
	# The way in to what turns.
	var gate := on(64, 104)
	clear(64, 104, 12.0)
	block(gate + Vector3(0, 2.6, 2.0), Vector3(10.0, 6.4, 3.0), stone)
	block(gate + Vector3(0, 1.6, 0.44), Vector3(3.2, 3.6, 0.2), paint(Color(0.02, 0.025, 0.03)), 0, false)
	for side in [-1.0, 1.0]:
		tube(gate + Vector3(side * 2.4, -0.5, -0.4), 0.6, 5.8, stone, 0.86, true, 12)
	for i in 13:
		block(gate + Vector3(-3.6 + i * 0.6, 4.7, 0.46), Vector3(0.12, 0.7 if i < 12 else 0.14, 0.08), paint(Color(0.5, 0.95, 1.0), 3.0), 0, false)
	light(gate + Vector3(0, 3.0, -2.6), Color(0.5, 0.95, 1.0), 3.0, 13.0)
	passage("RootGate", gate + Vector3(0, 1.4, -0.1), "Go in to where the turning comes from", HEART + Vector3(0, 0.15, 13.0), 0.0, Vector3(3.0, 3.0, 0.8), 0.0)
	person("Vesna Pike", "F_Punk", on(68.8, 100.6), 30, "Lives down here", {"lines": [
		"You fell. They always fall. Sit by the light a minute, it passes.",
		"Up there they think the isles float. Nothing floats. Something is holding them, and I sleep next to its door.",
		"The wind behind the village mesa puts you back by the ships. Look for the stones."]}, "Idle_Neutral")
	anchor("zep_underland", on(59.4, 99.6, 0.1), 0)


## A room round a machine that has held up thirteen isles since before there were people. Twelve arms push; one listens.
func _heart() -> void:
	zone("Heart", HEART + Vector3(0, 4, 0), 60.0)
	var sides := 13
	var dark := weathered(Color(0.2, 0.2, 0.23), Color(0.13, 0.12, 0.13), 0.2, 0.6, 0.1)
	var blue := Color(0.5, 0.95, 1.0)
	tube(HEART - Vector3(0, 0.5, 0), 17.0, 0.5, dark, 1.0, true, 40)
	tube(HEART + Vector3(0, 12.0, 0), 17.0, 0.5, dark, 1.0, true, 40)
	for i in sides:
		var way := TAU * i / sides + PI * 0.5
		var out := Vector3(cos(way), 0, sin(way))
		var yaw := 90.0 - rad_to_deg(way)
		block(HEART + out * 16.0 + Vector3(0, 6, 0), Vector3(8.0, 12.4, 0.6), dark, yaw)
		var side := Vector3(-out.z, 0, out.x) * 3.75
		tube(HEART + out * 15.2 + side, 0.5, 12.0, stone, 0.9, true, 10)
		if i == 0:
			continue # the way in
		# An arm for each isle.
		var live := i != 7
		var color := blue if live else Color(1.0, 0.55, 0.25)
		block(HEART + out * 13.6 + Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 1.6), stone, yaw)
		block(HEART + out * 13.0 + Vector3(0, 1.24, 0), Vector3(0.9, 0.06, 0.9), paint(color, 2.6), yaw, false)
		bar(HEART + out * 13.6 + Vector3(0, 1.2, 0), HEART + out * 9.0 + Vector3(0, 7.6, 0), 0.4, brass)
		bar(HEART + out * 9.0 + Vector3(0, 7.6, 0), HEART + out * 4.4 + Vector3(0, 5.2, 0), 0.26, brass)
		ball(HEART + out * 9.0 + Vector3(0, 7.6, 0), 0.45, paint(color, 2.4 if live else 0.6))
		if i % 3 == 0 or not live:
			light(HEART + out * 12.0 + Vector3(0, 2.6, 0), color, 1.8, 8.0)
	# What they hold: a core with rings that turn round it.
	tube(HEART, 3.0, 0.8, stone, 0.9, true, 26)
	job(func(data: Dictionary) -> void:
		var core := MeshInstance3D.new()
		core.mesh = SphereMesh.new()
		core.mesh.radius = 1.5
		core.mesh.height = 3.0
		core.position = HEART + Vector3(0, 4.6, 0)
		core.material_override = City._holo(blue, 2.4)
		data.node.add_child(core)
		sway(core, 12.0, 0.4, 5.0)
		for i in 3:
			var hoop := MeshInstance3D.new()
			hoop.mesh = TorusMesh.new()
			hoop.mesh.outer_radius = 2.3 + i * 0.75
			hoop.mesh.inner_radius = 2.12 + i * 0.75
			hoop.position = HEART + Vector3(0, 4.6, 0)
			hoop.rotation_degrees = Vector3(20 + i * 35, 0, i * 25)
			hoop.material_override = brass
			data.node.add_child(hoop)
			sway(hoop, [9.0, -14.0, 21.0][i])
		var probe := ReflectionProbe.new()
		probe.position = HEART + Vector3(0, 6, 0)
		probe.size = Vector3(35, 13, 35)
		probe.interior = true
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = Color(0.45, 0.6, 0.75)
		probe.ambient_color_energy = 0.5
		data.node.add_child(probe))
	light(HEART + Vector3(0, 4.6, 0), blue, 5.0, 18.0, true)
	hum("spaceEngineSmall_002", HEART + Vector3(0, 4, 0), -6.0, 34.0, 0.35)
	motes(HEART + Vector3(0, 5, 0), Vector3(20, 9, 20), 80, Color(0.6, 0.95, 1.0, 0.8), 0.05, 0.5, 0.2, 2.0, 7.0)
	block(HEART + Vector3(0, 1.6, 15.6), Vector3(3.4, 3.4, 0.2), paint(Color(0.02, 0.025, 0.03)), 0, false)
	passage("RootGateBack", HEART + Vector3(0, 1.4, 15.3), "Back out into the storm", on(64, 104) + Vector3(0, 0.2, -3.6), 0.0, Vector3(3.2, 2.8, 0.8))
	cache("ListenersGift", HEART + Vector3(cos(TAU * 7.0 / 13.0 + PI * 0.5) * 11.6, 0, sin(TAU * 7.0 / 13.0 + PI * 0.5) * 11.6), 0, "Take what the quiet arm has kept", [["machine_frame", 1], ["circuit_board", 10], ["steel_component", 8], ["copper_coil", 6]])
	anchor("zep_heart", HEART + Vector3(3.4, 0, 7.0), 30)


func _life() -> void:
	walker("F_Casual", [[-8.0, -6.0, 5], [-10.4, -20.0, 6], [-9.0, -29.0, 4], [0.0, -33.0, 7], [10.0, -28.0, 5], [10.6, -18.0], [7.6, -6.5, 7, "Interact", 0]])
	walker("M_Farmer", [[0.0, 4.0, 6], [0.4, -7.6, 5], [11.6, -14.6], [12.0, -26.0, 6], [27.0, -30.0, 6], [27.5, -42.0], [8.0, -42.0, 7]])
	walker("M_Adventurer", [[-24.0, 4.0, 8], [-9.0, 2.0, 4], [22.0, 4.0, 9], [4.0, 6.0]])
	walker("F_Punk", [[0.0, -46.0, 5], [0.0, -53.0, 9, "Idle_Neutral", 0], [-11.0, -42.0, 5], [-26.0, -41.0, 6], [-11.4, -40.0]])
	critters("puff", -4, -38, 3, 14.0, Color(0.95, 0.93, 0.88), Color(0.95, 0.6, 0.3), 0.8, 0.9, 5.0)
	animals("Alpaca", -4, -38, 4, 12.0, 0.31)
	critters("puff", 40, -12, 4, 12.0, Color(0.95, 0.93, 0.88), Color(0.95, 0.6, 0.3), 0.8, 0.9, 5.0)
	flock(Vector3(0, 30, -30), 14, 70.0, 1.3, Color(0.95, 0.95, 0.92), "gull", 10.0, 6.0)
	flock(Vector3(70, 26, -80), 9, 40.0, 1.0, Color(0.95, 0.6, 0.35), "gull", 9.0, 8.0)
	flight("Dispatcher", Vector3(-460, 90, 120), Vector3(460, 110, -60), 140.0, 40.0, 30.0, 2.4)
	sky = {"sound": "wind", "every": 520.0, "lasts": 120.0, "offset": 150.0, "wind": Vector3(9, 0.8, -4), "color": Color(1.0, 0.97, 0.9, 0.7), "grains": 700, "grain": Vector2(0.05, 0.05), "glow": 1.0, "thick": 1.5, "always": 0.12,
		"under": {"y": SEA, "fog": Color(0.07, 0.09, 0.13), "thick": 0.017, "light": 0.05, "ambient": 0.95, "ambient_color": Color(0.36, 0.45, 0.62)}}
