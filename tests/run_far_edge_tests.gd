extends SceneTree

## Far out on Saffra everything works as it does at the pads: driving, guns, camps, items and houses, also after
## nobody was near for a while. Run: godot --headless --path . -s res://tests/run_far_edge_tests.gd

const PEER := 5

var _failures := 0
var _world: Node3D
var _site: Node3D
var _base: Vector3
var _player: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _check(fine: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if fine else "FAIL", what])
	if not fine:
		_failures += 1


func _wait(steps: int) -> void:
	for _i in steps:
		await physics_frame


func _on(x: float, z: float, up := 0.2) -> Vector3:
	return _base + Vector3(x, _site.height(x, z) + up, z)


func _go(at: Vector3) -> void:
	_player.global_position = at
	_player.velocity = Vector3.ZERO
	await _wait(60)


func _run() -> void:
	_world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	await _wait(90)
	_site = _world.sites.saffra
	_base = _site.position
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.name = str(PEER)
	_player.owner_peer_id = PEER
	_player.character_id = "settler"
	_world.get_node("Players").add_child(_player)
	await _driving()
	await _guns()
	await _camp()
	await _items_and_houses()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


## The same drive near the pads and at the far edge: how much the height over the ground and the speed shake.
func _driving() -> void:
	var vehicles := root.get_node("Vehicles")
	for start: Array in [["near the pads", Vector2(0, 90)], ["at the far edge", Vector2(-1130, 640)]]:
		var road: Array = _site._plan.tracks[2] if start[0] == "near the pads" else _site._plan.tracks[4]
		var from: Vector2 = (road[0] as Vector2).lerp(road[1], 0.5)
		var way: Vector2 = (road[1] - from).normalized()
		await _go(_on(from.x, from.y))
		var craft: Node3D = vehicles.spawn_vehicle("scout_rover", _on(from.x, from.y, 0.6), atan2(-way.x, -way.y))
		_player.global_position = craft.global_position
		vehicles.server_enter(craft, PEER)
		await _wait(60)
		var jolts: Array[float] = []
		var before := craft.global_position
		var step := Vector3.ZERO
		for i in 420:
			craft.server_input(craft._seq, Vector3(0, 1, 0), false)
			await physics_frame
			var now := craft.global_position - before
			before = craft.global_position
			if i > 200:
				jolts.append((now - step).length())
			step = now
		jolts.sort()
		_check(craft.velocity.length() > 15.0 and jolts[int(jolts.size() * 0.95)] < 0.05, "a rover drives %s at %.0f m/s, and 95%% of its steps differ by less than %.1f mm" % [start[0], craft.velocity.length(), jolts[int(jolts.size() * 0.95)] * 1000.0])
		vehicles.server_leave(PEER, true)
		vehicles.remove_vehicle(craft)


func _guns() -> void:
	var vehicles := root.get_node("Vehicles")
	await _go(_on(-1224, -64))
	var camp: Node3D = load("res://scenes/enemies/encounter.gd").new()
	camp.name = "Camp_Edge"
	camp.position = _on(-1225, -60) - _base
	_site.get_node("Places").add_child(camp)
	for kind: String in ["scout_rover", "patrol_cruiser"]:
		camp._add("watcher:elite", _on(-1230, -30, 0.5) - camp.global_position)
		await _wait(5)
		var enemy: Node3D = null
		for one: Node3D in get_nodes_in_group("enemy"):
			if one.global_position.distance_to(_on(-1230, -30)) < 12.0 and one.health.alive:
				enemy = one
		_check(enemy != null, "an enemy stands at the far edge")
		if enemy == null:
			return
		var craft: Node3D = vehicles.spawn_vehicle(kind, _on(-1224, -64, 0.6), PI)
		_player.global_position = craft.global_position
		vehicles.server_enter(craft, PEER)
		await _wait(30)
		var hits := 0
		for _i in 6:
			if not is_instance_valid(enemy) or not enemy.health.alive:
				break
			enemy.health.current = enemy.health.max_health
			var was := float(enemy.health.current)
			var went: bool = vehicles.guns.server_fire(craft, (enemy.combat_body().low + enemy.combat_body().high) * 0.5)
			hits += int(not is_instance_valid(enemy) or float(enemy.health.current) < was)
			await _wait(25)
		_check(hits >= 4, "%s hits it %d times in 6" % [kind, hits])
		vehicles.server_leave(PEER, true)
		vehicles.remove_vehicle(craft)
		if is_instance_valid(enemy):
			camp._alive.clear()
			enemy.queue_free()
		await _wait(3)


func _camp() -> void:
	var place := Vector2(-560, 1130)
	var camp: Node3D = _site.get_node("Places").find_child("Camp_SouthLoop", true, false)
	await _go(_on(place.x + 45, place.y))
	await _wait(90)
	var first: int = camp._alive.size()
	print("       wait %.0f, server %s, %.0f m from it" % [camp._wait, camp.multiplayer.is_server(), camp.global_position.distance_to(_player.global_position)])
	await _go(_on(0, 0))
	await _wait(150)
	_check(camp._alive.is_empty(), "a camp of %d sleeps while nobody is near" % first)
	await _go(_on(place.x + 45, place.y))
	await _wait(120)
	var low := 0.0
	for enemy: Node3D in camp._alive.values():
		var at := enemy.global_position - _base
		low = minf(low, at.y - _site.height(at.x, at.z))
	_check(first == 3 and camp._alive.size() == 3 and low > -0.6, "it is back when somebody comes, on the ground (%d of %d, lowest %.2f m)" % [camp._alive.size(), first, low])


func _items_and_houses() -> void:
	var out := Vector2(-1420, -620)
	await _go(_on(out.x, out.y))
	var homes: Object = root.get_node("Fleet").structures
	var spawner := get_first_node_in_group("world_item_spawner")
	var item: Node3D = spawner.spawn_instance(ItemInstance.from_dict({"uid": "far_item", "def_id": "repair_kit", "count": 1}), _on(out.x + 2.0, out.y, 0.1))
	var lay: Vector3 = item.global_position
	var found: Dictionary = homes.find_spot("cabin" if homes.Catalog.TYPES.has("cabin") else homes.Catalog.TYPES.keys()[0], _player.global_position)
	_check(not found.is_empty(), "there is room for a house 1.5 km out")
	if found.is_empty():
		return
	var type: String = "cabin" if homes.Catalog.TYPES.has("cabin") else homes.Catalog.TYPES.keys()[0]
	var index: int = homes.raise("settler", "Settler", type, found, 0)
	# Another one right on a rock, as rocks may lie anywhere.
	var rock: Dictionary = _site.obstacles(found.position - _base, 160.0)[0]
	homes.raise("settler", "Settler", type, {"position": _base + rock.at, "yaw": 0}, 0)
	await _wait(5)
	_check(not _site.has_node("Loose_" + str(rock.id)), "a rock makes way for a house")
	var near: Array = _site.obstacles(found.position - _base, 30.0).filter(func(o: Dictionary) -> bool: return homes.covers(_base + o.at, 0.0))
	var stands := near.filter(func(o: Dictionary) -> bool: return _site.has_node("Loose_" + str(o.id)))
	_check(stands.is_empty(), "no rock stands in it (%d made way)" % near.size())
	_check(str(homes.survey(type, _on(-330, 1180, 0.0), 0).problem) != "", "no house on a track (%s)" % homes.survey(type, _on(-330, 1180, 0.0), 0).problem)
	await _go(_on(0, 0))
	await _wait(200)
	_check(not _site.has_ground(Vector3(out.x, 0, out.y)), "the ground goes when nobody is near")
	_check(is_instance_valid(item) and item.global_position.is_equal_approx(lay), "the item still lies there")
	await _go(_on(out.x, out.y))
	await _wait(60)
	_check(not _site.has_node("Loose_" + str(rock.id)), "and stays away")
	stands = near.filter(func(o: Dictionary) -> bool: return _site.has_node("Loose_" + str(o.id)))
	_check(stands.is_empty(), "still no rock in the house after coming back")
	homes.go_to_door(_player, index)
	await _wait(60)
	var at := _player.global_position - _base
	_check(absf(at.y - _site.height(at.x, at.z)) < 1.8 and _player.is_on_floor(), "stepping out of the house leads to its door, on the ground (%.2f m)" % (at.y - _site.height(at.x, at.z)))
