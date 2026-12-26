extends SceneTree

## The player for tests/still_join.sh: the computer stands still for STILL seconds right after it reached the server, and
## again as soon as the own character is there, as if it built a world all that time. Then it stays and is played with.

var _still := int(OS.get_environment("STILL")) * 1000
var _froze := false


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _own() -> Node3D:
	for node in get_nodes_in_group("player"):
		if node.is_local_owner():
			return node
	return null


func _freeze() -> void:
	if _froze:
		return
	_froze = true
	print("STILL connected, standing still")
	OS.delay_msec(_still)
	print("STILL awake again")


func _run() -> void:
	var session := root.get_node("Session")
	session.client_connected.connect(_freeze)
	session.client_failed.connect(func(why: String) -> void: print("STILL thrown out: ", why))
	var until := Time.get_ticks_msec() + _still + 60000
	var said := ""
	while _own() == null and Time.get_ticks_msec() < until:
		var peer := get_multiplayer().multiplayer_peer
		var now := "scene %s, connection %s, peers %s" % [current_scene.scene_file_path.get_file() if current_scene != null else "none", peer.get_connection_status() if peer != null else -1, get_multiplayer().get_peers()]
		if now != said:
			said = now
			print("STILL %6d ms  %s" % [Time.get_ticks_msec(), now])
		await create_timer(0.1).timeout
	if _own() == null:
		print("STILL FAIL never got a character")
		quit(1)
		return
	print("STILL in the world, standing still again")
	OS.delay_msec(_still)
	print("STILL awake again")
	await create_timer(12.0).timeout
	var p := _own()
	var from := p.global_position if p != null else Vector3.ZERO
	var far := 0.0
	for way: String in ["move_forward", "move_back", "move_left"]:
		Input.action_press(way)
		await create_timer(2.0).timeout
		Input.action_release(way)
		await create_timer(0.5).timeout
		p = _own()
		if p != null:
			far = maxf(far, p.global_position.distance_to(from))
			from = p.global_position
	var fine: bool = p != null and get_multiplayer().multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	print("STILL %s after both, round trip %d ms, walked %.1f m" % ["ok, still in the game" if fine else "FAIL not in the game", roundi(p._rtt_seconds() * 1000) if fine else -1, far])
	if not fine:
		quit(1)
		return
	await create_timer(20.0).timeout
	print("STILL steady, and gone")
	OS.kill(OS.get_process_id()) # without a goodbye to the server
