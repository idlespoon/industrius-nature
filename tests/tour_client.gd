extends SceneTree

## The player of tools/tour_vehicles.sh: gets into every vehicle it is set down beside, drives it for a moment,
## takes one picture and gets out. Writes one line for each ride.

var _done := {}


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var idle := 0.0
	while idle < 150.0:
		await create_timer(0.1).timeout
		idle += 0.1
		var me: Node3D = vehicles.player_of(root.multiplayer.get_unique_id()) if root.multiplayer.multiplayer_peer and current_scene and current_scene.has_node("Spawner") else null
		if me == null or me.riding != null:
			continue
		var next: Node3D
		for one: Node3D in vehicles.all():
			if not _done.has(one.vehicle_id) and one.driver() == 0 and one.global_position.distance_to(me.global_position) < 9.0 and (next == null or one.vehicle_id > next.vehicle_id):
				next = one
		if next == null:
			continue
		idle = 0.0
		for node in me.find_children("*", "", true, false):
			if "_asked_class" in node:
				node._asked_class = true
				if node.panel:
					node.panel.visible = false
		await _ride(vehicles, me, next)
	quit()


func _ride(vehicles: Node, me: Node3D, craft: Node3D) -> void:
	var asked := 0
	var health := roundi(me._health.current) if "current" in me._health else -1
	while me.riding != craft and asked < 60:
		craft.request_interact.rpc_id(1)
		asked += 1
		await create_timer(0.15).timeout
		if not is_instance_valid(craft) or not is_instance_valid(me):
			return
	if me.riding != craft:
		return
	_done[craft.vehicle_id] = true
	var kind: String = craft.kind
	var from := craft.global_position
	var place := OS.get_environment("TOUR_SHOTS").path_join("tour_%03d_%s.png" % [craft.vehicle_id, kind])
	vehicles.use_scripted = true
	var top := 0.0
	var worst := 0.0
	var close := INF
	var last := from
	var tick := Engine.get_physics_frames()
	var began := Time.get_ticks_msec()
	var shot := false
	var dark := 1.0
	while Time.get_ticks_msec() - began < 5500 and is_instance_valid(craft) and me.riding == craft:
		var t := (Time.get_ticks_msec() - began) / 1000.0
		var lift := 0.0
		if str(craft.def.drive) == "flyer" and t < 1.8:
			lift = 1.0
		elif str(craft.def.drive) == "sub" and t > 1.0 and t < 3.0:
			lift = -1.0
		vehicles.scripted = Vector4(0.5 if t > 2.4 and t < 3.4 else 0.0, 1.0 if t < 3.8 else 0.0, lift, 0.0)
		await physics_frame
		var steps := maxi(1, Engine.get_physics_frames() - tick)
		tick = Engine.get_physics_frames()
		worst = maxf(worst, craft.global_position.distance_to(last) - craft.velocity.length() * steps / 60.0)
		last = craft.global_position
		top = maxf(top, craft.velocity.length())
		var camera := root.get_camera_3d()
		if camera and t > 0.8:
			close = minf(close, camera.global_position.distance_to(craft.global_position))
		if not shot and t > 2.2 and DisplayServer.get_name() != "headless":
			shot = true
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			var small := picture.duplicate() as Image
			small.resize(16, 9, Image.INTERPOLATE_BILINEAR)
			dark = 0.0
			for x in range(2, 14):
				dark += small.get_pixel(x, 4).get_luminance() / 12.0
			picture.resize(640, 360, Image.INTERPOLATE_LANCZOS)
			picture.save_png(place)
			last = craft.global_position
			tick = Engine.get_physics_frames()
	if not is_instance_valid(craft):
		print("RIDE %s was destroyed" % kind)
		return
	var moved := from.distance_to(craft.global_position)
	vehicles.scripted = Vector4(0, 0, -1.0 if str(craft.def.drive) == "flyer" else 1.0, 0)
	var waited := 0.0
	while me.riding == craft and waited < 20.0:
		await create_timer(0.4).timeout
		waited += 0.4
		if waited > 1.5:
			vehicles.request_leave.rpc_id(1)
	vehicles.scripted = Vector4.ZERO
	await create_timer(0.8).timeout
	var beside := me.global_position.distance_to(craft.global_position)
	var odd := []
	if moved < 8.0:
		odd.append("HARDLY MOVED")
	if worst > 2.0:
		odd.append("JUMPED")
	if craft.hull < float(craft.def.hull) * 0.9:
		odd.append("DAMAGED")
	if close < float(craft.def.camera) * 0.45:
		odd.append("CAMERA CLOSE")
	if dark < 0.02:
		odd.append("DARK")
	if me.riding != null or waited > 12.0:
		odd.append("HARD TO LEAVE")
	if beside > 12.0:
		odd.append("FAR FROM IT")
	print("RIDE %d %s at %s: moved %.0f m, top %.0f, step %.1f, camera %.1f, light %.2f, hull %d%%, out after %.1f s, %.1f m away, health %d to %d %s" % [craft.vehicle_id, kind, from.snapped(Vector3.ONE), moved, top, worst, close, dark, roundi(100.0 * craft.hull / float(craft.def.hull)), waited, beside, health, roundi(me._health.current) if "current" in me._health else -1, " ".join(odd)])
