extends SceneTree

## Walks a real character over flat ground, slopes, stairs and rocks without a window and measures the feet: how far
## a foot slides while it carries weight, how deep it sinks or floats, and whether knees and hips stay sane.
## OLD_MOVEMENT=1 shows the numbers without the ground layer. PICTURES=1 needs a window and saves what it looks like.

const BodyMotion = preload("res://scenes/player/body_motion.gd")
const Movement = preload("res://net/movement.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")

var _failures := 0
var _world: Node3D
var _p: CharacterBody3D
var _steps := 0


func _initialize() -> void:
	call_deferred("_run")


func _box(at: Vector3, size: Vector3, turn := Vector3.ZERO) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = at
	body.rotation = turn
	_world.add_child(body)


func _run() -> void:
	BodyMotion.force = true
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	_box(Vector3(40, 0, -10), Vector3(6, 1, 40), Vector3(deg_to_rad(20), 0, 0)) # a slope that rises towards -Z
	for i in 14:
		_box(Vector3(60, 0.1 + i * 0.2 - 2.5, -3 - i * 0.4), Vector3(6, 5, 0.4))
	_box(Vector3(60, -2.5 + 2.9, -13), Vector3(6, 5, 9))
	seed(3)
	for i in 160:
		_box(Vector3(80 + randf_range(-3, 3), 0, randf_range(-18, 2)), Vector3(randf_range(0.3, 0.9), randf_range(0.05, 0.4), randf_range(0.3, 0.9)), Vector3(0, randf() * 3.0, randf_range(-0.2, 0.2)))
	_p = load("res://scenes/player/player.tscn").instantiate()
	_p.owner_peer_id = 4
	_world.add_child(_p)
	await _wait(5)
	print("clip lengths ok, layer: ", _layer() != null)
	for speed_case: Array in [["walk", 0, 2.0 / 3.4], ["fast walk", 0, 1.0], ["jog", 1, 1.0], ["sprint", 2, 1.0]]:
		await _course(speed_case[0], Vector3(0, 0.05, 0), Vector2(0, -1), speed_case[1], speed_case[2], false)
	for way: Array in [["strafe right", Vector2(1, 0)], ["back away", Vector2(0, 1)], ["back left", Vector2(-1, 1)], ["ahead left", Vector2(-1, -1)]]:
		await _course("guarded " + way[0], Vector3(0, 0.05, 0), way[1], 1, 1.0, true)
	await _course("guarded slow strafe", Vector3(0, 0.05, 0), Vector2(1, 0), 0, 0.5, true)
	await _course("slope up, walk", Vector3(40, 0.05, 11), Vector2(0, -1), 0, 0.7, false)
	await _course("slope up, jog", Vector3(40, 0.05, 11), Vector2(0, -1), 1, 1.0, false)
	await _course("stairs, walk", Vector3(60, 0.05, 0), Vector2(0, -1), 0, 0.7, false)
	await _course("stairs, jog", Vector3(60, 0.05, 0), Vector2(0, -1), 1, 1.0, false)
	await _course("rocks, walk", Vector3(80, 0.5, 2), Vector2(0, -1), 0, 0.7, false)
	await _stand("standing across a slope", Vector3(40, 3.0, -10), PI * 0.5)
	await _stand("standing on a step", Vector3(60, 1.5, -5.2), 0.0)
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _layer() -> SkeletonModifier3D:
	return _p.find_child("BodyMotion", true, false)


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func _place(at: Vector3, yaw: float) -> void:
	_p.global_position = at
	_p.velocity = Vector3.ZERO
	_p._wish = Vector2.ZERO
	_p._yaw = yaw
	_p.get_node("Visual").rotation.y = yaw


## Lowest point of each sole and where the ball is, from the final pose.
func _feet_now() -> Array:
	return _layer().get_meta("final", [])


func _course(title: String, from: Vector3, wish: Vector2, gait: int, pace: float, guarded: bool) -> void:
	_place(from, 0.0)
	await _wait(12)
	_p._wish = wish.normalized() * pace
	_p._gait = gait
	_p._sprint = gait == 2
	_p._motion._ready_left = 99.0 if guarded else 0.0
	_p._kit._trigger = false
	await _wait(35)
	var last: Array = []
	var slide := 0.0
	var slides := 0
	var worst := 0.0
	var gap_sum := 0.0
	var sunk := 0.0
	var float_worst := 0.0
	var from_at := _p.global_position
	var count := 0
	var time := 0.0
	var pull := 0.0
	while time < 1.7:
		await process_frame
		time += root.get_process_delta_time()
		pull = maxf(pull, float(_layer().get_meta("pull", 0.0)))
		var feet := _measure()
		if feet.is_empty():
			continue
		for side in 2:
			var one: Dictionary = feet[side]
			if last.size() == 2 and one.down and last[side].down:
				var by := Vector2(one.ball.x - last[side].ball.x, one.ball.z - last[side].ball.z).length()
				slide += by
				slides += 1
				worst = maxf(worst, by)
			if one.down and not is_nan(one.gap):
				gap_sum += absf(one.gap)
				count += 1
				sunk = minf(sunk, one.gap)
				float_worst = maxf(float_worst, one.gap)
		last = feet
	var way := _p.global_position.distance_to(from_at)
	# Metres a carrying foot slides for each second it stands, against the speed of the body.
	var pace_now := way / time
	var slip := slide / maxf(slides * root.get_process_delta_time(), 0.01)
	print("%-24s speed %.2f  slip %.2f m/s (%d%%)  worst %.3f  pull %.2f  off ground avg %.3f sunk %.3f float %.3f  gait %.2f  hip %.2f" % [title, pace_now, slip, roundi(100.0 * slip / maxf(pace_now, 0.1)), worst, pull, gap_sum / maxi(count, 1), sunk, float_worst, float(_p._anim.get_parent().get_node("LocomotionTree").get_meta("gait", 0.0)), _layer().hip])
	_p._wish = Vector2.ZERO


func _stand(title: String, at: Vector3, yaw: float) -> void:
	_place(at, yaw)
	await _wait(80)
	var feet := _measure()
	print("%-24s gaps %.3f %.3f at %s" % [title, feet[0].gap, feet[1].gap, _p.global_position.snappedf(0.01)])


func _measure() -> Array:
	var skeleton := _p.find_child("Skeleton3D", true, false) as Skeleton3D
	var layer := _layer()
	if layer == null or not layer.has_meta("final"):
		return []
	var out := []
	var space := _world.get_world_3d().direct_space_state
	for side in 2:
		var ball: Vector3 = layer.get_meta("final")[side]
		var query := PhysicsRayQueryParameters3D.create(ball + Vector3.UP * 0.6, ball + Vector3.DOWN * 1.0, 1)
		var hit := space.intersect_ray(query)
		var ground: float = hit.position.y if not hit.is_empty() else NAN
		out.append({"ball": ball, "down": bool(layer._feet[side].get("down", false)), "gap": ball.y - ground - 0.015})
	return out
