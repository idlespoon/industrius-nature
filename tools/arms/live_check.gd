extends Node

## Plays the proving grounds by itself in a real window against a real server, and saves pictures.
## Used through --ui-capture <folder containing "arms">. The part after the last "_" picks what to do.

const Abilities = preload("res://game/combat/abilities.gd")

var p: CharacterBody3D
var dir := ""


func run(player: Node) -> void:
	p = player
	# Input goes to the server as in real play; only the mouse stays free.
	p.set_meta("live_check", true)
	dir = Session.ui_capture_dir
	DirAccess.make_dir_recursive_absolute(dir)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await wait(3.0)
	var jobs := dir.get_file().get_slice("arms_", 1)
	await call("_do_" + jobs)
	print("LIVE done ", jobs, " hp=", p._health.current, " shield=", p._kit.shield, " xp=", p.xp, " level=", p.level, " fps=", Engine.get_frames_per_second())
	get_tree().quit()


func wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func shot(file: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file + ".png"))


func pick(id: String) -> void:
	p._kit.request_dev_class.rpc_id(1, id)
	await wait(0.7)


func nearest() -> Node3D:
	var best: Node3D = null
	for node in get_tree().get_nodes_in_group("enemy"):
		if node.health.alive and (best == null or node.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = node
	return best


func look_at_point(point: Vector3) -> void:
	var rig := p.get_node("CameraRig") as Node3D
	var camera := rig.get_node("SpringArm3D/Camera3D") as Camera3D
	for i in 4:
		var way := (point - camera.global_position).normalized()
		var now := -camera.global_basis.z
		rig.rotation.y = wrapf(rig.rotation.y + angle_difference(atan2(-now.x, -now.z), atan2(-way.x, -way.z)), -PI, PI)
		rig.pitch = clampf(rig.pitch + asin(way.y) - asin(now.y), rig.min_pitch, rig.max_pitch)
		rig.get_node("SpringArm3D").rotation.x = rig.pitch


func track(sec: float, walk: String = "", keep: float = 9.0) -> void:
	var left := sec
	while left > 0.0:
		var foe := nearest()
		if foe:
			var body: Dictionary = foe.combat_body() if foe.has_method("combat_body") else {"low": foe.global_position, "high": foe.global_position + Vector3.UP * 1.4}
			look_at_point((body.low + body.high) * 0.5)
			if not walk.is_empty():
				if foe.global_position.distance_to(p.global_position) > keep:
					Input.action_press(walk)
				else:
					Input.action_release(walk)
		await get_tree().process_frame
		left -= get_process_delta_time()
	if not walk.is_empty():
		Input.action_release(walk)


func tap(action: String) -> void:
	# Timers resume after input was read this frame, so wait for the next one.
	await get_tree().process_frame
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)


func _do_look() -> void:
	p.get_node("LoadoutPanel").open("class")
	await wait(0.3)
	await shot("class")
	p.get_node("LoadoutPanel").close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for id: String in Abilities.CLASSES:
		await pick(id)
		look_at_point(p.global_position + Vector3(0, 0.6, -20))
		await wait(0.5)
		await shot("hold_" + id)
	p.get_node("LoadoutPanel").open("talents")
	await wait(0.3)
	await shot("talents")
	p.get_node("LoadoutPanel").open("armor")
	await wait(0.3)
	await shot("armor")


func _do_fight() -> void:
	for id: String in ["trooper", "umbral", "smith", "luminar", "builder"]:
		await pick(id)
		await track(2.5, "move_forward", 12.0 if id in ["trooper", "smith", "builder"] else 5.0)
		Input.action_press("attack")
		await track(0.5)
		await shot(id + "_attack")
		await track(1.2)
		Input.action_release("attack")
		for i in 3:
			await wait(0.4)
			tap("power_%d" % (i + 1))
			await track(0.22)
			await shot("%s_power%d" % [id, i + 1])
			await track(0.5)
		await track(0.4)
		await shot(id + "_after")


## The painted flashes, impacts and explosions, a few frames after they start.
func _do_fx() -> void:
	await pick("trooper")
	await track(2.0, "move_forward", 8.0)
	Input.action_press("attack")
	for i in 4:
		await track(0.21)
		await shot("fire%d" % i)
	Input.action_release("attack")
	var Fx := load("res://scenes/combat/combat_fx.gd")
	var ahead: Vector3 = p.global_position - (p.get_node("CameraRig") as Node3D).global_basis.z * 7.0
	look_at_point(ahead + Vector3.UP * 0.6)
	Fx.burst(p, ahead + Vector3.UP * 0.4, Color(1.0, 0.5, 0.15), 2.6)
	for i in 5:
		await shot("burst%d" % i)
		await wait([0.05, 0.12, 0.3, 0.6, 0.1][i])
	Fx.impact(p, ahead + Vector3.UP * 1.2, Color(0.2, 0.8, 1.0))
	await get_tree().process_frame
	await shot("impact")


func _do_fight2() -> void:
	for id: String in ["survivor", "medic"]:
		await pick(id)
		await track(2.3, "move_forward", 6.0)
		for i in 4:
			await wait(0.3)
			tap("power_%d" % (i + 1))
			await track(0.25)
			await shot("%s_power%d" % [id, i + 1])
			await track(0.6)


## A brand new character, exactly as the player first sees it.
func _do_new() -> void:
	await shot("start")
	p.get_node("LoadoutPanel").open("class")
	await wait(0.4)
	await shot("class")
	p.get_node("LoadoutPanel").open("talents")
	await wait(0.4)
	await shot("talents")
	p.get_node("LoadoutPanel").open("armor")
	await wait(0.4)
	await shot("gear")
	p.get_node("LoadoutPanel").close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await wait(9.0)
	await shot("later")


func _do_wait() -> void:
	await pick("scout")
	await wait(28.0)
	await shot("watching")


## Both hands on long guns while aiming, from the left side.
func _do_hold() -> void:
	await pick("trooper")
	for id: String in ["pulse_rifle", "scatter_cannon", "rail_lance", "ranger_carbine", "rime_rifle", "bulwark_repeater", "longreach_rifle", "tesla_carbine", "arc_crossbow", "hornet_launcher", "hunting_rifle", "pump_shotgun"]:
		p._kit.request_dev_weapon.rpc_id(1, id)
		await wait(0.5)
		look_at_point(p.global_position + Vector3(4, 1.4, 20))
		Input.action_press("attack")
		await wait(0.3)
		var own := get_viewport().get_camera_3d()
		var near := Camera3D.new()
		near.fov = 50.0
		add_child(near)
		var face: Vector3 = p._aim_forward()
		var hands: Vector3 = p.global_position + Vector3.UP * 1.4 + face * 0.45
		near.look_at_from_position(hands + face.rotated(Vector3.UP, PI * 0.5) * 1.5 + Vector3.UP * 0.1, hands)
		near.make_current()
		await wait(0.08)
		print("LIVE %s yaw %.2f visual %.2f shown %.2v aim_from_rig %.2v camera %.2v" % [id, p._yaw, p.get_node("Visual").rotation.y, p.get_node("Visual").global_basis.z, -own.global_basis.z, own.global_position - p.global_position])
		await shot(id)
		own.make_current()
		near.queue_free()
		Input.action_release("attack")


## Every gun from the modular pack in hand and firing, seen from the side.
func _do_guns() -> void:
	await pick("trooper")
	var Arsenal := load("res://game/combat/arsenal.gd")
	for id: String in Arsenal.WEAPONS:
		if not (Arsenal.WEAPONS[id] as Dictionary).has("modular"):
			continue
		p._kit.request_dev_weapon.rpc_id(1, id)
		await wait(0.6)
		look_at_point(p.global_position + Vector3(4, 1.4, 20))
		await wait(0.35)
		# A second camera close to the hands, then back to the player's own for the shot.
		var own := get_viewport().get_camera_3d()
		var near := Camera3D.new()
		near.fov = 50.0
		add_child(near)
		var face: Vector3 = (p.get_node("Visual") as Node3D).global_basis.z.normalized()
		var hands: Vector3 = p.global_position + Vector3.UP * 1.25 + face * 0.25
		near.look_at_from_position(hands + face.rotated(Vector3.UP, -PI * 0.5) * 1.7 + Vector3.UP * 0.15, hands)
		near.make_current()
		await wait(0.1)
		await shot(id + "_hold")
		own.make_current()
		near.queue_free()
		await wait(0.1)
		Input.action_press("attack")
		await wait(0.12)
		await shot(id + "_fire")
		Input.action_release("attack")
		await wait(0.2)


## The older tools and weapons with their new looks, idle and in use.
func _do_old() -> void:
	await pick("trooper")
	for id: String in ["hunting_bow", "pulse_pistol", "ranger_carbine", "rail_lance", "siphon_pistol", "bulwark_repeater"]:
		p._kit.request_dev_weapon.rpc_id(1, id)
		await wait(0.5)
		look_at_point(p.global_position + Vector3(4, 1.4, 20))
		await wait(0.4)
		for moment: String in ["idle", "use"]:
			var own := get_viewport().get_camera_3d()
			var near := Camera3D.new()
			near.fov = 50.0
			add_child(near)
			var face: Vector3 = p._aim_forward()
			var hands: Vector3 = p.global_position + Vector3.UP * 1.15 + face * 0.3
			near.look_at_from_position(hands + face.rotated(Vector3.UP, -PI * 0.3) * 2.1 + Vector3.UP * 0.2, hands)
			if moment == "use":
				p.request_attack.rpc_id(1, p._client_aim_point())
				await wait(0.25)
			near.make_current()
			await wait(0.08)
			await shot(id + "_" + moment)
			own.make_current()
			near.queue_free()
