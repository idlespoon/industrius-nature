extends SceneTree

## The real player on the same small course near the middle of the world and as far out as the farthest planet, with
## different collision margins: standing, stairs, a slope, a wall to pull up, a low wall and a ladder. No network.
##   godot --headless --fixed-fps 60 --path . -s tests/far_course.gd

const Climbing = preload("res://scenes/player/climbing.gd")
const Motion = preload("res://scenes/player/motion.gd")
const OUT := [Vector3(300, 0, 300), Vector3(11400.37, 40.13, -512.71), Vector3(14000.61, 12.37, 903.29), Vector3(-10021.17, 3.91, 9987.43), Vector3(9100.83, 71.77, 11200.19)]

var _p: CharacterBody3D
var _world: Node3D
var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _box(at: Vector3, size: Vector3, tilt := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.rotation.x = tilt
	body.position = at
	_world.add_child(body)


func _put(at: Vector3) -> void:
	_p._motion._end()
	_p.global_position = at
	_p.velocity = Vector3.ZERO
	_p._wish = Vector2.ZERO
	_p._jump = false
	_p._jump_held = false
	for _i in 30:
		await physics_frame


func _go(steps: int, jump_at := -1) -> void:
	for i in steps:
		_p._yaw = 0.0
		_p._wish = Vector2(0, -1)
		_p._gait = 1
		_p._jump = i == jump_at
		_p._jump_held = jump_at >= 0 and i >= jump_at and i < jump_at + 40
		_p._health.current = _p._health.max_health
		_p._motion.stamina = 100.0
		_p._motion.reach(0.0)
		await physics_frame
	_p._wish = Vector2.ZERO
	_p._jump_held = false


func _run() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_p = load("res://scenes/player/player.tscn").instantiate()
	_p.owner_peer_id = 4
	_world.add_child(_p)
	for o: Vector3 in OUT:
		_box(o + Vector3(0, -0.5, 0), Vector3(90, 1, 60))
		for i in 10:
			_box(o + Vector3(0, 0.1 * (i + 1), -4.0 - i * 0.35), Vector3(3, 0.2 * (i + 1), 0.35)) # 20 cm stairs
		_box(o + Vector3(0, 1.0, -10.0), Vector3(3, 2.0, 5.35))
		_box(o + Vector3(8, 0.9, -8), Vector3(3, 0.3, 12), deg_to_rad(30.0))
		_box(o + Vector3(16, 1.0, -5), Vector3(3, 2.0, 4))
		_box(o + Vector3(24, 0.5, -4), Vector3(3, 1.0, 0.4))
		_box(o + Vector3(32, 2.0, -5), Vector3(4, 4.0, 4))
		Climbing.add_ladder(_world, "far", o + Vector3(32, 0, -2.95), 0.0, 4.0)
	for _i in 10:
		await physics_frame
	for margin: float in [0.001, 0.005]:
		_p.safe_margin = margin
		for o: Vector3 in OUT:
			var said := PackedStringArray()
			await _put(o + Vector3(-10, 0.05, 0))
			var low := INF
			var high := -INF
			var air := 0
			var drift := _p.global_position
			for _i in 120:
				await physics_frame
				low = minf(low, _p.global_position.y)
				high = maxf(high, _p.global_position.y)
				air += int(not _p.is_on_floor())
			drift -= _p.global_position
			said.append("standing: trembles %.1f mm, %d of 120 steps in the air, drifts %.1f mm" % [(high - low) * 1000.0, air, Vector2(drift.x, drift.z).length() * 1000.0])
			var fine := high - low < 0.012 and air == 0 and Vector2(drift.x, drift.z).length() < 0.01
			await _put(o + Vector3(0, 0.05, 0))
			var began := _p.global_position.z
			await _go(110)
			var at := _p.global_position - o
			said.append("stairs %.2f of 2.00 m high after %.1f m" % [at.y, began - _p.global_position.z])
			fine = fine and absf(at.y - 2.0) < 0.05
			await _put(o + Vector3(8, 0.05, 2))
			var top := 0.0
			for _i in 26:
				await _go(10)
				top = maxf(top, _p.global_position.y - o.y)
			said.append("slope up to %.2f m" % top)
			fine = fine and top > 3.0
			await _put(o + Vector3(16, 0.05, 0))
			await _go(100, 12)
			at = _p.global_position - o
			said.append("wall: at %.2f of 2.00 m" % at.y)
			fine = fine and absf(at.y - 2.0) < 0.05
			await _put(o + Vector3(24, 0.05, 0))
			await _go(70, 14)
			at = _p.global_position - o
			said.append("low wall: %.1f m behind it" % (-4.2 - at.z))
			fine = fine and at.z < -4.3
			await _put(o + Vector3(32, 0.05, -1.4))
			for _i in 30:
				if _p.global_position.y - o.y > 3.95 and _p.is_on_floor():
					break
				await _go(20)
			for _i in 30:
				await physics_frame
			at = _p.global_position - o
			said.append("ladder: at %.2f of 4.00 m" % at.y)
			fine = fine and absf(at.y - 4.0) < 0.1 and _p._motion.act == Motion.NONE
			_bad += int(not fine)
			print("%s margin %.3f, %.1f km out: %s" % ["PASS" if fine else "FAIL", margin, o.length() / 1000.0, "; ".join(said)])
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit(0 if _bad == 0 else 1)
