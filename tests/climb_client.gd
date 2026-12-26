extends SceneTree

## CLIENT=climb_client tools/arms/steps.sh: vaulting, climbing onto edges, ladders and everything that must not be climbed,
## over a slow connection and with the real keys. The climbing course of the proving ground is the place for it.

const Motion = preload("res://scenes/player/motion.gd")

var _p: CharacterBody3D
var _bad := 0
var _acts: Array[int] = []
var _highest := -INF
var _fixes := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _check(ok: bool, what: String) -> void:
	print("STEPS %s %s" % ["  ok " if ok else "FAIL", what])
	_bad += int(not ok)


func _wait(seconds: float) -> void:
	# In steps of the game, so that a busy computer walks as far as a quick one.
	for _i in roundi(seconds * 60.0):
		await physics_frame
		if _p != null:
			_highest = maxf(_highest, _p.global_position.y)
			if _p._diag_corr_count > _fixes:
				_fixes = _p._diag_corr_count
				print("STEPS     correction of %.2f m at %s, doing %d for %.2f s" % [_p._diag_corr_dist, _p.global_position.snappedf(0.01), _p._motion.act, _p._motion.act_age])


func _tap(action: String, steps: int) -> void:
	Input.action_press(action)
	for _i in steps:
		await physics_frame
	Input.action_release(action)


## Puts the player somewhere, looking along yaw in degrees.
func _stand(at: Vector3, yaw: float) -> void:
	var file := FileAccess.open(OS.get_environment("ORDERS"), FileAccess.WRITE)
	file.store_string("place %f %f %f" % [at.x, at.y, at.z])
	file.close()
	_p.get_node("CameraRig").rotation.y = deg_to_rad(yaw)
	await create_timer(0.4).timeout
	var until := Time.get_ticks_msec() + 4000
	while _p.global_position.distance_to(at) > 0.4 and Time.get_ticks_msec() < until:
		await physics_frame
	if _p.global_position.distance_to(at) > 0.4:
		print("STEPS   not where it should start: %s instead of %s" % [_p.global_position.snappedf(0.01), at])
	await create_timer(0.7).timeout
	_acts.clear()
	_highest = -INF


## Walks ahead for a while and jumps after the given time.
func _go(seconds: float, jump_at: float, hold: int = 3, sprint: bool = false) -> int:
	var fixes: int = _p._diag_corr_count
	Input.action_press("move_forward")
	if sprint:
		Input.action_press("sprint")
	await _wait(jump_at)
	print("STEPS   jump pressed at %s, speed %.1f" % [_p.global_position.snappedf(0.01), Vector2(_p.velocity.x, _p.velocity.z).length()])
	await _tap("jump", hold)
	await _wait(maxf(0.0, seconds - jump_at))
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _wait(0.5)
	return _p._diag_corr_count - fixes


func _run() -> void:
	while _p == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if node.is_local_owner():
				_p = node
	await create_timer(3.0).timeout
	_p._motion.acted.connect(func(kind: int) -> void: _acts.append(kind))
	print("STEPS round trip %d ms" % roundi(_p._rtt_seconds() * 1000))

	# The rock is 1.6 m high, 3.4 m wide, and its middle is at 16, 22.
	await _stand(Vector3(16, 0.1, 25.1), 0.0)
	var fixes := await _go(1.4, 0.25)
	_check(_acts == [Motion.MANTLE], "jumping at the rock climbs it: %s, now at %s" % [_acts, _p.global_position.snappedf(0.01)])
	_check(absf(_p.global_position.y - 1.6) < 0.1, "the player stands on top")
	_check(fixes <= 2, "climbing is smooth (%d corrections)" % fixes)

	# This shelf is 2.6 m high.
	await _stand(Vector3(28, 0.1, 25.6), 0.0)
	Input.action_press("move_forward")
	await _wait(0.12)
	fixes = _p._diag_corr_count
	await _tap("jump", 40)
	await _wait(0.7)
	Input.action_release("move_forward")
	await _wait(0.4)
	print("STEPS   with the key held in the air: %s, highest %.2f, %d corrections" % [_acts, _highest, _p._diag_corr_count - fixes])
	_check(_acts.has(Motion.MANTLE) and _p.global_position.y > 2.5, "holding the key in a jump catches the edge")

	# The wall is 3.2 m high: too high to climb.
	await _stand(Vector3(4, 0.1, 23.4), 0.0)
	await _go(1.0, 0.4, 20)
	_check(_acts.is_empty() and _p.global_position.y < 0.3 and _p.global_position.z > 22.2, "a high wall is not climbed: %s at %s" % [_acts, _p.global_position.snappedf(0.01)])

	# The low wall is 0.9 m high and 0.6 m deep, at 10, 22.
	await _stand(Vector3(10, 0.1, 26.0), 0.0)
	fixes = await _go(1.1, 0.62, 3, true)
	_check(_acts == [Motion.VAULT], "running at the low wall vaults it: %s, now at %s" % [_acts, _p.global_position.snappedf(0.01)])
	_check(_p.global_position.z < 21.4 and _p.global_position.y < 0.3, "the player is on the other side")
	_check(fixes <= 2, "the vault is smooth (%d corrections)" % fixes)

	# Away from any wall the same key is a jump.
	await _stand(Vector3(16, 0.1, 27.0), 180.0)
	await _go(0.9, 0.3)
	_check(_acts.is_empty() and _highest > 0.3, "in the open the key is a jump (%.2f m)" % _highest)

	await _stand(Vector3(22, 0.1, 25.1), 0.0)
	fixes = _p._diag_corr_count
	Input.action_press("move_forward")
	await _wait(1.3)
	var there := _p.global_position
	_check(_acts == [Motion.LADDER] and there.y > 0.5, "walking into the ladder climbs it: %s at %s" % [_acts, there.snappedf(0.01)])
	Input.action_release("move_forward")
	await _wait(0.5)
	there = _p.global_position
	await _wait(0.5)
	_check(_p.global_position.distance_to(there) < 0.16, "it is possible to rest on it")
	var visual: AnimationTree = _p.find_child("LocomotionTree", true, false)
	if visual != null:
		print("STEPS   the body plays %s" % (visual.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback).get_current_node())
	Input.action_press("move_forward")
	for _i in 40:
		if _acts.has(Motion.MANTLE) and _p._motion.act == Motion.NONE:
			break
		await _wait(0.1)
	Input.action_release("move_forward")
	await _wait(0.5)
	_check(absf(_p.global_position.y - 3.6) < 0.1 and _p.global_position.z < 23.8, "it ends on the roof: %s at %s" % [_acts, _p.global_position.snappedf(0.01)])
	_check(_p._diag_corr_count - fixes <= 3, "the ladder is smooth (%d corrections)" % (_p._diag_corr_count - fixes))

	_acts.clear()
	Input.action_press("move_back")
	await _wait(1.2)
	print("STEPS   backing off the roof: %s at %s" % [_acts, _p.global_position.snappedf(0.01)])
	await _wait(2.2)
	Input.action_release("move_back")
	await _wait(0.3)
	_check(_acts.has(Motion.LADDER) and not Motion.HARD_LAND in _acts and _p.global_position.y < 0.2, "backing off the roof goes down the ladder: %s at %s" % [_acts, _p.global_position.snappedf(0.01)])

	await _stand(Vector3(22, 0.1, 25.1), 0.0)
	Input.action_press("move_forward")
	await _wait(1.0)
	await _tap("jump", 3)
	Input.action_release("move_forward")
	await _wait(1.0)
	_check(_p._motion.act == Motion.NONE and _p.global_position.y < 0.2 and _p.global_position.z > 24.3, "jumping lets go of the ladder, now at %s" % _p.global_position.snappedf(0.01))

	print("STEPS %s" % ("OK" if _bad == 0 else "FAIL %d" % _bad))
	quit()
