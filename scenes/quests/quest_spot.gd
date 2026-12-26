extends Node3D

## One thing of the story in the world: a screen to read, a shard, a pylon, a hidden cube of light.
## What using it does is decided by the Journal on the server.

const Art = preload("res://game/art.gd")
const Story = preload("res://game/quests/story.gd")

@export var prompt_text := "Look closer"
@export var max_range := 3.6

const PROMPTS := {"terminal": "Read", "room": "Read", "shard": "Take", "pylon": "Strike the", "crystal": "Strike the", "bell": "Ring the", "stone": "Touch the", "lock": "Examine", "relay": "Approach", "cache": "Open", "echo": "Touch", "board": "Read the"}
const BOARD_WIDTH := 2.3
const TITLES := {"cache": "hidden cache", "echo": "cube of light", "board": "contract board"}

var spot_id := ""
var spec := {}
var _art: Node3D
var _light: OmniLight3D
var _spin: Node3D
var _lit := 0.0
var _time := 0.0


func setup(id: String) -> void:
	spot_id = id
	spec = Story.SPOTS[id]
	name = id
	rotation_degrees.y = float(spec.get("yaw", 0.0))


func _ready() -> void:
	var kind := str(spec.kind)
	if kind in ["landmark", "salvage", "lamp"]:
		set_process(kind != "landmark" and DisplayServer.get_name() != "headless")
		return
	add_to_group("interactable")
	add_to_group("quest_spot")
	prompt_text = "%s %s" % [PROMPTS.get(kind, "Use"), TITLES.get(kind, str(spec.title).to_lower() if kind in ["pylon", "crystal", "shard", "bell", "stone"] else str(spec.title))]
	prompt_text = str(spec.get("prompt", prompt_text))
	var body := StaticBody3D.new()
	body.name = "Body"
	# Solid things also stop people, small ones do not.
	body.collision_layer = 4 if kind in ["echo", "shard", "bell", "stone"] else 5
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = {"pylon": Vector3(1.0, 3.4, 1.0), "crystal": Vector3(1.4, 2.6, 1.4), "relay": Vector3(3.0, 5.0, 3.0), "echo": Vector3(0.9, 1.0, 0.9), "shard": Vector3(1.0, 1.8, 1.0), "cache": Vector3(1.3, 0.9, 0.9), "lock": Vector3(2.4, 2.4, 1.0), "bell": Vector3(1.6, 3.0, 1.6), "stone": Vector3(1.6, 1.0, 1.6), "board": Vector3(BOARD_WIDTH, 1.9, 0.8)}.get(kind, Vector3(1.1, 1.9, 0.8))
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	body.add_child(shape)
	add_child(body)
	if kind == "relay":
		max_range = 5.0
	set_process(DisplayServer.get_name() != "headless")
	if kind == "lock":
		# The way in opens for each player who has solved it, on the server and on their own computer.
		var timer := Timer.new()
		timer.wait_time = 0.4
		timer.autostart = true
		timer.timeout.connect(_let_through.bind(body))
		add_child(timer)


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func opened_by(player: Node) -> bool:
	var found: Dictionary = Journal.state_of(str(player.character_id)).found if multiplayer.is_server() else Journal.mine.get("found", {})
	return found.has(str(spec.puzzle))


func _let_through(body: StaticBody3D) -> void:
	for player: PhysicsBody3D in get_tree().get_nodes_in_group("player"):
		if str(player.character_id).is_empty() or player.global_position.distance_to(global_position) > 40.0:
			continue
		if not multiplayer.is_server() and int(player.owner_peer_id) != multiplayer.get_unique_id():
			continue
		if opened_by(player):
			player.add_collision_exception_with(body)


func focus_point() -> Vector3:
	return global_position + Vector3(0, 0.5 if str(spec.kind) in ["echo", "cache"] else 1.2, 0)


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if multiplayer.is_server():
		apply_interact_for_test(multiplayer.get_remote_sender_id(), Vector3.INF)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	var player: Node3D = Fleet.player_of(peer_id)
	if player == null or not can_reach(player.global_position if from_position == Vector3.INF else from_position):
		return false
	Journal.use_spot(player, spot_id)
	return true


## A pylon or crystal sounds and shines for a while.
func light_up(seconds: float) -> void:
	_lit = maxf(_lit, seconds)
	if DisplayServer.get_name() == "headless":
		return
	var tones := {"amber": 0.7, "cyan": 0.94, "violet": 1.12, "white": 1.4, "bell_1": 0.7, "bell_2": 0.79, "bell_3": 0.88, "bell_4": 1.05, "bell_5": 1.18, "bell_6": 1.41, "bell_7": 1.57, "1": 0.8, "2": 0.95, "3": 1.1, "4": 1.3, "5": 1.5}
	var sound := AudioStreamPlayer3D.new()
	sound.stream = Art.sound("forceField_000")
	sound.pitch_scale = float(tones.get(str(spec.get("key", "")), 1.0))
	sound.unit_size = 14.0
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	if sound.stream != null:
		sound.play()
	else:
		sound.queue_free()


func _process(delta: float) -> void:
	if _art == null:
		return
	_time += delta
	_lit = maxf(0.0, _lit - delta)
	var found: bool = (Journal.mine.get("found", {}) as Dictionary).has(spot_id)
	var kind := str(spec.kind)
	if kind in ["echo", "shard", "salvage"]:
		# Everyone finds their own, so what is taken only disappears for the one who took it.
		_art.visible = not found
	if kind == "lock":
		var open: bool = (Journal.mine.get("found", {}) as Dictionary).has(str(spec.puzzle))
		_art.position.y = move_toward(_art.position.y, 3.1 if open else 0.0, delta * 1.6)
	if _spin != null:
		_spin.rotation.y += delta * 0.8
		_spin.position.y = 1.0 + sin(_time * 1.6) * 0.08 if kind == "shard" else 0.45 + sin(_time * 1.6) * 0.05
	if _light != null:
		var base: float = 0.35 if kind in ["pylon", "crystal", "lamp"] else (0.0 if kind == "bell" else 1.0)
		_light.light_energy = lerpf(_light.light_energy, 4.0 if _lit > 0.0 else base, minf(1.0, delta * 6.0))


func show_art() -> void:
	if _art != null or str(spec.kind) == "landmark" and not spec.has("look"):
		return
	_art = Node3D.new()
	_art.name = "Art"
	add_child(_art)
	match str(spec.kind):
		"terminal", "room":
			match str(spec.get("look", "screen")):
				"none": # the place has built it
					pass
				"cart":
					_cart()
				"wreck":
					_wreck()
				"marker":
					_slab()
					_plate(Vector3(0, 1.0, 0.7), Color(1.0, 0.8, 0.4))
				_:
					_screen()
					_glow(Vector3(0, 1.3, 0.6), Color(0.3, 0.85, 1.0), 4.0)
		"board":
			Art.place_sized(_art, Art.ESSENTIALS + "Prop_Screen.gltf", BOARD_WIDTH)
			_header("CONTRACTS", Color(0.95, 0.72, 0.3))
			_glow(Vector3(0, 1.4, 0.8), Color(1.0, 0.75, 0.35), 5.0)
		"lock":
			Art.place_sized(_art, Art.KIT + "Door_Frame_Square_Blocked.gltf", 3.2)
			_glow(Vector3(0, 1.4, 0.8), Color(1.0, 0.25, 0.15), 6.0)
		"pylon":
			Art.place_sized(_art, Art.KIT + "Column_Astra.gltf", 3.4)
			_orb(Vector3(0, 3.7, 0), 0.32, spec.color)
			_glow(Vector3(0, 3.7, 0), spec.color, 9.0)
		"bell":
			# The flower itself belongs to the place. This is the light in it, and a ring to stand on.
			_orb(Vector3(0, 0.12, 0), 0.16, spec.color)
			_glow(Vector3(0, 2.6, 0), spec.color, 11.0)
		"stone":
			_glow(Vector3(0, 1.0, 0), Color(0.4, 1.0, 0.85), 4.0)
		"crystal":
			for i in 5:
				_crystal(Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (0.0 if i == 0 else 0.42), 2.5 if i == 0 else 1.0 + 0.22 * i, i * 17.0, spec.color)
			_glow(Vector3(0, 1.6, 0), spec.color, 8.0)
		"relay":
			Art.place_sized(_art, Art.ESSENTIALS + "Prop_SatelliteDish.gltf", 5.4)
			for i in 6:
				_crystal(Vector3(sin(i * 1.05), 0, cos(i * 1.05)) * 2.3, 1.2 + (i % 3) * 0.5, 14.0, Color(0.75, 0.4, 1.0))
			_glow(Vector3(0, 2.6, 0), Color(0.8, 0.5, 1.0), 14.0)
		"landmark":
			if str(spec.look) == "relay":
				Art.place_sized(_art, Art.ESSENTIALS + "Prop_SatelliteDish.gltf", 9.0, Vector3(0, -0.6, 0), 0.0)
				_glow(Vector3(0, 4.0, 0), Color(0.45, 0.8, 1.0), 26.0)
			else:
				var hull := Art.place_sized(_art, Art.SHIPS + str(spec.look) + ".gltf", 26.0, Vector3(0, -1.5, 0), 35.0)
				hull.rotation_degrees.z = 38.0
				_glow(Vector3(0, 7.0, 0), Color(0.5, 0.9, 0.85), 24.0)
		"salvage":
			Art.place_sized(_art, Art.ESSENTIALS + "Prop_Chest.gltf", 2.2, Vector3.ZERO, 25.0)
			_orb(Vector3(0, 3.2, 0), 0.28, Color(1.0, 0.7, 0.3))
			_glow(Vector3(0, 2.0, 0), Color(1.0, 0.7, 0.3), 14.0)
		"lamp":
			Art.place_sized(_art, Art.KIT + "Column_Astra.gltf", 6.0 + float(spec.get("lift", 0.0)), Vector3(0, -1.0 - float(spec.get("lift", 0.0)), 0))
			_orb(Vector3(0, 5.5, 0), 0.7, spec.color)
			_glow(Vector3(0, 5.5, 0), spec.color, 20.0)
		"cache":
			Art.place_sized(_art, Art.ESSENTIALS + "Prop_Chest.gltf", 1.2)
		"shard":
			_spin = Node3D.new()
			_art.add_child(_spin)
			_gem()
			_glow(Vector3(0, 1.0, 0), Color(0.7, 0.45, 1.0), 5.0)
		"echo":
			_spin = Node3D.new()
			_art.add_child(_spin)
			var cube := MeshInstance3D.new()
			cube.mesh = BoxMesh.new()
			cube.mesh.size = Vector3.ONE * 0.2
			cube.rotation_degrees = Vector3(35, 0, 45)
			cube.material_override = Art.tint(Color(0.85, 0.95, 1.0), 2.5)
			_spin.add_child(cube)
			_glow(Vector3(0, 0.5, 0), Color(0.7, 0.9, 1.0), 3.0)


## An ore cart that lost a wheel: a covered load that leans, and what fell off it.
func _cart() -> void:
	var load_up := Art.place_sized(_art, Art.ESSENTIALS + "Prop_Crate_Tarp_Large.gltf", 1.5, Vector3(0, 0.12, -0.3), 12.0)
	load_up.rotation_degrees.z = 9.0
	Art.place_sized(_art, Art.ESSENTIALS + "Prop_Crate.gltf", 0.7, Vector3(1.55, 0, 0.5), 38.0)
	var barrel := Art.place_sized(_art, Art.ESSENTIALS + "Prop_Barrel2_Open.gltf", 0.9, Vector3(-1.5, 0.3, 0.6), 20.0)
	barrel.rotation_degrees.x = 90.0
	_glow(Vector3(0, 1.7, 0.4), Color(1.0, 0.72, 0.35), 5.0)


func _wreck() -> void:
	var ship: String = {"rus_vane": "Omen", "rus_iron": "Challenger", "rus_solace": "Striker"}.get(spot_id, "Bob")
	var hull := Art.place_sized(_art, Art.SHIPS + ship + ".gltf", 13.0, Vector3(0, -1.0, -7.5), 35.0)
	hull.rotation_degrees.z = 14.0
	hull.rotation_degrees.x = -9.0
	_screen()
	_glow(Vector3(0, 1.3, 0.6), Color(1.0, 0.55, 0.25), 6.0)


## A reading post: a small computer on a stand.
## A sign fixed to the top edge of the board, readable from both sides.
func _header(text: String, color: Color) -> void:
	var top := BOARD_WIDTH * 0.77
	var sign_box := MeshInstance3D.new()
	sign_box.mesh = BoxMesh.new()
	sign_box.mesh.size = Vector3(BOARD_WIDTH * 0.62, 0.3, 0.12)
	sign_box.position = Vector3(0, top + 0.1, 0)
	sign_box.material_override = Art.tint(Color(0.1, 0.11, 0.13), 0.0)
	_art.add_child(sign_box)
	for side: float in [1.0, -1.0]:
		var label := Label3D.new()
		label.text = text
		label.modulate = color
		label.font_size = 44
		label.pixel_size = 0.005
		label.outline_size = 6
		label.double_sided = false
		label.position = Vector3(0, top + 0.1, 0.065 * side)
		label.rotation_degrees.y = 0.0 if side > 0.0 else 180.0
		label.visibility_range_end = 60.0
		_art.add_child(label)


func _screen() -> void:
	Art.place_sized(_art, Art.ESSENTIALS + "Prop_Computer.gltf", 1.5)


func _slab() -> void:
	for part: Array in [[Vector3(1.3, 0.25, 0.7), Vector3(0, 0.1, 0), 0.0], [Vector3(0.95, 1.5, 0.2), Vector3(0, 0.95, 0), -4.0]]:
		var stone := MeshInstance3D.new()
		stone.mesh = BoxMesh.new()
		stone.mesh.size = part[0]
		stone.position = part[1]
		stone.rotation_degrees.x = part[2]
		var look := Art.tint(Color(0.23, 0.24, 0.27), 0.0)
		look.roughness = 0.8
		stone.material_override = look
		_art.add_child(stone)


## Dark glass cut to a point at both ends, with a light caught inside and splinters around it.
func _gem() -> void:
	var glass := Art.tint(Color(0.5, 0.3, 0.95, 0.8), 0.9)
	glass.roughness = 0.05
	glass.metallic = 0.3
	for i in 5:
		var size := 1.0 if i == 0 else 0.22
		for end in [1.0, -1.0]:
			var half := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.radial_segments = 5
			mesh.rings = 1
			mesh.top_radius = 0.0
			mesh.bottom_radius = 0.17 * size
			mesh.height = (0.5 if end > 0.0 else 0.28) * size
			half.mesh = mesh
			half.material_override = glass
			half.rotation_degrees.x = 0.0 if end > 0.0 else 180.0
			half.position = Vector3(0, mesh.height * 0.5 * end, 0) + (Vector3.ZERO if i == 0 else Vector3(sin(i * PI * 0.5) * 0.36, 0.12 * (i - 2.5), cos(i * PI * 0.5) * 0.36))
			_spin.add_child(half)
	var core := MeshInstance3D.new()
	core.mesh = SphereMesh.new()
	core.mesh.radius = 0.08
	core.mesh.height = 0.16
	core.material_override = Art.tint(Color(0.85, 0.65, 1.0), 4.0)
	_spin.add_child(core)


func _orb(at: Vector3, radius: float, color: Color) -> void:
	var orb := MeshInstance3D.new()
	orb.mesh = SphereMesh.new()
	orb.mesh.radius = radius
	orb.mesh.height = radius * 2.0
	orb.material_override = Art.tint(color, 1.6)
	orb.position = at
	_art.add_child(orb)


func _crystal(at: Vector3, tall: float, lean: float, color: Color, parent: Node3D = null) -> void:
	var piece := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 1
	mesh.top_radius = 0.02
	mesh.bottom_radius = tall * 0.14
	mesh.height = tall
	piece.mesh = mesh
	piece.material_override = Art.tint(Color(color, 0.85), 0.7)
	piece.rotation_degrees = Vector3(lean * 0.6, at.x * 90.0, lean if at.x < 0.0 else -lean)
	piece.position = at + Vector3(0, tall * 0.45, 0)
	(parent if parent != null else _art).add_child(piece)


func _glow(at: Vector3, color: Color, reach: float) -> void:
	_light = OmniLight3D.new()
	_light.light_color = color
	_light.omni_range = reach
	_light.position = at
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 45.0
	_art.add_child(_light)


func _plate(at: Vector3, color: Color, text := "") -> void:
	var label := Label3D.new()
	label.text = text if not text.is_empty() else str(spec.title)
	label.modulate = color
	label.font_size = 40
	label.pixel_size = 0.005
	label.outline_size = 8
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.visibility_range_end = 40.0
	_art.add_child(label)
