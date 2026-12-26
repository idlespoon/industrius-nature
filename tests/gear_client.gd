extends SceneTree

## The player for tools/arms/gear.sh. Presses the real keys with each piece of movement gear on, and reports how far
## the server and the player's own screen disagreed. Then looks at the companion and at the new pages.

var _p: Node3D
var _failures := 0
var _heard := {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	while _p == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if node.is_local_owner():
				_p = node
	for i in 100:
		if _p._kit.rigs.size() == 4:
			break
		await create_timer(0.2).timeout
	var hooks := root.get_node("AudioHooks")
	hooks.played.connect(func(event: String, _at: Vector3) -> void: _heard[event] = true)
	_check(_p._kit.rigs.size() == 4 and _p._kit.companions.size() == 2, "the client knows its gear and companions")
	print("GEAR round trip %d ms" % roundi(_p._rtt_seconds() * 1000))
	var set_ups := [["", ""], ["lift", ""], ["drift", ""], ["", "burst"], ["", "grip"]]
	if OS.has_environment("SHORT"):
		set_ups = [["", ""], ["", ""], ["lift", ""], ["lift", ""]]
	for set_up: Array in set_ups:
		_p._kit.request_rig.rpc_id(1, "legs", set_up[0])
		_p._kit.request_rig.rpc_id(1, "thrust", set_up[1])
		await create_timer(0.5).timeout
		var label: String = (set_up[0] + set_up[1]) if set_up[0] + set_up[1] != "" else "nothing"
		var worst := 0.0
		var worst_at := ""
		var before: int = _p._diag_corr_count
		var seen := before
		var moved := 0.0
		var ground := _p.global_position.y
		var top := 0.0
		for round_no in 1:
			for step: Array in [["move_forward", true, 0.1], ["sprint", true, 0.08], ["sprint", false, 0.08], ["sprint", true, 0.3], ["jump", true, 0.25], ["jump", false, 0.08], ["jump", true, 0.9], ["jump", false, 0.3], ["sprint", false, 0.0], ["move_forward", false, 0.5]]:
				Input.action_press(step[0]) if step[1] else Input.action_release(step[0])
				var until := Time.get_ticks_msec() + int(step[2] * 1000)
				while Time.get_ticks_msec() < until:
					await physics_frame
					if _p._diag_corr_count > seen:
						seen = _p._diag_corr_count
						moved += _p._diag_corr_dist * 0.2
						if OS.has_environment("SHORT") and (_p._diag_corr_count - before) % 6 == 1:
							print("GEAR   %4d ms %s %s gap %.2f err %.2f at %s wall %s floor %s v %s" % [Time.get_ticks_msec() % 10000, step[0], step[1], _p._diag_corr_dist, _p._diag_pred_err, _p.global_position.snappedf(0.01), _p.is_on_wall(), _p.is_on_floor(), _p.velocity.snappedf(0.1)])
					if _p._diag_pred_err > worst:
						worst = _p._diag_pred_err
						worst_at = "%s %s round %d, up %.1f" % [step[0], step[1], round_no, _p.velocity.y]
					top = maxf(top, _p.global_position.y - ground)
			_p.get_node("CameraRig").rotation.y += PI
		print("GEAR %-8s highest %.1f m, corrections %d, moved %.2f m by them, furthest apart %.2f m, at %s" % [label, top, _p._diag_corr_count - before, moved, worst, worst_at])
	for i in 2:
		_p._kit.request_companion.rpc_id(1, i)
		var asked := Time.get_ticks_msec()
		for wait in 40:
			await create_timer(0.1).timeout
			if is_instance_valid(_p._kit._companion_view) and _p._kit._companion_view.kind_id == str(_p._kit.companions[i].kind):
				break
		await create_timer(0.3).timeout
		print("GEAR companion %d seen after %d ms" % [i, Time.get_ticks_msec() - asked])
		var view: Node3D = _p._kit._companion_view
		_check(is_instance_valid(view) and view._puppet.global_position.distance_to(_p.global_position) < 5.0 and not view._puppet.is_in_group("enemy"), "companion %d is seen beside its owner" % i)
	_p._kit.request_companion_name.rpc_id(1, 0, "Pip <3")
	_p._kit.request_companion.rpc_id(1, -1)
	await create_timer(2.6).timeout
	_check(_p._kit.companions[0].name == "Pip 3", "a companion can be named (%s)" % _p._kit.companions[0].name)
	_check(not is_instance_valid(_p._kit._companion_view), "a companion sent away disappears")
	for page: String in ["suit", "companions"]:
		if not _p.has_node("LoadoutPanel"):
			var panel: Node = load("res://scenes/combat/loadout_panel.gd").new()
			panel.name = "LoadoutPanel"
			_p.add_child(panel)
		_p.get_node("LoadoutPanel").open(page)
		await create_timer(0.3).timeout
	_check(_p.get_node("LoadoutPanel").find_child("Call_0", true, false) != null, "the companions page has its buttons")
	_check(_heard.has("player_hurt") and _heard.has("dry_fire"), "the player hears what the server decides (%s)" % ", ".join(_heard.keys()))
	print("GEAR OK" if _failures == 0 else "GEAR FAIL %d" % _failures)
	quit()


func _check(condition: bool, message: String) -> void:
	print(("GEAR pass " if condition else "GEAR FAIL ") + message)
	if not condition:
		_failures += 1
