extends SceneTree

## A player's own vehicle comes when called, and stays away where it can't stand.
## Run: godot --headless --path . -s res://tests/run_summon_tests.gd

const PEER := 5

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(fine: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if fine else "FAIL", what])
	if not fine:
		_failures += 1


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 90:
		await physics_frame
	var summon: Node = vehicles.summon
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = str(PEER)
	player.owner_peer_id = PEER
	player.character_id = "caller"
	world.get_node("Players").add_child(player)
	var base: Vector3 = world.sites.saffra.position
	for spot: Vector2 in [Vector2(700, 300), Vector2(-1000, 900), Vector2(0, -60)]:
		player.global_position = base + Vector3(spot.x, world.sites.saffra.height(spot.x, spot.y) + 0.2, spot.y)
		for _i in 40:
			await physics_frame
		summon._rest.clear()
		var said: String = summon.server_ask(PEER)
		_check(summon._coming.has(PEER), "it sets off to %s (%s)" % [spot, said])
		_check(summon.server_ask(PEER) == "Your vehicle is on its way.", "only once")
		if summon._coming.has(PEER):
			summon._coming[PEER].left = 0.05
		for _i in 120:
			await physics_frame
		var came: Node3D = summon._last("caller")
		var far := came.global_position.distance_to(player.global_position) if came else INF
		_check(far > 5.0 and far < 32.0 and came.is_on_floor() or (came and absf(came.velocity.y) < 0.5 and far < 32.0), "a %s stands %.0f m away" % [came.kind if came else "nothing", far])
		_check(vehicles.all().filter(func(v: Node3D) -> bool: return v.pad_key == "call:caller" and not v.is_queued_for_deletion()).size() == 1, "there is one of it")
		if came:
			came.hull = 77.0
			_check(summon.server_ask(PEER).contains("more seconds"), "it rests between calls")
	summon._rest.clear()
	_check(summon.server_ask(PEER) == "Your vehicle is right here.", "it says when it is near")
	var came: Node3D = summon._last("caller")
	_check(is_equal_approx(came.hull, 77.0), "it kept its damage (%.0f)" % came.hull)
	vehicles.owned["caller"] = ["hauler", "hover_jet"]
	vehicles.remove_vehicle(came)
	_check(summon._best("caller") != "scout_rover", "the best one comes when none is out (%s)" % summon._best("caller"))
	player.global_position = Vector3(0, 1200, 0)
	_check(not summon._coming.has(PEER) and summon.server_ask(PEER).contains("can't come"), "not into a ship")
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)
