extends Node3D

signal opened(peer_id: int)
signal inventory_changed

@export var prompt_text := "Open crate"
@export var max_range := 3.0
@export var grid_width := 5
@export var grid_height := 4
@export var entity_id := ""
@export var shipping_visual := false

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
	if shipping_visual:
		_build_shipping_visual()
	elif _mesh != null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.42, 0.3, 0.18)
		_mesh.material_override = _material


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	if shipping_visual:
		return global_position + Vector3(0.0, 1.4, 1.3)
	return global_position + Vector3(0.0, 0.6, 0.0)


func snapshot() -> Dictionary:
	return inventory.to_dict()


func apply_snapshot(data: Dictionary) -> void:
	inventory.from_dict(data)
	inventory.resize_keep_items(grid_width, grid_height)
	inventory.inventory_id = "storage_%s" % entity_id.to_lower()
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
	if player == null or not can_reach(player.global_position) or not _access_allowed(player):
		return
	if from_player:
		if not player.has_method("server_transfer_to_container"):
			return
		if player.server_transfer_to_container(self, item_uid, x, y):
			_broadcast_inventory()
			if Construction:
				Construction.note_storage_deposit(self, player)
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
	if player == null or not can_reach(player.global_position) or not _access_allowed(player):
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


func seed_catalog() -> void:
	var defs: Array = Items.catalog().all_defs()
	defs.sort_custom(func(a: ItemDef, b: ItemDef) -> bool:
		return a.width * a.height > b.width * b.height
	)
	for def in defs:
		var item: ItemInstance = Items.catalog().make_instance(def.id, 1)
		var spot := inventory.find_fit(item)
		if spot.x < 0 and def.width != def.height:
			item.rotated = true
			spot = inventory.find_fit(item)
		if spot.x >= 0:
			inventory.place(item, spot.x, spot.y)


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	if not _access_allowed(player):
		if player.has_method("client_inventory_feedback"):
			player.client_inventory_feedback.rpc_id(peer_id, "permission")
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


func _build_shipping_visual() -> void:
	var body := get_node_or_null("Body") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 5
		body.collision_mask = 0
		add_child(body)
	var shape := body.get_node_or_null("Shape") as CollisionShape3D
	if shape == null:
		shape = CollisionShape3D.new()
		shape.name = "Shape"
		body.add_child(shape)
	var box := BoxShape3D.new()
	box.size = Vector3(6.1, 2.6, 2.5)
	shape.shape = box
	shape.position = Vector3(0.0, 1.3, 0.0)
	_add_box("Hull", Vector3(0.0, 1.3, 0.0), Vector3(6.0, 2.5, 2.4), Color(0.7, 0.27, 0.11))
	_add_box("Roof", Vector3(0.0, 2.6, 0.0), Vector3(6.15, 0.14, 2.55), Color(0.38, 0.14, 0.07))
	_add_box("Base", Vector3(0.0, 0.08, 0.0), Vector3(6.2, 0.16, 2.55), Color(0.22, 0.12, 0.08))
	_add_box("DoorLeft", Vector3(-1.45, 1.28, 1.22), Vector3(2.7, 2.15, 0.08), Color(0.55, 0.2, 0.1))
	_add_box("DoorRight", Vector3(1.45, 1.28, 1.22), Vector3(2.7, 2.15, 0.08), Color(0.48, 0.17, 0.09))
	_add_box("DoorBar", Vector3(0.0, 1.28, 1.28), Vector3(0.1, 2.15, 0.06), Color(0.18, 0.1, 0.07))
	for i in 11:
		var rib_x := -2.5 + float(i) * 0.5
		_add_box("Rib", Vector3(rib_x, 1.3, -1.22), Vector3(0.08, 2.35, 0.06), Color(0.58, 0.22, 0.1))
		_add_box("Rib", Vector3(rib_x, 1.3, 1.18), Vector3(0.08, 2.2, 0.05), Color(0.58, 0.22, 0.1))
	for x in [-2.92, 2.92]:
		for z in [-1.18, 1.18]:
			_add_box("Post", Vector3(x, 1.32, z), Vector3(0.18, 2.64, 0.18), Color(0.24, 0.11, 0.07))
			_add_box("Casting", Vector3(x, 2.52, z), Vector3(0.28, 0.18, 0.28), Color(0.16, 0.16, 0.17))
			_add_box("Casting", Vector3(x, 0.14, z), Vector3(0.28, 0.18, 0.28), Color(0.16, 0.16, 0.17))
	var label := Label3D.new()
	label.name = "Label"
	label.text = "SHIPPING"
	label.font_size = 72
	label.modulate = Color(0.96, 0.92, 0.78)
	label.position = Vector3(0.0, 2.05, 1.32)
	add_child(label)


func _add_box(node_name: String, at: Vector3, size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	add_child(mesh)


func _access_allowed(player: Node) -> bool:
	var host := get_parent()
	if host != null and host.has_method("can_use"):
		return bool(host.can_use(str(player.get("character_id"))))
	return true


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null
