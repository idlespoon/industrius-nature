extends SceneTree

## Drives every vehicle on Tidewater without a network and checks where it ends up.
## Run: godot --headless --path . --script res://tests/run_vehicle_tests.gd [-- kind ...]

const Catalog = preload("res://game/vehicle_catalog.gd")
const Water = preload("res://game/water.gd")
const PEER := 5

var _failures := 0
var _world: Node3D
var _vehicles: Node
var _player: Node3D


func _initialize() -> void:
	# Four times real time, with the same step length as the game.
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	Engine.max_physics_steps_per_frame = 32
	call_deferred("_run")


func _run() -> void:
	_vehicles = root.get_node("Vehicles")
	_world = load("res://scenes/world/tidewater/tidewater.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	await _steps(90)
	_check(_vehicles.all().size() == 8, "every pad has its vehicle (%d)" % _vehicles.all().size())
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.name = str(PEER)
	_player.owner_peer_id = PEER
	_player.character_id = "vehicle_tester"
	_world.get_node("Players").add_child(_player)
	var wanted := OS.get_cmdline_user_args()
	for vehicle: Node3D in _vehicles.all():
		if wanted.is_empty() or wanted.has(vehicle.kind):
			await _try(vehicle)
	if wanted.is_empty() or wanted.has("save"):
		await _check_save()
	if wanted.is_empty() or wanted.has("swim"):
		await _check_swim()
	print("Vehicle tests: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	print("OK" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)


func _try(vehicle: Node3D) -> void:
	var kind: String = vehicle.kind
	var def: Dictionary = vehicle.def
	await _steps(60)
	var rest: Vector3 = vehicle.global_position
	_player.global_position = vehicle.exit_point() if vehicle.exit_point().is_finite() else rest + Vector3.UP * 3.0
	_check(_vehicles.server_enter(vehicle, PEER), "%s lets a player in" % kind)
	_check(_player.held_by == "vehicle" and _player.riding == vehicle, "%s holds its driver" % kind)
	_check(not _vehicles.server_enter(vehicle, PEER), "%s refuses the same player twice" % kind)
	await _drive(vehicle, Vector3.ZERO, 30)
	_check(vehicle.global_position.distance_to(rest) < 0.5, "%s stays put without input (%.2f m)" % [kind, vehicle.global_position.distance_to(rest)])
	var flyer := str(def.drive) == "flyer"
	if flyer:
		await _drive(vehicle, Vector3(0, 0, 1), 180)
		_check(vehicle.global_position.y > rest.y + 12.0, "%s climbs (%.1f m)" % [kind, vehicle.global_position.y - rest.y])
	if str(def.drive) == "sub":
		await _drive(vehicle, Vector3(0, 0, -1), 120)
		_check(vehicle.global_position.y < rest.y - 3.0, "%s dives (%.1f m)" % [kind, vehicle.global_position.y - rest.y])
	var from: Vector3 = vehicle.global_position
	var ahead: Vector3 = vehicle.heading()
	var top := 0.0
	for _i in 6:
		await _drive(vehicle, Vector3(0, 1, 0), 15)
		top = maxf(top, vehicle.speed())
	var moved: float = (vehicle.global_position - from).dot(ahead)
	_check(moved > 4.0 and top > float(def.top) * 0.3, "%s drives forward (%.1f m, %.1f m/s)" % [kind, moved, top])
	var yaw_before: float = vehicle.yaw
	await _drive(vehicle, Vector3(1, 0.6, 0), 40)
	_check(wrapf(vehicle.yaw - yaw_before, -PI, PI) < -0.12, "%s turns right (%.2f)" % [kind, wrapf(vehicle.yaw - yaw_before, -PI, PI)])
	_check(vehicle.global_basis.y.y > 0.55, "%s stays upright (%.2f)" % [kind, vehicle.global_basis.y.y])
	_check(_player.global_position.distance_to(vehicle.seat_transform(0).origin) < 1.0, "%s carries its driver" % kind)
	if flyer:
		_check(not _vehicles.server_leave(PEER).is_empty(), "%s keeps its pilot in the air" % kind)
	if str(def.drive) == "sub":
		await _drive(vehicle, Vector3(0, 0, 1), 300)
	else:
		await _drive(vehicle, Vector3(0, 0, -1 if flyer else 0), 300 if not flyer else 700)
	var y_gap := _clearance(vehicle)
	_check(absf(y_gap) < 1.2, "%s comes to rest at the surface (%.2f m)" % [kind, y_gap])
	var why: String = _vehicles.server_leave(PEER)
	_check(why.is_empty(), "%s lets its driver out %s" % [kind, why])
	if not why.is_empty():
		_vehicles.server_leave(PEER, true)
	_check(_player.held_by == "" and not vehicle.occupied(), "%s is empty again" % kind)
	await _steps(60)
	var wet := Water.surface(self, _player.global_position)
	_check(_player.global_position.distance_to(vehicle.global_position) < 14.0 and (is_nan(wet) or _player.global_position.y > wet - 1.6), "driver of %s is safe outside" % kind)


## Distance from where the vehicle should rest: water line, or ground.
func _clearance(vehicle: Node3D) -> float:
	var wet := Water.surface(self, vehicle.global_position)
	var ground: float = vehicle._probe(1.5).height
	var floor_y := ground + float(vehicle.def.ride)
	if str(vehicle.def.domain) == Catalog.WATER:
		floor_y = maxf(ground, wet - float(vehicle.def.draft))
	elif not is_nan(wet):
		floor_y = maxf(floor_y, wet - (0.0 if str(vehicle.def.drive) != "wheels" else 0.9) + (float(vehicle.def.ride) if str(vehicle.def.drive) != "wheels" else 0.0))
	return vehicle.global_position.y - floor_y


func _check_save() -> void:
	var blobs: Array = _vehicles.capture()
	_check(blobs.size() == 8, "all vehicles are saved")
	var parsed: Variant = JSON.parse_string(JSON.stringify(blobs))
	_vehicles.restore(parsed)
	_vehicles._pads.clear()
	for vehicle in _vehicles.all():
		_vehicles.remove_vehicle(vehicle)
	await _steps(10)
	_vehicles._stock_pads()
	await _steps(10)
	var worst := 0.0
	for blob: Dictionary in blobs:
		var best := INF
		for vehicle in _vehicles.all():
			if vehicle.kind == blob.kind:
				best = minf(best, vehicle.global_position.distance_to(Vector3(blob.x, blob.y, blob.z)))
		worst = maxf(worst, best)
	_check(_vehicles.all().size() == 8 and worst < 2.0, "vehicles come back where they were left (%.2f m)" % worst)
	var bike: Node3D = _vehicles.all().filter(func(v: Node) -> bool: return v.kind == "hover_bike")[0]
	bike.server_receive_damage(9999.0, 0)
	_check(bike.is_wrecked(), "a destroyed vehicle is a wreck")
	bike.wreck_left = 0.1
	await _steps(30)
	_check(not bike.is_wrecked() and bike.hull == float(bike.def.hull) and bike.global_position.distance_to(bike.home.origin) < 2.5, "a wreck returns to its pad repaired")


func _check_swim() -> void:
	_player.global_position = Vector3(-150, -4, 60)
	await _steps(240)
	_check(_player.global_position.y > -1.6 and _player.global_position.y < -0.6, "a swimmer floats (%.2f)" % _player.global_position.y)
	_check(_player.locomotion == 9, "a swimmer swims (%d)" % _player.locomotion)


func _drive(vehicle: Node3D, wanted: Vector3, count: int) -> void:
	for _i in count:
		vehicle.server_input(0, wanted, false)
		await physics_frame


func _steps(count: int) -> void:
	for _i in count:
		await physics_frame


func _check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_failures += 1
