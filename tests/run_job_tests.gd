extends SceneTree

## Every terminal in the galaxy offers jobs, and one job of every kind can be done. The vehicle is set down
## at each stop, since the way there is the player's part.

const Layout = preload("res://game/vehicle_layout.gd")
const Catalog = preload("res://game/vehicle_catalog.gd")
const PEER := 5
const RIDES := {"freight": "hauler", "passenger": "sedan", "airdrop": "shuttle", "buoys": "cutter", "dive": "deep_diver"}
var _failures := 0
var _paid := []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var jobs: Node = vehicles.jobs
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 90:
		await physics_frame
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = str(PEER)
	player.owner_peer_id = PEER
	player.character_id = "driver"
	world.get_node("Players").add_child(player)
	for _i in 10:
		await physics_frame
	jobs.job_finished.connect(func(_peer: int, kind: String, pay: int) -> void: _paid.append([kind, pay]))
	var done := {}
	for spec: Dictionary in Layout.terminals_for(world.scene_file_path):
		var from: Node3D = vehicles.terminal(spec.key)
		var seen := {}
		for _round in 4:
			for job: Dictionary in jobs.offers(spec.key):
				seen[job.kind] = int(seen.get(job.kind, 0)) + 1
			if _round < 3:
				jobs._offers.clear()
		var list: Array = jobs.offers(spec.key)
		_check(list.size() == 3, "%s offers three jobs (%s)" % [spec.key, seen])
		for job: Dictionary in list.duplicate():
			print("       %s | %d m, %d s, %d credits | needs %s" % [job.title, job.metres, job.seconds, job.pay, jobs.need(job)])
			if done.has(job.kind):
				continue
			done[job.kind] = true
			await _work(vehicles, player, from, job)
	# The race board.
	vehicles.records["cinder_dash"] = {"driver": {"time": 19.5, "medal": 2, "name": "Driver"}, "other": {"time": 15.9, "medal": 3, "name": "Kestrel"}}
	var races: Array = jobs.races_near("cinder", "driver")
	var dash: Dictionary = races.filter(func(one: Dictionary) -> bool: return one.id == "cinder_dash")[0]
	_check(races.size() == 2 and dash.time == 19.5 and dash.medal == 2 and dash.record == 15.9 and dash.holder == "Kestrel", "the board on Cinder lists two races, the player's best and the record")
	_check(jobs.races_near("nocturne", "driver").size() == 2 and jobs.races_near("tide_land", "driver").size() == 4 and jobs.races_near("frosthollow", "driver").size() == 1, "and other worlds list their own")
	var panel: CanvasLayer = load("res://scenes/vehicles/vehicle_panel.gd").new()
	root.add_child(panel)
	jobs.races = races
	panel.open(vehicles.terminal("cinder"), [], 100)
	panel._choose_race(dash)
	_check(panel._facts.text.contains("Kestrel") and panel._about.text.contains("a ground vehicle"), "a race shows its record and what it needs (%s)" % panel._about.text)
	panel._call()
	_check(not panel.visible and is_instance_valid(jobs.tracker) and not jobs.tracker.busy(), "the terminal shows the way to the start")
	jobs.race_started()
	panel.queue_free()
	_check(done.size() == RIDES.size(), "every kind of job came up (%s)" % [done.keys()])
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _work(vehicles: Node, player: Node3D, from: Node3D, job: Dictionary) -> void:
	var jobs: Node = vehicles.jobs
	player.global_position = from.global_position + from.global_basis.z * 1.5
	var taken: Dictionary = jobs.server_take(from.key, job.id, PEER)
	_check(taken.ok and not jobs.server_take(from.key, job.id, PEER).ok, "%s can be taken once" % job.title)
	var credits: int = root.get_node("Economy").credits_of(PEER)
	var small: Node3D = vehicles.spawn_vehicle("hover_bike" if job.domain != "ground" else "hover_jet", job.stops[0] + Vector3.UP, 0.0)
	_check(not jobs.can_do(job, small).is_empty(), "%s refuses the wrong vehicle" % job.kind)
	vehicles.remove_vehicle(small)
	var craft: Node3D = vehicles.spawn_vehicle(RIDES[job.kind], job.stops[0] + Vector3.UP, 0.0)
	player.global_position = craft.global_position
	_check(vehicles.server_enter(craft, PEER), "%s has a driver" % job.kind)
	for stop: Vector3 in job.stops:
		craft.place(stop + Vector3.UP * 0.5, 0.0)
		for _i in 150:
			craft.server_input(0, Vector3.ZERO, false)
			await physics_frame
		if jobs.run_of(PEER).is_empty():
			break
	_check(not _paid.is_empty() and _paid[-1][0] == job.kind and root.get_node("Economy").credits_of(PEER) > credits, "%s pays (%s)" % [job.kind, _paid[-1] if not _paid.is_empty() else jobs.run_of(PEER)])
	vehicles.server_leave(PEER, true)
	vehicles.remove_vehicle(craft)


func _check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_failures += 1
