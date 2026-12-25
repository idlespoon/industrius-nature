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
