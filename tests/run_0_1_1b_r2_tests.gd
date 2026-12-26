extends SceneTree

## 0.1.1b.R2 aiming, line of sight, enemy smoothing, and local correction checks.

const CombatRays = preload("res://game/combat_rays.gd")
const PORT := 7893

var _failures := 0
var _stage: Node3D
var _player: CharacterBody3D
var _enemy: CharacterBody3D


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_direction()
	await _test_hits()
	await _test_network_motion()
	await _test_action_sounds()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_direction() -> void:
	var from := Vector3(0, 1.2, 0)
	_check(CombatRays.direction(from, 0.0, Vector3(0, 6.2, -5)).y > 0.6, "aim follows the point upward")
	_check(CombatRays.direction(from, 0.0, Vector3(0, -3.8, -5)).y < -0.6, "aim follows the point downward")
	var facing := CombatRays.forward(0.0)
	_check(CombatRays.direction(from, 0.0, Vector3.INF).is_equal_approx(facing), "a missing aim point uses facing")
	_check(CombatRays.direction(from, 0.0, Vector3(NAN, 0, 0)).is_equal_approx(facing), "an invalid aim point uses facing")
	_check(CombatRays.direction(from, 0.0, Vector3(0, 1, 9)).is_equal_approx(facing), "a point behind the player is refused")


func _test_hits() -> void:
	_stage = Node3D.new()
	root.add_child(_stage)
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.owner_peer_id = 4
	_stage.add_child(_player)
	_player.set_physics_process(false)
	_enemy = _add_enemy(_stage, Vector3(0, 0, -6))
	var gun: ItemDef = Items.catalog().get_def("basic_firearm")
	var blade: ItemDef = Items.catalog().get_def("basic_melee")
	await _settle()

	_check(_damage(func() -> void: _player._hitscan(gun, Vector3(0, 0.7, -6))) > 0.0, "an open shot hits")
	_check(_damage(func() -> void: _player._hitscan(gun, Vector3(0, 6, -6))) == 0.0, "a shot over the enemy misses")
	_check(_damage(func() -> void: _player._hitscan(gun, Vector3(2, 0.7, -6))) == 0.0, "a shot beside the enemy misses")
	_enemy.position = Vector3(0, 4, -6)
	await _settle()
	_check(_damage(func() -> void: _player._hitscan(gun, Vector3(0, 4.7, -6))) > 0.0, "a shot reaches an enemy on higher ground")

	_enemy.position = Vector3(0, 0, -6)
	var wall := _add_wall(_stage, Vector3(0, 1.5, -3))
	await _settle()
	_check(_damage(func() -> void: _player._hitscan(gun, Vector3(0, 0.7, -6))) == 0.0, "a wall stops a shot")
	_enemy.position = Vector3(0, 0, -1.5)
	wall.position = Vector3(0, 1.5, -0.8)
	await _settle()
	_check(_damage(func() -> void: _player._melee_hit(blade)) == 0.0, "a wall stops a blade")
	_check(not _enemy._can_strike(_player), "a wall stops an enemy attack")
	wall.free()
	await _settle()
	_check(_damage(func() -> void: _player._melee_hit(blade)) > 0.0, "an open blade swing hits")
	_check(_enemy._can_strike(_player), "an enemy can attack in the open")
	_stage.free()


func _test_network_motion() -> void:
	var host := _peer_root("HostSide")
	var client := _peer_root("ClientSide")
	var server_peer := ENetMultiplayerPeer.new()
	_check(server_peer.create_server(PORT) == OK, "test server opens")
	host.multiplayer.multiplayer_peer = server_peer
	var client_peer := ENetMultiplayerPeer.new()
	client_peer.create_client("127.0.0.1", PORT)
	client.multiplayer.multiplayer_peer = client_peer
	var deadline := Time.get_ticks_msec() + 5000
	while host.multiplayer.get_peers().is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(not host.multiplayer.get_peers().is_empty(), "test client connects")

	var source := _add_enemy(host, Vector3.ZERO)
	var shown := _add_enemy(client, Vector3.ZERO)
	source.set_physics_process(false)
	var steps := 0
	var worst := 0.0
	var last := Vector3.ZERO
	for i in 60:
		source.position.x += 0.06
		if i % 3 == 0:
			source.sync_enemy.rpc(source.position, "chase", 45.0, true, 3, 0.0)
		await physics_frame
		await process_frame
		var moved := shown.position.distance_to(last)
		if moved > 0.001:
			steps += 1
		worst = maxf(worst, moved)
		last = shown.position
	_check(steps > 35, "the enemy moves on most frames, moved on %d of 60" % steps)
	_check(worst < 0.17, "no enemy step is a full update jump, worst %.3f m" % worst)
	_test_uneven_updates(shown)
	source.sync_enemy_death.rpc(source.position)
	source.sync_enemy.rpc(source.position, "chase", 45.0, true, 3, 0.0)
	for i in 10:
		await process_frame
	_check(shown.state == "dead" and shown.visible, "a killed enemy stays dead and shows its death first")

	var mine: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	mine.owner_peer_id = client.multiplayer.get_unique_id()
	client.add_child(mine)
	mine.set_process(false)
	mine.set_physics_process(false)
	mine._have_prediction = true
	mine._wish = Vector2.ZERO
	mine.velocity = Vector3.ZERO
	mine._predicted = Vector3.ZERO
	mine.global_position = Vector3(1.5, 0, 0)
	mine._keep_local_pose()
	_check(mine.global_position.x > 0.0 and mine.global_position.x < 0.6, "a small correction blends")
	for i in 30:
		mine.global_position = Vector3(1.5, 0, 0)
		mine._keep_local_pose()
	_check(absf(mine._predicted.x - 1.5) <= 0.061, "blending reaches the server position")
	mine.global_position = Vector3(20, 0, 0)
	mine._keep_local_pose()
	_check(is_equal_approx(mine.global_position.x, 20.0), "a respawn sized change snaps")
	mine.velocity = Vector3(5, 0, 0)
	mine._keep_local_pose()
	mine.velocity = Vector3.ZERO
	mine.global_position = Vector3(19.7, 0, 0)
	mine._keep_local_pose()
	_check(is_equal_approx(mine.global_position.x, 20.0), "stopping does not pull the player back")
	await _test_resting_position(host, client, mine)
	client_peer.close()
	server_peer.close()


## Updates sent every 50 ms arrive up to 40 ms late. The enemy must keep walking instead of stopping between them.
func _test_uneven_updates(shown: Node3D) -> void:
	shown.set_process(false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var arrivals := []
	for i in 160:
		arrivals.append([i * 0.05 + rng.randf() * 0.04, Vector3(i * 0.18, 0, 0)])
	var time := 0.0
	var frames := 0
	var still := 0
	var fastest := 0.0
	while not arrivals.is_empty():
		time += 1.0 / 60.0
		while not arrivals.is_empty() and float(arrivals[0][0]) <= time:
			shown._receive_pose(arrivals.pop_front()[1], 0.0)
		var before: float = shown.global_position.x
		shown._process(1.0 / 60.0)
		if time > 2.0:
			frames += 1
			var speed: float = (shown.global_position.x - before) * 60.0
			still += int(speed < 0.9)
			fastest = maxf(fastest, speed)
	_check(still <= frames / 50 and fastest < 7.2, "uneven updates still look like walking at 3.6 m/s: %d of %d frames nearly still, fastest %.1f m/s" % [still, frames, fastest])
	shown.set_process(true)


## The server stops while its last snapshots still look late to the client. The client must settle on it anyway.
func _test_resting_position(host: Node, client: Node, mine: CharacterBody3D) -> void:
	client.remove_child(mine)
	var source: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	for player: CharacterBody3D in [source, mine]:
		player.name = "Walker"
		player.owner_peer_id = client.multiplayer.get_unique_id()
	host.add_child(source)
	client.add_child(mine)
	for player: CharacterBody3D in [source, mine]:
		player.set_process(false)
		player.set_physics_process(false)
	source.position = Vector3(5, 0, 0)
	mine.global_position = Vector3(5.4, 0, 0)
	mine._predicted = mine.global_position
	mine._settle_until_msec = Time.get_ticks_msec() + 300
	var deadline := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < deadline:
		await process_frame
		mine._keep_local_pose()
	var gap: float = mine.global_position.distance_to(source.global_position)
	_check(gap <= 0.061, "a stopped player settles where the server has them, %.3f m apart" % gap)


func _peer_root(side: String) -> Node3D:
	var node := Node3D.new()
	node.name = side
	root.add_child(node)
	set_multiplayer(SceneMultiplayer.new(), node.get_path())
	return node


func _add_enemy(parent: Node, at: Vector3) -> CharacterBody3D:
	var enemy := CharacterBody3D.new()
	enemy.set_script(load("res://scenes/enemies/enemy.gd"))
	enemy.name = "Enemy"
	enemy.position = at
	parent.add_child(enemy)
	if parent == _stage:
		enemy.set_physics_process(false)
	return enemy


func _test_action_sounds() -> void:
	var audio: Node = root.get_node("AudioManager")
	for event in ["chop", "mine", "shot_pistol", "shot_rifle", "shot_shotgun", "shot_bow", "dry_fire"]:
		_check(audio._stream_for(audio._resolve_asset_id(event)) != null, "%s has a sound" % event)

	var world := Node3D.new()
	root.add_child(world)
	var server_api := SceneMultiplayer.new()
	var server_peer := ENetMultiplayerPeer.new()
	server_peer.create_server(PORT + 1, 2)
	server_api.multiplayer_peer = server_peer
	var client_api := SceneMultiplayer.new()
	var client_peer := ENetMultiplayerPeer.new()
	client_peer.create_client("127.0.0.1", PORT + 1)
	client_api.multiplayer_peer = client_peer
	var players: Array[Node] = []
	for api: SceneMultiplayer in [server_api, client_api]:
		var side := Node3D.new()
		side.name = "Side%d" % players.size()
		world.add_child(side)
		set_multiplayer(api, side.get_path())
		var player: Node = load("res://scenes/player/player.tscn").instantiate()
		player.name = "Runner"
		player.owner_peer_id = 9
		side.add_child(player)
		players.append(player)
	for i in 120:
		if client_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not server_api.get_peers().is_empty():
			break
		await physics_frame
	var heard: Array[String] = []
	var listen := func(event: String, _at: Vector3) -> void: heard.append(event)
	var hooks: Node = root.get_node("AudioHooks")
	hooks.played.connect(listen)
	players[0].harvest_total = players[0].HARVEST_SECONDS
	players[0].harvest_left = players[0].HARVEST_SECONDS
	players[0]._play_action("chop")
	for i in int(players[0].HARVEST_SECONDS * Engine.physics_ticks_per_second) + 30:
		await physics_frame
	hooks.played.disconnect(listen)
	_check(heard.count("chop") == 3, "a client hears each axe strike once (%d)" % heard.count("chop"))
	world.queue_free()
	await process_frame


func _add_wall(parent: Node, at: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4, 3, 0.2)
	shape.shape = box
	wall.add_child(shape)
	wall.position = at
	parent.add_child(wall)
	return wall


func _damage(action: Callable) -> float:
	_enemy.health.setup(1000.0, 0.0)
	action.call()
	return 1000.0 - _enemy.health.current


func _settle() -> void:
	await physics_frame
	await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
