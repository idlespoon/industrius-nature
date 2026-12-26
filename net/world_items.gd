extends Node

const WORLD_ITEM_SCENE := preload("res://scenes/interact/world_item.tscn")
## How much loot from enemies may lie around. Past this the oldest loot goes. What players drop never counts.
const KEEP := 300

## Seconds that loot from a defeated enemy waits to be picked up.
const LOOT_SEC := 600.0

@onready var _spawner: MultiplayerSpawner = $MultiplayerSpawner


func _ready() -> void:
	add_to_group("world_item_spawner")
	# Path is relative to the MultiplayerSpawner node (ItemSpawner/MultiplayerSpawner).
	_spawner.spawn_path = NodePath("../../WorldItems")
	_spawner.spawn_function = _spawn_for_replicator
	# With a limit, items beyond it exist only on the server and nobody can see them.
	_spawner.spawn_limit = 0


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
	var peer := multiplayer.multiplayer_peer
	var spawned: Node = null
	if _spawner != null and peer != null and not (peer is OfflineMultiplayerPeer):
		var host := get_node_or_null("../../WorldItems")
		if host == null:
			host = get_parent().get_node_or_null("WorldItems")
		if host != null:
			spawned = _spawner.spawn(payload)
	if spawned == null:
		spawned = _spawn_local(payload)
	if Persist:
		Persist.mark_world_dirty()
	return spawned


## Loot from an enemy. It goes away after a while, so that long sessions do not fill the ground.
## Things players drop themselves stay.
func spawn_loot(item: ItemInstance, at: Vector3) -> Node:
	_make_room()
	var node := spawn_instance(item, at)
	if node != null:
		node.add_to_group("enemy_loot")
		var timer := Timer.new()
		timer.wait_time = LOOT_SEC
		timer.one_shot = true
		timer.autostart = true
		timer.timeout.connect(node.queue_free)
		node.add_child(timer)
	return node


func _make_room() -> void:
	var lying := get_tree().get_nodes_in_group("enemy_loot").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	for i in lying.size() - KEEP + 1:
		lying[i].queue_free()


func _spawn_for_replicator(data: Variant) -> Node:
	# MultiplayerSpawner parents the returned node under spawn_path.
	return _make_world_item(data)


func _spawn_local(data: Variant) -> Node:
	var node := _make_world_item(data)
	var host := get_parent().get_node_or_null("WorldItems")
	if host == null:
		host = get_parent()
	host.add_child(node, true)
	return node


func _make_world_item(data: Variant) -> Node:
	var node := WORLD_ITEM_SCENE.instantiate()
	node.name = str(data["item"]["uid"])
	node.position = Vector3(float(data["x"]), float(data["y"]), float(data["z"]))
	node.configure(data["item"])
	return node
