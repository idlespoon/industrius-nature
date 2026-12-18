extends Node3D

signal opened(peer_id: int)
signal inventory_changed

@export var prompt_text := "Open crate"
@export var max_range := 3.0
@export var grid_width := 5
@export var grid_height := 4
@export var entity_id := ""

var inventory := InventoryGrid.new()
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
var _open_peers := {}


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("storage_container")
	if entity_id.is_empty():
		entity_id = str(name)
	if inventory.width != grid_width or inventory.height != grid_height or inventory.inventory_id.is_empty():
		inventory.setup(grid_width, grid_height, "storage_%s" % entity_id.to_lower())
	_mesh = get_node_or_null("Mesh") as MeshInstance3D
	if _mesh != null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.42, 0.3, 0.18)
		_mesh.material_override = _material


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.6, 0.0)


func snapshot() -> Dictionary:
	return inventory.to_dict()


func apply_snapshot(data: Dictionary) -> void:
	inventory.from_dict(data)
	inventory_changed.emit()


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_open_for(peer_id)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1 or not can_reach(from_position):
		return false
	_open_for(peer_id)
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_place(item_uid: String, x: int, y: int, from_player: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	if from_player:
		if not player.has_method("server_transfer_to_container"):
			return
		if player.server_transfer_to_container(self, item_uid, x, y):
			_broadcast_inventory()
		elif player.has_method("client_inventory_feedback"):
			player.client_inventory_feedback.rpc_id(peer_id, "full")
	else:
		var moved: Dictionary = inventory.move_or_merge(item_uid, x, y)
		if bool(moved.get("ok", false)):
			_broadcast_inventory()
		elif player.has_method("client_inventory_feedback"):
			player.client_inventory_feedback.rpc_id(peer_id, str(moved.get("reason", "blocked")))


@rpc("any_peer", "reliable", "call_remote")
func request_take(item_uid: String, x: int, y: int) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	if not player.has_method("server_transfer_from_container"):
		return
	if player.server_transfer_from_container(self, item_uid, x, y):
		_broadcast_inventory()


@rpc("any_peer", "reliable", "call_remote")
func request_rotate(item_uid: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	var item := inventory.get_item(item_uid)
	if item == null:
		return
	if inventory.set_rotated(item_uid, not item.rotated):
		_broadcast_inventory()


@rpc("authority", "reliable", "call_local")
func sync_inventory(data: Dictionary) -> void:
	apply_snapshot(data)


func seed_item(def_id: String, quantity: int, x: int, y: int) -> void:
	var item: ItemInstance = Items.catalog().make_instance(def_id, quantity)
	inventory.place(item, x, y)


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	_open_peers[peer_id] = true
	opened.emit(peer_id)
	player._open_container_path = get_path()
	sync_inventory.rpc_id(peer_id, snapshot())
	if player.has_method("client_open_container"):
		player.client_open_container.rpc_id(peer_id, get_path())


func _broadcast_inventory() -> void:
	inventory_changed.emit()
	var data := snapshot()
	for peer_id in _open_peers.keys():
		sync_inventory.rpc_id(int(peer_id), data)
	if multiplayer.is_server() and Persist:
		Persist.mark_world_dirty()


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null
