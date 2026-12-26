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
	var wanted := _parts()
	for vehicle: Node3D in _vehicles.all():
		if wanted.is_empty() or wanted.has(vehicle.kind):
			await _try(vehicle)
	if wanted.has("bought"):
		await _check_bought()
	if wanted.has("guns"):
		await _check_guns()
	if wanted.has("terminal"):
		await _check_terminals()
	if wanted.has("workshop"):
		await _check_workshop()
	if wanted.is_empty() or wanted.has("save"):
		await _check_save()
	if wanted.is_empty() or wanted.has("swim"):
		await _check_swim()
	print("Vehicle tests: %s" % ("PASS" if _failures == 0 else "%d FAILED" % _failures))
	print("OK" if _failures == 0 else "FAIL")
	quit(0 if _failures == 0 else 1)


## What to test: vehicle kinds, "save", "swim", "bought", "guns" or "terminal". Without any, the parked vehicles,
## saving and swimming. run_garage_tests.gd covers the others.
func _parts() -> PackedStringArray:
	return OS.get_cmdline_user_args()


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
	if str(def.drive) == "legs":
		await _drive(vehicle, Vector3.ZERO, 60)
		var floor_y: float = vehicle.global_position.y
		var below: Node3D = load("res://tests/fake_target.gd").new()
		_world.add_child(below)
		below.global_position = vehicle.global_position + Vector3(3, 0, 0)
		await _drive(vehicle, Vector3(0, 0, 1), 60)
		_check(vehicle.global_position.y > floor_y + 5.0 and vehicle.fuel < 0.6, "%s jumps on its jets (%.1f m, %d%% left)" % [kind, vehicle.global_position.y - floor_y, roundi(vehicle.fuel * 100.0)])
		_check(below.taken == 0.0, "%s hurts nobody by jumping" % kind)
		await _drive(vehicle, Vector3(0, 0, 1), 400)
		_check(vehicle.global_position.y < floor_y + 16.0, "%s cannot fly for good (%.1f m)" % [kind, vehicle.global_position.y - floor_y])
		await _drive(vehicle, Vector3.ZERO, 200)
		await _drive(vehicle, Vector3(0, 0, 1), 60)
		await _drive(vehicle, Vector3(0, 0, -1), 60)
		_check(below.taken > 30.0 and below.by == PEER, "%s stomps what it lands beside (%.0f)" % [kind, below.taken])
		_check(is_equal_approx(vehicle.hull, float(def.hull)), "%s is not hurt by landing" % kind)
		below.free()
	if flyer:
		_check(not _vehicles.server_leave(PEER).is_empty(), "%s keeps its pilot in the air" % kind)
	if str(def.drive) == "sub":
		await _drive(vehicle, Vector3(0, 0, 1), 300)
	else:
		await _drive(vehicle, Vector3(0, 0, -1 if flyer else 0), 300 if not flyer else 700)
	var y_gap := _clearance(vehicle)
	# On a steep slope a wide hull touches the ground beside the middle first.
	var touching: bool = vehicle.get_last_slide_collision() != null and y_gap < 2.0 and vehicle.velocity.length() < 0.5
	_check(absf(y_gap) < 1.2 or touching, "%s comes to rest at the surface (%.2f m, touching %s, %.2f m/s)" % [kind, y_gap, vehicle.get_last_slide_collision() != null, vehicle.velocity.length()])
	var why: String = _vehicles.server_leave(PEER)
	_check(why.is_empty(), "%s lets its driver out %s" % [kind, why])
	if not why.is_empty():
		_vehicles.server_leave(PEER, true)
	_check(_player.held_by == "" and not vehicle.occupied(), "%s is empty again" % kind)
	await _steps(60)
	var wet := Water.surface(self, _player.global_position)
	_check(_player.global_position.distance_to(vehicle.global_position) < 14.0 and (is_nan(wet) or _player.global_position.y > wet - 1.6), "driver of %s is safe outside" % kind)
	# Out of the way of the next one.
	vehicle.place(vehicle.home.origin, vehicle.home.basis.get_euler().y)


## Vehicles that only a terminal provides, each driven from the landing field.
func _check_bought() -> void:
	var parked := {}
	for vehicle: Node3D in _vehicles.all():
		parked[vehicle.kind] = true
	for kind: String in Catalog.kinds():
		if parked.has(kind):
			continue
		var vehicle: Node3D = _vehicles.spawn_vehicle(kind, Vector3(32, 4.2, -12), -PI * 0.5)
		_check(vehicle != null, "%s can be placed" % kind)
		if vehicle:
			await _try(vehicle)
			_vehicles.remove_vehicle(vehicle)
			await _steps(4)


## In run_garage_tests.gd.
func _check_workshop() -> void:
	pass


func _check_guns() -> void:
	for kind: String in Catalog.kinds():
		if not Catalog.def(kind).has("gun"):
			continue
		var gun: Dictionary = Catalog.def(kind).gun
		var vehicle: Node3D = _vehicles.spawn_vehicle(kind, Vector3(-5, 4.2, 0) if str(Catalog.def(kind).domain) != "water" else Vector3(60, 0, 130), -PI * 0.5)
		await _steps(60)
		_player.global_position = vehicle.global_position + Vector3(0, 0, 4)
		_check(_vehicles.server_enter(vehicle, PEER), "%s takes a gunner" % kind)
		var ahead: Node3D = load("res://tests/fake_target.gd").new()
		var behind: Node3D = load("res://tests/fake_target.gd").new()
		_world.add_child(ahead)
		_world.add_child(behind)
		ahead.global_position = vehicle.global_position + Vector3(12, 0, 0)
		behind.global_position = vehicle.global_position + Vector3(-12, 0, 0)
		var chest := Vector3.UP * 0.7
		var fired: bool = _vehicles.guns.server_fire(vehicle, ahead.global_position + chest)
		var again: bool = _vehicles.guns.server_fire(vehicle, ahead.global_position + chest)
		_check(fired, "%s fires" % kind)
		_check(ahead.taken >= float(gun.damage) and ahead.by == PEER, "%s hits what is ahead (%.0f)" % [kind, ahead.taken])
		_check(not again, "%s cannot fire faster than its gun" % kind)
		var ready_at := Time.get_ticks_msec() + roundi(float(gun.every) * 1000.0) + 100
		while Time.get_ticks_msec() < ready_at:
			await physics_frame
		_vehicles.guns.server_fire(vehicle, behind.global_position + chest)
		_check((behind.taken > 0.0) == bool(gun.get("turret", false)), "%s only shoots backwards with a turret (%.0f)" % [kind, behind.taken])
		ahead.free()
		behind.free()
		_vehicles.server_leave(PEER, true)
		await _steps(4)
		_vehicles.remove_vehicle(vehicle)
		await _steps(4)


func _check_terminals() -> void:
	var economy := root.get_node("Economy")
	# Boats have to be in reach of someone standing on the pier.
	for spot: Array in [["wave_runner", Vector3(1.8, 1, 90)], ["deep_diver", Vector3(-1.8, 1, 92)], ["cutter", Vector3(-3.5, 1, 112)]]:
		var boats: Array = _vehicles.all().filter(func(v: Node3D) -> bool: return v.kind == spot[0])
		boats[0].place(boats[0].home.origin, boats[0].home.basis.get_euler().y)
		await _steps(90)
		_check(boats[0].can_reach(spot[1]), "%s can be boarded from the pier" % spot[0])
	economy.set_credits(PEER, 700)
	var before: int = _vehicles.all().size()
	var land: Node3D = _vehicles.terminal("tide_land")
	_player.global_position = Vector3(-60, 4, 0)
	_check(not _vehicles.server_call_vehicle("tide_land", "coupe", PEER).ok, "a terminal needs someone in front of it")
	_player.global_position = land.global_position + land.global_basis.z * 1.6
	_check(not _vehicles.server_call_vehicle("tide_land", "wave_runner", PEER).ok, "a land terminal sells no boats")
	_check(not _vehicles.server_call_vehicle("tide_land", "patrol_cruiser", PEER).ok and economy.credits_of(PEER) == 700, "too little money buys nothing")
	var bought: Dictionary = _vehicles.server_call_vehicle("tide_land", "coupe", PEER)
	_check(bought.ok and economy.credits_of(PEER) == 50 and _vehicles.owns("vehicle_tester", "coupe"), "a coupe is bought once (%s)" % bought.text)
	await _steps(30)
	bought = _vehicles.server_call_vehicle("tide_land", "scout_rover", PEER)
	await _steps(30)
	_check(bought.ok and _vehicles.all().size() == before + 1, "a new call replaces the last one (%s)" % bought.text)
	bought = _vehicles.server_call_vehicle("tide_land", "coupe", PEER)
	await _steps(30)
	_check(bought.ok and economy.credits_of(PEER) == 50, "an owned vehicle comes back for free (%s)" % bought.text)
	var sea: Node3D = _vehicles.terminal("tide_sea")
	_player.global_position = sea.global_position + sea.global_basis.z * 1.0
	for kind: String in ["wave_runner", "cutter", "deep_diver"]:
		_vehicles.owned["vehicle_tester"].append(kind)
		bought = _vehicles.server_call_vehicle("tide_sea", kind, PEER)
		await _steps(90)
		var here: Array = _vehicles.all().filter(func(v: Node3D) -> bool: return v.pad_key == "call:vehicle_tester")
		_check(bought.ok and here.size() == 1 and here[0].can_reach(Vector3(3.6, 1, 110)), "a called %s lies beside the pier (%s) %s" % [kind, bought.text, here.map(func(v: Node3D) -> Vector3: return v.global_position)])
	for vehicle: Node3D in _vehicles.all():
		if vehicle.pad_key == "call:vehicle_tester":
			_vehicles.remove_vehicle(vehicle)
	await _steps(10)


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
