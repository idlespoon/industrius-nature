extends SceneTree

## Pictures of fixed views on every world, to compare the look of the game before and after a change.
##   OUT=C:/pictures VIEWS=industria,cinder godot --path . --resolution 1280x720 -s tests/look.gd
## VIEWS holds world names or single views (cinder.far). BURST=6 also saves that many frames in a row,
## MOVE=0.05 slides the camera by that many metres each of those frames, and prints how much each frame
## differs from the one before. TIMES=1 prints the time a frame takes on the graphics card and processor.

## name -> [camera x, height over the ground, z, target x, height over the ground, z, field of view]
const VIEWS := {
	"industria.pads": [0, 1.7, 58, -6, 3.0, 20, 65], "industria.road": [2, 1.7, 8, -4, 2.0, -50, 65], "industria.hill": [-30, 2.5, -40, 20, 8, -120, 65],
	"industria.town": [6, 1.7, 70, -14, 2.5, 92, 65], "industria.high": [-60, 26, 60, 10, 0, -60, 65], "industria.grass": [14, 0.7, 2, 6, 0.4, -10, 50],
	"cinder.pads": [0, 1.7, 48, 10, 4, 0, 65], "cinder.far": [-40, 1.7, -30, -100, 10, -110, 65], "cinder.ground": [40, 1.5, 0, 46, 0.2, -8, 60],
	"rustfall.pads": [0, 1.7, 48, 10, 4, 0, 65], "rustfall.far": [-40, 1.7, -30, -100, 10, -110, 65], "rustfall.high": [60, 24, 90, -30, 0, -40, 65], "rustfall.ground": [40, 1.5, 0, 46, 0.2, -8, 60],
	"frosthollow.pads": [0, 1.7, 48, 10, 4, 0, 65], "frosthollow.far": [-40, 1.7, -30, -100, 10, -110, 65], "frosthollow.high": [60, 24, 90, -30, 0, -40, 65], "frosthollow.ground": [40, 1.5, 0, 46, 0.2, -8, 60],
	"glowmire.pads": [0, 1.7, 48, 10, 4, 0, 65], "glowmire.far": [-40, 1.7, -30, -100, 10, -110, 65], "glowmire.high": [60, 24, 90, -30, 0, -40, 65], "glowmire.ground": [40, 1.5, 0, 46, 0.2, -8, 60],
	"tidewater.pads": [0, 1.7, 30, 0, 3, -20, 65], "tidewater.shore": [0, 2.5, 52, 30, 0, 140, 65], "tidewater.high": [60, 40, 150, 0, 0, 0, 65], "tidewater.surf": [-26, 1.9, 60, 40, -1, 84, 65], "tidewater.sun": [0, 3, 50, 45, 14, 110, 65],
	"meridian.pads": [0, 1.7, 48, 10, 4, 0, 65],
	"nocturne.pads": [0, 1.7, 48, 10, 4, 0, 65], "nocturne.far": [-40, 1.7, -30, -100, 10, -110, 65], "zephyr.pads": [0, 1.7, 48, 10, 4, 0, 65], "zephyr.high": [60, 24, 90, -30, 0, -40, 65],
}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var out := OS.get_environment("OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var began := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 20:
		await process_frame
	print("loaded in ms ", Time.get_ticks_msec() - began)
	var world := current_scene
	var camera := Camera3D.new()
	camera.far = 4000.0
	world.add_child(camera)
	camera.make_current()
	var view: Node = world.get_node("SpaceView")
	view.set_process(false)
	var port := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(port, true)
	var wanted := OS.get_environment("VIEWS").split(",", false)
	var burst := int(OS.get_environment("BURST"))
	var move := float(OS.get_environment("MOVE"))
	var shown := ""
	var views := VIEWS.duplicate()
	for want in wanted:
		var id := want.get_slice(".", 0)
		if view.Galaxy.is_wild(id): # name any uncharted world
			views[id + ".pads"] = [9, 1.7, 40, -10, 4, -30, 65]
			views[id + ".ahead"] = [0, 1.7, -4, 0, 5, -200, 65]
			views[id + ".left"] = [-80, 1.7, 90, -260, 6, 120, 65]
			views[id + ".far"] = [40, 2.0, 260, 0, 4, 0, 65]
			views[id + ".high"] = [-150, 60, 260, 20, 0, 40, 65]
			views[id + ".ground"] = [40, 1.5, -20, 46, 0.2, -28, 60]
			await _open(world, id)
	for id: String in views:
		var site := id.get_slice(".", 0)
		if not wanted.is_empty() and not (id in wanted or site in wanted):
			continue
		if shown != site:
			shown = site
			view._enter(site)
			for i in int(OS.get_environment("SETTLE") if OS.has_environment("SETTLE") else "200"): # grass and woods grow over some frames
				await process_frame
		var v: Array = views[id]
		var base: Vector3 = view.Galaxy.SITES[site].at
		var from := base + Vector3(v[0], 0, v[2])
		var to := base + Vector3(v[3], 0, v[5])
		from.y = _ground(world, site, from) + float(v[1])
		to.y = _ground(world, site, to) + float(v[4])
		camera.global_position = from
		camera.look_at(to)
		camera.fov = v[6]
		for i in 50:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, id])
		if OS.has_environment("PICK"): # what lies under a point of the picture
			var spot := Vector2(float(OS.get_environment("PICK").get_slice(",", 0)), float(OS.get_environment("PICK").get_slice(",", 1)))
			var start := camera.project_ray_origin(spot)
			var way := camera.project_ray_normal(spot)
			for node: GeometryInstance3D in world.find_children("*", "GeometryInstance3D", true, false):
				if node.is_visible_in_tree() and (node.global_transform * node.get_aabb()).intersects_ray(start, way) != null:
					print("pick ", id, " ", (node.global_transform * node.get_aabb()), " ", node.get_class(), " ", node.get_path())
		if OS.get_environment("DUMP") == "1":
			var env: Environment = view._environment.environment
			var line := id
			for name in ["sky_top", "sky_horizon", "star_color", "star_dir", "air", "stars", "cover", "land", "cloud_tint"]:
				line += "  %s %s" % [name, env.sky.sky_material.get_shader_parameter(name)]
			print("dump ", line, " fog ", env.fog_light_color, " ", env.fog_density, " sun ", view._sun.light_color, " ", view._sun.light_energy)
		if OS.get_environment("TIMES") == "1":
			var gpu := []
			var cpu := []
			for i in 60:
				await process_frame
				gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
				cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(port) + RenderingServer.get_frame_setup_time_cpu())
			gpu.sort()
			cpu.sort()
			print("time %s gpu %.2f cpu %.2f draws %d prims %d" % [id, gpu[30], cpu[30], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if OS.has_environment("PARTS"): # what each part of the view costs
			for path in OS.get_environment("PARTS").split(","):
				var part: Node3D = world.get_node_or_null(path)
				if part == null:
					continue
				var parent := part.get_parent()
				var order := part.get_index()
				parent.remove_child(part)
				var cost := []
				for i in 40:
					await process_frame
					cost.append(RenderingServer.viewport_get_measured_render_time_gpu(port))
				cost.sort()
				print("time without %s: gpu %.2f prims %d" % [path, cost[20], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
				parent.add_child(part)
				parent.move_child(part, order)
				for i in 10:
					await process_frame
		var last: Image
		for i in burst:
			camera.global_position += camera.global_basis.x * move
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			shot.save_png("%s/%s_%02d.png" % [out, id, i])
			if last != null:
				print("change %s %d %s" % [id, i, shot.compute_image_metrics(last, false)])
			last = shot
	quit()


func _open(world: Node, id: String) -> void:
	var fleet := root.get_node("Fleet")
	if world.sites.has(id):
		return
	var began := Time.get_ticks_msec()
	fleet.wilds.open(id)
	while not (world.sites.has(id) and world.sites[id].built) and Time.get_ticks_msec() < began + 30000:
		await process_frame
	print("opened ", id, " in ms ", Time.get_ticks_msec() - began)


func _ground(world: Node, site: String, at: Vector3) -> float:
	if site == "industria":
		var h: float = world.get_node("Terrain3D").data.get_height(at)
		return 0.0 if is_nan(h) else h
	if site == "meridian":
		return 0.5
	return world.ground_height(site, at.x, at.z)
