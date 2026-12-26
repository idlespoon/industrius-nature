extends SceneTree

## The real player scene as somebody else's computer shows it. The messages of the server are written into it by hand, every
## third frame, so the result does not depend on how busy this computer is. Run with --fixed-fps 60.

const PACE := 4.0

var _bad := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	_bad += int(not ok)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var nobody := ENetMultiplayerPeer.new()
	nobody.create_client("127.0.0.1", 8399)
	root.multiplayer.multiplayer_peer = nobody
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	var config: SceneReplicationConfig = player.get_node("MultiplayerSynchronizer").replication_config
	_check(config.has_property(^".:net_step") and config.property_get_replication_mode(^".:net_step") == SceneReplicationConfig.REPLICATION_MODE_ALWAYS, "the server says in which step a place was true")
	player.owner_peer_id = 77
	root.add_child(player)
	_check(not root.multiplayer.is_server() and not player.is_local_owner(), "this is somebody else's computer")
	var last := 0.0
	var stood := 0
	var slowest := INF
	var fastest := 0.0
	for i in 300:
		if i % 3 == 0:
			player.net_step = 1000 + i
			player.position = Vector3(i / 60.0 * PACE, 0, 0)
			player.get_node("Visual").rotation.y = 0.5
		player._smooth_remote(1.0 / 60.0)
		if i > 90:
			var pace := (player.global_position.x - last) * 60.0
			stood += int(pace < 0.2)
			slowest = minf(slowest, pace)
			fastest = maxf(fastest, pace)
		last = player.global_position.x
		player._shown_usec = Time.get_ticks_usec()
	_check(stood == 0, "a runner never stands still between two messages (%d of 209 frames)" % stood)
	_check(slowest > PACE * 0.8 and fastest < PACE * 1.2, "4 m/s is shown as %.2f to %.2f m/s" % [slowest, fastest])
	_check(absf(player.get_node("Visual").rotation.y - 0.5) < 0.01, "and faces where the server says")
	player.set("_remote_have", false)
	player.net_step += 1
	player.position = Vector3(500, 0, 0)
	player._smooth_remote(1.0 / 60.0)
	_check(player.global_position.x > 499.0, "set down somewhere else, the body is there at once")
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit(0 if _bad == 0 else 1)
