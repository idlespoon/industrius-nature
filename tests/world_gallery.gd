extends SceneTree

## Pictures of whole worlds without a server, from where a player would stand.
##   SITES=vesper_w0,nocturne OUT=C:/pictures godot --path . -s tests/world_gallery.gd
## VIEWS=7_yard,5_side takes only these.
## AT="hall:0 1.7 -5:0 3 -20;..." takes these instead: name, where from and where to, seen from the middle of the site. A name that begins with g_
## counts the heights from the ground.
## Then a yard, the screen to choose a landing site, and with MAP=1 the star map.

var out := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var galaxy: GDScript = load("res://game/galaxy.gd")
	out = OS.get_environment("OUT")
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 30:
		await process_frame
	var world: Node3D = current_scene
	var fleet := root.get_node("Fleet")
	fleet.world = world
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.far = 6000.0
	world.add_child(camera)
	camera.make_current()
	var view: Node = world.get_node_or_null("SpaceView")
	if view == null:
		view = load("res://scenes/space/space_view.gd").new()
		view.name = "SpaceView"
		world.add_child(view)
		view.setup(world)
	view.set_process(false)
	for site: String in OS.get_environment("SITES").split(",", false):
		if galaxy.is_wild(site):
			fleet.wilds.open(site)
			var stop := Time.get_ticks_msec() + 30000
			while not (world.sites.has(site) and world.sites[site].built) and Time.get_ticks_msec() < stop:
				await process_frame
		view._enter(site)
		var pad: Vector3 = world.pad_position(site, 0)
		var way: float = world._hatch_side(site)
		# Out of the hatch, then four directions a short walk away, two far spots and one from above.
		var spots := [
			["1_hatch", pad + Vector3(9, 0, 13 * way), pad + Vector3(-4, 1, -6 * way), 1.7],
			["2_ahead", pad + Vector3(0, 0, 26 * way), pad + Vector3(0, 3, 200 * way), 1.7],
			["3_left", pad + Vector3(-60, 0, 60 * way), pad + Vector3(-260, 3, 120 * way), 1.7],
			["4_right", pad + Vector3(80, 0, 90 * way), pad + Vector3(260, 3, 200 * way), 1.7],
			["5_far", pad + Vector3(40, 0, 240 * way), pad + Vector3(0, 0, 0), 2.6],
			["6_above", pad + Vector3(-180, 0, 260 * way), pad + Vector3(20, 0, 40 * way), 70.0],
		]
		if galaxy.is_wild(site):
			var yard: Vector3 = world.pad_position(site, 4)
			spots.append(["7_yard", yard + Vector3(34, 0, 22), yard + Vector3(10, 1, -8), 1.7])
		if site == "nocturne":
			var mid: Vector3 = galaxy.SITES[site].at
			spots = [["1_pads", pad + Vector3(9, 0, 13 * way), pad + Vector3(-4, 1, -6 * way), 1.7], ["2_street", mid + Vector3(0, 0, 2), mid + Vector3(0, 4, -60), 1.7], ["3_market", mid + Vector3(30, 0, -39), mid + Vector3(-60, 3, -39), 1.7],
				["4_drowned", mid + Vector3(-60, 0, -39), mid + Vector3(-88, 2, -42), 1.7], ["5_side", mid + Vector3(52, 0, -20), mid + Vector3(52, 3, -90), 1.7], ["6_back", mid + Vector3(-50, 0, -86), mid + Vector3(40, 3, -86), 1.7]]
		if not OS.get_environment("AT").is_empty():
			spots = []
			for one: String in OS.get_environment("AT").split(";", false):
				var from := one.get_slice(":", 1).split_floats(" ")
				var to := one.get_slice(":", 2).split_floats(" ")
				if one.begins_with("g_"): # heights above the ground
					from[1] += world.ground_height(site, galaxy.SITES[site].at.x + from[0], galaxy.SITES[site].at.z + from[2])
					to[1] += world.ground_height(site, galaxy.SITES[site].at.x + to[0], galaxy.SITES[site].at.z + to[2])
				spots.append([one.get_slice(":", 0), galaxy.SITES[site].at + Vector3(from[0], from[1], from[2]), galaxy.SITES[site].at + Vector3(to[0], to[1], to[2]), -1.0])
		var only := OS.get_environment("VIEWS")
		for spot: Array in spots:
			if not only.is_empty() and not only.split(",").has(spot[0]):
				continue
			var from: Vector3 = spot[1]
			if spot[3] > 0.0:
				from.y = world.ground_height(site, from.x, from.z) + float(spot[3])
			camera.global_position = from
			camera.look_at(spot[2])
			var slowest := 0
			for i in 70:
				var began := Time.get_ticks_msec()
				await process_frame
				slowest = maxi(slowest, Time.get_ticks_msec() - began)
			print("SLOWEST %s %s: %d ms" % [site, spot[0], slowest])
			await _save("%s_%s" % [site, spot[0]])
		if galaxy.is_wild(site):
			view.picker.open(site)
			for i in 60:
				await process_frame
			await _save("%s_8_choose" % site)
			view.picker.close()
	if OS.get_environment("MAP") == "1":
		var data: Dictionary = fleet.create_ship("gallery", "Gallery")
		view.open_map(int(data.slot))
		view.map.system = "far_1"
		view.map._refresh()
		for i in 20:
			await process_frame
		await _save("star_map")
	quit()


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, label], 0.9)
	print("DONE ", label)
