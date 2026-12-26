extends SceneTree

## A real server and one real client take the whole trip: terminal, pod, ship in orbit, pod, ground.
## tests/headless.sh <port> tests/pod_server.gd, then the same with SAVE=<a copy of its save> and AGAIN=1 for coming back.

const Galaxy = preload("res://game/galaxy.gd")
const Path = preload("res://game/pod_path.gd")
var fleet: Node
var failed := 0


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


func aboard(data: Dictionary) -> bool:
	return me() != null and Galaxy.ship_slot_at(me().global_position) == int(data.slot)


## The settlement of the player: its beacon is there for the client too, and again after a restart.
func _town(mine: Dictionary, again: bool) -> void:
	var land: Node = fleet.structures
	var index := -1
	for one: int in land.structures:
		if str(land.structures[one].type) == "settlement":
			index = one
	if again:
		note(index >= 0, "the settlement is still there")
	elif index < 0:
		var found: Dictionary = land.find_spot("settlement", me().global_position)
		index = land.raise("alpha", "Alpha", "settlement", found, 0) if not found.is_empty() else -1
		note(index >= 0, "a settlement is founded at %s" % mine.site)
	if index < 0:
		return
	await create_timer(2.0).timeout
	var beacon: Node3D = land.outside_of(index).get_node_or_null("PodBeacon")
	note(beacon != null, "it has a pod beacon")
	if beacon == null:
		return
	fleet.move_player(me(), beacon.global_transform * Vector3(0, 0.4, 2.4), 0.0)
	await create_timer(3.0).timeout
	note(me().is_on_floor() and me().global_position.distance_to(beacon.global_position) < 5.0, "the client stands in front of it")
	fleet.use_console(-1, "pod", me().owner_peer_id)
	note(await until(aboard.bind(mine), 25.0), "and rides from it to the ship")
	await create_timer(1.0).timeout
	fleet.use_console(int(mine.slot), "airlock", me().owner_peer_id)
	note(await until(func() -> bool: return me().held_by == "" and Galaxy.site_at(me().global_position) == str(mine.site), 30.0), "and back down")
	await create_timer(1.0).timeout


## The game is left in the middle of a ride, and somebody comes back to it. Needs COMES_BACK=2 for tests/headless.sh.
func _leave(mine: Dictionary) -> void:
	for up: bool in [true, false]:
		var way := "up" if up else "down"
		if up:
			var station: Node3D = fleet.pods.station(str(mine.site))
			fleet.move_player(me(), station.global_transform * Vector3(-2.6, 0.2, 2.6), 0.0)
			await create_timer(1.5).timeout
			fleet.use_console(-1, "pod", me().owner_peer_id)
		else:
			fleet.use_console(int(mine.slot), "airlock", me().owner_peer_id)
		await create_timer(5.0).timeout
		note(fleet.pods.in_cabin(me().global_position) and fleet.pods.rides.size() == 1, "%s: on the way" % way)
		var peer: int = me().owner_peer_id
		root.multiplayer.multiplayer_peer.disconnect_peer(peer)
		note(await until(func() -> bool: return me() == null, 20.0), "%s: gone from the game" % way)
		await create_timer(16.0).timeout
		note(fleet.pods.rides.is_empty(), "%s: the empty pod is gone too" % way)
		print("CLIENT AGAIN")
		note(await until(func() -> bool: return me() != null and me().owner_peer_id != peer, 120.0), "%s: back in the game" % way)
		if me() == null:
			return
		await create_timer(5.0).timeout
		note(aboard(mine) and str(me().held_by).is_empty() and me().is_on_floor(), "%s: awake aboard the ship, free to move: %s" % [way, me().global_position - fleet.origin(mine)])


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await create_timer(1.0).timeout
	fleet = root.get_node("Fleet")
	await until(func() -> bool: return fleet.world != null, 60.0)
	note(await until(func() -> bool: return me() != null and not fleet.ship_of("alpha").is_empty(), 420.0), "a client is in")
	await create_timer(5.0).timeout
	var mine: Dictionary = fleet.ship_of("alpha")
	var again := not OS.get_environment("AGAIN").is_empty()
	if again:
		note(mine.mode == "orbit" and mine.site == "rustfall" and float(mine.fuel) > 10.0, "the ship still waits above Rustfall")
		note(Galaxy.site_at(me().global_position) == "rustfall" and me().is_on_floor(), "and the player stands where they left: %s" % me().global_position)
	else:
		note(mine.mode == "orbit" and mine.site == Galaxy.HOME_SITE and aboard(mine), "a new player wakes aboard, in orbit above home")
	var goal := "rustfall"
	for round_trip in 2:
		var site := str(mine.site)
		var station: Node3D = fleet.pods.station(site)
		if not (round_trip == 0 and not again):
			fleet.move_player(me(), station.global_transform * Vector3(-2.6, 0.2, 2.6), 0.0)
			await create_timer(1.5).timeout
			fleet.use_console(-1, "pod", me().owner_peer_id)
			note(me().held_by == "pod", "a pod takes the player at %s" % site)
			await create_timer(6.0).timeout
			note(fleet.pods.in_cabin(me().global_position), "the client agrees that they are in the cabin: %s" % me().global_position)
			note(await until(aboard.bind(mine), 14.0), "and they step out aboard")
			await create_timer(1.0).timeout
		if round_trip == 0:
			fleet.bring_to(mine, goal)
			await create_timer(1.0).timeout
		fleet.use_console(int(mine.slot), "airlock", me().owner_peer_id)
		note(me().held_by == "pod", "the airlock starts the way down")
		station = fleet.pods.station(str(mine.site))
		note(await until(func() -> bool: return me().held_by == "" and me().global_position.distance_to(station.global_position) < 10.0, 30.0), "it ends beside the station at %s" % mine.site)
		await create_timer(2.0).timeout
		note(me().is_on_floor() and me().global_position.distance_to(station.global_position) < 10.0, "standing on the deck")
	await _town(mine, again)
	if OS.has_environment("COMES_BACK"):
		await _leave(mine)
	note(root.get_node("Persist").save_all(true) == OK, "saved")
	await create_timer(3.0).timeout
	print("TEST DONE, %d failed" % failed)
	quit(1 if failed else 0)
