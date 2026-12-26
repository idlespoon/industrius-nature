extends SceneTree

## Two players for tools/arms/watch.sh. ROLE=act dodges three times and swings a blade, ROLE=see says what arrives.

const Motion = preload("res://scenes/player/motion.gd")

var _me: CharacterBody3D
var _other: CharacterBody3D


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	while _me == null or _other == null:
		await create_timer(0.2).timeout
		for node in get_nodes_in_group("player"):
			if node.is_local_owner():
				_me = node
			else:
				_other = node
	if OS.get_environment("ROLE") == "act":
		await _act()
	else:
		await _see()
	quit(0)


func _act() -> void:
	load("res://game/combat/arsenal.gd").weapon("arc_blade_azure")
	for node in get_nodes_in_group("resource_node"):
		node.remove_from_group("resource_node") # the server left them out as well
	await create_timer(4.0).timeout
	print("STEPS actor: round trip %d ms, holds '%s'" % [roundi(_me._rtt_seconds() * 1000), _me.held_def])
	for way in ["move_left", "move_right", ""]:
		if way != "":
			Input.action_press(way)
			await create_timer(0.3).timeout
		Input.action_press("dodge")
		await physics_frame
		await physics_frame
		Input.action_release("dodge")
		await create_timer(0.2).timeout
		if way != "":
			Input.action_release(way)
		await create_timer(1.8).timeout
	print("STEPS actor: dodged %d times, breath %.0f, sent %d" % [_me._motion._act_count, _me._motion.stamina, _me._motion.taken])
	for i in 3:
		# Without a window there is no captured mouse, so the order goes out directly.
		var pressed := Time.get_ticks_msec()
		_me._kit.set_trigger.rpc_id(1, true, _me._client_aim_point())
		_me._kit.own_swing.press(Items.catalog().get_def("arc_blade_azure"), load("res://game/combat/arsenal.gd").weapon("arc_blade_azure"))
		print("STEPS actor: the swing %s shows %d ms after the click" % [_me._action_clip, Time.get_ticks_msec() - pressed])
		await create_timer(0.1).timeout
		_me._kit.set_trigger.rpc_id(1, false, _me._client_aim_point())
		print("STEPS actor: held the button for %d ms at %.0f fps" % [Time.get_ticks_msec() - pressed, Engine.get_frames_per_second()])
		await create_timer(0.6).timeout
	_me._kit.set_trigger.rpc_id(1, true, _me._client_aim_point())
	await create_timer(0.24).timeout
	_me._kit.hold_trigger.rpc_id(1)
	await create_timer(0.3).timeout
	_me._kit.set_trigger.rpc_id(1, false, _me._client_aim_point())
	print("STEPS actor: breath after three swings %.0f" % _me._motion.stamina)
	await create_timer(3.0).timeout


func _see() -> void:
	var dodges := []
	var clips := []
	var count: int = _other._motion.shown()[1]
	var clip := ""
	var until := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < until:
		await process_frame
		if not is_instance_valid(_other) or not _other.is_inside_tree():
			break
		var act: Array = _other._motion.shown()
		if int(act[1]) != count:
			count = int(act[1])
			if int(act[0]) != 0:
				dodges.append(int(act[0]))
		if str(_other._action_clip) != clip:
			clip = str(_other._action_clip)
			if not clip.is_empty():
				clips.append(clip)
	print("STEPS watcher: saw dodges %s and movements %s" % [dodges, clips])
	print("STEPS %s" % ("OK" if dodges.size() == 3 and clips.size() >= 4 and clips.filter(func(c: String) -> bool: return not c.begins_with("Sword_Light")).size() == 1 else "FAIL the watcher missed something"))
