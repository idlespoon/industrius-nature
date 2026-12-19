extends Node

const PIECE_SCENE := preload("res://scenes/build/building_piece.tscn")

@onready var _spawner: MultiplayerSpawner = $MultiplayerSpawner


func _ready() -> void:
	add_to_group("building_spawner")
	_spawner.spawn_path = NodePath("../../Buildings")
	_spawner.spawn_function = _spawn_for_replicator


func spawn_piece(data: Dictionary) -> Node:
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		return null
	var spawned: Node = null
	var peer := multiplayer.multiplayer_peer
	if _spawner != null and peer != null and not (peer is OfflineMultiplayerPeer):
		spawned = _spawner.spawn(data)
	if spawned == null:
		spawned = _spawn_local(data)
	return spawned


func despawn_piece(piece: Node) -> void:
	if piece == null:
		return
	piece.queue_free()


func _spawn_for_replicator(data: Variant) -> Node:
	return _make_piece(data)


func _spawn_local(data: Dictionary) -> Node:
	var node := _make_piece(data)
	var host := get_parent().get_node_or_null("Buildings")
	if host == null:
		host = get_parent()
	host.add_child(node, true)
	return node


func _make_piece(data: Variant) -> Node:
	var node := PIECE_SCENE.instantiate()
	node.name = str(data.get("entity_id", "building"))
	node.apply_spawn(data)
	return node
