extends SceneTree

## Saffra's ground is under everybody who needs it, wherever they are and however fast they come.
## Run: godot --headless --path . -s res://tests/run_wide_ground_tests.gd

const PEER := 5
const SITE := "saffra"

var _failures := 0
var _world: Node3D
var _site: Node3D
var _base: Vector3
var _vehicles: Node


func _initialize() -> void:
	call_deferred("_run")


func _check(fine: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if fine else "FAIL", what])
	if not fine:
		_failures += 1


func _run() -> void:
	_vehicles = root.get_node("Vehicles")
	var before := Performance.get_monitor(Performance.MEMORY_STATIC)
	_world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	if not _world.get("sites"):
		print("FAIL the galaxy does not load")
		quit(1)
		return
	_site = _world.sites[SITE]
	_base = _site.position
	var alone: Node3D = load("res://scenes/space/wide_site.gd").new()
	before = Performance.get_monitor(Performance.MEMORY_STATIC)
	var began := Time.get_ticks_usec()
	alone.setup(SITE)
	alone.position.y = -20000.0
	root.add_child(alone)
	print("       the start takes %.1f ms and %.1f MB" % [(Time.get_ticks_usec() - began) / 1000.0, (Performance.get_monitor(Performance.MEMORY_STATIC) - before) / 1048576.0])
	alone.free()
	await _lie_of_the_land()
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = str(PEER)
	player.owner_peer_id = PEER
	player.character_id = "wanderer"
	_world.get_node("Players").add_child(player)
	await _arrivals(player)
	await _far_apart(player)
	await _fast_jet(player)
	_loose(player)
	await _picture()
	await _frames(30)
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for _i in count:
		await physics_frame


func _ray(at: Vector3) -> Dictionary:
	return _world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 600, at.z), Vector3(at.x, -200, at.z), 1))


## Shape of the land, and the edges between tiles.
func _lie_of_the_land() -> void:
	var low := INF
	var high := -INF
	var steep := 0
	var count := 0
	for x in range(-1700, 1701, 25):
		for z in range(-1700, 1701, 25):
			if Vector2(x, z).length() > 1700.0:
				continue
			var h: float = _site.ground_at(x, z)
			low = minf(low, h)
			high = maxf(high, h)
			count += 1
			var rise := Vector2(_site.ground_at(x + 4.0, z) - h, _site.ground_at(x, z + 4.0) - h).length() / 4.0
			if rise > 0.7:
				steep += 1
	_check(low > -52.0 and high < 160.0 and high - low > 50.0, "the land lies between %.0f and %.0f m" % [low, high])
	_check(float(steep) / count < 0.06, "%.1f%% of it is steeper than 35 degrees" % (100.0 * steep / count))
	var worst := 0.0
	var line: Array = _site._plan.tracks[0]
	for road: Array in _site._plan.tracks:
		for i in road.size() - 1:
			for k in 60:
				var a: Vector2 = road[i].lerp(road[i + 1], k / 60.0)
				var b: Vector2 = road[i].lerp(road[i + 1], (k + 1) / 60.0)
				worst = maxf(worst, absf(_site.height(a.x, a.y) - _site.height(b.x, b.y)) / a.distance_to(b))
	_check(worst < 0.36, "the steepest piece of track rises %.0f%%" % (worst * 100.0))
	_check(_world.ground_height(SITE, _base.x, _base.z + 26.0) == _base.y, "the pads stand level")
	var far: Vector2 = line.back()
	_world.ready_ground(SITE, _base + Vector3(far.x, 0, far.y))
	await _frames(2)
	var off := 0.0
	for i in 40:
		var at := _base + Vector3(far.x + i * 0.23, 0, far.y + i * 0.17)
		var hit := _ray(at)
		off = maxf(off, absf(float(hit.position.y) - _world.ground_height(SITE, at.x, at.z)) if not hit.is_empty() else INF)
	_check(off < 0.02, "a ray and the heights agree within %.1f mm" % (off * 1000.0))


## Somebody logs in far out, is moved to the other end, and comes near the edge.
func _arrivals(player: Node3D) -> void:
	for at: Vector2 in [Vector2(-1500, 900), Vector2(1200, -1210), Vector2(20, 1700), Vector2(64, 700.01), Vector2(-1810, -60)]:
		_site.waits.clear()
		var spot: Vector3 = _base + Vector3(at.x, _site.height(at.x, at.y) + 0.05, at.y)
		player.global_position = spot
		player.velocity = Vector3.ZERO
		await _frames(45)
		var gap: float = player.global_position.y - _world.ground_height(SITE, player.global_position.x, player.global_position.z)
		var most: float = _site.waits.max() if not _site.waits.is_empty() else 0.0
		_check(absf(gap) < 0.6 and player.global_position.distance_to(spot) < 4.0, "arriving at %s leaves them on the ground (%.2f m, moved %.2f m, held up %.1f ms)" % [at, gap, player.global_position.distance_to(spot), most])


func _far_apart(player: Node3D) -> void:
	var rover: Node3D = _vehicles.spawn_vehicle("scout_rover", _base + Vector3(-1300, _site.height(-1300, -700) + 2.0, -700), 0.0)
	rover.velocity = Vector3.DOWN
	player.global_position = _base + Vector3(1400, _site.height(1400, 700) + 0.1, 700)
	await _frames(120)
	_check(absf(rover.global_position.y - _world.ground_height(SITE, rover.global_position.x, rover.global_position.z)) < 1.5, "a rover and a person 3 km apart both have ground")
	print("       %d tiles for two of them, %d of these stay for good" % [_site._tiles.size(), _site._fixed.size()])
	_check(_site._tiles.size() < _site._fixed.size() + 45, "ground far from everybody is not kept")
	_vehicles.remove_vehicle(rover)


## Straight across at full speed with boost, close to the ground.
func _fast_jet(player: Node3D) -> void:
	player.global_position = _base + Vector3(-1700, _site.height(-1700, 0) + 3.0, 0)
	await _frames(30)
	var jet: Node3D = _vehicles.spawn_vehicle("interceptor", player.global_position + Vector3(6, 3, 0), -PI * 0.5)
	await _frames(20)
	player.global_position = jet.global_position
	_site.busiest = 0.0
	_check(_vehicles.server_enter(jet, PEER), "a pilot gets in")
	_site.waits.clear()
	print("       from %s, hull %.0f, driver %d" % [jet.global_position - _base, jet.hull, jet.driver()])
	var slowest := 0.0
	var total := 0.0
	var frames := 0
	var missing := 0
	var top := 0.0
	while jet.global_position.x < _base.x + 1600.0 and frames < 6000:
		var here := jet.global_position - _base
		var wanted: float = _site.height(here.x, here.z) + 25.0
		jet._seq += 1
		jet.server_input(jet._seq, Vector3(0, 1, clampf((wanted - here.y) * 0.15, -1, 1)), true)
		var began := Time.get_ticks_usec()
		await physics_frame
		var took := (Time.get_ticks_usec() - began) / 1000.0
		slowest = maxf(slowest, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		total += took
		frames += 1
		top = maxf(top, jet.velocity.length())
		if not _site.has_ground(jet.global_position - _base):
			missing += 1
	_check(jet.global_position.x >= _base.x + 1600.0, "a jet crosses 3.3 km in %.0f s, up to %.0f m/s" % [frames / 60.0, top])
	_check(missing == 0 and _site.waits.is_empty(), "its ground was always there in time (%d late, held up %s ms)" % [missing, _site.waits])
	print("       the ground itself took %.1f ms at most in one step, the whole game %.1f ms at most and %.1f on average" % [_site.busiest, slowest, total / frames])
	_vehicles.server_leave(PEER, true)
	_vehicles.remove_vehicle(jet)


## The squares that are drawn leave no hole and never lie on each other, on the ground and from a landing ship.
func _picture() -> void:
	_site._coat = _site._ground_material()
	_site._drawn = true
	for at: Vector3 in [Vector3(0, 380, 0), Vector3(20, 5, 30), Vector3(700, 40, -300), Vector3(1800, 10, 200), Vector3(1700, 900, 200)]:
		_site.look_from = _base + at
		_site.busiest = 0.0
		var began := Time.get_ticks_msec()
		var close := -1
		var worst := 0.0
		var corners := 0
		await _frames(8)
		for _i in 1500:
			await physics_frame
			var near: Vector3i = _site._need.keys().reduce(func(a: Vector3i, b: Vector3i) -> Vector3i: return a if _site._gap(a, _base * 0.0 + at) <= _site._gap(b, at) else b) if not _site._need.is_empty() else Vector3i.ZERO
			if close < 0 and _site._pieces.has(near) and _site._pieces[near].visible:
				close = Time.get_ticks_msec() - began
			if _site._need.size() > 0 and _site._need.keys().all(func(k: Vector3i) -> bool: return _site._pieces.has(k)) and _site._pieces.keys().all(func(k: Vector3i) -> bool: return _site._need.has(k) or _site._widest().has(k)):
				break
		await _frames(12)
		var area := 0.0
		for key: Vector3i in _site._pieces:
			if _site._pieces[key].visible:
				area += pow(128.0 * (1 << key.x), 2)
				corners += 1
		worst = absf(area - 4096.0 * 4096.0)
		_check(worst < 1.0, "from %s the whole world shows in %d squares (%d triangles), the nearest after %.1f s, all after %.1f s" % [at, corners, corners * 2304, close / 1000.0, (Time.get_ticks_msec() - began) / 1000.0])
		print("       at most %.1f ms in one step" % _site.busiest)
	# Somebody steps into a house and out again, then lands somewhere else at once.
	_site.look_from = Vector3(0, 90000, 0)
	await _frames(120)
	_site.look_from = _base + Vector3(300, 30, 300)
	var bare := 0
	for i in 120:
		await physics_frame
		if i == 60:
			_site.look_from = _base + Vector3(-1500, 30, -900)
		var at: Vector3 = _site.look_from - _base
		var shown := false
		for key: Vector3i in _site._pieces:
			var wide := 128.0 * (1 << key.x)
			shown = shown or (_site._pieces[key].visible and Rect2(key.y * wide, key.z * wide, wide, wide).has_point(Vector2(at.x, at.z)))
		bare += int(not shown)
	_check(bare == 0, "the drawn ground is there at once after a house or a jump (%d steps without)" % bare)
	_site._drawn = false
	_site.look_from = Vector3.INF


func _loose(player: Node3D) -> void:
	var at := Vector3(-700, 0, 300)
	_site.ready_ground(at)
	var found: Array = _site.obstacles(at, 90.0)
	_check(found.size() > 3, "%d rocks and trees stand around a place" % found.size())
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(at) < b.at.distance_to(at))
	var id: String = found[0].id
	var node: Node = _site.get_node_or_null("Loose_" + id)
	_check(node is StaticBody3D and node.is_in_group("loose_ground"), "each has a body in its group")
	_site.clear_obstacles([id])
	_check(_site.obstacles(at, 90.0).size() == found.size() - 1 and node.is_queued_for_deletion(), "a house clears one")
	_site.restore_obstacles([id])
	_check(_site.obstacles(at, 90.0).size() == found.size(), "and it comes back when the house goes")
	_check(load("res://game/galaxy.gd").site_at(_base + Vector3(-1880, 20, 100)) == SITE and load("res://game/galaxy.gd").site_at(Vector3(6000, 0, 300)) == "tidewater", "the map knows whose ground this is")
	player.global_position = Vector3(0, 2, 90)
