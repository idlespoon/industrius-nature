extends SceneTree

## Something falls on every world, a hauler and a person on foot load it, raiders come, and a terminal pays.
## Run: godot --headless --path . -s res://tests/run_skyfall_tests.gd

const PEER := 5

var _failures := 0
var _paid := []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var falls: Node = vehicles.falls
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 90:
		await physics_frame
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = str(PEER)
	player.owner_peer_id = PEER
	player.character_id = "scavenger"
	world.get_node("Players").add_child(player)
	for _i in 10:
		await physics_frame
	# The test moves the clock itself.
	falls.set_physics_process(false)
	falls.salvage_paid.connect(func(_peer: int, crates: int, credits: int) -> void: _paid.append([crates, credits]))
	var grounds: Array = falls._grounds()
	var worlds := {}
	for terminal: Node3D in grounds:
		var site: String = falls.Galaxy.site_at(terminal.global_position)
		worlds[site] = int(worlds.get(site, 0)) + 1
	_check(worlds.size() == 9 and int(worlds.get("saffra", 0)) == 5, "things fall on nine worlds, and at five places of the widest (%s)" % worlds)
	for terminal: Node3D in grounds:
		var key := str(terminal.key)
		_check(vehicles._host.has_node("Raiders_" + key), "%s has a camp for raiders" % key)
		player.global_position = terminal.global_position + Vector3.UP * 60.0
		_check(falls.drop(terminal), "something falls near %s" % key)
		if not falls.falls.has(key):
			continue
		var fall: Dictionary = falls.falls[key]
		var away: float = (fall.at as Vector3).distance_to(terminal.bay)
		print("       %s, %d crates, %d m away" % [fall.kind, fall.left, away])
		_check(away > 60.0 and away < 170.0, "%s is a drive away (%d m)" % [key, away])
	var terminal: Node3D = grounds[1]
	var key := str(terminal.key)
	falls.falls.clear()
	falls._waits.clear()
	player.global_position = terminal.global_position + Vector3.UP * 60.0
	falls.step(0.25)
	_check(falls._waits.has(key) and falls._waits.size() == 1, "only a world with people on it waits for a fall")
	falls._waits[key] = 0.1
	falls.step(0.25)
	_check(falls.falls.has(key), "the wait ends with a fall")
	falls.falls.clear()
	falls.drop(terminal, "pod")
	var fall: Dictionary = falls.falls[key]
	var hauler: Node3D = vehicles.spawn_vehicle("hauler", fall.at + Vector3(11, 1.5, 0), 0.0)
	await _frames(60)
	player.global_position = hauler.global_position
	_check(vehicles.server_enter(hauler, PEER), "a hauler has a driver")
	hauler.velocity = Vector3.ZERO
	falls.step(1.0)
	_check(int(fall.left) == 16 and falls._loads.is_empty(), "nothing can be loaded before it lands")
	falls.step(60.0)
	var hull: float = hauler.hull
	falls.step(0.25)
	await _frames(3)
	var raiders: Node3D = vehicles._host.get_node("Raiders_" + key)
	_check(raiders._alive.size() == 3, "raiders come when loading starts (%d)" % raiders._alive.size())
	for _i in 40:
		hauler.velocity = Vector3.ZERO
		falls.step(1.0)
	_check(int(fall.left) == 4 and int(falls._loads["v%d" % hauler.vehicle_id].crates) == 12, "a hauler takes twelve crates and no more (%d left)" % fall.left)
	_check(hull > 0.0 and _paid.is_empty(), "nothing is paid out in the wilds")
	var economy := root.get_node("Economy")
	var credits: int = economy.credits_of(PEER)
	var steel: int = player.inventory.count_def("steel_component")
	hauler.place(terminal.bay, 0.0)
	hauler.velocity = Vector3.ZERO
	falls.step(0.25)
	_check(_paid.size() == 1 and _paid[0][0] == 12 and economy.credits_of(PEER) - credits == _paid[0][1], "a terminal pays for them (%s)" % [_paid])
	_check(player.inventory.count_def("steel_component") - steel == 4, "and some of the goods stay with the driver")
	falls.step(0.25)
	_check(_paid.size() == 1, "they are paid once")
	vehicles.server_leave(PEER, true)
	vehicles.remove_vehicle(hauler)
	for foe: Node in raiders._alive.values():
		foe.free()
	raiders._alive.clear()
	# On foot, one at a time.
	player.global_position = fall.at + Vector3(2, 0.5, 0)
	for _i in 5:
		falls.step(1.0)
	_check(int(falls._loads.get("p%d" % PEER, {}).get("crates", 0)) == 1 and int(fall.left) == 3, "a person carries one crate")
	player.global_position = terminal.global_position + terminal.global_basis.z * 1.5
	falls.step(0.25)
	_check(_paid.size() == 2 and _paid[1][0] == 1, "and is paid for it")
	# A load is lost with its vehicle.
	var bike: Node3D = vehicles.spawn_vehicle("hover_bike", fall.at + Vector3(8, 1.5, 0), 0.0)
	await _frames(30)
	player.global_position = bike.global_position
	vehicles.server_enter(bike, PEER)
	bike.velocity = Vector3.ZERO
	falls.step(1.0)
	_check(falls._loads.has("v%d" % bike.vehicle_id), "a bike takes one")
	bike.server_receive_damage(9999.0, 0)
	falls.step(0.25)
	_check(falls._loads.is_empty(), "a wreck loses its load")
	# What players see is built without errors.
	var look: Node3D = falls.Look.new()
	vehicles._host.add_child(look)
	look.build({"kind": "satellite", "at": fall.at, "left": 5, "lands": 3.0, "id": 1})
	look._process(0.1)
	look.update({"kind": "satellite", "at": fall.at, "left": 3, "lands": 0.0, "id": 1})
	_check(look._down and look._crates.filter(func(c: Node3D) -> bool: return c.visible).size() == 3, "the wreck shows the crates that are left")
	var hud: CanvasLayer = falls.hud()
	hud.news(key, falls._describe(key), true)
	hud._process(0.1)
	hud.carry(1, 4)
	hud._process(0.1)
	hud.queue_free()
	look.queue_free()
	falls.step(500.0)
	falls.step(0.25)
	_check(not falls.falls.has(key) and float(falls._waits[key]) > 300.0, "what is left goes away, and the sky is quiet for a while")
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_failures += 1
