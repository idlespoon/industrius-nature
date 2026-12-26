extends SceneTree

## What it costs to draw 20 people at once, all in view: bare, in coveralls, in armor. Needs a display. The frame rate may
## be capped, because the time the graphics card and the renderer really worked is read, not the time between frames.
##   godot --path . --resolution 1280x720 --max-fps 30 -s tests/crowd_draw.gd [-- <picture folder>]

const Look = preload("res://scenes/player/character_visual.gd")
const Gear = preload("res://scenes/player/gear_visual.gd")
const MODELS := ["regular_male", "regular_female", "superhero_male", "superhero_female", "teen_male", "teen_female"]


func _initialize() -> void:
	_run()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 30, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(60, 60)
	world.add_child(ground)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.position = Vector3(0, 3.2, 7.5)
	camera.look_at(Vector3(0, 0.8, -1.5))
	var view := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(view, true)
	var people: Array[Node3D] = []
	for i in 20:
		var host := Node3D.new()
		var visual := Node3D.new()
		visual.name = "Visual"
		host.add_child(visual)
		world.add_child(host)
		host.position = Vector3((i % 5 - 2) * 1.5, 0, -(i / 5) * 1.6)
		host.rotation.y = PI
		var model: String = MODELS[i % 6]
		Look.play_locomotion(Look.rebuild(host, model, "dark", (load("res://game/character_catalog.gd")).default_hair_for_model(model)), 1)
		people.append(host)
	for look: String in ["bare", ",,,", ",nomad,nomad,nomad", ",,,", ",nomad,nomad,nomad"]:
		if look != "bare":
			for i in 20:
				Gear.apply(people[i], look, "person %d" % i)
			await create_timer(6.0).timeout
		else:
			await create_timer(2.0).timeout
		var cpu := []
		var gpu := []
		for i in 90:
			await process_frame
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(view))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(view))
		cpu.sort()
		gpu.sort()
		print("DRAW %-22s graphics card %.2f ms, renderer %.2f ms, %d draw calls, %d triangles" % [look, gpu[45], cpu[45],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if not OS.get_cmdline_user_args().is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/crowd_%s.png" % [OS.get_cmdline_user_args()[0], "bare" if look == "bare" else ("armor" if "nomad" in look else "suit")])
	quit()
