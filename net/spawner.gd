extends Node

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var players := {}
var _cursor := 0


func _ready() -> void:
	$MultiplayerSpawner.spawn_path = NodePath("../../Players")
	$MultiplayerSpawner.spawn_function = _spawn
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


@rpc("any_peer", "reliable", "call_remote")
func request_spawn() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if players.has(peer_id) or peer_id <= 1:
		return
	var markers := get_parent().get_node("SpawnPoints").get_children()
	if markers.is_empty():
		push_error("No spawn points")
		return
	var marker: Node3D = markers[_cursor % markers.size()]
	_cursor += 1
	var origin := marker.global_position
	$MultiplayerSpawner.spawn({
		"id": peer_id,
		"x": origin.x,
		"y": origin.y,
		"z": origin.z,
	})
	print("Spawned peer %d" % peer_id)


func _spawn(data: Variant) -> Node:
	var player := PLAYER_SCENE.instantiate()
	var peer_id := int(data["id"])
	player.name = str(peer_id)
	player.owner_peer_id = peer_id
	player.position = Vector3(float(data["x"]), float(data["y"]), float(data["z"]))
	player.set_multiplayer_authority(1)
	players[peer_id] = player
	return player


func _on_peer_disconnected(peer_id: int) -> void:
	if not players.has(peer_id):
		return
	var player: Node = players[peer_id]
	players.erase(peer_id)
	print("Removed peer %d" % peer_id)
	if multiplayer.is_server():
		Economy.clear_peer(peer_id)
		if is_instance_valid(player):
			player.queue_free()
