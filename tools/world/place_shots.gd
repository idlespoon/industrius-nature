extends SceneTree

## Pictures of a landing site without playing through the game.
## godot --path . -s tools/world/place_shots.gd -- <site> <out folder> "name:x,y,z>x,y,z;..."
## The first point is the camera and the second is what it looks at, relative to the site. A y that
## starts with "g" counts from the ground, such as g1.7.
## With "heights" in place of the views it prints a map of ground heights instead.

const Galaxy = preload("res://game/galaxy.gd")
var site: Node3D


func _point(text: String) -> Vector3:
	var part := text.split(",")
	var x := float(part[0])
	var z := float(part[2])
	return Vector3(x, site.height(x, z) + float(part[1].substr(1)) if part[1].begins_with("g") else float(part[1]), z)


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var spec: Dictionary = Galaxy.SITES[args[0]]
	var planet := str(spec.kind) == "planet"
	site = load("res://scenes/space/%s_site.gd" % ("planet" if planet else "station")).new()
	site.setup(args[0])
	if args[2] == "heights":
		for z in range(-150, 151, 15):
			var row := "%5d |" % z
			for x in range(-150, 151, 15):
				row += "%4d" % roundi(site.height(x, z))
			print(row)
		quit()
		return
	var began := Time.get_ticks_msec()
	root.add_child(site)
	site.position = Vector3.ZERO
	print("solid parts ms ", Time.get_ticks_msec() - began)
	for pad in 4:
		site.add_child(load("res://scenes/space/landing_pad.gd").make("Pad_%d" % pad, site.pad_spot(pad) + Vector3(0, 0.5, 0), 0.5))
	var view = load("res://scenes/space/space_view.gd").new()
	var env := WorldEnvironment.new()
	env.environment = view._make_environment(str(spec.get("biome", "moon")))
	var sky: ShaderMaterial = env.environment.sky.sky_material
	sky.set_shader_parameter("nebula", Galaxy.SYSTEMS[str(spec.system)].nebula)
	sky.set_shader_parameter("star_color", Galaxy.SYSTEMS[str(spec.system)].star_color)
	root.add_child(env)
	var haze := env.environment.fog_density
	process_frame.connect(func() -> void: env.environment.fog_density = haze) # as the space view does; weather adds to it
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	root.add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -view.STAR_DIR)
	sun.light_color = Galaxy.SYSTEMS[str(spec.system)].star_color
	sun.light_energy = float(site.get("biome").sun) if planet else 2.1
	sun.shadow_enabled = true
	view.free()
	var camera := Camera3D.new()
	camera.fov = 75
	camera.far = 900
	root.add_child(camera)
	site.show_art()
	var places := site.get_node_or_null("Places")
	began = Time.get_ticks_msec()
	if places != null:
		places.finish_art()
		for someone in places.find_children("*", "Node3D", true, false):
			if someone.has_method("show_model"):
				someone.show_model()
	if OS.has_environment("BIG"):
		for seen: VisualInstance3D in site.find_children("*", "VisualInstance3D", true, false):
			var size := (seen.global_transform * seen.get_aabb()).size
			if size.length() > 80.0:
				print("big draws ", seen.get_path(), " ", seen.get_class(), " ", size)
	print("art ms ", Time.get_ticks_msec() - began)
	for item in args[2].split(";", false):
		var label := item.get_slice(":", 0)
		var way := item.get_slice(":", 1).split(">")
		camera.position = _point(way[0])
		camera.look_at(_point(way[1]))
		for _i in maxi(10, int(OS.get_environment("SHOT_FRAMES"))):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [args[1], args[0], label], 0.9)
		print(label, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " at ", camera.position)
	quit()
