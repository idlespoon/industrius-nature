extends SceneTree

## Photographs every enemy kind beside a 1.8 m post, still and with its attack clip.
## Godot --path . --position 40,40 --resolution 320x200 -s res://tools/arms/lineup.gd

const OUT := "res://tests/results/live/lineup_%s.png"
const COLUMNS := 6
const GAP := Vector2(4.6, 5.2)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var Bestiary: GDScript = load("res://game/combat/bestiary.gd")
	var view := SubViewport.new()
	view.size = Vector2i(1680, 1000)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.13, 0.15, 0.18)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.7, 0.78, 0.9)
	world.environment.ambient_light_energy = 0.7
	view.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 30, 0)
	view.add_child(sun)
	var robots := []
	var i := 0
	for id: String in Bestiary.KINDS:
		var at := Vector3((i % COLUMNS) * GAP.x, -(i / COLUMNS) * GAP.y, 0)
		var robot: Node3D = load("res://scenes/enemies/robot.gd").new()
		robot.kind_id = id
		robot.position = at
		view.add_child(robot)
		robot.set_process(false)
		robot.set_physics_process(false)
		# Robots face -Z, and the camera looks from +Z.
		robot._visual.rotation.y = PI * 0.86
		robots.append(robot)
		var post := MeshInstance3D.new()
		post.mesh = BoxMesh.new()
		(post.mesh as BoxMesh).size = Vector3(0.05, 1.8, 0.05)
		post.position = at + Vector3(-1.9, 0.9, 0)
		view.add_child(post)
		var label := Label3D.new()
		label.text = id
		label.pixel_size = 0.011
		label.position = at + Vector3(0, -0.4, 0)
		view.add_child(label)
		i += 1
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = GAP.y * 3.1
	camera.position = Vector3((COLUMNS - 1) * GAP.x * 0.5, -GAP.y + 1.9, 25)
	view.add_child(camera)
	for shot in 2:
		for robot in robots:
			if shot == 1:
				robot.show_windup()
		await create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		view.get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT % ["idle", "attack"][shot]))
	print("LINEUP ", robots.size())
	quit()
