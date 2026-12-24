extends Node3D

@export var prompt_text := "Open bank vault"
@export var max_range := 3.2

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("bank_vault")
	_build_visual()


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 1.1, 0.0)


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	_open_for(multiplayer.get_remote_sender_id())


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id < 1 or not can_reach(from_position):
		return false
	_open_for(peer_id)
	return true


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	if player.has_method("server_play_interact"):
		player.server_play_interact()
	var peer := multiplayer.multiplayer_peer
	var remote := peer != null and not (peer is OfflineMultiplayerPeer) and multiplayer.get_peers().has(peer_id)
	if remote and player.has_method("server_open_bank"):
		player.server_open_bank(peer_id)
		return
	if player.has_method("server_open_bank") and multiplayer.is_server():
		player._bank_open = true
	if player.has_method("_open_bank_storage"):
		player._open_bank_storage()


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _build_visual() -> void:
	if get_node_or_null("Body") != null:
		return
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 5
	body.collision_mask = 0
	add_child(body)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(1.15, 1.7, 0.85)
	shape.shape = box
	shape.position = Vector3(0.0, 0.85, 0.0)
	body.add_child(shape)
	_box_mesh("Shell", Vector3(1.15, 1.7, 0.85), Vector3(0.0, 0.85, 0.0), Color(0.28, 0.32, 0.36))
	_box_mesh("Door", Vector3(0.92, 1.42, 0.06), Vector3(0.0, 0.86, 0.44), Color(0.42, 0.46, 0.5))
	_box_mesh("Wheel", Vector3(0.22, 0.22, 0.08), Vector3(0.28, 0.9, 0.5), Color(0.72, 0.62, 0.28))
	var label := Label3D.new()
	label.name = "Label"
	label.text = "BANK VAULT"
	label.font_size = 42
	label.modulate = Color(0.96, 0.9, 0.7)
	label.position = Vector3(0.0, 1.86, 0.0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)


func _box_mesh(node_name: String, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	mesh.material_override = material
	add_child(mesh)
