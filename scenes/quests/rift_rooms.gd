extends Node3D

## The rooms of one rift. Floors, walls, gates and things to use are the same on the server and for the
## people inside. Only clients see art, a line that says what to do, and a sky that is not there.

const Art = preload("res://game/art.gd")
const Layout = preload("res://game/quests/rift_layout.gd")
const Thing = preload("res://scenes/quests/rift_thing.gd")
const ENCOUNTER := "res://scenes/enemies/encounter.gd"
const TURN := {Vector2i(-1, 0): 0.0, Vector2i(0, -1): -90.0, Vector2i(1, 0): 180.0, Vector2i(0, 1): 90.0}
const MOOD := {"machines": Color(0.45, 0.8, 1.0), "brood": Color(0.55, 1.0, 0.5), "lost": Color(1.0, 0.72, 0.42)}
const THICK := 0.5
const SKIN := 0.4

var plan := {}
var number := 0
var run := {}
var camps: Array[Node3D] = []
var gates: Array[StaticBody3D] = []
var vault_gate: StaticBody3D
var _things := {}
var _art: Node3D
var _lamps: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _board: Label3D
var _say: Label
var _air: Environment
var _camera: Camera3D


func setup(from: Dictionary) -> void:
	name = "Rift_%d" % int(from.id)
	plan = from.plan
	number = int(from.number)


func _ready() -> void:
	var id := int(name.get_slice("_", 1))
	_build_solids()
	for i in plan.rooms.size():
		var room: Dictionary = plan.rooms[i]
		var camp: Node3D = load(ENCOUNTER).new()
		camp.name = "Camp_%d" % i
		var none: Array[String] = []
		camp.members = none
		camp.wake_range = 500.0
		camp.position = room.at
		add_child(camp)
		camps.append(camp)
		if i < plan.rooms.size() - 1:
			gates.append(_gate("Gate_%d" % i, Layout.doorway(room, room.way), room.way))
		if str(room.kind) == "lock":
			for lamp in 4:
				_thing("Lamp_%d" % lamp, id, "lamp", "Light the %s lamp" % Layout.LAMPS[lamp].to_lower(), Vector3(0.9, 2.4, 0.9), lamp_spot(room, lamp), lamp)
	vault_gate = _gate("VaultGate", Layout.doorway(plan.rooms[plan.vault.host], plan.vault_way), plan.vault_way)
	var last: Dictionary = plan.rooms.back()
	_thing("WayOut", id, "leave", "Leave the rift", Vector3(2.0, 3.0, 2.0), way_out())
	_thing("WayOutLast", id, "leave", "Leave the rift", Vector3(2.0, 3.0, 2.0), last.at + Vector3(8.0, 0, 8.0))
	_thing("Hoard", id, "hoard", "Take your share", Vector3(1.8, 1.4, 1.4), last.at)
	_thing("VaultHoard", id, "vault_hoard", "Open the old chest", Vector3(1.4, 1.2, 1.2), plan.vault.at)
	var wall: Array = Layout._wall_spots(plan, plan.rooms.size() - 1)[0]
	_thing("LastDoor", id, "knock", "Knock", Vector3(1.8, 2.6, 1.8), wall[0])
	_things.LastDoor.rotation_degrees.y = TURN[wall[1]] + 90.0
	_thing("Panel", id, "panel", "Pull the loose plate", Vector3(1.0, 1.6, 1.0), plan.panel[0])
	if DisplayServer.get_name() != "headless":
		_build_art()
	else:
		set_process(false)


## A corner of the first room, away from the way in and on.
func way_out() -> Vector3:
	return plan.rooms[0].at + Vector3(0, 0, 4.4)


static func lamp_spot(room: Dictionary, lamp: int) -> Vector3:
	return (room.at as Vector3) + Vector3(-5.5 if lamp % 2 == 0 else 5.5, 0, -3.6 if lamp < 2 else 3.6)


func _thing(label: String, id: int, what: String, prompt: String, size: Vector3, at: Vector3, extra := 0) -> void:
	var thing: Node3D = Thing.make(label, id, what, prompt, size, extra)
	thing.position = at
	add_child(thing)
	_things[label] = thing


func _bounds() -> AABB:
	var box := AABB(Vector3.ZERO, Vector3.ZERO)
	for cell: Vector2i in plan.cells:
		box = box.expand(Vector3(cell.x, 0, cell.y) * Layout.CELL)
	return box.grow(Layout.CELL)


func _build_solids() -> void:
	var solid := StaticBody3D.new()
	solid.name = "Solid"
	solid.collision_layer = 1
	solid.collision_mask = 0
	add_child(solid)
	var box := _bounds()
	var middle := box.get_center()
	for y: float in [-0.5, Layout.HEIGHT + 0.5]:
		_box(solid, Vector3(middle.x, y, middle.z), Vector3(box.size.x, 1.0, box.size.z))
	for wall: Array in _walls():
		_box(solid, wall[0] + Vector3(0, Layout.HEIGHT * 0.5, 0), wall[1])


## Every edge between floor and nothing, as [point on the ground, size].
func _walls() -> Array:
	var out := []
	for cell: Vector2i in plan.cells:
		for way: Vector2i in TURN:
			if not plan.cells.has(cell + way):
				var at := Vector3(cell.x, 0, cell.y) * Layout.CELL + Vector3(way.x, 0, way.y) * (Layout.CELL * 0.5 + THICK * 0.5 - 0.15)
				out.append([at, Vector3(THICK if way.x != 0 else Layout.CELL + THICK, Layout.HEIGHT, THICK if way.y != 0 else Layout.CELL + THICK)])
	return out


func _box(body: StaticBody3D, center: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = center
	body.add_child(shape)
	return shape


func _gate(label: String, at: Vector3, way: Vector2i) -> StaticBody3D:
	var gate := StaticBody3D.new()
	gate.name = label
	gate.collision_layer = 1
	gate.collision_mask = 0
	gate.position = at
	gate.rotation.y = PI * 0.5 if way.x != 0 else 0.0
	_box(gate, Vector3(0, Layout.HEIGHT * 0.5, 0), Vector3(Layout.CELL, Layout.HEIGHT, 0.5))
	add_child(gate)
	return gate


func _open_gate(gate: StaticBody3D, open: bool) -> void:
	gate.collision_layer = 0 if open else 1
	gate.visible = not open


## Shows what the server says.
func apply(state: Dictionary) -> void:
	run = state
	for i in gates.size():
		_open_gate(gates[i], i < int(run.at) or bool(run.done))
	_open_gate(vault_gate, bool(run.vault))
	_things.Panel.ready_to_use = not bool(run.vault)
	_things.VaultHoard.ready_to_use = bool(run.vault)
	_things.Hoard.ready_to_use = bool(run.done)
	_things.WayOutLast.ready_to_use = bool(run.done)
	# Only people who know what the wall is see a door in it.
	var knows: bool = multiplayer.is_server() or (Journal.mine.get("codex", []) as Array).has("rift_5")
	_things.LastDoor.ready_to_use = knows and (bool(run.done) or bool(run.get("friend", false)))
	var kind: String = plan.rooms[int(run.at)].kind
	for lamp in _lamps.size():
		var lit: bool = (run.lit as Array).has(lamp) or _lock_index() < int(run.at)
		_lamps[lamp].material_override = Art.tint(Layout.LAMP_COLORS[lamp] if lit else Color(Layout.LAMP_COLORS[lamp]).darkened(0.65), 4.0 if lit else 0.35)
	if _ring != null:
		_ring.visible = kind == "hold" and not bool(run.done)
		_ring.scale = Vector3.ONE * (1.0 - 0.12 * float(run.charge))
	if _board != null:
		_board.visible = _lock_index() >= int(run.at)
	if _say != null:
		_say.text = "RIFT%s   Room %d of %d\n%s" % [", DEPTH %d" % int(run.depth) if int(run.depth) > 0 else "", int(run.at) + 1, plan.rooms.size(), Journal.rifts.hint(run.merged({"plan": plan}))]


func _lock_index() -> int:
	for i in plan.rooms.size():
		if str(plan.rooms[i].kind) == "lock":
			return i
	return -1


# --- what people see -----------------------------------------------------------------------------

func _build_art() -> void:
	_art = Node3D.new()
	_art.name = "Art"
	add_child(_art)
	var mood: Color = MOOD[plan.family]
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var jobs := {}
	var add := func(piece: String, at: Transform3D) -> void:
		if not jobs.has(piece):
			jobs[piece] = []
		jobs[piece].append(at)
	var walls: Array = [["WallAstra_Straight_Flat", "TopPlates_Straight"], ["WallWideBand_Straight", "TopCables_Straight"], ["WallPipe_Straight", "TopSimple_Straight"], ["WallAstra_Straight_Divided", "TopAstra_Straight"]]
	var main: Array = walls[{"machines": 0, "brood": 2, "lost": 1}[plan.family]]
	for cell: Vector2i in plan.cells:
		var at := Vector3(cell.x, 0, cell.y) * Layout.CELL
		var turn := Basis(Vector3.UP, PI * 0.5 * float((cell.x + cell.y) & 1))
		add.call("Platform_DarkPlates" if rng.randf() < 0.6 else "Platform_Simple2", Transform3D(turn, at))
		add.call("Platform_DarkPlates", Transform3D(Basis(Vector3.RIGHT, PI), at + Vector3(0, Layout.HEIGHT, 0)))
		for way: Vector2i in TURN:
			if not plan.cells.has(cell + way):
				var pieces: Array = main if rng.randf() < 0.7 else walls[rng.randi() % walls.size()]
				for piece: String in pieces:
					add.call(piece, Transform3D(Basis(Vector3.UP, deg_to_rad(TURN[way])), at))
	for piece: String in jobs:
		_batch(Art.KIT + piece + ".gltf", jobs[piece])
	_casing()
	for i in plan.rooms.size() + 1:
		var room: Dictionary = plan.rooms[i] if i < plan.rooms.size() else plan.vault
		var color: Color = {"boss": Color(1.0, 0.4, 0.35), "vault": Color(1.0, 0.85, 0.5), "hold": Color(0.75, 0.5, 1.0)}.get(str(room.kind), mood)
		_light(room.at + Vector3(0, 3.9, 0), color.lerp(Color.WHITE, 0.35), 3.2, 8.0 + 3.0 * maxi(room.size.x, room.size.y) * 0.6)
		var half := Vector3(room.size.x, 0, room.size.y) * Layout.CELL * 0.5 - Vector3(0.3, 0, 0.3)
		for side in [-1.0, 1.0]:
			_glow_bar(room.at + Vector3(half.x * side, Layout.HEIGHT - 0.2, 0), Vector3(0.08, 0.08, half.z * 2.0), color)
			_glow_bar(room.at + Vector3(0, Layout.HEIGHT - 0.2, half.z * side), Vector3(half.x * 2.0, 0.08, 0.08), color)
		if room.way != Vector2i.ZERO:
			var door := Layout.doorway(room, room.way)
			var side := Vector3(absi(room.way.y), 0, absi(room.way.x))
			for end in [-1.0, 1.0]:
				_glow_bar(door + side * 1.95 * end + Vector3(0, 2.0, 0), Vector3(0.1, 4.0, 0.1), color)
	for gate in gates:
		var field := MeshInstance3D.new()
		field.mesh = BoxMesh.new()
		field.mesh.size = Vector3(3.9, 4.9, 0.08)
		field.position.y = Layout.HEIGHT * 0.5
		field.material_override = Art.tint(Color(0.6, 0.25, 0.9, 0.3), 0.45)
		gate.add_child(field)
	# Looks like the wall beside it, unless somebody listens.
	var false_wall := Node3D.new()
	false_wall.rotation_degrees.y = 90.0
	vault_gate.add_child(false_wall)
	for piece: String in main:
		Art.place(false_wall, Art.KIT + piece + ".gltf", Transform3D(Basis.IDENTITY, Vector3(1.9, 0, 0)))
		Art.place(false_wall, Art.KIT + piece + ".gltf", Transform3D(Basis(Vector3.UP, PI), Vector3(-1.9, 0, 0)))
	var wall_way: Vector2i = plan.panel[1]
	Art.place(_things.Panel, Art.KIT + "Prop_WallBand_BrokenPlate.gltf", Transform3D(Basis(Vector3.UP, deg_to_rad(TURN[wall_way])).scaled(Vector3.ONE * 0.9), Vector3(0, 1.0, 0)))
	_glow_bar(plan.panel[0] + Vector3(wall_way.x, 0, wall_way.y) * 0.1 + Vector3(0, 0.95, 0), Vector3(0.22, 0.05, 0.22), Color(1.0, 0.8, 0.4))
	for label: String in ["Hoard", "VaultHoard"]:
		Art.place_sized(_things[label], Art.ESSENTIALS + "Prop_Chest.gltf", 1.9 if label == "Hoard" else 1.3)
		_things[label].add_child(_lamp_light(Vector3(0, 1.8, 0), Color(1.0, 0.82, 0.45), 6.0))
	for label: String in ["WayOut", "WayOutLast"]:
		_things[label].add_child(portal(Color(0.4, 0.9, 1.0), "WAY OUT"))
	Art.place_sized(_things.LastDoor, Art.KIT + "Door_Frame_Square_Blocked.gltf", 3.4)
	_things.LastDoor.add_child(_lamp_light(Vector3(0, 1.6, 0.9), Color(1.0, 0.8, 0.5), 5.0))
	_dress_rooms(rng)
	_say_line()
	_make_air(mood)


func _dress_rooms(rng: RandomNumberGenerator) -> void:
	var props: Array = {"machines": ["Prop_Computer", "Prop_Locker", "Prop_Barrel_Large"], "brood": ["Prop_Barrel2_Open", "Prop_Crate_Tarp", "Prop_Barrel1"], "lost": ["Prop_Locker", "Prop_Crate", "Prop_GunRack"]}[plan.family]
	for i in plan.rooms.size():
		var room: Dictionary = plan.rooms[i]
		match str(room.kind):
			"hold":
				var edge := TorusMesh.new()
				edge.outer_radius = Journal.rifts.RING
				edge.inner_radius = edge.outer_radius - 0.16
				_ring = _part(edge, room.at + Vector3(0, 0.12, 0), Color(0.8, 0.5, 1.0), 2.5)
			"lock":
				for lamp in 4:
					var at := lamp_spot(room, lamp)
					Art.place_sized(_art, Art.KIT + "Column_Astra.gltf", 2.0, at)
					var ball := SphereMesh.new()
					ball.radius = 0.34
					ball.height = 0.68
					_lamps.append(_part(ball, at + Vector3(0, 2.4, 0), Layout.LAMP_COLORS[lamp], 0.4))
				_board = Label3D.new()
				_board.text = "\n".join((plan.clues as Array).map(func(c: Array) -> String: return Layout.say(c)))
				_board.font_size = 44
				_board.pixel_size = 0.0052
				_board.outline_size = 10
				_board.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				_board.modulate = Color(0.85, 0.95, 1.0)
				_board.position = room.at + Vector3(0, 2.5, 0)
				_art.add_child(_board)
		for spot: Array in Layout._wall_spots(plan, i):
			if (spot[0] as Vector3).distance_to(plan.panel[0]) < 3.0 or str(room.kind) in ["lock", "start"] or rng.randf() > 0.3:
				continue
			var inward: Vector3 = spot[0] - Vector3(spot[1].x, 0, spot[1].y) * 0.35
			var piece: String = props[rng.randi() % props.size()]
			Art.place(_art, Art.ESSENTIALS + piece + ".gltf", Art.at(inward, float(TURN[spot[1]]) + 90.0))


## Many copies of one model, drawn together.
func _batch(path: String, places: Array) -> void:
	var holder := Node3D.new()
	add_child(holder)
	var model := Art.place(holder, path)
	for part: MeshInstance3D in holder.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = part.mesh.duplicate()
		for i in mesh.get_surface_count():
			var swap := part.get_surface_override_material(i)
			if swap != null and mesh is ArrayMesh:
				mesh.surface_set_material(i, swap)
		var local := holder.global_transform.affine_inverse() * part.global_transform
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = places.size()
		for i in places.size():
			many.set_instance_transform(i, (places[i] as Transform3D) * local)
		var drawn := MultiMeshInstance3D.new()
		drawn.multimesh = many
		drawn.material_override = part.material_override
		_art.add_child(drawn)
	model.queue_free()
	holder.queue_free()


## The upright parts of the skin, as [center, size]. They stand behind the art of the walls, whose faces are on the
## very edge of the floor and whose pipes reach a third of a metre back, and never in another room.
func _skin() -> Array:
	var out := []
	for cell: Vector2i in plan.cells:
		for way: Vector2i in TURN:
			if plan.cells.has(cell + way):
				continue
			var along := Vector2i(absi(way.y), absi(way.x))
			var low := Layout.CELL * 0.5
			var high := low
			# Round an outer corner it goes on, and before the wall of a room across the corner it ends.
			if plan.cells.has(cell - along + way):
				low -= SKIN
			elif not plan.cells.has(cell - along):
				low += SKIN + THICK
			if plan.cells.has(cell + along + way):
				high -= SKIN
			elif not plan.cells.has(cell + along):
				high += SKIN + THICK
			var side := Vector3(along.x, 0, along.y)
			var out_way := Vector3(way.x, 0, way.y)
			var at := Vector3(cell.x, 0, cell.y) * Layout.CELL + out_way * (Layout.CELL * 0.5 + SKIN + THICK * 0.5) + side * (high - low) * 0.5
			out.append([at + Vector3(0, Layout.HEIGHT * 0.5, 0), out_way.abs() * THICK + side * (low + high) + Vector3(0, Layout.HEIGHT + 1.6, 0)])
	return out


## A dark skin behind the walls, so that no daylight comes in through the gaps.
func _casing() -> void:
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.02, 0.02, 0.03)
	dark.roughness = 1.0
	var box := _bounds()
	var middle := box.get_center()
	var slabs := [[Vector3(middle.x, -0.6, middle.z), Vector3(box.size.x, 0.6, box.size.z)], [Vector3(middle.x, Layout.HEIGHT + 0.9, middle.z), Vector3(box.size.x, 0.6, box.size.z)]]
	slabs.append_array(_skin())
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = BoxMesh.new()
	many.instance_count = slabs.size()
	for i in slabs.size():
		many.set_instance_transform(i, Transform3D(Basis.from_scale(slabs[i][1]), slabs[i][0]))
	var skin := MultiMeshInstance3D.new()
	skin.multimesh = many
	skin.material_override = dark
	_art.add_child(skin)


func _part(mesh: Mesh, at: Vector3, color: Color, power: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.material_override = Art.tint(color, power)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_art.add_child(part)
	return part


func _glow_bar(at: Vector3, size: Vector3, color: Color) -> void:
	var bar := BoxMesh.new()
	bar.size = size
	_part(bar, at, color, 2.5)


static func _lamp_light(at: Vector3, color: Color, reach: float, power := 1.6) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = power
	light.omni_range = reach
	light.light_specular = 0.3
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	return light


func _light(at: Vector3, color: Color, power: float, reach: float) -> void:
	_art.add_child(_lamp_light(at, color, reach, power))


## A standing ring of light with a word over it.
static func portal(color: Color, text: String) -> Node3D:
	var out := Node3D.new()
	for i in 2:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.outer_radius = 1.35 - i * 0.22
		torus.inner_radius = torus.outer_radius - 0.1
		ring.mesh = torus
		ring.position.y = 1.45
		ring.rotation = Vector3(PI * 0.5, 0.35 * i, 0)
		ring.material_override = Art.tint(color, 3.0)
		out.add_child(ring)
	var sheet := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.15
	disc.bottom_radius = 1.15
	disc.height = 0.02
	sheet.mesh = disc
	sheet.position.y = 1.45
	sheet.rotation.x = PI * 0.5
	sheet.material_override = Art.tint(Color(color, 0.35), 1.2)
	out.add_child(sheet)
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 10
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.position.y = 3.2
	out.add_child(label)
	out.add_child(_lamp_light(Vector3(0, 1.6, 0), color, 7.0))
	return out


func _say_line() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_say = Label.new()
	_say.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_say.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_say.position.y = 14
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_say.add_theme_font_size_override("font_size", 15)
	_say.add_theme_color_override("font_color", Color(0.9, 0.84, 1.0))
	_say.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.1))
	_say.add_theme_constant_override("outline_size", 5)
	layer.add_child(_say)


func _make_air(mood: Color) -> void:
	_air = Environment.new()
	_air.background_mode = Environment.BG_COLOR
	_air.background_color = Color(0.01, 0.01, 0.02)
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_air.ambient_light_color = mood.lerp(Color(0.6, 0.6, 0.8), 0.6)
	_air.ambient_light_energy = 0.42
	_air.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_air.glow_enabled = true
	_air.glow_intensity = 0.5
	_air.fog_enabled = true
	_air.fog_light_color = mood.darkened(0.8)
	_air.fog_density = 0.012


func _process(_delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		_camera = get_viewport().get_camera_3d()
	if _camera != null and _camera.environment != _air and _camera.is_inside_tree() and Journal.rifts.up_here(_camera.global_position):
		_camera.environment = _air

	for ring: Node in [_things.WayOut, _things.WayOutLast, _things.Hoard]:
		if ring.visible and ring.get_child_count() > 1:
			(ring.get_child(1) as Node3D).rotation.y += _delta * 0.4


func _exit_tree() -> void:
	if _camera != null and is_instance_valid(_camera) and _camera.environment == _air:
		_camera.environment = null
