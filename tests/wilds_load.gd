extends SceneTree

## How hard the server works with two uncharted worlds open and a player at a nest on each, against the same two
## players on Cinder. Run by tests/wilds_load.sh, which starts two clients.

const Galaxy = preload("res://game/galaxy.gd")
var fleet: Node
var work := PackedFloat32Array()
var gaps := PackedInt32Array()
var _last := 0


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await create_timer(0.1).timeout
	return false


func measure(label: String, seconds: float) -> void:
	work.clear()
	gaps.clear()
	await create_timer(seconds).timeout
	var sum := 0.0
	for one in work:
		sum += one
	work.sort()
	gaps.sort()
	print("LOAD %-34s busiest frame of a second: %.1f ms on average, 1 in 20 above %.1f; longest gap %d ms, gaps over 50 ms: %d of %d; %d nodes, %d enemies" % [
		label, sum / work.size(), work[int(work.size() * 0.95)], gaps[-1], Array(gaps).filter(func(ms: int) -> bool: return ms > 50).size(), gaps.size(),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), get_nodes_in_group("enemy").size()])


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec()
	if _last > 0:
		gaps.append(now - _last)
		if now - _last > 250:
			print("LOAD halt of %d ms, until %.1f, players at %s" % [now - _last, fmod(Time.get_unix_time_from_system(), 10000.0), get_nodes_in_group("player").map(func(one: Node3D) -> Vector3: return one.global_position.round())])
		work.append((Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0)
	_last = now
	return false


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await create_timer(1.0).timeout
	fleet = root.get_node("Fleet")
	var here := func() -> bool: return not fleet.ship_of("alpha").is_empty() and not fleet.ship_of("bravo").is_empty()
	if not await until(here, 120.0):
		print("LOAD FAIL the players did not come")
		quit(1)
		return
	await create_timer(5.0).timeout
	var people: Array = get_nodes_in_group("player")
	for i in 2:
		fleet.move_player(people[i], Galaxy.SITES.cinder.at + Vector3(6.0 * i, 1.0, 45), 0.0)
	await create_timer(5.0).timeout
	await measure("both on Cinder", 20.0)
	var sites := ["far_0_w0", "far_1_w0"]
	for i in 2:
		fleet.wilds.open(sites[i])
		var ship: Dictionary = fleet.ship_of(["alpha", "bravo"][i])
		ship.merge({"site": sites[i], "last_site": sites[i], "system": Galaxy.SITES[sites[i]].system, "mode": fleet.DOCKED}, true)
		fleet._broadcast()
		await measure("while %s is built" % sites[i], 5.0)
	for i in 2:
		fleet.move_player(people[i], Galaxy.SITES[sites[i]].at + Vector3(0, 1.0, 45), 0.0)
	await create_timer(5.0).timeout
	await measure("one player on each world, at the pads", 20.0)
	for i in 2:
		var nests := get_nodes_in_group("encounter").filter(func(camp: Node3D) -> bool: return Galaxy.site_at(camp.global_position) == sites[i])
		if nests.is_empty():
			print("LOAD no nest on ", sites[i])
		else:
			fleet.move_player(people[i], nests[0].global_position + Vector3(0, 1.5, 0), 0.0)
	await measure("one player in a nest on each", 20.0)
	for person: Node3D in get_nodes_in_group("player"):
		print("LOAD %s ends at %s" % [person.name, person.global_position.round()])
	quit()
