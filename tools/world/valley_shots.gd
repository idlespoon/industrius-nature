extends SceneTree

## Pictures of the dressed home valley without a server.
## godot --path . -s tools/world/valley_shots.gd -- <out folder> "name:x,y,z>x,y,z;..."

func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var valley: Node3D = load("res://scenes/world/valley.tscn").instantiate()
	root.add_child(valley)
	load("res://scenes/world/colony.gd").dress(valley)
	var camera := Camera3D.new()
	camera.fov = 75
	camera.far = 900
	root.add_child(camera)
	camera.current = true
	for item in args[1].split(";", false):
		var way := item.get_slice(":", 1).split(">")
		var from := way[0].split_floats(",")
		var to := way[1].split_floats(",")
		camera.look_at_from_position(Vector3(from[0], from[1], from[2]), Vector3(to[0], to[1], to[2]))
		camera.current = true
		for _i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/valley_%s.jpg" % [args[0], item.get_slice(":", 0)], 0.9)
	quit()
