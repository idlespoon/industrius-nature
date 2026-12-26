extends SceneTree

## A real galaxy server that opens and closes uncharted worlds around one player, who is cut off and comes back.
## tests/wilds.sh starts and kills the client when this script asks for it with a line "CLIENT on" or "CLIENT off".

const Galaxy = preload("res://game/galaxy.gd")
var fleet: Node
var failed := 0
var halts := 0
var _last := 0


func note(ok: bool, text: String) -> void:
	failed += 0 if ok else 1
	print("PASS " if ok else "FAIL ", text)


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await create_timer(0.1).timeout
	return false


func me() -> Node3D:
	var all := get_nodes_in_group("player")
	return null if all.is_empty() else all[0]


func built(site: String) -> bool:
	return current_scene.sites.has(site) and current_scene.sites[site].built


func dock(data: Dictionary, site: String) -> void:
	note(fleet.wilds.open(site), "%s can be landed on" % site)
	data.site = site
	data.last_site = site
	data.system = Galaxy.SITES[site].system
	data.mode = fleet.DOCKED
	fleet._broadcast()


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await create_timer(1.0).timeout
	fleet = root.get_node("Fleet")
	var vehicles := root.get_node("Vehicles")
	await until(func() -> bool: return fleet.world != null, 60.0)
	print("CLIENT on")
	await until(func() -> bool: return me() != null and not fleet.ship_of("alpha").is_empty(), 90.0)
	await create_timer(4.0).timeout
	var mine: Dictionary = fleet.ship_of("alpha")
	dock(mine, "far_0_w0")
	note(await until(built.bind("far_0_w0"), 20.0), "far_0_w0 is built")
	var ground: Vector3 = Galaxy.SITES.far_0_w0.at
	fleet.move_player(me(), ground + Vector3(20, 0.5, 45), 0.0)
	vehicles.owned["alpha"] = ["hover_bike"]
	var bike: Node3D = vehicles.spawn_vehicle("hover_bike", ground + Vector3(24, 0.5, 45), 0.0, "call:alpha")
	note(bike != null, "alpha's own bike stands on far_0_w0")
	await create_timer(3.0).timeout
	print("CLIENT off") # the connection is cut, not closed
	note(await until(func() -> bool: return me() == null, 60.0), "alpha is gone")
	await create_timer(3.0).timeout
	note(built("far_0_w0"), "the world waits while alpha's ship stands there")
	# More expeditions fill the places, then one too many arrives.
	for i in Galaxy.Frontier.SPOTS.size() - 1:
		var other: Dictionary = fleet.create_ship("other%d" % i, "Other %d" % i)
		dock(other, "far_%d_w0" % (i + 1))
		note(await until(built.bind("far_%d_w0" % (i + 1)), 20.0), "far_%d_w0 is built" % (i + 1))
	note(fleet.wilds.open("far_12_w0"), "one more ship may land, because nobody is at the others")
	note(not current_scene.sites.has("far_0_w0"), "the first deserted world has closed")
	note(str(mine.mode) == fleet.FLYING and str(mine.system) == "far_0" and str(mine.site).is_empty(), "alpha's ship waits in orbit in %s" % mine.system)
	note(not is_instance_valid(bike) or bike.is_queued_for_deletion() or not bike.is_inside_tree(), "the bike left with the world")
	note(vehicles.owned.get("alpha", []).has("hover_bike"), "and is still in alpha's garage")
	note(vehicles.all().all(func(one: Node3D) -> bool: return Galaxy.site_at(one.global_position) != "" and current_scene.sites.has(Galaxy.site_at(one.global_position)) or Galaxy.site_at(one.global_position) == "industria"), "no vehicle hangs over an empty place")
	print("CLIENT on")
	note(await until(func() -> bool: return me() != null, 90.0), "alpha comes back")
	await create_timer(3.0).timeout
	note(Galaxy.ship_slot_at(me().global_position) == int(mine.slot), "aboard their own ship, at %s" % me().global_position)
	var desk: Node3D = vehicles.terminal("cinder")
	fleet.move_player(me(), desk.global_position + Vector3(0, 0.3, 1.6), 0.0)
	await create_timer(1.0).timeout
	var answer: Dictionary = vehicles.server_call_vehicle("cinder", "hover_bike", int(me().owner_peer_id))
	note(answer.ok, "the bike can be called on Cinder: %s" % answer.text)
	# Now somebody who is cut off on a world where no ship of theirs stands.
	note(await until(built.bind("far_12_w0"), 20.0), "far_12_w0 is built")
	fleet.move_player(me(), Galaxy.SITES.far_12_w0.at + Vector3(0, 0.5, 45), 0.0)
	await create_timer(2.0).timeout
	print("CLIENT off")
	note(await until(func() -> bool: return me() == null, 60.0), "alpha is gone again")
	note(await until(func() -> bool: return not current_scene.sites.has("far_12_w0"), 70.0), "far_12_w0 closed after a while")
	print("CLIENT on")
	note(await until(func() -> bool: return me() != null, 90.0), "alpha comes back")
	await create_timer(3.0).timeout
	note(Galaxy.ship_slot_at(me().global_position) == int(mine.slot), "aboard their own ship, at %s" % me().global_position)
	print("CLIENT off")
	print("DONE %s failed=%d" % ["OK" if failed == 0 else "FAIL", failed])
	quit(0 if failed == 0 else 1)


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if now - _last > 250 and _last > 0 and me() != null:
		print("at a server halt of %d ms" % (now - _last))
	_last = now
	return false
