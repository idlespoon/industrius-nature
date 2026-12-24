extends Node3D

signal state_changed

@export var prompt_text := "Generator project"
@export var max_range := 3.2
@export var entity_id := "generator_project"

const REQUIRED_DEF := "industrial_generator"
const REQUIRED_QTY := 1

var inventory := InventoryGrid.new()
var completed := false
var contributions := {} # character_id -> delivered qty
var _open_peers := {}
var _mesh: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("generator_project")
	inventory.setup(6, 5, "project_%s" % entity_id)
	_mesh = get_node_or_null("Mesh") as MeshInstance3D
	if _mesh != null:
		_material = StandardMaterial3D.new()
		_mesh.material_override = _material
	_apply_visual()
	var WorldModels = load("res://game/world_models.gd")
	WorldModels.hide_mesh(self)
	WorldModels.show_fitted(self, "res://art/props/factory/machine-fortified.glb", Vector3(1.5, 1.55, 1.7))


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.6, 0.0)


func snapshot_state() -> Dictionary:
	return {
		"entity_id": entity_id,
		"completed": completed,
		"contributions": contributions.duplicate(true),
		"inventory": inventory.to_dict(),
	}


func apply_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	completed = bool(data.get("completed", false))
	contributions = (data.get("contributions", {}) as Dictionary).duplicate(true)
	var inv: Dictionary = data.get("inventory", {})
	if not inv.is_empty():
		inventory.from_dict(inv)
		inventory.resize_keep_items(6, 5)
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
func request_contribute(item_uid: String) -> void:
	if not multiplayer.is_server():
		return
	contribute(multiplayer.get_remote_sender_id(), item_uid)


@rpc("authority", "reliable", "call_local")
func sync_state(data: Dictionary) -> void:
	apply_state(data)


func contribute(peer_id: int, item_uid: String) -> Dictionary:
	if completed:
		return {"ok": false, "reason": "already_complete"}
	var player := _player_for(peer_id)
	if peer_id <= 1 or player == null or not can_reach(player.global_position):
		return {"ok": false, "reason": "unauthorized"}
	var item: ItemInstance = player.inventory.get_item(item_uid)
	if item == null or item.def_id != REQUIRED_DEF:
		return {"ok": false, "reason": "wrong_item"}
	var spot := inventory.find_fit(item)
	if spot.x < 0:
		return {"ok": false, "reason": "full"}
	if not player.inventory.transfer_to(inventory, item_uid, spot.x, spot.y):
		return {"ok": false, "reason": "transfer"}
	var cid := str(player.get("character_id"))
	contributions[cid] = int(contributions.get(cid, 0)) + item.quantity
	player._push_inventory()
	player._mark_persist_dirty()
	_try_complete()
	broadcast()
	if Persist:
		Persist.commit_related([cid], true)
	return {"ok": completed, "reason": "complete" if completed else "contributed"}


func _try_complete() -> void:
	if completed:
		return
	if inventory.count_def(REQUIRED_DEF) < REQUIRED_QTY:
		return
	completed = true
	prompt_text = "Generator online"


func broadcast() -> void:
	state_changed.emit()
	_apply_visual()
	var data := snapshot_state()
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		for peer_id in _open_peers.keys():
			sync_state.rpc_id(int(peer_id), data)
	if Persist:
		Persist.mark_world_dirty()


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	_open_peers[peer_id] = true
	sync_state.rpc_id(peer_id, snapshot_state())
	if player.has_method("client_open_project"):
		player.client_open_project.rpc_id(peer_id, get_path())


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _apply_visual() -> void:
	if _material == null:
		return
	_material.albedo_color = Color(0.2, 0.7, 0.4) if completed else Color(0.25, 0.4, 0.55)
