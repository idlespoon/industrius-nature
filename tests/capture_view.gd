extends SceneTree

## Saves one picture of a world: godot --path . -s res://tests/capture_view.gd -- <scene> <file.png> <from x,y,z> <to x,y,z>

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var world: Node3D = load(args[0]).instantiate()
	root.add_child(world)
	current_scene = world
	var camera := Camera3D.new()
	camera.far = 3000.0
	world.add_child(camera)
	camera.make_current()
	var from := _point(args[2])
	var to := _point(args[3])
	camera.look_at_from_position(from, to, Vector3.FORWARD if absf(from.x - to.x) + absf(from.z - to.z) < 0.5 else Vector3.UP)
	for _i in 100:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	quit()


func _point(text: String) -> Vector3:
	var parts := text.split_floats(",")
	return Vector3(parts[0], parts[1], parts[2])
