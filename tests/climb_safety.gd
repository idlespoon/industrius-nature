extends SceneTree

## Looks for places where climbing takes a player somewhere wrong: through a ceiling, over a railing, off a deck, out of
## a ship, or out of a seat. A real player first meets a few built traps, then jumps at whatever stands around in a ship
## with all its decks, at the station and in the colony. No network, and quicker than real time:
## PART=traps, ship or sites runs only that, so that they can run side by side, HULL=drover another ship and SITE=meridian,valley only those places.
##   godot --headless --fixed-fps 60 --path . -s tests/climb_safety.gd

const Climbing = preload("res://scenes/player/climbing.gd")
const Motion = preload("res://scenes/player/motion.gd")
const BodyMotion = preload("res://scenes/player/body_motion.gd")
const TRIES := 45

class Seat extends Node3D:
	var kind := "hover_bike"

	func seat_player(_player: Node3D) -> void:
		pass


var _bad := 0
var _p: CharacterBody3D
var _world: Node
var _acts: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	_bad += int(not ok)


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = at
	_world.add_child(body)


func _put(at: Vector3) -> void:
	_p._motion._end()
	_p._motion.stamina = 100.0
	_p.global_position = at
	_p.velocity = Vector3.ZERO
	_p._wish = Vector2.ZERO
	_p._yaw = 0.0
	_p._jump = false
	for _i in 6:
		await physics_frame
	_acts.clear()


## Runs in this direction, jumps, holds the key for a while and stops.
func _leap(yaw: float, gait: int, run_up: int, hold: int) -> void:
	for i in run_up + 75:
		_p._yaw = yaw
		_p._wish = Vector2(0, -1) if i < run_up + 40 else Vector2.ZERO
		_p._gait = gait
		_p._sprint = gait == 2
		_p._jump = i == run_up
		_p._jump_held = i >= run_up and i < run_up + hold
		_p._health.current = _p._health.max_health
		_p._motion.reach(yaw)
		await physics_frame
	_p._jump_held = false


func _free(at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.6
	query.shape = body
	query.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * 0.95)
	query.collision_mask = 1
	query.exclude = [_p.get_rid()]
	return _p.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [_p.get_rid()])
	return _p.get_world_3d().direct_space_state.intersect_ray(query)


func _traps() -> void:
	var o := Vector3(3000, 500, 3000)
	_box(o + Vector3(0, -0.5, 0), Vector3(200, 1, 20))
	# Name, x, size and middle of the wall, bottom of the ceiling, and whether climbing is right.
	for row: Array in [
		["a table under a high ceiling is climbed", 0.0, 0.9, 3.0, 3.2, true],
		["a table under a ceiling too low to stand on it is not", 8.0, 0.9, 3.0, 2.4, false],
		["a rock with a ceiling 1.2 m above it is not", 16.0, 1.6, 3.0, 2.8, false],
		["a 1.6 m rock under a 3.6 m ceiling is climbed", 24.0, 1.6, 3.0, 3.6, true],
	]:
		var x: float = row[1]
		_box(o + Vector3(x, float(row[2]) * 0.5, -3.0), Vector3(5, row[2], row[3]))
		_box(o + Vector3(x, float(row[4]) + 0.25, 0), Vector3(5, 0.5, 12))
		await _put(o + Vector3(x, 0.05, 1.0))
		await _leap(0.0, 1, 14, 3)
		var at := _p.global_position - o
		_check((absf(at.y - float(row[2])) < 0.1 if row[5] else at.y < 0.1 and _acts.is_empty()) and _free(_p.global_position), "%s: %s at %s" % [row[0], _acts, (at - Vector3(x, 0, 0)).snappedf(0.01)])
	# A deck that ends at a railing, high above the ground.
	for thick: float in [0.1, 0.5]:
		for high: float in [0.9, 1.2]:
			var x := 60.0 + thick * 40.0 + high * 60.0
			_box(o + Vector3(x, 8.0, 0), Vector3(4, 1, 6))
			_box(o + Vector3(x, 8.5 + high * 0.5, -3.0 + thick * 0.5), Vector3(4, high, thick))
			for gait in [1, 2]:
				await _put(o + Vector3(x, 8.55, 1.5))
				await _leap(0.0, gait, 20, 3)
				_check(_p.global_position.y - o.y > 8.4, "a %.1f m railing %.1f m thick holds somebody at pace %d: %s, height %.2f" % [high, thick, gait, _acts, _p.global_position.y - o.y])
	# Sitting down in the middle of a climb, and getting out somewhere else.
	await _put(o + Vector3(24, 0.05, 1.0))
	for i in 40:
		_p._wish = Vector2(0, -1)
		_p._jump = i == 14
		_p._motion.reach(0.0)
		await physics_frame
		if _p._motion.act == Motion.MANTLE and _p._motion.act_age > 0.3:
			break
	var midway: int = _p._motion.act
	var seat: Node3D = Seat.new()
	_world.add_child(seat)
	_p.riding = seat
	_p.global_position = o + Vector3(-20, 0.05, 0)
	for _i in 20:
		await physics_frame
	_p.riding = null
	_p._wish = Vector2.ZERO
	var out := _p.global_position
	for _i in 40:
		await physics_frame
	_check(midway == Motion.MANTLE and _p._motion.act == Motion.NONE and _p.global_position.distance_to(out) < 0.2, "a seat taken in the middle of a climb ends it (%d), and getting out moves nobody (%.2f m)" % [midway, _p.global_position.distance_to(out)])


## Jumps at things in this box, wherever the search says that they can be climbed.
func _around(what: String, middle: Vector3, half: Vector3, roof: bool) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var tried := 0
	var climbed := 0
	var looked := 0
	var wrong := PackedStringArray()
	while tried < TRIES and looked < 9000:
		looked += 1
		if looked % 60 == 0:
			await physics_frame
		var spot := middle + Vector3(dice.randf_range(-half.x, half.x), dice.randf_range(-half.y, half.y), dice.randf_range(-half.z, half.z))
		var ground := _ray(spot, spot + Vector3.DOWN * 6.0)
		if ground.is_empty() or ground.normal.y < 0.8 or not _free(ground.position + Vector3.UP * 0.02):
			continue
		if roof and _ray(ground.position + Vector3.UP * 0.3, ground.position + Vector3.UP * 12.0).is_empty():
			continue
		var from: Vector3 = ground.position + Vector3.UP * 0.04
		var yaw := dice.randf_range(-PI, PI)
		_p.global_position = from
		_p.velocity = Vector3.ZERO
		_p.force_update_transform()
		var found := Climbing.find(_p, Basis(Vector3.UP, yaw) * Vector3.FORWARD, 0.4, true, dice.randf() < 0.5)
		if found.is_empty():
			continue
		tried += 1
		await _put(from)
		await _leap(yaw, 1 + tried % 2, 4, [3, 30][tried % 2])
		climbed += int(Motion.MANTLE in _acts or Motion.VAULT in _acts)
		for _i in 90:
			if _p.is_on_floor() and _p._motion.act == Motion.NONE:
				break
			await physics_frame
		var to := _p.global_position
		var fault := ""
		if not _p.is_on_floor():
			fault = "never lands"
		elif not _free(to + Vector3.UP * 0.03):
			fault = "stuck in something"
		elif to.y < from.y - 1.6 and not _acts.is_empty():
			fault = "fell"
		elif to.y > from.y + 3.7:
			fault = "too high up"
		elif roof and _ray(to + Vector3.UP * 0.3, to + Vector3.UP * 14.0).is_empty():
			fault = "outside, without a roof"
		if not fault.is_empty():
			wrong.append("%s: %s to %s, %s" % [fault, (from - middle).snappedf(0.01), (to - middle).snappedf(0.01), _acts])
	_check(wrong.is_empty(), "%s: %d jumps at edges, %d climbed, %d went wrong" % [what, tried, climbed, wrong.size()])
	for line in wrong.slice(0, 6):
		print("     ", line)


func _run() -> void:
	BodyMotion.force = true
	var fleet := root.get_node("Fleet")
	_world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	for _i in 30:
		await physics_frame
	_p = load("res://scenes/player/player.tscn").instantiate()
	_p.owner_peer_id = 4
	_world.add_child(_p)
	_p._motion.acted.connect(func(kind: int) -> void: _acts.append(kind))
	var part := OS.get_environment("PART")
	if part in ["", "traps"]:
		await _traps()
	for hull: String in ((OS.get_environment("HULL") if OS.has_environment("HULL") else "wayfarer").split(",") if part in ["", "ship"] else []):
		var ship: Dictionary = fleet.create_ship("ann", "Test", hull)
		ship.upgrades = {"decks": 3}
		_world._refresh_ships()
		for _i in 10:
			await physics_frame
		var at: Vector3 = fleet.origin(ship)
		for level: Array in [["main deck", 1.5], ["lower deck", -6.5], ["glass deck", 9.5]]:
			await _around("%s, %s" % [hull, level[0]], at + Vector3(0, level[1], 0), Vector3(9, 1.2, 18), true)
	for id: String in (_world.sites if part in ["", "sites"] else {}):
		if not OS.has_environment("SITE") or id in OS.get_environment("SITE").split(","):
			await _around("around " + id, _world.sites[id].global_position + Vector3(0, 6, 0), Vector3(60, 6, 60), false)
	if part in ["", "sites"] and (not OS.has_environment("SITE") or "valley" in OS.get_environment("SITE")):
		await _around("around the valley pads", _world.VALLEY_PADS[0] + Vector3(0, 6, 0), Vector3(40, 8, 40), false)
	print("%d s" % (Time.get_ticks_msec() / 1000))
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit()
