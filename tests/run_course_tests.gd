extends SceneTree

## An autopilot drives every race course on Tidewater, to show that each can be finished and pays its reward.
## Run: godot --headless --path . --script res://tests/run_course_tests.gd [-- course ...]

const KINDS := {"shoreline": ["scout_rover", "hover_bike"], "harbor_run": ["wave_runner"], "high_circuit": ["hover_jet"], "deep_road": ["deep_diver"]}

var _failures := 0
var _vehicles: Node
var _done := {} # peer -> [course, medal, seconds]
var _running := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_vehicles = root.get_node("Vehicles")
	var world: Node3D = load(_world_path()).instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 90:
		await physics_frame
	_vehicles.race_finished.connect(func(peer: int, id: String, medal: int, seconds: float) -> void: _done[peer] = [id, medal, seconds])
	var wanted := OS.get_cmdline_user_args()
	for course: Node3D in get_nodes_in_group("race_course"):
		var short := str(course.course_id).trim_prefix("tidewater_")
		if (wanted.is_empty() or wanted.has(short)) and not _kinds(course, short).is_empty():
			_running += 1
			_race_all(course, _kinds(course, short), 4 + _running)
	while _running > 0:
		await physics_frame
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _world_path() -> String:
	return "res://scenes/world/tidewater/tidewater.tscn"


func _kinds(_course: Node3D, short: String) -> Array:
	return KINDS.get(short, [])


## What stands beside the course before the race.
func _prepare(_course: Node3D) -> void:
	pass


## The courses run side by side, each with its own driver.
func _race_all(course: Node3D, kinds: Array, peer: int) -> void:
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = str(peer)
	player.owner_peer_id = peer
	player.character_id = "racer%d" % peer
	current_scene.get_node("Players").add_child(player)
	for kind: String in kinds:
		await _race(course, kind, player, peer)
	_running -= 1


func _race(course: Node3D, kind: String, player: Node3D, peer: int) -> void:
	var gates: Array = course.gates
	var toward: Vector3 = gates[1] - gates[0]
	var yaw := atan2(-toward.x, -toward.z)
	_prepare(course)
	var from: Vector3 = course.to_global(gates[0] - toward.normalized() * 6.0)
	var craft: Node3D = _vehicles.spawn_vehicle(kind, from, yaw)
	await physics_frame
	# A new player may first be put aboard a ship, so try until the seat is taken.
	for _i in 120:
		player.global_position = craft.global_position
		if _vehicles.server_enter(craft, peer):
			break
		await physics_frame
	_check(craft.driver() == peer, "%s has a driver (%s)" % [kind, player.held_by])
	craft.place(from, yaw)
	var xp: int = player.xp
	_done.erase(peer)
	var next := 1
	var stuck := 0.0
	# Counted in game time, since a busy computer runs the game slower.
	var steps := 0
	while not _done.has(peer) and steps < 110 * 60 and stuck < 12.0:
		steps += 1
		var run: Dictionary = course._runs.get(peer, {})
		if not run.is_empty():
			next = mini(int(run.next), gates.size() - 1)
		var goal: Vector3 = course.to_global(gates[next]) - craft.global_position
		var off := wrapf(craft.yaw - atan2(-goal.x, -goal.z), -PI, PI)
		var speed_now: float = craft.planar.length()
		stuck = stuck + 1.0 / 60.0 if speed_now < 2.0 else 0.0
		var gas := 1.0 if absf(off) < 0.5 else (0.45 if absf(off) < 1.2 else 0.15)
		var lift := clampf(goal.y * 0.25, -1.0, 1.0) if str(craft.def.drive) in ["flyer", "sub"] else 0.0
		craft.server_input(0, Vector3(clampf(off * 2.5, -1.0, 1.0), gas, lift), false)
		await physics_frame
	if not _done.has(peer) and craft.get_last_slide_collision():
		print("       blocked by %s" % craft.get_last_slide_collision().get_collider().get_path())
	var name_of := "%s with %s" % [course.title, kind]
	_check(_done.has(peer), "%s can be finished %s" % [name_of, "" if _done.has(peer) else "(gate %d, at %s, hull %d)" % [next, craft.global_position.snapped(Vector3.ONE), craft.hull]])
	if _done.has(peer):
		print("       %.1f s, medal %d, pars %s, hull %d" % [_done[peer][2], _done[peer][1], course.pars, craft.hull])
		_check(player.xp > xp and _vehicles.records.has(course.course_id), "%s pays and is recorded" % name_of)
	_vehicles.server_leave(peer, true)
	_vehicles.remove_vehicle(craft)
	await physics_frame


func _check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_failures += 1
