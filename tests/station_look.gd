extends SceneTree

## Pictures of Meridian Station from space, two of them a frame apart. Needs a window.


func _initialize() -> void:
	var out := "res://tests/results/station_look"
	DirAccess.make_dir_recursive_absolute(out)
	var stage := Node3D.new()
	root.add_child(stage)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.02, 0.012, 0.03)
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.environment.ambient_light_color = Color(0.5, 0.4, 0.5)
	air.environment.ambient_light_energy = 0.25
	air.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	air.environment.glow_enabled = true
	stage.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.5, 0.9, 0)
	sun.light_color = Color(1.0, 0.85, 0.7)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 900.0
	stage.add_child(sun)
	var wheel: Node3D = load("res://scenes/space/station_model.gd").new()
	stage.add_child(wheel)
	var camera := Camera3D.new()
	camera.far = 9000.0
	camera.fov = 60.0
	stage.add_child(camera)
	var shots := {"side": Vector3(150, 70, 260), "below": Vector3(-190, -120, 170), "near": Vector3(128, 14, 62), "far": Vector3(500, 180, 900), "speck": Vector3(1500, 300, 3200)}
	for name: String in shots:
		camera.position = shots[name]
		camera.look_at(Vector3(60, 0, 0) if name == "near" else Vector3.ZERO)
		for _i in 40:
			await process_frame
		for twin in 2:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, name, twin], 0.92)
			await process_frame
	quit()
