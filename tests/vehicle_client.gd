extends SceneTree

## One player for run_vehicle_net_probe.gd. The role is in VEHICLE_ROLE: "drive" gets in and drives,
## "ride" joins as a passenger when it can, and both write what they saw to VEHICLE_REPORT.

const KIND := "VEHICLE_KIND"
var _seen := {}
var _role := ""
var _start := 0


func _initialize() -> void:
	_role = OS.get_environment("VEHICLE_ROLE")
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var kind := OS.get_environment(KIND)
	var steady := 0
	var me: Node3D
	var craft: Node3D
	for _i in 2400:
		await create_timer(0.05).timeout
		me = vehicles.player_of(root.multiplayer.get_unique_id()) if current_scene and current_scene.has_node("Spawner") else null
		var found: Array = vehicles.all().filter(func(v: Node) -> bool: return v.kind == kind)
		if me:
			found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(me.global_position) < b.global_position.distance_to(me.global_position))
		craft = found[0] if not found.is_empty() and me and found[0].global_position.distance_to(me.global_position) < 12.0 else null
		# The game opens a second connection after a slow start, which replaces the player.
		if _i % 40 == 0:
			print("PROBE %d ms: scene %s, me %s at %s, nearest %s" % [Time.get_ticks_msec(), current_scene.name if current_scene else "-", me.name if me else "-", me.global_position if me else Vector3.ZERO, found[0].global_position if not found.is_empty() else "none"])
		steady = steady + 1 if me and craft else 0
		if steady > 80:
			break
	print("PROBE after %d ms: player %s, vehicle %s, vehicles %d, scene %s" % [Time.get_ticks_msec(), me, craft, vehicles.all().size(), current_scene])
	if me == null or craft == null:
		_report({"error": "no player or vehicle"})
		return
	vehicles.use_scripted = true
	var others := 0
	for _i in 200:
		others = get_nodes_in_group("player").size()
		if (others >= 2 or not OS.get_environment("VEHICLE_SHOTS").is_empty()) and (_role == "drive" or craft.driver() != 0):
			break
		await create_timer(0.05).timeout
	for _i in 60:
		craft.request_interact.rpc_id(1)
		await create_timer(0.1).timeout
		if me.riding == craft:
			break
	print("PROBE seated after %d ms: %s" % [Time.get_ticks_msec(), me.riding == craft])
	var out := {"players": others, "seated": me.riding == craft, "seat": craft.seat_of(me.owner_peer_id)}
	# Wait until both are aboard, then drive a set course.
	for _i in 100:
		if not craft.seats.has(0) or craft.seats.size() == 1:
			break
		await create_timer(0.05).timeout
	out["aboard"] = craft.seats.count(0) == craft.seats.size() - 2
	await create_timer(0.5).timeout
	# No class window over the pictures.
	for node in me.find_children("*", "", true, false):
		if "_asked_class" in node:
			node._asked_class = true
			node.panel.visible = false
	if not OS.get_environment("VEHICLE_RACE").is_empty():
		await _race(vehicles, craft)
		return
	vehicles.guns.scripted_fire = OS.get_environment("VEHICLE_FIRE") == "1"
	var from := craft.global_position
	var shots := OS.get_environment("VEHICLE_SHOTS")
	# Saving a picture stalls this computer's copy, which then gets corrected. Measure steps without pictures.
	var shot := 4 if OS.get_environment("VEHICLE_SMOOTH") == "1" else 0
	var worst_step := 0.0
	var worst_ride := 0.0
	var top := 0.0
	var last := craft.global_position
	var last_tick := Engine.get_physics_frames()
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 7000:
		var t := float(Time.get_ticks_msec() - began) / 1000.0
		var lift := 1.0 if str(craft.def.drive) == "flyer" and t < 2.0 else 0.0
		var side := -0.5 if str(craft.def.domain) == "water" else 0.5
		if str(craft.def.drive) == "legs":
			lift = 1.0 if t > 2.6 and t < 3.4 else (-1.0 if t > 3.8 else 0.0)
		vehicles.scripted = Vector4(side if t > 2.5 and t < 4.0 else 0.0, 1.0 if t < 4.5 else 0.0, lift, 0.0)
		if not shots.is_empty() and shot < 4 and t > 0.3 + shot * 1.4:
			shot += 1
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(shots.path_join("%s_ride%d.png" % [kind + OS.get_environment("VEHICLE_TAG"), shot]))
		await physics_frame
		# Taking a picture can let several steps pass between two looks.
		var steps := maxi(1, Engine.get_physics_frames() - last_tick)
		last_tick = Engine.get_physics_frames()
		var motion := craft.global_position - last
		if motion.length() - craft.velocity.length() * steps / 60.0 > 1.5:
			print("JUMP at %.2f s: %.1f m in %d steps, %d ms, speed %.0f" % [t, motion.length(), steps, Time.get_ticks_msec() - began - int(t * 1000.0), craft.velocity.length()])
		last = craft.global_position
		worst_step = maxf(worst_step, motion.length() - craft.velocity.length() * steps / 60.0)
		worst_ride = maxf(worst_ride, me.global_position.distance_to(craft.seat_transform(craft.seat_of(me.owner_peer_id)).origin))
		top = maxf(top, craft.velocity.length())
	out["moved"] = from.distance_to(craft.global_position)
	out["worst_step"] = worst_step
	out["worst_ride"] = worst_ride
	out["top"] = top
	out["shots"] = vehicles.guns.drawn
	out["fps"] = Engine.get_frames_per_second()
	out["draws"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	out["triangles"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	vehicles.guns.scripted_fire = false
	vehicles.scripted = Vector4(0, 0, -1, 0)
	await create_timer(4.0 if str(craft.def.drive) != "flyer" else 9.0).timeout
	out["at"] = [craft.global_position.x, craft.global_position.y, craft.global_position.z]
	if _role == "ride":
		await create_timer(1.0).timeout
	for _i in 30:
		vehicles.request_leave.rpc_id(1)
		await create_timer(0.1).timeout
		if me.riding == null:
			break
	await create_timer(1.0).timeout
	out["out"] = me.riding == null and me.held_by == ""
	out["beside"] = me.global_position.distance_to(craft.global_position)
	_report(out)


## Drives the course named in VEHICLE_RACE the way a player would, with pictures on the way.
func _race(vehicles: Node, craft: Node3D) -> void:
	var course: Node3D
	for one: Node3D in get_nodes_in_group("race_course"):
		if str(one.course_id) == OS.get_environment("VEHICLE_RACE"):
			course = one
	var out := {"started": 0.0, "gates": 0, "finish": ""}
	var began := Time.get_ticks_msec()
	var shots := [0.5, 14.0, 26.0]
	while Time.get_ticks_msec() - began < 80000:
		var t := (Time.get_ticks_msec() - began) / 1000.0
		if out.started == 0.0 and course._next > 0:
			out.started = t
		out.gates = maxi(out.gates, course._next)
		if is_instance_valid(course._hud) and course._hud._done:
			out.finish = course._hud._clock.text + " | " + course._hud._line.text
			await _shot("race_end")
			await create_timer(2.0).timeout
			out["still_shown"] = is_instance_valid(course._hud) and course._hud._done
			break
		var goal: Vector3 = course.next_gate() - craft.global_position
		var off := wrapf(craft.yaw - atan2(-goal.x, -goal.z), -PI, PI)
		vehicles.scripted = Vector4(clampf(off * 2.5, -1.0, 1.0), 1.0 if absf(off) < 0.5 else 0.4, 0.0, 0.0)
		if t < 3.5 and str(craft.def.domain) == "water":
			vehicles.scripted = Vector4(0, 1, 0, 0) # clear of the pier first
		if not shots.is_empty() and t > shots[0]:
			shots.pop_front()
			await _shot("race_%d" % shots.size())
		await physics_frame
	out["took"] = (Time.get_ticks_msec() - began) / 1000.0
	_report(out)


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("VEHICLE_SHOTS").path_join(label + ".png"))


func _report(data: Dictionary) -> void:
	var file := FileAccess.open(OS.get_environment("VEHICLE_REPORT"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	await create_timer(2.5).timeout
	quit()
