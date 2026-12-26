extends Node3D

## A wild plant, a place to dig, or a pot anybody can cook in. The homestead on the server decides what it gives.

const Art = preload("res://game/art.gd")
const Data = preload("res://game/quests/homestead.gd")

@export var prompt_text := "Pick"
@export var max_range := 3.2

var kind := "plant"
var thing_id := ""
var crop := ""
var _art: Node3D
var _check := 0.0


static func make(what: String, id: String, grows: String) -> Node3D:
	var node: Node3D = load("res://scenes/quests/field_thing.gd").new()
	node.name = id
	node.kind = what
	node.thing_id = id
	node.crop = grows
	node.prompt_text = {"plant": "Pick %s" % str(Data.CROPS.get(grows, {}).get("name", "")).to_lower(), "dig": "Dig", "pot": "Use the cooking pot"}[what]
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 5 if what == "pot" else 4
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = {"plant": Vector3(1.0, 1.3, 1.0), "dig": Vector3(1.6, 0.7, 1.6), "pot": Vector3(1.0, 1.1, 1.0)}[what]
	shape.position.y = shape.shape.size.y * 0.5
	body.add_child(shape)
	node.add_child(body)
	return node


func _ready() -> void:
	add_to_group("interactable")
	set_process(DisplayServer.get_name() != "headless")


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0, 0.6, 0)


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if multiplayer.is_server():
		apply_interact_for_test(multiplayer.get_remote_sender_id(), Vector3.INF)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	var player: Node3D = Fleet.player_of(peer_id)
	if player == null or not can_reach(player.global_position if from_position == Vector3.INF else from_position):
		return false
	Journal.homestead.use(player, self)
	return true


## Everyone picks their own, so a plant is only bare for the one who picked it.
func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.7
	# These can arrive after the rest of the place has been drawn.
	if _art == null and is_visible_in_tree() and get_parent().has_meta("shown"):
		show_art()
	if kind != "pot" and _art != null:
		_art.visible = Journal.homestead.rests(Journal.mine, thing_id) <= 0


func show_art() -> void:
	if _art != null:
		return
	_art = Node3D.new()
	add_child(_art)
	match kind:
		"plant":
			for i in 3:
				var way := Vector3(sin(i * 2.1), 0, cos(i * 2.1)) * 0.32
				plant(_art, Data.CROPS[crop], [1.15, 0.8, 0.65][i], way, i * 100.0, true)
		"dig":
			for i in 5:
				var way := Vector3(sin(i * 1.3), -0.02, cos(i * 1.3)) * (0.35 + 0.12 * (i % 3))
				Art.place_sized(_art, Data.ENV + "Rock_%d.gltf" % (1 + i % 4), 0.32 + 0.08 * (i % 3), way, i * 50.0)
			Art.place_sized(_art, Data.NATURE + "bones.glb", 0.55, Vector3(0, 0.03, 0), 30.0)
		"pot":
			pot(_art)


## One plant with fruit in its own color. Also used for what grows in a planter.
static func plant(parent: Node3D, spec: Dictionary, tall: float, at: Vector3, yaw: float, ripe: bool) -> void:
	Art.place_sized(parent, Data.ENV + "%s.gltf" % spec.model, tall, at, yaw)
	if not ripe:
		return
	for i in 4:
		var fruit := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.055 * clampf(tall, 0.7, 1.2)
		ball.height = ball.radius * 2.2
		ball.radial_segments = 10
		ball.rings = 5
		fruit.mesh = ball
		fruit.material_override = Art.tint(spec.color, 0.7)
		var turn := deg_to_rad(yaw) + i * 1.7
		fruit.position = at + Vector3(sin(turn) * tall * 0.24, tall * (0.3 + 0.13 * i), cos(turn) * tall * 0.24)
		parent.add_child(fruit)


## A field stove with a pot on it.
static func pot(parent: Node3D) -> void:
	for part: Array in [[0.42, 0.36, 0.5, 0.25, Color(0.2, 0.22, 0.26), 0.0], [0.3, 0.3, 0.05, 0.53, Color(1.0, 0.45, 0.12), 2.2], [0.33, 0.27, 0.34, 0.74, Color(0.62, 0.66, 0.7), 0.0], [0.29, 0.29, 0.02, 0.9, Color(0.85, 0.5, 0.2), 0.25]]:
		var piece := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[0]
		mesh.bottom_radius = part[1]
		mesh.height = part[2]
		mesh.radial_segments = 16
		piece.mesh = mesh
		piece.position.y = part[3]
		piece.material_override = Art.tint(part[4], part[5])
		parent.add_child(piece)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.6, 0.25)
	glow.omni_range = 3.5
	glow.light_energy = 0.8
	glow.position.y = 1.2
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 25.0
	parent.add_child(glow)
