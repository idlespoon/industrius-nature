extends SceneTree

## A player who walks up to the vehicle terminal of a site, looks at the window and calls a vehicle.
## TERMINAL is the terminal's key, VEHICLE_SHOTS the picture folder. Needs terminal_server.gd.

func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var key := OS.get_environment("TERMINAL")
	var me: Node3D
	var from: Node3D
	for _i in 400:
		await create_timer(0.05).timeout
		me = vehicles.player_of(root.multiplayer.get_unique_id()) if current_scene and current_scene.has_node("Spawner") else null
		from = vehicles.terminal(key)
		if me and from and me.global_position.distance_to(from.global_position) < 3.0:
			break
	if me == null or from == null:
		print("TERMINAL no player or terminal")
		quit(1)
		return
	await create_timer(2.0).timeout
	for node in me.find_children("*", "", true, false):
		if "_asked_class" in node:
			node._asked_class = true
			node.panel.visible = false
	print("TERMINAL ground %s player %s" % [from.global_position, me.global_position])
	await _shot(key + "_stand")
	from.request_interact.rpc_id(1)
	await create_timer(1.0).timeout
	print("TERMINAL window open %s" % vehicles.blocks_input())
	var panel: CanvasLayer = vehicles._panel
	panel._choose("coupe" if (from.domains as Array).has("ground") else "cutter")
	await create_timer(0.6).timeout
	await _shot(key + "_window")
	panel._go.pressed.emit()
	await create_timer(1.5).timeout
	print("TERMINAL reply: ", panel._note.text, " | ", panel._purse.text)
	await _shot(key + "_bought")
	panel._improve("paint", 6)
	panel._improve("hull", 0)
	await create_timer(1.5).timeout
	print("TERMINAL workshop: ", panel._note.text, " | ", panel._purse.text, " | ", vehicles.workshop.mine)
	await _shot(key + "_shop")
	if OS.get_environment("TERMINAL_JOB") == "1":
		await _take_job(vehicles, panel, me, key)
		return
	print("TERMINAL escape closes it: ", me.handle_cancel() and not vehicles.blocks_input())
	await create_timer(0.5).timeout
	var bay: Vector3 = from.bay
	var here: Array = vehicles.all().filter(func(v: Node3D) -> bool: return str(v.kind) in ["coupe", "cutter"] and v.global_position.distance_to(bay) < 8.0)
	print("TERMINAL vehicle in bay: %s" % [here.map(func(v: Node3D) -> Array: return [v.kind, v.global_position])])
	await _shot(key + "_bay")
	quit()


## Takes the job to fetch someone, gets into the new car and drives to each marker.
func _take_job(vehicles: Node, panel: CanvasLayer, me: Node3D, key: String) -> void:
	for node in me.find_children("*", "", true, false):
		if "_asked_class" in node:
			node._asked_class = true
			node.panel.visible = false
	var job := {}
	for one: Dictionary in vehicles.jobs.shown:
		if one.kind == "passenger":
			job = one
	panel._choose_job(job)
	await create_timer(0.4).timeout
	await _shot(key + "_job")
	panel._go.pressed.emit()
	await create_timer(1.0).timeout
	print("TERMINAL job: ", panel._note.text)
	me.handle_cancel()
	var car: Node3D
	for _i in 40:
		await create_timer(0.25).timeout
		for one: Node3D in vehicles.all():
			if one.kind == "coupe":
				car = one
		if car and me.riding == car:
			break
		if car:
			car.request_interact.rpc_id(1)
	print("TERMINAL in the car: ", car != null and me.riding == car)
	if car == null or me.riding != car:
		quit(1)
		return
	vehicles.use_scripted = true
	var began := Time.get_ticks_msec()
	var shots := 0
	while Time.get_ticks_msec() - began < 75000 and is_instance_valid(vehicles.jobs.tracker) and not vehicles.jobs.tracker._over:
		var goal: Vector3 = (job.stops as Array)[vehicles.jobs.tracker._next] - car.global_position
		goal.y = 0.0
		var off := wrapf(car.yaw - atan2(-goal.x, -goal.z), -PI, PI)
		var pace: float = car.planar.length()
		var wanted := 0.0 if goal.length() < 9.0 else clampf(goal.length() * 0.5, 4.0, 16.0)
		vehicles.scripted = Vector4(clampf(off * 2.5, -1.0, 1.0), 0.7 if pace < wanted and absf(off) < 0.9 else (0.2 if pace < 2.0 and wanted > 0.0 else 0.0), 1.0 if pace > wanted + 2.0 else 0.0, 0.0)
		if shots == 0 and Time.get_ticks_msec() - began > 2500:
			shots = 1
			await _shot(key + "_drive")
		await physics_frame
	vehicles.scripted = Vector4(0, 0, 1, 0)
	await create_timer(0.5).timeout
	print("TERMINAL job after %.0f s: %s | %s" % [(Time.get_ticks_msec() - began) / 1000.0, vehicles.jobs.tracker._title.text if is_instance_valid(vehicles.jobs.tracker) else "", vehicles.jobs.tracker._line.text.replace("\n", " / ") if is_instance_valid(vehicles.jobs.tracker) else ""])
	await _shot(key + "_paid")
	quit()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("VEHICLE_SHOTS").path_join("terminal_" + label + ".png"))
