extends SceneTree

## Pictures of the combat effects on an empty stage. Usage: godot -s res://tools/arms/fx_stage.gd -- out_folder

const Fx := preload("res://scenes/combat/combat_fx.gd")
const SHADES := [Color(0.2, 0.8, 1.0), Color(1.0, 0.45, 0.15), Color(0.5, 1.0, 0.4)]

var world: Node3D


func _initialize() -> void:
	_run()


func _run() -> void:
	var out := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	world = Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.1, 0.12, 0.16)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.5, 0.55, 0.65)
	sky.environment.glow_enabled = true
	world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	var plane := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(60, 60)
	plane.mesh = sheet
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.34, 0.33, 0.31)
	plane.material_override = paint
	ground.add_child(plane)
	world.add_child(ground)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.look_at_from_position(Vector3(0, 2.4, 7.5), Vector3(0, 1.0, 0))
	camera.make_current()
	for i in 20:
		await process_frame
	for moment: float in [0.03, 0.15, 0.5, 1.6]:
		Fx.burst(world, Vector3(0, 0.5, 0), Color(1.0, 0.5, 0.15), 2.6)
		await _shot(out, "burst", moment)
		await create_timer(5.2 - moment).timeout
	for moment: float in [0.03, 0.1]:
		for i in 3:
			Fx.impact(world, Vector3(i * 2.0 - 2.0, 1.2, 3.0), SHADES[i])
		await _shot(out, "impact", moment)
		await create_timer(0.9).timeout
	for moment: float in [0.02, 0.05]:
		for i in 3:
			Fx.flash(world, Vector3(i * 2.0 - 2.0, 1.2, 3.0), SHADES[i])
		await _shot(out, "flash", moment)
		await create_timer(0.5).timeout
	quit()


func _shot(out: String, label: String, moment: float) -> void:
	await create_timer(moment).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%03d.png" % [out, label, int(moment * 100)])
