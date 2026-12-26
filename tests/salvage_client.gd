extends SceneTree

## The player of tools/play_salvage.sh: gets in, watches the fall, drives up, loads, fights the raiders from the
## vehicle, and jumps if it is a mech. Pictures go to SALVAGE_SHOTS when there is a window.

var _shots := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var began := Time.get_ticks_msec()
	while vehicles.falls.falls.is_empty():
		await create_timer(0.3).timeout
		if Time.get_ticks_msec() - began > 90000:
			print("SALVAGE nothing fell")
			quit(1)
			return
	var key: String = vehicles.falls.falls.keys()[0]
	var fall: Dictionary = vehicles.falls.falls[key]
	print("SEES %s at %s in %.0f s" % [fall.kind, fall.at, fall.lands])
	var began_ms := Time.get_ticks_msec()
	var craft: Node3D = null
	var me: Node3D = null
	while me == null or me.riding == null:
		await create_timer(0.3).timeout
		me = vehicles.player_of(root.multiplayer.get_unique_id())
		if me == null or Time.get_ticks_msec() - began_ms > 30000:
			continue
		for node in me.find_children("*", "", true, false):
			if "_asked_class" in node:
				node._asked_class = true
				if node.panel:
					node.panel.visible = false
		for one: Node3D in vehicles.all():
			if one.global_position.distance_to(me.global_position) < 10.0:
				craft = one
				craft.request_interact.rpc_id(1)
	print("RIDING %s" % craft.kind)
	vehicles.use_scripted = true
	await create_timer(1.0).timeout
	await _shot("seat")
	# Look up at what is coming.
	var rig := me.get_node("CameraRig")
	var lands := began_ms + int(float(fall.lands) * 1000.0)
	while Time.get_ticks_msec() < lands - 5000:
		await create_timer(0.2).timeout
	await _shot("fall")
	while Time.get_ticks_msec() < lands + 350:
		await create_timer(0.05).timeout
	await _shot("impact")
	await create_timer(2.0).timeout
	var arrived := Time.get_ticks_msec()
	while is_instance_valid(craft) and craft.global_position.distance_to(fall.at) > 13.0 and Time.get_ticks_msec() - arrived < 12000:
		var goal: Vector3 = fall.at - craft.global_position
		var off := wrapf(craft.yaw - atan2(-goal.x, -goal.z), -PI, PI)
		vehicles.scripted = Vector4(clampf(off * 2.0, -1.0, 1.0), 0.7, 0.0, 0.0)
		await physics_frame
	vehicles.scripted = Vector4.ZERO
	print("LEFT to go %.1f m, at %s" % [craft.global_position.distance_to(fall.at), craft.global_position])
	await _shot("wreck")
	await create_timer(4.0).timeout
	print("LEFT %d crates, hud says '%s' / '%s'" % [vehicles.falls.falls.get(key, {}).get("left", -1), vehicles.falls._hud._title.text if vehicles.falls._hud else "", vehicles.falls._hud._line.text if vehicles.falls._hud else ""])
	await _shot("loading")
	vehicles.guns.scripted_fire = craft.def.has("gun")
	var foes := get_nodes_in_group("enemy").filter(func(e: Node3D) -> bool: return e.global_position.distance_to(craft.global_position) < 60.0)
	print("SEES %d raiders: %s" % [foes.size(), foes.map(func(e: Node) -> String: return "%s of %s" % [e.kind_id, e.get_parent().name])])
	for turn in 10:
		if not is_instance_valid(craft) or me.riding != craft:
			break
		var foe: Node3D = null
		for one: Node3D in get_nodes_in_group("enemy"):
			if is_instance_valid(one) and one.global_position.distance_to(craft.global_position) < 60.0 and (foe == null or one.global_position.distance_to(craft.global_position) < foe.global_position.distance_to(craft.global_position)):
				foe = one
		var until := Time.get_ticks_msec() + 2200
		while Time.get_ticks_msec() < until and is_instance_valid(craft):
			var steer := 0.0
			if is_instance_valid(foe):
				var goal: Vector3 = foe.global_position - craft.global_position
				steer = clampf(wrapf(craft.yaw - atan2(-goal.x, -goal.z), -PI, PI) * 2.0, -1.0, 1.0)
				rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-goal.x, -goal.z), 0.1)
			var lift := 0.0
			if str(craft.def.drive) == "legs" and turn in [2, 5]:
				lift = 1.0 if until - Time.get_ticks_msec() > 1300 else -1.0
			vehicles.scripted = Vector4(steer, 0.0, lift, 0.0)
			await physics_frame
			if turn == 2 and _shots == 5 and until - Time.get_ticks_msec() < 1500:
				await _shot("jump")
		await _shot("fight%d" % turn)
	vehicles.guns.scripted_fire = false
	if is_instance_valid(craft):
		print("HULL %d, health %d" % [craft.hull, me._health.current])
	while root.multiplayer.get_peers().size() > 0 and Time.get_ticks_msec() - began < 150000:
		await create_timer(0.5).timeout
		if vehicles.falls._hud and str(vehicles.falls._hud._title.text).contains("delivered"):
			print("PAID '%s'" % vehicles.falls._hud._line.text)
			await _shot("paid")
			break
	quit()


func _shot(label: String) -> void:
	_shots += 1
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	picture.save_png(OS.get_environment("SALVAGE_SHOTS").path_join("salvage_%s_%02d_%s.png" % [OS.get_environment("SALVAGE_KIND"), _shots, label]))
