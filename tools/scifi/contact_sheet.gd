extends SceneTree

## Renders a labelled grid of models to one PNG, to choose art by eye.
## godot --path . -s tools/scifi/contact_sheet.gd -- <out.png> <columns> <model.gltf>...

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var cols := int(args[1])
	var paths := args.slice(2)
	var cell := 260
	var rows := ceili(paths.size() / float(cols))
	root.size = Vector2i(cols * cell, rows * cell)
	var sheet := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGB8)
	var view := SubViewport.new()
	view.size = Vector2i(cell, cell)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.35, 0.38, 0.42)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color.WHITE
	env.environment.ambient_light_energy = 0.7
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	view.add_child(sun)
	var camera := Camera3D.new()
	view.add_child(camera)
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	view.add_child(label)
	for i in paths.size():
		var packed := load(paths[i]) as PackedScene
		if packed == null:
			continue
		var model := packed.instantiate() as Node3D
		view.add_child(model)
		var box := load("res://game/world_models.gd").parent_aabb(model) as AABB
		var span := maxf(box.size.length(), 0.01)
		var dir := Vector3(0.75, 0.6, 1.0).normalized()
		camera.near = span * 0.01
		camera.far = span * 10.0
		camera.position = box.get_center() + dir * span * 0.95
		camera.look_at(box.get_center())
		label.text = "%s\n%.1f x %.1f x %.1f  (%.1f,%.1f,%.1f)" % [paths[i].get_file().get_basename(), box.size.x, box.size.y, box.size.z, box.position.x, box.position.y, box.position.z]
		for _n in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := view.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * cell))
		model.free()
	sheet.save_png(args[0])
	quit()
