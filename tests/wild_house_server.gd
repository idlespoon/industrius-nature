extends "res://tests/wilds_server.gd"

## A real server and a real player whose house stands on an uncharted world. The player is cut off inside, the world
## closes, and they come back and walk out of the door. tests/wild_house.sh runs it.


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await create_timer(1.0).timeout
	fleet = root.get_node("Fleet")
	var land: Node = fleet.structures
	await until(func() -> bool: return fleet.world != null, 60.0)
	print("CLIENT on")
	await until(func() -> bool: return me() != null and not fleet.ship_of("alpha").is_empty(), 90.0)
	await create_timer(4.0).timeout
	var site := "far_0_w0"
	note(fleet.wilds.open(site), "%s opens" % site)
	note(await until(built.bind(site), 90.0), "and is built")
	await create_timer(1.0).timeout
	var index := -1
	for type: String in ["cabin", "settlement"]:
		var spot: Dictionary = land.find_spot(type, fleet.world.pad_position(site, 0))
		note(not spot.is_empty(), "room for a %s" % type)
		var made: int = land.raise("alpha", "Alpha", type, spot, 0)
		index = made if type == "cabin" else index
		await create_timer(1.0).timeout
	fleet.move_player(me(), land.origin(index) + Vector3(0, 0.2, -2.5), 0.0)
	await create_timer(3.0).timeout
	note(land.index_at(me().global_position) == index, "alpha is in the cabin")
	await _out(land, index, site, "with the world open")
	fleet.move_player(me(), land.origin(index) + Vector3(0, 0.2, -2.5), 0.0)
	await create_timer(3.0).timeout
	print("CLIENT off")
	note(await until(func() -> bool: return me() == null, 120.0), "alpha is cut off")
	fleet.wilds._close(fleet.wilds.open_worlds.find_key(site))
	await create_timer(1.0).timeout
	note(not land.standing(land.structures[index]) and land.outside_of(index) == null, "the world is closed")
	print("CLIENT on")
	note(await until(func() -> bool: return me() != null, 90.0), "alpha is back")
	await create_timer(4.0).timeout
	note(land.index_at(me().global_position) == index, "and wakes in the cabin, at %s" % me().global_position)
	await _out(land, index, site, "after the world was closed")
	note(land.settlements(site).size() == 1 and land.outside_of(200) != null, "the settlement stands there again")
	print("DONE failed=%d" % failed)
	quit(1 if failed else 0)


func _out(land: Node, index: int, site: String, when: String) -> void:
	var began := Time.get_ticks_msec()
	land.leave(me(), index)
	note(await until(func() -> bool: return Galaxy.site_at(me().global_position) == site and land.index_at(me().global_position) < 0, 65.0), "%s: out of the door after %d ms" % [when, Time.get_ticks_msec() - began])
	var door: Vector3 = land.door_point(land.structures[index])
	await create_timer(6.0).timeout
	note(me().global_position.distance_to(door) < 3.0, "%s: still in front of it 6 seconds later, %s from the door" % [when, (me().global_position - door).snapped(Vector3.ONE * 0.1)])
