extends Node3D

## Something to use in a rift, or the door to one. What it does is decided by the rifts on the server.

@export var prompt_text := "Use"
@export var max_range := 3.2

var action := ""
var run_id := 0
var site := ""
var arg := 0
## Things that are not there yet, or not any more, cannot be used.
var ready_to_use := true:
	set(value):
		ready_to_use = value
		visible = value
		if _shape != null:
			_shape.set_deferred("disabled", not value)
var _shape: CollisionShape3D
var _check := 0.0


static func make(label: String, run: int, what: String, prompt: String, size: Vector3, extra := 0) -> Node3D:
	var node: Node3D = load("res://scenes/quests/rift_thing.gd").new()
	node.name = label
	node.run_id = run
	node.action = what
	node.prompt_text = prompt
	node.arg = extra
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 4
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position.y = size.y * 0.5
	body.add_child(shape)
	node.add_child(body)
	node._shape = shape
	return node


func _ready() -> void:
	add_to_group("interactable")
	set_process(action == "enter")
	if action == "enter":
		ready_to_use = false


## The door in the world follows the last calmed anomaly.
func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.4
	var open: bool = Journal.rifts.door_open(site)
	if open:
		global_position = Journal.anomalies.here[site].at
		if get_child_count() == 1 and DisplayServer.get_name() != "headless":
			add_child(load("res://scenes/quests/rift_rooms.gd").portal(Color(0.72, 0.45, 1.0), "RIFT"))
		var depth := int(Journal.anomalies.here[site].get("depth", 0))
		var level := int(Journal.anomalies.SITES[site].level) + depth
		prompt_text = "Enter the rift: enemies of level %d" % level
		for sign: Label3D in find_children("*", "Label3D", true, false):
			sign.text = "RIFT%s\nEnemies of level %d" % [", DEPTH %d" % depth if depth > 0 else "", level]
			sign.position.y = 3.4
	if open != ready_to_use:
		ready_to_use = open


func can_reach(from_position: Vector3) -> bool:
	return ready_to_use and focus_point().distance_to(from_position + Vector3(0, 0.9, 0)) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if multiplayer.is_server():
		apply_interact_for_test(multiplayer.get_remote_sender_id(), Vector3.INF)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	var player: Node3D = Fleet.player_of(peer_id)
	if player == null or not can_reach(player.global_position if from_position == Vector3.INF else from_position):
		return false
	Journal.rifts.use(player, action, run_id, site, arg)
	return true
