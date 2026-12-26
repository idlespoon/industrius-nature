extends SceneTree

## How long the game's own code takes in each physics step while a jet flies at full speed, on another world and
## across Saffra. With NO_SAFFRA=1 Saffra is left out altogether.
## Run: godot --headless --path . -s res://tests/wide_pace.gd

const PEER := 5


class Clock extends Node:
	var last := false
	static var began := 0
	static var took: Array[float] = []
	func _physics_process(_delta: float) -> void:
		if last:
			took.append((Time.get_ticks_usec() - began) / 1000.0)
		else:
			began = Time.get_ticks_usec()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var galaxy: Script = load("res://game/galaxy.gd")
	if OS.has_environment("NO_SAFFRA"):
		galaxy.SITES.erase("saffra")
		galaxy.placed.erase("saffra")
	var began := Time.get_ticks_msec()
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	print("the world stands after %d ms" % (Time.get_ticks_msec() - began))
	for last in [false, true]:
		var clock := Clock.new()
		clock.last = last
		clock.process_physics_priority = 100000 if last else -100000
		root.add_child(clock)
	for _i in 240:
		await physics_frame
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = str(PEER)
	player.owner_peer_id = PEER
	player.character_id = "wanderer"
	world.get_node("Players").add_child(player)
	await _fly(world, player, "cinder", galaxy.SITES.cinder.at + Vector3(0, 70, 0), true)
	if galaxy.SITES.has("saffra"):
		await _fly(world, player, "saffra, circling", galaxy.SITES.saffra.at + Vector3(0, 70, 0), true)
		await _fly(world, player, "saffra, straight across", galaxy.SITES.saffra.at + Vector3(-1690, 90, 0), false)
	quit()


func _fly(world: Node3D, player: Node3D, label: String, at: Vector3, circle: bool) -> void:
	var vehicles: Node = root.get_node("Vehicles")
	if world.has_method("ready_ground"):
		world.ready_ground(load("res://game/galaxy.gd").site_at(at), at)
	var jet: Node3D = vehicles.spawn_vehicle("interceptor", at, -PI * 0.5)
	player.global_position = jet.global_position
	if not vehicles.server_enter(jet, PEER):
		print("no pilot")
	for _i in 120:
		await physics_frame
	Clock.took.clear()
	var frames := 0
	var site: Node3D = world.sites.get("saffra")
	var slow_ground := 0
	var most := 0.0
	if site:
		site.waits.clear()
		site.busiest = 0.0
	while frames < 2000 and (circle or jet.global_position.x < at.x + 3300.0):
		jet.server_input(jet._seq, Vector3(0.6 if circle else 0.0, 1.0, clampf((at.y - jet.global_position.y) * 0.1, -1.0, 1.0)), true)
		frames += 1
		await physics_frame
		if site:
			most = maxf(most, site.busiest)
			slow_ground += int(site.busiest > 50.0)
			site.busiest = 0.0
	var took := Clock.took.duplicate()
	took.sort()
	var n := took.size()
	print("%s: %d steps, speed %.0f | middle %.1f ms, 99%% under %.1f, worst %.1f | over 16 ms: %d, over 50 ms: %d" % [label, n, jet.velocity.length(), took[n / 2], took[int(n * 0.99)], took[-1],
		took.filter(func(t: float) -> bool: return t > 16.0).size(), took.filter(func(t: float) -> bool: return t > 50.0).size()])
	if site:
		print("      steps: the ground took over 50 ms in %d of them, %.1f at most, made at once %s" % [slow_ground, most, site.waits])
	vehicles.server_leave(PEER, true)
	vehicles.remove_vehicle(jet)
