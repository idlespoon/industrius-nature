extends Node

const WORLD_ITEM_SCENE := preload("res://scenes/interact/world_item.tscn")

@onready var _spawner: MultiplayerSpawner = $MultiplayerSpawner


func _ready() -> void:
	add_to_group("world_item_spawner")
	_spawner.spawn_path = NodePath("../WorldItems")
	_spawner.spawn_function = _spawn


func spawn_item(def_id: String, quantity: int, at: Vector3, rotated: bool = false) -> Node:
	if not multiplayer.is_server():
		return null
	var item: ItemInstance = Items.catalog().make_instance(def_id, quantity, rotated)
	return spawn_instance(item, at)


func spawn_instance(item: ItemInstance, at: Vector3) -> Node:
	if not multiplayer.is_server() or item == null:
		return null
	var payload := {
		"item": item.to_dict(),
		"x": at.x,
		"y": at.y,
		"z": at.z,
	}
	if _spawner != null and multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		var spawned: Node = _spawner.spawn(payload)
		if spawned != null:
			return spawned
	return _spawn_local(payload)


func _spawn(data: Variant) -> Node:
	return _spawn_local(data)


func _spawn_local(data: Variant) -> Node:
	var node := WORLD_ITEM_SCENE.instantiate()
	node.name = str(data["item"]["uid"])
	node.position = Vector3(float(data["x"]), float(data["y"]), float(data["z"]))
	node.configure(data["item"])
	var host := get_parent().get_node_or_null("WorldItems")
	if host == null:
		host = get_parent()
	host.add_child(node, true)
	return node
