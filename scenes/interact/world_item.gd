extends Node3D

const WorldModels = preload("res://game/world_models.gd")

signal picked_up(peer_id: int, item_uid: String)

@export var prompt_text := "Pick up"
@export var max_range := 3.0

var item_data := {}
var _claimed := false
var _mesh: MeshInstance3D
var _material: StandardMaterial3D
## Models read so far, by path. They stay, so that the next one of a kind appears at once.
static var _kept := {}
var _reading := ""
var _shown := ""


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("world_item")
	_mesh = get_node_or_null("Mesh") as MeshInstance3D
	if _mesh != null:
		_material = StandardMaterial3D.new()
		_mesh.material_override = _material
	_apply_visual()
	_show_model()


func configure(data: Dictionary) -> void:
	item_data = data.duplicate(true)
	_apply_visual()


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.35, 0.0)


func item_instance() -> ItemInstance:
	return ItemInstance.from_dict(item_data)


func get_item_dict() -> Dictionary:
	return item_data.duplicate(true)


func to_persist_blob() -> Dictionary:
	return {
		"item": item_data.duplicate(true),
		"x": global_position.x,
		"y": global_position.y,
		"z": global_position.z,
	}


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 1:
		return
	_try_pickup(peer_id)


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1 or not can_reach(from_position):
		return false
	return _try_pickup(peer_id)


func _try_pickup(peer_id: int) -> bool:
	if _claimed:
		return false
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return false
	if not player.has_method("server_try_pickup_item"):
		return false
	_claimed = true
	var ok: bool = player.server_try_pickup_item(item_data)
	if not ok:
		_claimed = false
		return false
	AudioHooks.play("item_pickup", global_position)
	picked_up.emit(peer_id, str(item_data.get("uid", "")))
	if multiplayer.is_server() and Persist:
		Persist.mark_world_dirty()
	queue_free()
	return true


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _apply_visual() -> void:
	if _material == null:
		return
	var def: ItemDef = Items.catalog().get_def(str(item_data.get("def_id", "")))
	if def == null:
		_material.albedo_color = Color(0.7, 0.7, 0.7)
		return
	_material.albedo_color = def.color
	prompt_text = "Pick up %s" % def.display_name
	_show_model()


## The model is read in the background: the first loot of a fight must not stop the game. A plain shape stands in.
func _show_model() -> void:
	set_process(false)
	var def_id := str(item_data.get("def_id", ""))
	if def_id.is_empty():
		return
	var path := WorldModels.item_path(def_id)
	if path == _shown:
		return
	if _kept.has(path) or (DisplayServer.get_name() == "headless" and not OS.has_environment("PLAY_WITHOUT_WINDOW")):
		_use_model(path)
	elif ResourceLoader.load_threaded_request(path) == OK or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_reading = path
		set_process(true)
	else:
		_use_model(path)


func _process(_delta: float) -> void:
	if ResourceLoader.load_threaded_get_status(_reading) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		set_process(false)
		_use_model(_reading)


func _use_model(path: String) -> void:
	if not _kept.has(path):
		var read := ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED
		_kept[path] = ResourceLoader.load_threaded_get(path) if read else load(path)
	_shown = path
	if _mesh:
		_mesh.visible = false
	WorldModels.show_prop(self, path, 0.48)
