extends SceneTree

## Saves pictures of the vehicles on Tidewater. Run without --headless:
## godot --path . --script res://tests/capture_vehicles.gd -- <folder>

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var world: Node3D = load("res://scenes/world/tidewater/tidewater.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var camera := Camera3D.new()
	camera.far = 1500.0
	world.add_child(camera)
	camera.make_current()
	for _i in 120:
		await process_frame
	# With "paint": every vehicle of the land and sky in its finishes, one row for each.
	if OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "paint":
		for old in root.get_node("Vehicles").all():
			old.queue_free()
		await process_frame
		var line := 0
		for kind: String in ["hover_bike", "coupe", "sedan", "scout_rover", "patrol_cruiser", "hover_jet"]:
			for i in 8:
				var one: Node3D = root.get_node("Vehicles").spawn_vehicle(kind, Vector3(-24 + i * 7.0, 4.3, 24 - line * 8.5), PI + 0.5)
				one.set_tune({"paint": i})
			line += 1
		for _i in 90:
			await process_frame
		camera.fov = 60.0
		camera.look_at_from_position(Vector3(0, 24, 40), Vector3(0, 4, 4))
		for _i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("paint.png"))
		quit()
		return
	# With "new" after the folder: a row of the vehicles that only the terminals provide.
	if OS.get_cmdline_user_args().size() > 1:
		var row := 0
		for kind: String in ["sedan", "taxi", "coupe", "van", "box_truck", "rescue_van", "patrol_cruiser", "sky_skiff", "interceptor"]:
			root.get_node("Vehicles").spawn_vehicle(kind, Vector3(-18 + (row % 5) * 7 + (row / 5) * 3, 4.3, -2 - (row / 5) * 14), PI + 0.5)
			row += 1
		for _i in 90:
			await process_frame
		camera.look_at_from_position(Vector3(-3, 12, 18), Vector3(-3, 4, -8))
		for _i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("new_vehicles.png"))
		quit()
		return
	var shots := {"overview": [Vector3(-10, 70, 200), Vector3(0, 0, 0)], "harbor": [Vector3(26, 9, 128), Vector3(0, 1, 92)], "plateau": [Vector3(0, 12, 44), Vector3(0, 4, 0)]}
	for vehicle: Node3D in root.get_node("Vehicles").all():
		var reach := float(vehicle.def.length) * 1.25 + 1.5
		var at := vehicle.global_position
		shots[vehicle.kind] = [at + Basis(Vector3.UP, vehicle.yaw + 0.7) * Vector3(0, reach * 0.42, -reach), at + Vector3.UP * 0.9]
	for label: String in shots:
		camera.look_at_from_position(shots[label][0], shots[label][1])
		for _i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(label + ".png"))
	quit()
