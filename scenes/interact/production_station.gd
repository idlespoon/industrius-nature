extends Node3D

signal state_changed

@export var prompt_text := "Use station"
@export var max_range := 3.2
@export var entity_id := ""
@export var station_type := "workbench"
@export var input_width := 8
@export var input_height := 6
@export var output_width := 8
@export var output_height := 6

var input_inventory := InventoryGrid.new()
var output_inventory := InventoryGrid.new()
var queue: Array[Dictionary] = []
var active := false
var _open_peers := {}
var _seen_requests := {}
var _seen_tx := {}
var _mesh: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("production_station")
	if entity_id.is_empty():
		entity_id = str(name).to_lower()
	input_inventory.setup(input_width, input_height, "station_in_%s" % entity_id)
	output_inventory.setup(output_width, output_height, "station_out_%s" % entity_id)
	_mesh = get_node_or_null("Mesh") as MeshInstance3D
	if _mesh != null:
		_material = StandardMaterial3D.new()
		_mesh.material_override = _material
	_apply_visual()
	_show_model()
	if Production:
		Production.register_station(self)


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.7, 0.0)


func snapshot_state() -> Dictionary:
	return {
		"entity_id": entity_id,
		"station_type": station_type,
		"active": active,
		"input": input_inventory.to_dict(),
		"output": output_inventory.to_dict(),
		"queue": queue.duplicate(true),
		"seen_requests": _seen_requests.duplicate(true),
	}


func apply_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	active = bool(data.get("active", false))
	var input_data: Dictionary = data.get("input", {})
	var output_data: Dictionary = data.get("output", {})
	if not input_data.is_empty():
		input_inventory.from_dict(input_data)
		input_inventory.resize_keep_items(input_width, input_height)
	if not output_data.is_empty():
		output_inventory.from_dict(output_data)
		output_inventory.resize_keep_items(output_width, output_height)
	queue.clear()
	for job in data.get("queue", []):
		if typeof(job) == TYPE_DICTIONARY:
			queue.append(job)
	_seen_requests = (data.get("seen_requests", {}) as Dictionary).duplicate(true)
	_apply_visual()
	state_changed.emit()


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	_open_for(multiplayer.get_remote_sender_id())


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1 or not can_reach(from_position):
		return false
	_open_for(peer_id)
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_deposit(item_uid: String, x: int = -1, y: int = -1, quantity: int = -1, request_id: String = "") -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _accept_tx(peer_id, request_id):
		return
	var result: Dictionary = Production.deposit(self, peer_id, item_uid, x, y, quantity)
	_open_peers[peer_id] = true
	sync_state.rpc_id(peer_id, snapshot_state())
	_reply(peer_id, result)


@rpc("any_peer", "reliable", "call_remote")
func request_take(bin: String, item_uid: String, x: int = -1, y: int = -1, quantity: int = -1, request_id: String = "") -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _accept_tx(peer_id, request_id):
		return
	var result: Dictionary = Production.take(self, peer_id, bin, item_uid, x, y, quantity)
	_open_peers[peer_id] = true
	sync_state.rpc_id(peer_id, snapshot_state())
	_reply(peer_id, result)


@rpc("any_peer", "reliable", "call_remote")
func request_move(bin: String, item_uid: String, x: int, y: int, quantity: int = -1, request_id: String = "") -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if not _accept_tx(peer_id, request_id):
		return
	var result: Dictionary = Production.move_inside(self, peer_id, bin, item_uid, x, y, quantity)
	_reply(peer_id, result)


@rpc("any_peer", "reliable", "call_remote")
func request_start(recipe_id: String, request_id: String) -> void:
	if not multiplayer.is_server():
		return
	# Clients may name a recipe and a request id. They cannot supply quantities or times.
	Production.submit_job(self, multiplayer.get_remote_sender_id(), recipe_id, request_id)


@rpc("authority", "reliable", "call_local")
func sync_state(data: Dictionary) -> void:
	apply_state(data)


func broadcast() -> void:
	state_changed.emit()
	_apply_visual()
	var data := snapshot_state()
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		for peer_id in _open_peers.keys():
			sync_state.rpc_id(int(peer_id), data)
	if multiplayer.is_server() and Persist:
		Persist.mark_world_dirty()


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	var host := get_parent()
	if host != null and host.has_method("can_use") and not bool(host.can_use(str(player.get("character_id")))):
		if player.has_method("client_inventory_feedback"):
			player.client_inventory_feedback.rpc_id(peer_id, "permission")
		return
	_open_peers[peer_id] = true
	sync_state.rpc_id(peer_id, snapshot_state())
	if player.has_method("client_open_production"):
		player.client_open_production.rpc_id(peer_id, get_path())


func _accept_tx(peer_id: int, request_id: String) -> bool:
	var clean := request_id.strip_edges()
	if clean.is_empty():
		return true
	if clean.length() > 64:
		return false
	var key := "%d:%s" % [peer_id, clean]
	if _seen_tx.has(key):
		return false
	_seen_tx[key] = true
	if _seen_tx.size() > 256:
		_seen_tx.clear()
		_seen_tx[key] = true
	return true


func _reply(peer_id: int, result: Dictionary) -> void:
	var player := _player_for(peer_id)
	if player != null and player.has_method("client_inventory_feedback") and not bool(result.get("ok", false)):
		player.client_inventory_feedback.rpc_id(peer_id, str(result.get("reason", "rejected")))


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _apply_visual() -> void:
	if _material == null:
		return
	var color := Color(0.45, 0.28, 0.16)
	if station_type == "furnace":
		color = Color(0.42, 0.22, 0.16)
	elif station_type == "fabricator":
		color = Color(0.28, 0.34, 0.4)
	if active:
		color = color.lightened(0.25)
	_material.albedo_color = color


func _show_model() -> void:
	var WorldModels = load("res://game/world_models.gd")
	WorldModels.hide_mesh(self)
	var path := "res://art/props/survival/workbench.glb"
	var target := Vector3(1.35, 1.05, 1.05)
	if station_type == "furnace":
		path = "res://art/props/factory/machine-window.glb"
		target = Vector3(1.35, 1.45, 1.45)
	elif station_type == "fabricator":
		path = "res://art/props/factory/machine.glb"
		target = Vector3(1.7, 1.45, 1.4)
	WorldModels.show_fitted(self, path, target)
