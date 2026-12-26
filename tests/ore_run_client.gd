extends SceneTree

## The player of tools/play_ore_run.sh, without a window: calls the rover beside the pads of Saffra, gets in, drives to a
## rich place more than 500 m out, gets out, scans and takes a sample there.

const Strata = preload("res://game/strata.gd")

var me: Node3D
var _bad := 0
var _scans := []
var _samples := []


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _until(check: Callable, seconds: float) -> bool:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < stop:
		if check.call():
			return true
		await process_frame
	return false


func _note(good: bool, what: String) -> void:
	print("%s %s" % ["PASS" if good else "FAIL", what])
	_bad += int(not good)


func _walk_to(goal: Callable, near: float, seconds: float) -> bool:
	var there := await _until(func() -> bool:
		var away: Vector3 = goal.call() - me.global_position
		me.get_node("CameraRig").rotation.y = atan2(-away.x, -away.z)
		Input.action_press("move_forward")
		return Vector2(away.x, away.z).length() < near, seconds)
	Input.action_release("move_forward")
	return there


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var journal := root.get_node("Journal")
	while me == null:
		await create_timer(0.3).timeout
		if root.multiplayer.multiplayer_peer != null and root.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			me = vehicles.player_of(root.multiplayer.get_unique_id())
	journal.prospecting.scanned.connect(func(result: Dictionary) -> void: _scans.append(result))
	journal.prospecting.sampled.connect(func(result: Dictionary) -> void: _samples.append(result))
	var site: Node3D = current_scene.sites.saffra
	var base := site.position
	_note(await _until(func() -> bool: return Vector2(me.global_position.x - base.x, me.global_position.z - base.z).length() < 200.0, 90.0), "stands on Saffra")
	await create_timer(4.0).timeout

	var known: Array = vehicles.all()
	var before := known.map(func(v: Node3D) -> int: return v.vehicle_id)
	vehicles.summon.ask.rpc_id(1)
	var found := [null]
	var came := await _until(func() -> bool:
		for one: Node3D in vehicles.all():
			if not one.vehicle_id in before and one.global_position.distance_to(me.global_position) < 40.0:
				found[0] = one
		return found[0] != null, 25.0)
	_note(came, "the rover comes when it is called")
	if not came:
		quit(1)
		return
	var craft: Node3D = found[0]
	await create_timer(1.0).timeout
	await _walk_to(func() -> Vector3: return craft.global_position, 3.0, 20.0)
	for _i in 30:
		if me.riding == craft:
			break
		craft.request_interact.rpc_id(1)
		await create_timer(0.2).timeout
	_note(me.riding == craft, "gets into the %s" % craft.kind)

	var here := Vector2(me.global_position.x - base.x, me.global_position.z - base.z)
	var spots: Array = Strata.deposits("saffra", "copper_ore").filter(func(d: Dictionary) -> bool: return (d.at as Vector2).distance_to(here) > 500.0)
	spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a.at as Vector2).distance_to(here) < (b.at as Vector2).distance_to(here))
	var goal: Vector2 = spots[0].at
	print("     copper at %s, %.0f m away" % [goal, goal.distance_to(here)])
	var began := Time.get_ticks_msec()
	var slow := 0
	var stuck := 0
	var top := 0.0
	var near := INF
	var mark := Vector2.INF
	var backed := INF
	while Time.get_ticks_msec() - began < 200000:
		var at := Vector2(craft.global_position.x - base.x, craft.global_position.z - base.z)
		near = at.distance_to(goal)
		if near < 12.0:
			break
		var way := goal - at
		var off := wrapf(atan2(-way.x, -way.y) - craft.yaw, -PI, PI) # above 0: the goal is on the left
		Input.action_release("move_left")
		Input.action_release("move_right")
		if absf(off) > 0.06:
			Input.action_press("move_left" if off > 0.0 else "move_right", clampf(absf(off) * 2.0, 0.2, 1.0))
		Input.action_press("move_forward", clampf(near / 60.0, 0.35, 1.0))
		top = maxf(top, craft.velocity.length())
		# A boulder in the way: back off, then drive past it, on the other side each time.
		slow = slow + 1 if at.distance_to(mark) < 2.0 else 0
		if slow == 0:
			mark = at
		if slow > 15:
			stuck += 1
			slow = 0
			var side := "move_left" if stuck % 2 else "move_right"
			var other := "move_right" if stuck % 2 else "move_left"
			for action: String in ["move_forward", "move_left", "move_right"]:
				Input.action_release(action)
			Input.action_press("move_back")
			Input.action_press(other)
			await create_timer(2.0).timeout
			var off_it := Vector2(craft.global_position.x - base.x, craft.global_position.z - base.z).distance_to(at)
			backed = minf(backed, off_it)
			Input.action_release("move_back")
			Input.action_release(other)
			Input.action_press("move_forward")
			Input.action_press(side, 0.6)
			await create_timer(1.0).timeout
			Input.action_release(side)
			await create_timer(1.5 + 0.5 * stuck).timeout
		await create_timer(0.1).timeout
	for action: String in ["move_forward", "move_left", "move_right"]:
		Input.action_release(action)
	_note(near < 12.0, "drove there in %.0f s, %.0f m short, at most %.0f m/s, stuck %d times, backed off at least %.1f m" % [(Time.get_ticks_msec() - began) / 1000.0, near, top, stuck, backed])
	await _until(func() -> bool: return craft.velocity.length() < 0.5, 8.0)
	vehicles.request_leave.rpc_id(1)
	_note(await _until(func() -> bool: return me.riding == null, 5.0), "gets out")
	await _walk_to(func() -> Vector3: return base + Vector3(goal.x, 0, goal.y), 2.0, 20.0)
	await create_timer(1.5).timeout

	journal.prospecting.request_scan.rpc_id(1, "copper_ore")
	_note(await _until(func() -> bool: return not _scans.is_empty(), 6.0), "the scanner answers")
	if not _scans.is_empty():
		_note(float(_scans[-1].get("best", 0.0)) >= float(spots[0].power) - 0.1, "the ground is rich here: %.2f of %.2f" % [float(_scans[-1].get("best", 0.0)), spots[0].power])
	journal.prospecting.request_sample.rpc_id(1, "copper_ore")
	_note(await _until(func() -> bool: return _samples.any(func(one: Dictionary) -> bool: return one.has("got")), 14.0), "a sample is in the bag: %s" % [_samples])
	print("OK" if _bad == 0 else "FAILED %d" % _bad)
	quit(0 if _bad == 0 else 1)
