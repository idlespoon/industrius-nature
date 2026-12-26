extends SceneTree

## Climbs every ladder in the settlements: up, a rest half way, onto the roof, and down again. No network.
##   godot --headless --fixed-fps 60 --path . -s tests/world_ladder.gd

const Climbing = preload("res://scenes/player/climbing.gd")
const Motion = preload("res://scenes/player/motion.gd")

var _bad := 0
var _p: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	_bad += int(not ok)


func _walk(way: Vector2, steps: int, yaw: float) -> void:
	for _i in steps:
		_p._yaw = yaw
		_p._wish = way
		_p._health.current = _p._health.max_health
		_p._motion.reach(yaw)
		await physics_frame
	_p._wish = Vector2.ZERO


func _run() -> void:
	var world: Node = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 30:
		await physics_frame
	_p = load("res://scenes/player/player.tscn").instantiate()
	_p.owner_peer_id = 4
	world.add_child(_p)
	var ladders := get_nodes_in_group("ladder")
	_check(not ladders.is_empty(), "%d ladders in the world" % ladders.size())
	for ladder: Node3D in ladders:
		var high := float(ladder.get_meta("high"))
		var foot := ladder.global_position
		var yaw := ladder.global_rotation.y
		_p.global_position = foot - Climbing.inward(ladder) * 1.6 + Vector3.UP * 0.1
		_p.velocity = Vector3.ZERO
		for _i in 20:
			await physics_frame
		await _walk(Vector2(0, -1), 120, yaw)
		_check(_p._motion.act == Motion.LADDER, "%s: walking into it takes hold, at %.1f m" % [ladder.name, _p.global_position.y - foot.y])
		var rest := _p.global_position.y
		for _i in 30:
			await physics_frame
		_check(absf(_p.global_position.y - rest) < 0.15, "%s: resting on it" % ladder.name)
		for _i in 30:
			if _p.global_position.y - foot.y > high - 0.1 and _p.is_on_floor():
				break
			await _walk(Vector2(0, -1), 20, yaw)
		for _i in 40:
			await physics_frame
		var top := _p.global_position - foot
		_check(absf(top.y - high) < 0.3 and _p.is_on_floor() and _p._motion.act == Motion.NONE, "%s: standing on top, %s" % [ladder.name, top.snappedf(0.01)])
		_check(top.dot(Climbing.inward(ladder)) < 1.6, "%s: standing near the edge" % ladder.name)
		await _walk(Vector2(0, 1), 70, yaw)
		_check(_p._motion.act == Motion.LADDER, "%s: backing off takes hold again" % ladder.name)
		for _i in 40:
			if _p._motion.act != Motion.LADDER:
				break
			await _walk(Vector2(0, 1), 20, yaw)
		for _i in 20:
			await physics_frame
		_check(absf(_p.global_position.y - foot.y) < 0.5, "%s: back on the ground" % ladder.name)
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit()
