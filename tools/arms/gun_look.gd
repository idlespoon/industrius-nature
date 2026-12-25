extends SceneTree

## Every modular gun from the side, with a red ball at its origin. Usage: godot -s res://tools/arms/gun_look.gd -- out.png

const FOLDER := "res://assets/scifi_runtime/arms/guns/"


func _initialize() -> void:
	_run()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.75, 0.78, 0.82)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color.WHITE
	world.add_child(sky)
	var i := 0
	for file in DirAccess.get_files_at(FOLDER):
		if not file.ends_with(".gltf"):
			continue
		var gun := (load(FOLDER + file) as PackedScene).instantiate() as Node3D
		var box := AABB()
		var first := true
		for mesh: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			var xf := Transform3D.IDENTITY
			var step: Node = mesh
			while step != gun and step is Node3D:
				xf = (step as Node3D).transform * xf
				step = step.get_parent()
			var part := xf * mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
		print("GUN %s low %.2v high %.2v" % [file, box.position, box.end])
		var spot := Vector3((i % 5) * 2.4 - 4.8, 2.2 - floorf(i / 5.0) * 1.35, 0)
		var size := 2.0 / maxf(box.size.x, maxf(box.size.y, box.size.z))
		gun.scale = Vector3.ONE * size
		gun.position = spot
		if box.size.z > box.size.x:
			gun.rotation.y = PI * 0.5
		world.add_child(gun)
		var ball := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.05
		mesh.height = 0.1
		ball.mesh = mesh
		var red := StandardMaterial3D.new()
		red.albedo_color = Color.RED
		red.no_depth_test = true
		red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ball.material_override = red
		ball.position = spot
		world.add_child(ball)
		var label := Label3D.new()
		label.text = file.get_basename()
		label.font_size = 40
		label.modulate = Color.BLACK
		label.outline_size = 0
		label.position = spot + Vector3(0, 0.55, 0)
		world.add_child(label)
		i += 1
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.2
	camera.position = Vector3(0, 0, 10)
	world.add_child(camera)
	camera.make_current()
	for n in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
