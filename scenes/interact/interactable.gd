extends Node3D

signal state_changed(active: bool)

@export var prompt_text := "Activate"
@export var max_range := 3.0
@export var active := false:
	set(value):
		if active == value:
			return
		active = value
		_apply_visual()
		state_changed.emit(active)

var _mesh: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group("interactable")
	_mesh = get_node_or_null("Mesh") as MeshInstance3D
	if _mesh != null:
		_material = StandardMaterial3D.new()
		_mesh.material_override = _material
	_apply_visual()


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.5, 0.0)


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 1:
		return
	var player := _player_for(peer_id)
	if player == null:
		return
	if not can_reach(player.global_position):
		return
	active = not active


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1:
		return false
	if not can_reach(from_position):
		return false
	active = not active
	return true


func _player_for(peer_id: int) -> Node3D:
	for node in get_tree().get_nodes_in_group("player"):
		if node is Node3D and int(node.get("owner_peer_id")) == peer_id:
			return node as Node3D
	return null


func _apply_visual() -> void:
	var mesh := get_node_or_null("Mesh") as MeshInstance3D
	if mesh:
		mesh.visible = false
	if get_node_or_null("AssetModel") == null:
		var WorldModels = load("res://game/world_models.gd")
		WorldModels.show_fitted(self, "res://art/props/survival/signpost.glb", Vector3(0.55, 1.35, 0.16))
	if _material == null:
		return
	_material.albedo_color = Color(0.2, 0.75, 0.35) if active else Color(0.75, 0.55, 0.15)
	_material.emission_enabled = active
	_material.emission = Color(0.15, 0.55, 0.25) if active else Color.BLACK
	_material.emission_energy_multiplier = 1.4 if active else 0.0
