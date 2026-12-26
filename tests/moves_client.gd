extends SceneTree

## CLIENT=moves_client tools/arms/steps.sh: dodges, short sprints, falls, exhaustion, the lock on an enemy and changed keys,
## over a slow connection and with the real keys.

const Motion = preload("res://scenes/player/motion.gd")

var _p: CharacterBody3D
var _bad := 0
var _acts: Array[int] = []


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _check(ok: bool, what: String) -> void:
	print("STEPS %s %s" % ["  ok " if ok else "FAIL", what])
	_bad += int(not ok)


func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await physics_frame


## Holds an action for a number of movement steps, so that a slow computer does not change what is tested.
func _tap(action: String, steps: int) -> void:
	Input.action_press(action)
	for _i in steps:
		await physics_frame
	Input.action_release(action)


func _order(text: String) -> void:
	var file := FileAccess.open(OS.get_environment("ORDERS"), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _kinds() -> Array[int]:
	var out := _acts.duplicate()
	_acts.clear()
	return out


func _run() -> void:
	while _p == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if node.is_local_owner():
				_p = node
	await create_timer(3.0).timeout
	var motion: Node = _p._motion
	motion.acted.connect(func(kind: int) -> void: _acts.append(kind))
	print("STEPS round trip %d ms" % roundi(_p._rtt_seconds() * 1000))

	for way: Array in [["move_forward", "ahead"], ["move_left", "left"], ["", "standing"]]:
		await _wait(1.6)
		_kinds()
		if way[0] != "":
			Input.action_press(way[0])
			await _wait(0.35)
		var from := _p.global_position
		var had: float = motion.stamina
		var fixes: int = _p._diag_corr_count
		await _tap("dodge", 2)
		if way[0] != "":
			Input.action_release(way[0])
		await _wait(1.0)
		var kinds := _kinds()
		# The server's answer waits behind bigger messages while the world is still arriving.
		var asked := Time.get_ticks_msec()
		while (int(_p.motion_act) >> 3 & 63) != motion._act_count and Time.get_ticks_msec() - asked < 3000:
			await process_frame
		if Time.get_ticks_msec() - asked > 50:
			print("STEPS   the server's count came %d ms later than one second" % (Time.get_ticks_msec() - asked))
		var seen: int = int(_p.motion_act) >> 3 & 63
		_check(kinds.size() == 1 and kinds[0] in [Motion.STEP, Motion.ROLL], "one dodge %s: %s, %.1f m, breath %.0f to %.0f, %d corrections" % [way[1], kinds, from.distance_to(_p.global_position), had, motion.stamina, _p._diag_corr_count - fixes])
		_check(seen == motion._act_count, "the server did the same dodge (%d, %d)" % [seen, motion._act_count])
		_check(_p._diag_corr_count - fixes <= 2, "the dodge is smooth")

	await _wait(1.5)
	Input.action_press("move_forward")
	await _tap("sprint", 6)
	await _wait(0.9)
	var got := _kinds()
	print("STEPS   held %.3f rest %.2f tick %d" % [_p.get_node("MoveControl")._held, _p.get_node("MoveControl")._rest, Engine.physics_ticks_per_second])
	_check(got.size() == 1, "a short tap on the sprint key dodges %s breath %.0f" % [got, motion.stamina])
	await _wait(0.8)
	await _tap("sprint", 16)
	await _wait(0.4)
	_check(_kinds().is_empty(), "a short sprint does not dodge")
	await _tap("sprint", 5)
	await _wait(0.4)
	_check(_kinds().is_empty(), "a second press soon after a sprint does not dodge")
	Session().tap_dodge = false
	await _wait(0.8)
	await _tap("sprint", 5)
	await _wait(0.4)
	_check(_kinds().is_empty(), "the tap can be switched off")
	Session().tap_dodge = true
	Input.action_release("move_forward")

	await _wait(1.0)
	_order("spent")
	for _i in 40:
		await _wait(0.05)
		if motion.stamina < 20.0:
			break
	var low: float = motion.stamina
	await _tap("dodge", 2)
	await _wait(0.1)
	print("STEPS   breath %.0f when asked, dodges %s, tired %s" % [low, _kinds(), motion.has(Motion.TIRED)])
	_check(low < 20.0, "being out of breath arrives from the server")

	_order("calm")
	await _wait(3.5)
	_kinds()
	_order("lift 13")
	await _wait(3.4)
	_check(_kinds() == [Motion.HARD_LAND], "a long fall while standing ends in a hard landing")
	_order("lift 13")
	await _wait(0.5)
	Input.action_press("move_forward")
	await _wait(2.6)
	Input.action_release("move_forward")
	_check(_kinds() == [Motion.ROLL], "a long fall while moving ends in a roll")
	_order("lift 3")
	await _wait(1.6)
	_check(_kinds().is_empty(), "a short fall is just a landing")

	var enemies := get_nodes_in_group("enemy")
	print("STEPS   %d enemies" % enemies.size())
	if not enemies.is_empty():
		_order("enemy")
		await _wait(0.8)
		await _tap("lock_on", 2)
		await _wait(1.0)
		var target: Node3D = motion.lock_target()
		_check(target != null, "the view locks onto an enemy")
		if target != null:
			var camera: Camera3D = _p.get_node("CameraRig/SpringArm3D/Camera3D")
			var control: Node = _p.get_node("MoveControl")
			var off := rad_to_deg((-camera.global_basis.z).angle_to(control._middle(target) - _p.get_node("CameraRig").eye()))
			print("STEPS   enemy at %s, eye at %s, pitch %.2f, player at %s" % [control._middle(target), _p.get_node("CameraRig").eye(), _p.get_node("CameraRig").pitch, _p.global_position])
			_check(off < 6.0, "the enemy is in the middle of the view (%.1f degrees off)" % off)
			Input.action_press("move_right")
			await _wait(0.8)
			Input.action_release("move_right")
			off = rad_to_deg((-camera.global_basis.z).angle_to(control._middle(target) - _p.get_node("CameraRig").eye()))
			_check(off < 14.0, "it stays there while circling (%.1f degrees off)" % off)
			_check(motion.has(Motion.STEADY), "the server knows that this is a fight")
			await _tap("lock_on", 2)
			await _wait(0.2)
			_check(motion.lock_target() == null, "the same key lets go")

	print("STEPS %s" % ("OK" if _bad == 0 else "FAIL %d" % _bad))
	quit()


func Session() -> Node:
	return root.get_node("Session")
