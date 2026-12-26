extends Node3D

## Base for the hand-made content of a landing site (scenes/places/<site>.tscn).
##
## Override _build(). Everything solid or usable is made at once, the same way on the server and on
## every client. Art is only recorded, and is made on clients when the camera first comes near.
## Pieces that never move are drawn together in batches, one batch per model and zone.

const Solids = preload("res://scenes/places/solids.gd")
const Art = preload("res://game/art.gd")
const Passage = preload("res://scenes/places/passage.gd")
const Resident = preload("res://scenes/places/resident.gd")
const Cavern = preload("res://scenes/places/cavern.gd")
const RESOURCE := preload("res://scenes/world/resource_node.tscn")
const STORAGE := preload("res://scenes/interact/storage_container.tscn")
const ENCOUNTER := "res://scenes/enemies/encounter.gd"
const WORLDS := "res://assets/scifi_runtime/worlds/"

const CELL := 4.0
const STOREY := 5.0
const TURN := {"W": 0.0, "N": -90.0, "E": 180.0, "S": 90.0}
const OUT := {"W": Vector3(-1, 0, 0), "N": Vector3(0, 0, -1), "E": Vector3(1, 0, 0), "S": Vector3(0, 0, 1)}
## Milliseconds of art made per frame while a zone fills in.
const AT_ONCE := 6 ## Kinds of models that a zone starts to draw in one frame.
const BUDGET_MS := 7

## Box sizes of models that get in the way: size, and the height of the middle.
## Pieces that block the way. Their true outlines are in piece_solids.gd, made from this list by
## tools/world/bake_piece_solids.gd. The size here counts only for a piece that has no outline there.
const SOLID := {
	"Prop_Crate": Vector3(1.6, 1.5, 1.5), "Prop_Crate_Large": Vector3(3.5, 1.5, 1.5), "Prop_Crate_Tarp": Vector3(1.7, 1.6, 1.7),
	"Prop_Crate_Tarp_Large": Vector3(3.2, 1.6, 1.7), "Prop_Desk_L": Vector3(2.2, 0.9, 2.2), "Prop_Desk_Large": Vector3(4.0, 1.0, 2.0),
	"Prop_Chair": Vector3(1.1, 1.6, 0.9),
	"Prop_Desk_Medium": Vector3(2.8, 0.9, 1.0), "Prop_Desk_Small": Vector3(2.1, 0.9, 1.0), "Prop_Barrel1": Vector3(0.7, 1.1, 0.6),
	"Prop_Barrel2_Closed": Vector3(0.5, 0.8, 0.5), "Prop_Locker": Vector3(1.0, 2.7, 0.5), "Prop_GunRack": Vector3(1.2, 1.3, 0.9),
	"Prop_Shelves_WideTall": Vector3(2.0, 2.7, 0.5), "Prop_Shelves_ThinTall": Vector3(1.4, 2.7, 0.5), "Prop_Shelves_WideShort": Vector3(2.0, 1.2, 0.5),
	"Prop_Shelves_ThinShort": Vector3(1.4, 1.2, 0.5), "Prop_Computer": Vector3(0.7, 1.4, 0.6), "Prop_Barrel_Large": Vector3(0.5, 1.1, 0.5),
	"Prop_Pod": Vector3(2.0, 4.1, 2.0), "Prop_Pod_Short": Vector3(2.0, 3.4, 2.0), "Prop_SatelliteDish": Vector3(0.6, 5.8, 0.6),
	"Column_Hollow": Vector3(0.9, 5.0, 0.9), "Column_Pipes": Vector3(0.8, 5.0, 0.8), "Column_Large_Straight": Vector3(1.4, 5.0, 1.4),
	"Column_MetalSupport": Vector3(0.6, 5.0, 0.6), "Column_Round": Vector3(0.7, 5.0, 0.7),
	"Base_Large": Vector3(7.6, 5.0, 7.6), "GeodesicDome": Vector3(7.6, 5.3, 7.6), "House_Cylinder": Vector3(4.2, 4.3, 4.2),
	"House_Single": Vector3(3.6, 4.0, 3.6), "House_Open": Vector3(3.6, 4.0, 3.6), "SolarPanel_Ground": Vector3(1.3, 1.1, 1.7),
	"SolarPanel_Structure": Vector3(4.0, 2.0, 4.0), "Rover_1": Vector3(3.6, 3.4, 5.0), "Rover_2": Vector3(3.6, 3.4, 6.4), "Rover_Round": Vector3(4.0, 4.0, 3.6),
}

## Heights of the boards and tops one can put things on. tests/run_clip_tests.gd compares them with the models.
const TOPS := {
	"Prop_Shelves_WideTall": [0.48, 1.21, 1.94], "Prop_Shelves_ThinTall": [0.48, 1.21, 1.94], "Prop_Shelves_WideShort": [0.48, 1.21], "Prop_Shelves_ThinShort": [0.48, 1.21],
	"Prop_Desk_L": [0.94], "Prop_Desk_Large": [0.99], "Prop_Desk_Medium": [0.94], "Prop_Desk_Small": [0.94],
}
## Things that lie on furniture. Whoever stands in a shelf or on a desk is put down on the nearest board of it.
const LOOSE := ["Prop_Mug", "Prop_Screen", "Prop_Ammo_Closed", "Prop_Ammo_Small", "Prop_Mine", "Prop_Barrel2_Closed", "Prop_HealthPack_Tube", "Prop_Syringe", "Prop_Clamp", "Pickup_Jar"]
const ROCKS := ["Rock_1", "Rock_2", "Rock_3", "Rock_4", "Rock_Large_1", "Rock_Large_2", "Rock_Large_3", "Rock_Big_1", "Rock_Big_2", "Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3", "Rock_Medium_4"]
const STONES := "res://assets/scifi_runtime/nature/"

var site: Node3D
var headless := true
var _zones := {} # name -> {node, at, reach, jobs, batches}
var _zone := ""
var shells := [] ## Every building that can be walked into: {box, zone}.
var stalls := [] ## Where the market stalls stand: {at, yaw}. Nothing big may stand in one.
var _ways := [] ## The lintels over doors into a hall. A sign there has 3.7 m.
var _solids: StaticBody3D
var _names := {}
var _look := 0.0
## What life.gd moves about. Filled in by walker(), critters(), flock() and weather().
var walkers: Array[Dictionary] = []
var herds: Array[Dictionary] = []
var flocks: Array[Dictionary] = []
var flights: Array[Dictionary] = []
var geysers: Array[Dictionary] = []
var beasts: Array[Dictionary] = []
var by_night: Array = [] ## [thing, property, by day, by night], for lamps and lights in the sky
var sky := {}
static var _templates := {}
static var _paints := {}


const WaterPool = preload("res://scenes/world/water_pool.gd")
## How far outside a zone its models start loading.
const AHEAD := 80.0
static var _kept := {} # path -> model that has been loaded
static var _paths := {} # piece -> path
static var _fetch_frame := -1
static var _fetch_until := 0 # shared by every place and person, in milliseconds


func _ready() -> void:
	site = get_parent() as Node3D
	headless = DisplayServer.get_name() == "headless" and not OS.has_environment("ALL_ART") and not has_meta("draw") # tests/run_sight_tests.gd wants the art without a window
	_solids = StaticBody3D.new()
	_solids.name = "Solids"
	_solids.collision_layer = 1
	_solids.collision_mask = 0
	add_child(_solids)
	zone("Ground", Vector3.ZERO, 420.0)
	for x in [-14.0, 0.0, 14.0]:
		clear(x, 53.0, 8.0) # the rover, bike and jet that wait here
	for x in [24.0, 32.0]:
		clear(x, 50.0, 8.0) # the vehicle terminal, and where called vehicles appear
	for z in [14.0, 25.0, 36.0]:
		clear(-63.0, z, 7.0)
	_build()
	load("res://scenes/origins/ground.gd").dress(self)
	set_process(not headless)
	if not headless:
		var life: Node3D = load("res://scenes/places/life.gd").new()
		life.name = "Life"
		life.place = self
		add_child(life)


func _build() -> void:
	pass


# --- zones and batches -------------------------------------------------------------------------

## Art added after this belongs to the zone, which is only drawn while the camera is within reach.
func zone(label: String, at: Vector3, reach: float) -> void:
	_zone = label
	if _zones.has(label):
		return
	var node := Node3D.new()
	node.name = "Zone" + label
	node.visible = false
	add_child(node)
	_zones[label] = {"node": node, "at": at, "reach": reach, "jobs": [], "needs": {}, "batches": {}, "ready": false, "things": [], "settled": false}


func _process(delta: float) -> void:
	var start := Time.get_ticks_msec()
	_tend(delta)
	_slow("everything", "", start)


func _tend(delta: float) -> void:
	_look -= delta
	var camera: Camera3D = load("res://game/art.gd").eye(self)
	if camera == null:
		return
	var eye := to_local(camera.global_position)
	var stop := Time.get_ticks_msec() + BUDGET_MS
	for label: String in _zones:
		var data: Dictionary = _zones[label]
		var near: bool = is_visible_in_tree() and eye.distance_to(data.at) < data.reach
		data.node.visible = near
		if not data.needs.is_empty() and is_visible_in_tree() and eye.distance_to(data.at) < data.reach + AHEAD:
			_fetch(data.needs)
		if near and not data.ready and data.needs.is_empty():
			while not data.jobs.is_empty() and Time.get_ticks_msec() < stop:
				var began := Time.get_ticks_msec()
				(data.jobs.pop_front() as Callable).call()
				_slow("a job", label, began)
			if data.jobs.is_empty():
				var began := Time.get_ticks_msec()
				data.ready = _flush(data, AT_ONCE)
				_slow("drawing", label, began)


## Models come off the disk a few at a time, a little each frame, so that arriving somewhere does not stop the game
## for long. Not in the background: the game once stopped for good while other code was loading models too.
## needs holds the paths still wanted. Loaded ones are kept, and leave the list.
static func _fetch(needs: Dictionary) -> void:
	if _fetch_frame != Engine.get_process_frames():
		_fetch_frame = Engine.get_process_frames()
		_fetch_until = Time.get_ticks_msec() + BUDGET_MS
	for path: String in needs.keys():
		if not _kept.has(path) and ResourceLoader.exists(path):
			if Time.get_ticks_msec() >= _fetch_until:
				return
			_kept[path] = load(path)
		needs.erase(path)


func _slow(what: String, label: String, began: int) -> void:
	if Time.get_ticks_msec() - began > 250:
		print("slow ms ", Time.get_ticks_msec() - began, " for ", what, " in ", name, " ", label)


func _need(piece: String) -> void:
	if headless:
		return
	if not _paths.has(piece):
		_paths[piece] = path_of(piece)
	_zones[_zone].needs[_paths[piece]] = false


## Makes everything at once. Tests and pictures use it.
func finish_art() -> void:
	for label: String in _zones:
		var data: Dictionary = _zones[label]
		var began := Time.get_ticks_msec()
		for job: Callable in data.jobs:
			job.call()
		data.jobs.clear()
		if not data.ready:
			_flush(data)
			data.ready = true
		if Time.get_ticks_msec() - began > 400:
			print("slow art ms ", Time.get_ticks_msec() - began, " in ", label)


## Hands the models to the graphics card, at most so many kinds at once. The first time a kind is drawn takes a
## while, and a whole district in one frame stood still for seconds. True when nothing is left.
func _flush(data: Dictionary, most := 1000000) -> bool:
	for key: String in data.batches.keys():
		if most <= 0:
			return false
		most -= 1
		var batch: Dictionary = data.batches[key]
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = batch.mesh
		many.instance_count = batch.at.size()
		for i in batch.at.size():
			many.set_instance_transform(i, batch.at[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		if not batch.shadow:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		data.node.add_child(node)
		data.batches.erase(key)
	return true


func job(work: Callable) -> void:
	if not headless:
		_zones[_zone].jobs.append(work.bind(_zones[_zone]))


# --- art ---------------------------------------------------------------------------------------

static func path_of(piece: String) -> String:
	if piece.begins_with("res://"):
		return piece
	if piece in ROCKS and ResourceLoader.exists(STONES + piece + ".gltf"):
		return STONES + piece + ".gltf"
	if piece.contains("/"):
		return WORLDS + piece + (".glb" if piece.begins_with("kenney/") else ".gltf")
	for dir in [Art.ESSENTIALS, Art.KIT] if piece.begins_with("Prop_") else [Art.KIT, Art.NATURE, Art.ITEMS, Art.VEHICLES, Art.SHIPS, Art.ESSENTIALS]:
		for ending in [".gltf", ".glb"]:
			if ResourceLoader.exists(dir + piece + ending):
				return dir + piece + ending
	return Art.KIT + piece + ".gltf"


## The meshes of a model with their places in it, repainted if tone is not white.
func _template(piece: String, tone: Color, glow: float) -> Array:
	var key := "%s %s %.2f" % [piece, tone.to_html(), glow]
	if _templates.has(key):
		return _templates[key]
	var holder := Node3D.new()
	add_child(holder)
	var model := Art.place(holder, path_of(piece))
	var found := []
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.visible:
			continue
		var at := holder.global_transform.affine_inverse() * mesh.global_transform
		var made := mesh.mesh
		var own := false
		for i in made.get_surface_count():
			var material := mesh.get_active_material(i)
			if tone != Color.WHITE or glow > 0.0:
				material = _painted(material, tone, glow)
			if material != made.surface_get_material(i):
				if not own:
					made = made.duplicate()
					own = true
				made.surface_set_material(i, material)
		found.append([made, at])
	holder.free()
	_templates[key] = found
	return found


static func _painted(material: Material, tone: Color, glow: float) -> Material:
	var base := material as BaseMaterial3D
	if base == null or base.emission_enabled:
		return material
	var key := "%d %s %.2f" % [base.get_instance_id(), tone.to_html(), glow]
	if not _paints.has(key):
		var made := base.duplicate() as BaseMaterial3D
		made.albedo_color = base.albedo_color * tone
		if glow > 0.0:
			made.emission_enabled = true
			made.emission = Color.BLACK
			made.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
			if base.albedo_texture != null:
				made.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				made.emission_texture = base.albedo_texture
			made.emission = tone if base.albedo_texture != null else base.albedo_color * tone
			made.emission_energy_multiplier = glow
		_paints[key] = made
	return _paints[key]


## Draws a model that never moves. Rocks also block the way.
func art(piece: String, at: Transform3D, tone := Color.WHITE, glow := 0.0, shadow := true) -> void:
	if piece.begins_with("Rock_"):
		Solids.add_rock(_solids, piece, at)
	_need(piece)
	var thing := {"piece": piece, "at": at}
	if not headless and (TOPS.has(piece) or LOOSE.has(piece)):
		_zones[_zone].things.append(thing)
	job(func(data: Dictionary) -> void:
		if not data.settled:
			_settle(data)
		var parts := _template(piece, tone, glow)
		for i in parts.size():
			_batch(data, "%s %s %.2f %d" % [piece, tone.to_html(), glow, i], parts[i][0], thing.at * (parts[i][1] as Transform3D), shadow))


## A flat top that is no model, such as a counter: loose things nearest to it are put down on it.
func surface(middle: Vector3, wide: float, deep: float, yaw := 0.0) -> void:
	if not headless:
		_zones[_zone].things.append({"piece": "", "at": pose(middle, yaw), "half": Vector3(wide, 0, deep) * 0.5})


## Puts loose things down on the furniture they are at, however high somebody wrote that they should be.
func _settle(data: Dictionary) -> void:
	data.settled = true
	for thing: Dictionary in data.things:
		if not LOOSE.has(thing.piece):
			continue
		var box := AABB()
		for part: Array in _template(thing.piece, Color.WHITE, 0.0):
			var here: AABB = thing.at * (part[1] as Transform3D) * (part[0] as Mesh).get_aabb()
			box = here if box.size == Vector3.ZERO else box.merge(here)
		var foot := box.position.y
		var best := INF
		for under: Dictionary in data.things:
			if not TOPS.has(under.piece) and not under.has("half"):
				continue
			var spot: Vector3 = (under.at as Transform3D).affine_inverse() * box.get_center()
			var half: Vector3 = under.half if under.has("half") else SOLID[under.piece] * 0.5
			if absf(spot.x) > half.x + 0.1 or absf(spot.z) > half.z + 0.1 or spot.y < -0.5 or spot.y > 3.6:
				continue
			for top: float in ([0.0] if under.has("half") else TOPS[under.piece]):
				var high: float = ((under.at as Transform3D) * Vector3(0, top, 0)).y
				if absf(high - foot) < absf(best - foot):
					best = high
		if best != INF:
			thing.at.origin.y += best - foot + 0.004


func _batch(data: Dictionary, key: String, mesh: Mesh, at: Transform3D, shadow := true) -> void:
	if not data.batches.has(key):
		data.batches[key] = {"mesh": mesh, "at": [], "shadow": shadow}
	data.batches[key].at.append(at)


static func pose(at: Vector3, yaw := 0.0, scale := 1.0, tilt := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw), deg_to_rad(tilt.z))).scaled(Vector3.ONE * scale), at)


## A model standing on a point. Things listed in SOLID also block the way.
func prop(piece: String, at: Vector3, yaw := 0.0, scale := 1.0, tone := Color.WHITE, glow := 0.0) -> void:
	art(piece, pose(at, yaw, scale), tone, glow)
	if piece.begins_with("Rock_"):
		return # art() has made it solid
	if Solids.PARTS.has(piece):
		Solids.add(_solids, Solids.PARTS[piece], pose(at, yaw), scale)
	elif SOLID.has(piece):
		var size: Vector3 = SOLID[piece] * scale
		solid(at + Vector3(0, size.y * 0.5, 0), size, yaw)


## Like prop, on the ground of the site.
func stand(piece: String, x: float, z: float, yaw := 0.0, scale := 1.0, tone := Color.WHITE, sink := 0.0) -> void:
	prop(piece, on(x, z) - Vector3(0, sink, 0), yaw, scale, tone)


func on(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, (site.height(x, z) if site != null and site.has_method("height") else 0.0) + up, z)


## A model of its own, for things that move. ready_call gets the node once it exists.
func actor(piece: String, at: Transform3D, ready_call := Callable()) -> void:
	_need(piece)
	job(func(data: Dictionary) -> void:
		var node := Art.place(data.node, path_of(piece), at)
		if ready_call.is_valid():
			ready_call.call(node))


static func animate(node: Node3D, names: Array) -> void:
	for player: AnimationPlayer in node.find_children("*", "AnimationPlayer", true, false):
		for wanted: String in names:
			for label in player.get_animation_list():
				if label == wanted or label.ends_with("|" + wanted) or label.ends_with("/" + wanted):
					player.get_animation(label).loop_mode = Animation.LOOP_LINEAR
					player.play(label)
					player.seek(fmod(absf(node.global_position.x) * 0.37, 1.0), true)
					return


# --- plain shapes ------------------------------------------------------------------------------

func solid(middle: Vector3, size: Vector3, yaw := 0.0, tilt := Vector3.ZERO) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.transform = pose(middle, yaw, 1.0, tilt)
	_solids.add_child(shape)


func solid_round(foot: Vector3, radius: float, tall: float) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = radius
	shape.shape.height = tall
	shape.position = foot + Vector3(0, tall * 0.5, 0)
	_solids.add_child(shape)


## Flat colour, optionally glowing. metal gives painted steel instead of matt.
static func paint(color: Color, glow := 0.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var key := "flat %s %.2f %.2f %.2f" % [color.to_html(), glow, metal, rough]
	if not _paints.has(key):
		var made := Art.tint(color, glow)
		made.metallic = metal
		made.roughness = rough
		_paints[key] = made
	return _paints[key]


func block(middle: Vector3, size: Vector3, material: Material, yaw := 0.0, blocks := true, tilt := Vector3.ZERO) -> void:
	if blocks:
		solid(middle, size, yaw, tilt)
	job(func(data: Dictionary) -> void:
		_shape(data, "box", material, pose(middle, yaw, 1.0, tilt) * Transform3D(Basis.from_scale(size), Vector3.ZERO)))


## A round post, tank or disc. top is the width at the top compared with the foot.
func tube(foot: Vector3, radius: float, tall: float, material: Material, top := 1.0, blocks := true, sides := 24) -> void:
	if blocks:
		solid_round(foot, radius * maxf(1.0, top), tall)
	job(func(data: Dictionary) -> void:
		_shape(data, "tube%.2f_%d" % [top, sides], material, Transform3D(Basis.from_scale(Vector3(radius, tall, radius)), foot + Vector3(0, tall * 0.5, 0))))


## A round bank with sloping sides, wide at the foot.
func bank(foot: Vector3, radius: float, top_radius: float, tall: float, material: Material) -> void:
	var faces := PackedVector3Array()
	for i in 32:
		var from := Vector2.from_angle(TAU * i / 32.0)
		var to := Vector2.from_angle(TAU * (i + 1) / 32.0)
		var low := [Vector3(from.x * radius, 0, from.y * radius), Vector3(to.x * radius, 0, to.y * radius)]
		var high := [Vector3(from.x * top_radius, tall, from.y * top_radius), Vector3(to.x * top_radius, tall, to.y * top_radius)]
		faces.append_array(PackedVector3Array([low[0], high[0], low[1], low[1], high[0], high[1]]))
	var shape := CollisionShape3D.new()
	shape.shape = ConcavePolygonShape3D.new()
	shape.shape.backface_collision = true
	shape.shape.set_faces(faces)
	shape.position = foot
	_solids.add_child(shape)
	tube(foot, radius, tall, material, top_radius / radius, false, 32)


func ring(middle: Vector3, radius: float, thick: float, material: Material, tilt := Vector3.ZERO, yaw := 0.0) -> void:
	job(func(data: Dictionary) -> void:
		_shape(data, "ring%.3f" % (thick / radius), material, pose(middle, yaw, radius, tilt)))


func ball(middle: Vector3, radius: float, material: Material) -> void:
	job(func(data: Dictionary) -> void: _shape(data, "ball", material, pose(middle, 0.0, radius)))


## A bar from one point to another, such as a pipe, cable or beam.
func bar(from: Vector3, to: Vector3, thick: float, material: Material, blocks := false) -> void:
	if blocks:
		var line := (to - from).normalized()
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(thick, thick, from.distance_to(to))
		shape.transform = Transform3D(Basis.looking_at(line, Vector3.RIGHT if absf(line.y) > 0.95 else Vector3.UP), (from + to) * 0.5)
		_solids.add_child(shape)
	job(func(data: Dictionary) -> void:
		var along := to - from
		var up := Vector3.RIGHT if absf(along.normalized().y) > 0.95 else Vector3.UP
		var turn := Basis.looking_at(along.normalized(), up)
		_shape(data, "box", material, Transform3D(turn * Basis.from_scale(Vector3(thick, thick, along.length())), (from + to) * 0.5)))


## A cable that hangs between two points.
func cable(from: Vector3, to: Vector3, sag: float, thick := 0.05, color := Color(0.05, 0.05, 0.06)) -> void:
	var last := from
	for i in range(1, 9):
		var t := i / 8.0
		var next := from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		bar(last, next, thick, paint(color))
		last = next


static var _shapes := {}


func _shape(data: Dictionary, label: String, material: Material, at: Transform3D) -> void:
	var key := "%s %d" % [label, material.get_instance_id()]
	if not _shapes.has(key):
		var mesh: PrimitiveMesh
		if label == "box":
			mesh = BoxMesh.new()
		elif label == "puff": # a ball for things that come in hundreds
			mesh = SphereMesh.new()
			mesh.radius = 1.0
			mesh.height = 2.0
			mesh.radial_segments = 10
			mesh.rings = 5
		elif label == "ball":
			mesh = SphereMesh.new()
			mesh.radius = 1.0
			mesh.height = 2.0
			mesh.radial_segments = 20
			mesh.rings = 10
		elif label.begins_with("ring"):
			mesh = TorusMesh.new()
			mesh.outer_radius = 1.0
			mesh.inner_radius = 1.0 - float(label.trim_prefix("ring"))
		else:
			var spec := label.trim_prefix("tube").split("_")
			mesh = CylinderMesh.new()
			mesh.bottom_radius = 1.0
			mesh.top_radius = float(spec[0])
			mesh.height = 1.0
			mesh.radial_segments = int(spec[1])
			mesh.rings = 1
		mesh.material = material
		_shapes[key] = mesh
	_batch(data, key, _shapes[key], at)


func light(at: Vector3, color: Color, energy := 1.5, reach := 9.0, shadows := false, street := false) -> void:
	job(func(data: Dictionary) -> void:
		var made := OmniLight3D.new()
		made.position = at
		made.light_color = color
		made.light_energy = energy
		made.omni_range = reach
		made.light_specular = 0.4
		made.shadow_enabled = shadows
		made.distance_fade_enabled = true
		made.distance_fade_begin = maxf(45.0, reach * 3.0)
		made.distance_fade_length = 15.0
		data.node.add_child(made)
		if street:
			by_night.append([made, "light_energy", energy * 0.3, energy * 1.5])
			by_night.append([made, "omni_range", reach, reach * 1.35]))


## A lamp post for streets and paths.
func lamp(x: float, z: float, color: Color, tall := 4.2, energy := 1.8, reach := 11.0) -> void:
	var foot := on(x, z)
	var steel := paint(Color(0.13, 0.14, 0.16), 0.0, 0.5, 0.5)
	tube(foot - Vector3(0, 0.4, 0), 0.22, 0.75, steel, 0.8)
	tube(foot, 0.07, tall, steel, 0.8, false, 8)
	tube(foot + Vector3(0, tall - 0.05, 0), 0.34, 0.1, steel, 0.7, false, 12)
	tube(foot + Vector3(0, tall - 0.22, 0), 0.2, 0.18, paint(color, 4.0), 1.2, false, 12)
	light(foot + Vector3(0, tall - 0.5, 0), color, energy, reach, false, true)


func sign_text(text: String, at: Vector3, yaw: float, tall := 0.5, color := Color(1.0, 0.8, 0.45), glow := true, wide := INF) -> void:
	for way: Dictionary in _ways:
		if (at - (way.at as Vector3)).length() < 1.0:
			wide = minf(wide, 3.7)
	job(func(data: Dictionary) -> void:
		var label := Label3D.new()
		label.text = text
		label.font_size = 96
		label.outline_size = 0
		label.pixel_size = minf(tall / 96.0, wide / _font().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x)
		label.modulate = color * (1.6 if glow else 1.0)
		label.modulate.a = 1.0
		label.shaded = not glow
		label.double_sided = false
		label.transform = pose(at, yaw)
		label.visibility_range_end = 110.0
		data.node.add_child(label))


static func _font() -> Font:
	var theme := ThemeDB.get_project_theme()
	return theme.default_font if theme != null and theme.default_font != null else ThemeDB.fallback_font


## A free-standing board with a name on it, readable from its front (+Z before turning).
func board(text: String, x: float, z: float, yaw: float, color := Color(1.0, 0.72, 0.3), wide := 5.0) -> void:
	var foot := on(x, z)
	var steel := paint(Color(0.12, 0.13, 0.15), 0.0, 0.5, 0.5)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	for side in [-1.0, 1.0]:
		block(foot + turn * Vector3(side * wide * 0.42, 1.2, 0), Vector3(0.16, 3.2, 0.16), steel, yaw)
	block(foot + turn * Vector3(0, 2.4, 0), Vector3(wide, 0.95, 0.14), steel, yaw)
	block(foot + turn * Vector3(0, 1.86, 0.02), Vector3(wide, 0.05, 0.16), paint(color, 3.0), yaw, false)
	sign_text(text, foot + turn * Vector3(0, 2.42, 0.09), yaw, 0.52, color, true, wide - 0.3)


# --- ground ------------------------------------------------------------------------------------

## A worn track over the ground. width is the full width in metres.
func track(points: Array, width: float, color: Color) -> void:
	job(func(data: Dictionary) -> void:
		var curve := Curve2D.new()
		for i in points.size():
			var ahead: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
			curve.add_point(points[i], -ahead, ahead)
		curve.bake_interval = 0.5
		var length := curve.get_baked_length()
		var steps := ceili(length / 1.2)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(length * 100)
		for i in steps + 1:
			var far := length * i / steps
			var at := curve.sample_baked(far)
			var along := (curve.sample_baked(minf(far + 0.5, length)) - curve.sample_baked(maxf(far - 0.5, 0.0))).normalized()
			var side := Vector2(-along.y, along.x)
			for j in 9:
				var u := j / 4.0 - 1.0
				var spot := at + side * u * width * 0.5 * (1.0 + (rng.randf_range(-0.12, 0.12) if absf(u) > 0.7 else 0.0))
				var fade := smoothstep(1.0, 0.55, absf(u)) * smoothstep(0.0, 3.0, minf(far, length - far) + 0.4)
				var rut := 0.82 if absf(absf(u) - 0.42) < 0.16 else 1.0
				tool.set_color(Color(color.r * rut, color.g * rut, color.b * rut, color.a * fade))
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(u * width * 0.12, far * 0.12))
				tool.add_vertex(on(spot.x, spot.y, 0.07))
		for i in steps:
			for j in 8:
				var a := i * 9 + j
				for k in [a, a + 9, a + 1, a + 1, a + 9, a + 10]:
					tool.add_index(k)
		tool.generate_normals()
		var node := MeshInstance3D.new()
		node.mesh = tool.commit()
		node.material_override = _track_material()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		data.node.add_child(node))


static func _fill(texture: NoiseTexture2D, noise: FastNoiseLite) -> void:
	load("res://game/late_noise.gd").fill(texture, noise)


static func _track_material() -> StandardMaterial3D:
	if not _paints.has("track"):
		var made := StandardMaterial3D.new()
		made.vertex_color_use_as_albedo = true
		made.vertex_color_is_srgb = true
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.roughness = 0.95
		var noise := FastNoiseLite.new()
		noise.frequency = 0.03
		noise.fractal_octaves = 5
		var texture := NoiseTexture2D.new()
		texture.width = 256
		texture.height = 256
		texture.seamless = true
		texture.generate_mipmaps = true
		_fill(texture, noise)
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.6, 0.6, 0.6))
		ramp.set_color(1, Color(1.15, 1.15, 1.15))
		texture.color_ramp = ramp
		made.albedo_texture = texture
		_paints["track"] = made
	return _paints["track"]


## A round or square level base that reaches into a slope. Returns the height of its top.
func terrace(x: float, z: float, radius: float, material: Material, lift := 0.3) -> float:
	var low := INF
	var high := -INF
	for i in 145:
		var way := Vector2.from_angle(TAU * i / 24.0) * radius * ceilf(i / 24.0) / 6.0
		var h := on(x + way.x, z + way.y).y
		low = minf(low, h)
		high = maxf(high, h)
	var top := high + lift
	tube(Vector3(x, low - 1.0, z), radius, top - low + 1.0, material, 1.0, true, 32)
	return top


## Ground that random rocks and plants keep out of.
func clear(x: float, z: float, radius: float, lawn := false) -> void: # grass may grow on a lawn, between what stands there
	var mark := Marker3D.new()
	mark.position = Vector3(x, 0, z)
	mark.set_meta("radius", radius)
	if lawn:
		mark.set_meta("lawn", true)
	mark.add_to_group("keep_clear")
	add_child(mark)


## Keeps a way free, for walking or driving, by clearing circles along it.
func clear_way(points: Array, width := 10.0) -> void:
	for i in points.size() - 1:
		var from: Vector2 = points[i]
		var to: Vector2 = points[i + 1]
		var count := maxi(1, ceili(from.distance_to(to) / (width * 0.5)))
		for j in count + 1:
			var at := from.lerp(to, float(j) / count)
			clear(at.x, at.y, width * 0.6)


## A place the quest scripts can use. A person there looks along the direction that yaw 0 gives: -Z.
func anchor(id: String, at: Vector3, yaw := 0.0) -> void:
	var mark := Marker3D.new()
	mark.name = "Anchor_" + id
	mark.position = at
	mark.rotation_degrees.y = yaw
	mark.set_meta("anchor", id)
	mark.add_to_group("quest_anchor")
	add_child(mark)


# --- things to use -----------------------------------------------------------------------------

func _id(label: String) -> String:
	return "%s_%s" % [site.site_id if site != null and site.get("site_id") != null else "place", label.to_lower()]


func resource(kind: String, at: Vector3, yaw := 0.0) -> void:
	_names[kind] = int(_names.get(kind, 0)) + 1
	var node := RESOURCE.instantiate()
	node.name = "Place_%s_%d" % [kind, _names[kind]]
	node.resource_id = kind
	node.entity_id = _id("place_%s_%d" % [kind, _names[kind]])
	node.position = at
	node.rotation_degrees.y = yaw
	add_child(node)


## goods: [[item id, count], ...]
func cache(label: String, at: Vector3, yaw: float, prompt: String, goods: Array, model := "Prop_Chest") -> void:
	var node := STORAGE.instantiate()
	node.name = label
	node.entity_id = _id(label)
	node.prompt_text = prompt
	if ResourceLoader.exists(path_of(model)):
		node.model_path = path_of(model)
	node.position = at
	node.rotation_degrees.y = yaw
	add_child(node)
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		for i in goods.size():
			node.seed_item(str(goods[i][0]), int(goods[i][1]), (i % 3) * 3, (i / 3) * 3)


## The outfit, or a like one where a copy of the game does not have it yet.
static func outfit(look: String) -> String:
	var like: String = {"M_Farmer": "M_Worker", "F_Formal": "F_Suit"}.get(look, "")
	return look if like.is_empty() or ResourceLoader.exists(WORLDS + "people/" + look + ".gltf") else like


## Someone to talk to. look: a model in worlds/people. talk: {"lines": [...], "topics": {question: answer}}
func person(label: String, look: String, at: Vector3, yaw: float, role: String, talk: Dictionary, pose_name := "Idle") -> void:
	var node := Resident.new()
	node.name = label.validate_node_name().replace(" ", "")
	node.npc_id = _id(node.name)
	node.display_name = label
	node.look = WORLDS + "people/" + outfit(look) + ".gltf"
	node.role = role
	node.talk = talk
	node.pose_name = pose_name
	node.position = at
	node.rotation_degrees.y = yaw
	add_child(node)


## A door that takes the player somewhere else on the same site. facing is a yaw in degrees.
func passage(label: String, at: Vector3, prompt: String, to: Vector3, facing: float, size := Vector3(2.4, 2.6, 0.8), yaw := 0.0) -> void:
	var node := Passage.new()
	node.name = label
	node.prompt_text = prompt
	node.to = to
	node.facing = facing
	node.size = size
	node.position = at
	node.rotation_degrees.y = yaw
	add_child(node)


func camp(label: String, at: Vector3, members: Array[String], level: int, radius := 6.0, respawn := 120.0) -> void:
	if not ResourceLoader.exists(ENCOUNTER):
		return
	var node: Node3D = load(ENCOUNTER).new()
	node.name = "Camp_" + label
	node.members = members
	node.level = level
	node.radius = radius
	node.respawn_sec = respawn
	node.wake_range = 70.0
	node.position = at
	add_child(node)


# --- sound, air and movement -------------------------------------------------------------------

func hum(sound: String, at: Vector3, volume := -8.0, reach := 22.0, pitch := 1.0) -> void:
	job(func(data: Dictionary) -> void:
		var stream := Art.sound(sound)
		if stream == null:
			return
		stream = stream.duplicate()
		stream.set("loop", true)
		var node := AudioStreamPlayer3D.new()
		node.stream = stream
		node.volume_db = volume
		node.max_distance = reach
		node.unit_size = 4.0
		node.pitch_scale = pitch
		node.position = at
		node.autoplay = true
		data.node.add_child(node))


## Drifting motes, steam or dust in a box. rise is metres per second upwards.
func motes(middle: Vector3, box: Vector3, count: int, color: Color, size := 0.08, rise := 0.15, drift := 0.3, glow := 1.5, life := 7.0) -> void:
	job(func(data: Dictionary) -> void:
		var node := GPUParticles3D.new()
		node.amount = count
		node.lifetime = life
		node.preprocess = life
		node.position = middle
		node.visibility_aabb = AABB(-box * 0.5 - Vector3.ONE * 4.0, box + Vector3.ONE * 8.0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var how := ParticleProcessMaterial.new()
		how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		how.emission_box_extents = box * 0.5
		how.direction = Vector3.UP
		how.spread = 25.0
		how.initial_velocity_min = rise * 0.5
		how.initial_velocity_max = rise
		how.gravity = Vector3.ZERO
		how.turbulence_enabled = drift > 0.0
		how.turbulence_noise_strength = drift
		how.turbulence_noise_scale = 3.0
		how.scale_min = 0.5
		how.scale_max = 1.4
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
		fade.colors = PackedColorArray([Color(color, 0), color, color, Color(color, 0)])
		var ramp := GradientTexture1D.new()
		ramp.gradient = fade
		how.color_ramp = ramp
		node.process_material = how
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * size
		quad.material = _mote_material(glow, size > 1.2)
		node.draw_pass_1 = quad
		data.node.add_child(node))


static func _mote_material(glow: float, fog := false) -> StandardMaterial3D:
	var key := "mote %.2f %s" % [glow, fog]
	if not _paints.has(key):
		var made := StandardMaterial3D.new()
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if glow > 0.0 else BaseMaterial3D.SHADING_MODE_PER_PIXEL
		made.vertex_color_use_as_albedo = true
		made.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		made.albedo_color = Color.WHITE * maxf(glow, 1.0)
		made.albedo_color.a = 1.0
		var round := Gradient.new()
		round.set_color(0, Color.WHITE)
		round.set_color(1, Color(1, 1, 1, 0))
		var dot := GradientTexture2D.new()
		dot.gradient = round
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(0.5, 0.0)
		made.albedo_texture = dot
		made.proximity_fade_enabled = true
		made.proximity_fade_distance = 2.2 if fog else 0.4
		if fog: # smoke and mist thin out in front of the eyes instead of standing there like a ball
			made.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
			made.distance_fade_min_distance = 2.0
			made.distance_fade_max_distance = 16.0
		_paints[key] = made
	return _paints[key]


## Turns and bobs a node for as long as it exists. Seconds per turn; 0 keeps it still.
static func sway(node: Node3D, turn_sec: float, bob := 0.0, bob_sec := 4.0) -> void:
	if turn_sec != 0.0:
		node.create_tween().set_loops().tween_property(node, "rotation:y", TAU * signf(turn_sec), absf(turn_sec)).as_relative()
	if bob > 0.0:
		var up := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
		up.tween_property(node, "position:y", bob, bob_sec * 0.5).as_relative()
		up.tween_property(node, "position:y", -bob, bob_sec * 0.5).as_relative()


# --- rooms and buildings -----------------------------------------------------------------------

## A room of wall kit pieces with its collision. from is the low corner (x, z) at floor height y.
## walls: "N", "S", "E", "W" to one entry per 4 m cell: [wall, top], "door" or null for an open side.
func room(from: Vector3, cells: Vector2i, floors: Array, ceiling: String, walls: Dictionary, tone := Color.WHITE, ambient := Color(0.55, 0.65, 0.75), ambient_energy := 0.55) -> void:
	var size := Vector3(cells.x * CELL, STOREY, cells.y * CELL)
	var mid := from + size * 0.5
	solid(Vector3(mid.x, from.y - 0.25, mid.z), Vector3(size.x + 0.4, 0.5, size.z + 0.4))
	if not ceiling.is_empty():
		solid(Vector3(mid.x, from.y + STOREY + 0.2, mid.z), Vector3(size.x + 0.4, 0.4, size.z + 0.4))
	for x in cells.x:
		for z in cells.y:
			var at := from + Vector3((x + 0.5) * CELL, 0, (z + 0.5) * CELL)
			art(floors[(x + z) % floors.size()], pose(at, 90.0 if (x + z) % 2 else 0.0), tone)
			if not ceiling.is_empty():
				art(ceiling, pose(at + Vector3(0, STOREY, 0), 0.0, 1.0, Vector3(180, 0, 0)), tone)
	for side: String in walls:
		var row: Array = walls[side]
		for i in row.size():
			var cell := Vector2(i, 0 if side == "N" else cells.y - 1) if side in ["N", "S"] else Vector2(0 if side == "W" else cells.x - 1, i)
			var at := from + Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL)
			_wall(at, side, row[i], tone, true)
	job(func(data: Dictionary) -> void:
		var probe := ReflectionProbe.new()
		probe.position = Vector3(mid.x, from.y + 2.4, mid.z)
		probe.size = Vector3(size.x + 0.5, STOREY + 0.6, size.z + 0.5)
		probe.interior = true
		probe.box_projection = true
		probe.blend_distance = 0.4
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = ambient
		probe.ambient_color_energy = ambient_energy
		data.node.add_child(probe))


func _wall(cell: Vector3, side: String, pieces: Variant, tone: Color, blocks: bool) -> void:
	if pieces == null:
		return
	var yaw: float = TURN[side]
	var edge: Vector3 = cell + OUT[side] * 2.15
	if pieces is String: # a doorway
		art("Door_Frame_Square", pose(cell + OUT[side] * 2.0, 0.0 if side in ["N", "S"] else 90.0), tone)
		if blocks:
			var along := Vector3(1, 0, 0) if side in ["N", "S"] else Vector3(0, 0, 1)
			for way in [-1.0, 1.0]:
				solid(edge + along * way * 1.75 + Vector3(0, STOREY * 0.5, 0), Vector3(0.5, STOREY, 0.5))
			solid(edge + Vector3(0, 4.35, 0), Vector3(4, 1.3, 0.3) if side in ["N", "S"] else Vector3(0.3, 1.3, 4))
		return
	for piece: String in pieces:
		art(piece, pose(cell, yaw), tone)
	if blocks:
		solid(edge + Vector3(0, STOREY * 0.5, 0), Vector3(4, STOREY, 0.3) if side in ["N", "S"] else Vector3(0.3, STOREY, 4))


## A building that can be walked into: a room inside a shell of wall pieces that face outwards.
## outer: the same form as walls. doors in walls must match "door" in outer.
func hall(from: Vector3, cells: Vector2i, floors: Array, ceiling: String, walls: Dictionary, outer: Dictionary, tone := Color.WHITE, outer_tone := Color.WHITE, trim := Color(0.13, 0.14, 0.16), accent := Color(1.0, 0.65, 0.25)) -> void:
	room(from, cells, floors, ceiling, walls, tone)
	shells.append({"box": AABB(from, Vector3(cells.x * CELL, STOREY, cells.y * CELL)), "zone": _zone})
	var size := Vector3(cells.x * CELL, STOREY, cells.y * CELL)
	var mid := from + size * 0.5
	var steel := paint(trim, 0.0, 0.4, 0.55)
	const GAP := 0.75
	for side: String in outer:
		var row: Array = outer[side]
		var back: String = {"N": "S", "S": "N", "E": "W", "W": "E"}[side]
		for i in row.size():
			var cell := Vector2(i, 0 if side == "N" else cells.y - 1) if side in ["N", "S"] else Vector2(0 if side == "W" else cells.x - 1, i)
			var at: Vector3 = from + Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL) + OUT[side] * (4.0 + GAP)
			if row[i] is String:
				# The way through the wall: jambs, lintel and a sill.
				var middle: Vector3 = from + Vector3((cell.x + 0.5) * CELL, 0, (cell.y + 0.5) * CELL) + OUT[side] * (2.0 + GAP * 0.5 + 0.1)
				var across := side in ["N", "S"]
				_ways.append({"at": middle + Vector3(0, 4.4, 0)})
				var along := Vector3(1, 0, 0) if across else Vector3(0, 0, 1)
				for way in [-1.0, 1.0]:
					block(middle + along * way * 1.78 + Vector3(0, 2.5, 0), Vector3(0.46, 5, GAP + 0.5) if across else Vector3(GAP + 0.5, 5, 0.46), steel)
				block(middle + Vector3(0, 4.4, 0), Vector3(4, 1.3, GAP + 0.5) if across else Vector3(GAP + 0.5, 1.3, 4), steel)
				block(middle + Vector3(0, 3.72, 0) + OUT[side] * 0.5, Vector3(3.0, 0.07, 0.3) if across else Vector3(0.3, 0.07, 3.0), paint(accent, 4.0), 0.0, false)
				block(middle - Vector3(0, 0.13, 0), Vector3(3.6, 0.24, GAP + 0.6) if across else Vector3(GAP + 0.6, 0.24, 3.6), steel)
				light(middle + OUT[side] * 1.6 + Vector3(0, 3.0, 0), accent, 1.3, 7.0)
			else:
				_wall(at, back, row[i], outer_tone, false)
	# Corners, plinth and roof.
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			block(mid + Vector3(x * (size.x * 0.5 + GAP * 0.5), 0.15, z * (size.z * 0.5 + GAP * 0.5)), Vector3(GAP + 0.35, STOREY + 0.5, GAP + 0.35), steel)
	var wide := Vector3(size.x + GAP * 2 + 0.3, 0.55, size.z + GAP * 2 + 0.3)
	for side in [-1.0, 1.0]:
		block(Vector3(mid.x, from.y + STOREY + 0.45, mid.z + side * wide.z * 0.5), Vector3(wide.x + 0.3, 0.9, 0.3), steel)
		block(Vector3(mid.x + side * wide.x * 0.5, from.y + STOREY + 0.45, mid.z), Vector3(0.3, 0.9, wide.z + 0.3), steel)
	block(Vector3(mid.x, from.y + STOREY + 0.32, mid.z), Vector3(wide.x, 0.2, wide.z), paint(trim.lightened(0.08), 0.0, 0.2, 0.8))
	block(Vector3(mid.x, from.y - 1.0, mid.z), Vector3(wide.x - 0.1, 1.9, wide.z - 0.1), steel)
	clear(mid.x, mid.z, maxf(size.x, size.z) * 0.5 + 4.0)


## A wedge to walk up, from the ground to a height. at is the middle of the top edge; it runs out along yaw's +Z.
func ramp(at: Vector3, yaw: float, wide: float, run: float, rise: float, material: Material) -> void:
	var tilt := rad_to_deg(atan2(rise, run))
	var length := sqrt(run * run + rise * rise) + 0.5
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	block(at + turn * Vector3(0, -rise * 0.5 - 0.2, run * 0.5), Vector3(wide, 0.4, length), material, yaw, true, Vector3(tilt, 0, 0))


# --- caves -------------------------------------------------------------------------------------

## Adds a cave that has its domes and tunnels set. looks: rock, dark, dust, vein_color, vein, rough, shine.
func cavern(cave: Cavern, looks: Dictionary, ambient: Color, energy := 0.4) -> void:
	var mesh := cave.build()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	(shape.shape as ConcavePolygonShape3D).backface_collision = true
	_solids.add_child(shape)
	job(func(data: Dictionary) -> void:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = rock(looks)
		data.node.add_child(node)
		var probe := ReflectionProbe.new()
		var mid := (cave.low + cave.high) * 0.5
		probe.position = cave.origin + Vector3(mid.x, 5, mid.y)
		probe.size = Vector3(cave.high.x - cave.low.x + 4.0, 30, cave.high.y - cave.low.y + 4.0)
		probe.interior = true
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = ambient
		probe.ambient_color_energy = energy
		probe.max_distance = 60.0
		data.node.add_child(probe))


static func rock(looks: Dictionary) -> ShaderMaterial:
	var key := "rock %s" % [looks]
	if not _paints.has(key):
		var made := ShaderMaterial.new()
		made.shader = load("res://scenes/places/shaders/cave.gdshader")
		for label: String in looks:
			made.set_shader_parameter(label, looks[label])
		for bumps in [false, true]:
			var texture_key := "rock noise %s" % bumps
			if not _paints.has(texture_key):
				var noise := FastNoiseLite.new()
				noise.frequency = 0.02
				noise.fractal_octaves = 5
				var texture := NoiseTexture2D.new()
				texture.width = 512
				texture.height = 512
				texture.seamless = true
				texture.generate_mipmaps = true
				texture.as_normal_map = bumps
				texture.bump_strength = 7.0
				_fill(texture, noise)
				_paints[texture_key] = texture
			made.set_shader_parameter("detail_normal" if bumps else "noise_tex", _paints[texture_key])
		_paints[key] = made
	return _paints[key]


## Still water. y is the height of its surface.
func water(middle: Vector3, radius: float, color: Color, glow := 0.0) -> void:
	job(func(data: Dictionary) -> void:
		var pool := WaterPool.make(radius, color, glow)
		pool.position = middle
		data.node.add_child(pool))


## A cluster of upright crystals. It blocks the way at its foot.
func crystals(foot: Vector3, count: int, tall: float, color: Color, glow: float, seed_value: int, lit := true) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var key := "crystal %s %.2f" % [color.to_html(), glow]
	if not _paints.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(color, 1.0).darkened(0.25)
		made.roughness = 0.12
		made.metallic_specular = 0.8
		made.emission_enabled = true
		made.emission = Color(color, 1.0)
		made.emission_energy_multiplier = glow
		made.rim_enabled = true
		made.rim = 0.7
		_paints[key] = made
	solid_round(foot - Vector3(0, 0.5, 0), tall * 0.16, tall * 0.8 + 0.5)
	for i in count:
		var way := rng.randf_range(0, 360)
		var size := tall * (1.0 if i == 0 else rng.randf_range(0.3, 0.75))
		var lean := rng.randf_range(2, 9) if i == 0 else rng.randf_range(14, 42)
		var thick := size * rng.randf_range(0.09, 0.14)
		var tilt := pose(foot, way, 1.0, Vector3(lean, 0, 0))
		var body := tilt * Transform3D(Basis.from_scale(Vector3(thick, size * 0.8, thick)), Vector3(0, size * 0.4 - 0.2, 0))
		var point := tilt * Transform3D(Basis.from_scale(Vector3(thick * 1.12, size * 0.22, thick * 1.12)), Vector3(0, size * 0.91 - 0.2, 0))
		job(func(data: Dictionary) -> void:
			_shape(data, "tube1.12_6", _paints[key], body)
			_shape(data, "tube0.00_6", _paints[key], point))
	if lit:
		light(foot + Vector3(0, tall * 0.5, 0), Color(color, 1.0), 1.4 * maxf(glow, 0.4), tall * 2.2 + 3.0)


# --- weathered things --------------------------------------------------------------------------

## A surface with stains and wear: adobe, rusty hull plates, old concrete. worn shows through where the noise is high.
static func weathered(color: Color, worn: Color, metal := 0.0, rough := 0.85, size := 0.12) -> StandardMaterial3D:
	var key := "worn %s %s %.2f %.2f %.2f" % [color.to_html(), worn.to_html(), metal, rough, size]
	if not _paints.has(key):
		var made := StandardMaterial3D.new()
		var noise := FastNoiseLite.new()
		noise.frequency = 0.02
		noise.fractal_octaves = 6
		noise.fractal_gain = 0.68
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0, 0.36, 0.66, 1.0])
		ramp.colors = PackedColorArray([color.darkened(0.12), color, color.lerp(worn, 0.62), worn.lerp(color, 0.25)])
		var texture := NoiseTexture2D.new()
		texture.width = 512
		texture.height = 512
		texture.seamless = true
		texture.generate_mipmaps = true
		_fill(texture, noise)
		texture.color_ramp = ramp
		made.albedo_texture = texture
		made.uv1_triplanar = true
		made.uv1_world_triplanar = true
		made.uv1_scale = Vector3.ONE * size
		made.metallic = metal
		made.roughness = rough
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paints[key] = made
	return _paints[key]


## A curved skin of plates along +X of frame, such as a ship's hull or a skull. stations: [x, half height, half
## width, lift of the middle]. from and to are angles in degrees, 0 at +Z and 90 straight up. lost is how much of
## it is missing; keep(x, angle) can also leave a plate out by returning false.
func skin(frame: Transform3D, stations: Array, from: float, to: float, sides: int, material: Material, lost := 0.0, seed_value := 1, keep := Callable(), blocks := true, breath := 0.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(station: Array, angle: float, out: float) -> Vector3:
		return frame * Vector3(station[0], station[3] + sin(angle) * (station[1] + out), cos(angle) * (station[2] + out))
	for i in stations.size() - 1:
		for j in sides:
			var a := deg_to_rad(lerpf(from, to, float(j) / sides))
			var b := deg_to_rad(lerpf(from, to, float(j + 1) / sides))
			var out := rng.randf_range(-0.05, 0.05)
			if rng.randf() < lost or (keep.is_valid() and not keep.call((stations[i][0] + stations[i + 1][0]) * 0.5, rad_to_deg((a + b) * 0.5))):
				continue
			for layer in [out, out - 0.16]:
				var p: Array = [at.call(stations[i], a, layer), at.call(stations[i + 1], a, layer), at.call(stations[i + 1], b, layer), at.call(stations[i], b, layer)]
				var normal: Vector3 = (p[2] - p[0]).cross(p[1] - p[3]).normalized()
				if normal.dot(frame.basis * Vector3(0, sin((a + b) * 0.5), cos((a + b) * 0.5))) < 0.0:
					normal = -normal
				if layer != out:
					normal = -normal
				var far := [Vector2(stations[i][0], a), Vector2(stations[i + 1][0], a), Vector2(stations[i + 1][0], b), Vector2(stations[i][0], b)]
				for k in ([0, 1, 2, 0, 2, 3] if layer == out else [0, 2, 1, 0, 3, 2]):
					tool.set_normal(normal)
					tool.set_uv(far[k] * Vector2(1.0, 8.0)) # metres, near enough
					tool.add_vertex(p[k])
	var mesh := tool.commit()
	if blocks:
		var shape := CollisionShape3D.new()
		shape.shape = mesh.create_trimesh_shape()
		(shape.shape as ConcavePolygonShape3D).backface_collision = true
		_solids.add_child(shape)
	job(func(data: Dictionary) -> void:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = material
		data.node.add_child(node)
		if breath > 0.0: # swells and settles, like something asleep
			var swell := func(t: float) -> void: node.transform = frame * Transform3D(Basis.from_scale(Vector3(1.0 + t * 0.3, 1.0 + t, 1.0 + t * 0.6)), Vector3.ZERO) * frame.affine_inverse()
			var tween := node.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
			tween.tween_method(swell, 0.0, breath, 3.2)
			tween.tween_method(swell, breath, 0.0, 4.4)
			tween.tween_interval(0.8))


## A curved beam: part of an ellipse in the plane of frame's Z and Y.
## With blocks, the part below head height stops people. What is above stays soft, because floors may cross it.
func arc(frame: Transform3D, tall: float, wide: float, from: float, to: float, thick: float, material: Material, taper := 1.0, steps := 10, blocks := false) -> void:
	for i in steps:
		var a := deg_to_rad(lerpf(from, to, float(i) / steps))
		var b := deg_to_rad(lerpf(from, to, float(i + 1) / steps))
		bar(frame * Vector3(0, sin(a) * tall, cos(a) * wide), frame * Vector3(0, sin(b) * tall, cos(b) * wide), thick * lerpf(1.0, taper, float(i) / steps), material, blocks and maxf(sin(a), sin(b)) * tall < 3.4)


## A thick-walled desert house. Nobody is home, but there is light in the windows.
func house(x: float, z: float, size: Vector3, yaw: float, wall: Material, dome := false, glow := Color(1.0, 0.7, 0.35)) -> void:
	var foot := on(x, z)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var dark := paint(Color(0.07, 0.06, 0.055))
	block(foot + Vector3(0, size.y * 0.5 - 0.5, 0), size + Vector3(0, 1, 0), wall, yaw)
	block(foot + Vector3(0, 0.1, 0), Vector3(size.x + 0.7, 1.0, size.z + 0.7), wall, yaw)
	for side in [-1.0, 1.0]:
		block(foot + turn * Vector3(side * (size.x * 0.5 - 0.15), size.y + 0.25, 0), Vector3(0.4, 0.55, size.z + 0.1), wall, yaw, false)
		block(foot + turn * Vector3(0, size.y + 0.25, side * (size.z * 0.5 - 0.15)), Vector3(size.x + 0.1, 0.55, 0.4), wall, yaw, false)
	if dome:
		ball(foot + Vector3(0, size.y - 0.3, 0), minf(size.x, size.z) * 0.4, wall)
	var front := size.z * 0.5
	block(foot + turn * Vector3(-size.x * 0.18, 1.35, front + 0.08), Vector3(1.9, 2.5, 0.34), wall, yaw, false)
	block(foot + turn * Vector3(-size.x * 0.18, 1.25, front + 0.2), Vector3(1.3, 2.15, 0.14), paint(Color(0.12, 0.2, 0.22), 0.0, 0.4, 0.5), yaw, false)
	block(foot + turn * Vector3(-size.x * 0.18, 2.45, front + 0.27), Vector3(0.9, 0.08, 0.08), paint(glow, 3.0), yaw, false)
	for spot in [Vector3(size.x * 0.27, size.y * 0.56, front), Vector3(-size.x * 0.25, size.y * 0.6, -front)]:
		block(foot + turn * (spot + Vector3(0, 0, signf(spot.z) * 0.02)), Vector3(1.2, 0.8, 0.12), dark, yaw, false)
		block(foot + turn * (spot + Vector3(0, 0, signf(spot.z) * 0.06)), Vector3(0.95, 0.55, 0.1), paint(glow, 1.6), yaw, false)
		block(foot + turn * (spot + Vector3(0, 0, signf(spot.z) * 0.13)), Vector3(0.07, 0.6, 0.06), dark, yaw, false)
	for i in 4:
		var beam := turn * Vector3((i - 1.5) * size.x * 0.23, size.y - 0.35, 0)
		bar(foot + beam + turn * Vector3(0, 0, front - 0.1), foot + beam + turn * Vector3(0, 0, front + 0.55), 0.17, paint(Color(0.2, 0.12, 0.08)))
	clear(x, z, maxf(size.x, size.z) * 0.5 + 2.0)


## A market stall that opens towards yaw's +Z, under striped cloth.
func stall(x: float, z: float, yaw: float, cloth: Color, second: Color, goods: Array) -> void:
	var foot := on(x, z)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var wood := paint(Color(0.26, 0.16, 0.1), 0.0, 0.0, 0.9)
	stalls.append({"at": foot, "yaw": yaw})
	for sx in [-1.7, 1.7]:
		bar(foot + turn * Vector3(sx, 0, 1.2), foot + turn * Vector3(sx, 2.5, 1.2), 0.1, wood)
		bar(foot + turn * Vector3(sx, 0, -1.2), foot + turn * Vector3(sx, 3.1, -1.2), 0.1, wood)
	for i in 6:
		block(foot + turn * Vector3((i - 2.5) * 0.66, 2.78, 0.15), Vector3(0.66, 0.05, 3.2), paint(cloth if i % 2 else second), yaw, false, Vector3(12.0, 0, 0))
		block(foot + turn * Vector3((i - 2.5) * 0.66, 2.3, 1.72), Vector3(0.62, 0.36, 0.04), paint(cloth if i % 2 else second), yaw, false)
	block(foot + turn * Vector3(0, 0.5, 0.7), Vector3(3.3, 1.0, 0.8), wood, yaw)
	block(foot + turn * Vector3(0, 1.03, 0.7), Vector3(3.5, 0.08, 1.0), paint(cloth.darkened(0.35)), yaw, false)
	surface(foot + turn * Vector3(0, 1.07, 0.7), 3.5, 1.0, yaw)
	for i in goods.size():
		art(str(goods[i][0]), pose(foot + turn * Vector3(-1.35 + 2.7 * i / maxf(goods.size() - 1, 1), 1.07 + float(goods[i][2]), 0.7), yaw + i * 47.0, float(goods[i][1])))
	light(foot + turn * Vector3(0, 2.2, 0.6), Color(1.0, 0.72, 0.4), 1.0, 5.0)


## Three blades that turn on a pole.
func turbine(x: float, z: float, tall: float, reach: float, yaw: float, seconds: float) -> void:
	var foot := on(x, z)
	var pale := paint(Color(0.72, 0.66, 0.58), 0.0, 0.2, 0.6)
	tube(foot - Vector3(0, 0.6, 0), 1.1, 1.2, paint(Color(0.3, 0.26, 0.23)), 0.8)
	tube(foot, 0.42, tall, pale, 0.5)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	block(foot + Vector3(0, tall + 0.2, 0), Vector3(0.9, 0.9, 2.4), pale, yaw, false)
	job(func(data: Dictionary) -> void:
		var hub := Node3D.new()
		hub.transform = Transform3D(turn, foot + Vector3(0, tall + 0.2, 0) + turn * Vector3(0, 0, 1.5))
		data.node.add_child(hub)
		var spin := Node3D.new()
		hub.add_child(spin)
		for i in 3:
			var blade := MeshInstance3D.new()
			blade.mesh = BoxMesh.new()
			blade.mesh.size = Vector3(0.55, reach, 0.12)
			blade.position = Vector3(0, reach * 0.5, 0).rotated(Vector3.BACK, TAU * i / 3.0)
			blade.rotation = Vector3(0, 0, TAU * i / 3.0)
			blade.material_override = pale
			spin.add_child(blade)
		spin.create_tween().set_loops().tween_property(spin, "rotation:z", TAU, seconds).as_relative())


# --- the sky ------------------------------------------------------------------------------------

## A world that hangs in the sky. colors: low, mid, high, air, star. sun is the way its light comes from.
func sky_globe(at: Vector3, radius: float, colors: Array, sun: Vector3, clouds := 0.4, bands := 0.0, tilt := Vector3.ZERO) -> void:
	job(func(data: Dictionary) -> void:
		var globe := MeshInstance3D.new()
		globe.mesh = SphereMesh.new()
		globe.mesh.radius = radius
		globe.mesh.height = radius * 2.0
		globe.mesh.radial_segments = 96
		globe.mesh.rings = 48
		globe.position = at
		globe.rotation_degrees = tilt
		globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var look := ShaderMaterial.new()
		look.shader = _clear_sky_shader()
		look.render_priority = -1 # before any rings, which it hides where they pass behind it
		for i in 5:
			look.set_shader_parameter(["low", "mid", "high", "air", "star_color"][i], colors[i])
		look.set_shader_parameter("star_dir", sun)
		look.set_shader_parameter("clouds", clouds)
		look.set_shader_parameter("bands", bands)
		look.set_shader_parameter("seed", radius * 0.01)
		globe.material_override = look
		data.node.add_child(globe))


## The planet shader of the space view, left alone by the haze of a site. It only adds light, so that the night side
## has the colour of the sky, like the moon by day.
static func _clear_sky_shader() -> Shader:
	if not _paints.has("sky globe"):
		var made := Shader.new()
		made.code = (load("res://scenes/space/shaders/planet.gdshader") as Shader).code.replace("render_mode ambient_light_disabled;", "render_mode ambient_light_disabled, fog_disabled, blend_add, depth_draw_always;")
		_paints["sky globe"] = made
	return _paints["sky globe"]


# --- life ----------------------------------------------------------------------------------------

## Somebody who goes round and round a way: [x, z] to pass, or [x, z, seconds, pose, yaw] to stop there. Nobody can
## talk to them. tools/world/find_way.gd works out a way that is clear.
func walker(look: String, points: Array, pace := 1.0) -> void:
	walkers.append({"look": outfit(look), "points": points, "pace": pace})


## Small animals round a spot: puff, snail, bot or shell. shy is how fast they run from people, 0 for not at all.
func critters(kind: String, x: float, z: float, count: int, roam: float, color: Color, second: Color, size := 1.0, pace := 1.0, shy := 5.0, glow := 0.0, steps := 5.0) -> void:
	herds.append({"kind": kind, "at": Vector2(x, z), "count": count, "roam": roam, "color": color, "second": second, "size": size, "pace": pace, "shy": shy, "glow": glow, "steps": steps})


## Animals from the packs: Alpaca, Husky or ShibaInu. shy is how fast they run from people. None where a copy of the
## game does not have the model.
func animals(kind: String, x: float, z: float, count: int, roam: float, size := 1.0, pace := 0.9, shy := 0.0) -> void:
	if ResourceLoader.exists(path_of("creatures/" + kind)):
		critters(kind, x, z, count, roam, Color.WHITE, Color.WHITE, size, pace, shy)
		herds[-1]["model"] = path_of("creatures/" + kind)


## Things that fly in wide rounds. call is a sound from sound_box.gd.
func flock(at: Vector3, count: int, reach: float, wide: float, color: Color, call_name: String, speed := 9.0, beat := 7.0, glow := 1.0) -> void:
	flocks.append({"at": at, "count": count, "reach": reach, "wide": wide, "color": color, "call": call_name, "speed": speed, "beat": beat, "glow": glow})


## A ship that passes over every so many seconds, by the clock. from and to are far apart and out of sight.
## thrown: starts slowly and goes faster and faster, like something that leaves a rail.
func flight(model: String, from: Vector3, to: Vector3, every: float, seconds: float, offset := 0.0, size := 1.0, turn := 180.0, color := Color(0.6, 0.85, 1.0), sound := "engine", thrown := false) -> void:
	flights.append({"model": model, "from": from, "to": to, "every": every, "seconds": seconds, "offset": offset, "size": size, "turn": turn, "color": color, "sound": sound, "thrown": thrown})


## Water that goes up by the clock.
func geyser(at: Vector3, every: float, lasts: float, offset: float, tall: float) -> void:
	geysers.append({"at": at, "every": every, "lasts": lasts, "offset": offset, "tall": tall})


## A worm as long as a street that goes from one hole in the ground to another, by the clock.
func great_worm(from: Vector3, to: Vector3, tall: float, radius: float, every: float, lasts: float, offset := 0.0) -> void:
	beasts.append({"from": from, "to": to, "tall": tall, "radius": radius, "every": every, "lasts": lasts, "offset": offset})


func site_name() -> String:
	return str(site.get("site_id")) if site != null and site.get("site_id") != null else ""


## A light ball, for blossom, foam and anything else that comes in hundreds.
func puff(middle: Vector3, radius: float, material: Material) -> void:
	job(func(data: Dictionary) -> void: _shape(data, "puff", material, pose(middle, 0.0, radius)))
