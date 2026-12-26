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
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(file + ".png"))


func pick(id: String) -> void:
	p._kit.request_dev_class.rpc_id(1, id)
	await wait(0.7)


func nearest() -> Node3D:
	var best: Node3D = null
	if not is_inside_tree():
		return null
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
	for id: String in ["basic_melee", "iron_blade", "nail_bat"]:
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


## Left click in the middle of a control, as a player would.
func click(target: Control) -> void:
	var at := target.get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		get_viewport().push_input(event, true)
		await get_tree().process_frame
	await wait(0.6)


## The picture button on the gear row with this name.
func pick_gear(def_name: String) -> void:
	for node in p.find_children("*", "Label", true, false):
		if node.is_visible_in_tree() and (node as Label).text.contains(def_name) and node.get_parent().get_index() == 1:
			await click(node.get_parent().get_parent().get_child(0))
			return
	print("CLICK picture of ", def_name, " MISSING")


## The first enabled button that shows this text, on itself or on a label inside.
func button_with(text: String) -> Button:
	for node in p.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree() or button.disabled or button.is_queued_for_deletion():
			continue
		if button.text.begins_with(text):
			return button
		for label in button.find_children("*", "Label", true, false):
			if (label as Label).text.begins_with(text):
				return button
	return null


func press(text: String) -> void:
	var button := button_with(text)
	print("CLICK ", text, "" if button else " MISSING")
	if button:
		await click(button)


## Talents, power training, upgrades and salvage through the real panel. Needs SERVER=tests/growth_server.gd.
func _do_grow() -> void:
	await pick("trooper")
	await wait(1.5)
	tap("class_menu")
	await wait(0.6)
	await shot("1_class")
	await press("Improve")
	await shot("2_trained")
	await press("Talents")
	await shot("3_talents")
	var names := []
	for tree: Dictionary in load("res://game/combat/talents.gd").TREES.values():
		names.append(str(tree.talents.values()[0].name))
	for title: String in [names[0], names[0], names[1], names[2], names[3]]:
		await press(title)
	await shot("4_spent")
	await press("Gear")
	await shot("5_gear")
	for pair: Array in [["vector_pistol", "Upgrade"], ["ranger_carbine", "Take apart"]]:
		await pick_gear(Items.catalog().get_def(pair[0]).display_name)
		await shot("6_picked_" + pair[0])
		await press(pair[1])
		await press("Upgrade" if pair[1] == "Upgrade" else "Yes, take it apart")
		await shot("7_done_" + pair[0])
	await press("Talents")
	await press("Reset talents")
	await shot("8_reset")
	await press("Close")
	await shot("9_closed")


## Every class page, for the power symbols.
func _do_glyphs() -> void:
	await wait(1.0)
	for id: String in Abilities.CLASSES:
		await pick(id)
		p.get_node("CombatControl").panel.open("class") if p.has_node("CombatControl") else tap("class_menu")
		await wait(0.4)
		await shot(id)
		p.get_node("CombatControl").panel.close_panel() if p.has_node("CombatControl") else tap("class_menu")
		await wait(0.3)


## Two players side by side: a trooper shoots the nearest enemy while a medic stays close and heals.
func _do_duoa() -> void:
	await _duo("trooper")


func _do_duob() -> void:
	await _duo("medic")


func _duo(id: String) -> void:
	await pick(id)
	await wait(4.0)
	var mate: Node3D = null
	for node in get_tree().get_nodes_in_group("player"):
		if node != p:
			mate = node
	print("DUO ", id, " sees mate=", mate != null, " look=", mate.gear_look if mate else "", " holds=", mate.held_def if mate else "")
	var lowest := 999.0
	for i in 12:
		await track(0.6, "move_forward", 9.0)
		Input.action_press("attack")
		await track(1.2)
		Input.action_release("attack")
		if mate and is_instance_valid(mate):
			lowest = minf(lowest, mate._health.current)
		if i % 3 == 1:
			tap("power_1")
			await track(0.3)
			await shot("%s_power_%d" % [id, i])
		elif i % 3 == 2:
			tap("power_2")
			await track(0.4)
			await shot("%s_fight_%d" % [id, i])
	if mate and is_instance_valid(mate):
		look_at_point(mate.global_position + Vector3.UP)
		await wait(0.3)
		await shot(id + "_mate")
	print("DUO ", id, " xp=", p.xp, " hp=", p._health.current, " mate lowest hp seen=", lowest)


## Fights what tests/boss_server.gd sends us to. Walks sideways, runs out of warning rings a third of a second
## after they show, keeps the distance its weapon needs, uses every power and heals when hurt. CLASS picks who fights.
func _do_boss() -> void:
	await pick(OS.get_environment("CLASS") if OS.get_environment("CLASS") != "" else "trooper")
	while nearest() == null or nearest().global_position.distance_to(p.global_position) > 40.0:
		await wait(0.2)
	await wait(1.0)
	await shot("start")
	var began := Time.get_ticks_msec()
	var next_power := 0.0
	var next_heal := 0.0
	var side := 1.0
	var turn_at := 0.0
	var power := 0
	var pictures := 0
	while is_inside_tree() and p.is_alive() and nearest() != null:
		var now := (Time.get_ticks_msec() - began) / 1000.0
		if now > 200.0:
			break
		var foe := nearest()
		var away := foe.global_position - p.global_position
		away.y = 0.0
		var body: Dictionary = foe.combat_body() if foe.has_method("combat_body") else {"low": foe.global_position, "high": foe.global_position + Vector3.UP * 1.4, "radius": 0.4}
		look_at_point((body.low + body.high) * 0.5)
		var blade: bool = str(p._kit.held().get("kind", "")) == "blade"
		var gap := away.length() - float(body.radius)
		if now > turn_at:
			turn_at = now + randf_range(1.2, 2.6)
			side = -side
		var wish := away.normalized().cross(Vector3.UP) * side * (0.4 if blade else 1.0)
		if gap > (1.2 if blade else 15.0):
			wish += away.normalized()
		elif gap < (0.3 if blade else 9.0):
			wish -= away.normalized()
		var flee := false
		for node in get_tree().get_nodes_in_group("enemy"):
			for ring: Dictionary in node.get("rings") if node.get("rings") != null else []:
				if Time.get_ticks_msec() > ring.lands or Time.get_ticks_msec() < ring.shown + 330:
					continue
				var off: Vector3 = p.global_position - ring.at
				off.y = 0.0
				if off.length() < ring.size + 0.6:
					wish = off.normalized() if off.length() > 0.3 else away.normalized().cross(Vector3.UP)
					flee = true
		_steer(wish, flee)
		if not blade and p.magazine <= 0 and p.inventory.count_def(p._equipped_def().ammo_def if p._equipped_def() else "") <= 0:
			# Out of ammunition: take the second weapon.
			tap("hotbar_2")
			await wait(0.5)
		if not Input.is_action_pressed("attack"):
			Input.action_press("attack")
		if now > next_power:
			next_power = now + 1.3
			power = power % 4 + 1
			tap("power_%d" % power)
		if p._health.current < p._health.max_health * 0.5 and now > next_heal and p.inventory.count_def("med_gel") > 0:
			next_heal = now + 8.0
			await _heal()
		if pictures < 4 and now > 4.0 + pictures * 9.0:
			pictures += 1
			await shot("fight_%d" % pictures)
		await get_tree().process_frame
	_steer(Vector3.ZERO, false)
	Input.action_release("attack")
	await shot("end")
	if OS.has_environment("DIE"):
		await _come_back()
	await wait(1.0)


## Holds the movement keys that come closest to a direction on the ground.
func _steer(wish: Vector3, run: bool) -> void:
	var face: Vector3 = p._aim_forward()
	var ahead := wish.dot(Vector3(face.x, 0, face.z).normalized())
	var right := wish.dot(Vector3(-face.z, 0, face.x).normalized())
	for pair in [["move_forward", ahead > 0.35], ["move_back", ahead < -0.35], ["move_right", right > 0.35], ["move_left", right < -0.35], ["sprint", run]]:
		if pair[1] and not Input.is_action_pressed(pair[0]):
			Input.action_press(pair[0])
		elif not pair[1] and Input.is_action_pressed(pair[0]):
			Input.action_release(pair[0])


## Takes out the med gel, uses it and goes back to the first weapon.
func _heal() -> void:
	Input.action_release("attack")
	tap("hotbar_3")
	await wait(0.35)
	tap("attack")
	await wait(0.5)
	tap("hotbar_1")
	await wait(0.3)


## One picture from a camera beside the player, with the interface hidden.
func portrait(file: String, turn: float = 0.75, far: float = 2.6) -> void:
	var own := get_viewport().get_camera_3d()
	var near := Camera3D.new()
	near.fov = 50.0
	add_child(near)
	var middle := p.global_position + Vector3.UP * 1.0
	var face: Vector3 = p._aim_forward()
	face = Vector3(face.x, 0, face.z).normalized()
	near.look_at_from_position(middle + face.rotated(Vector3.UP, -turn) * far + Vector3.UP * 0.35, middle)
	near.make_current()
	var hidden := []
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if layer.visible:
			hidden.append(layer)
			layer.visible = false
	await get_tree().process_frame
	await shot(file)
	for layer in hidden:
		layer.visible = true
	own.make_current()
	near.queue_free()


## Pictures to show how far things are: a fight on a planet, some classes up close, and the pages.
func _do_show() -> void:
	await pick("trooper")
	while nearest() == null or nearest().global_position.distance_to(p.global_position) > 40.0:
		await wait(0.2)
	Input.action_press("attack")
	await track(1.2)
	await shot("fight_1")
	await track(0.4)
	tap("power_2")
	await track(0.35)
	await shot("fight_2")
	await track(0.5)
	await shot("fight_3")
	await portrait("gun_1")
	await track(0.4)
	Input.action_release("attack")
	for id: String in ["umbral", "luminar", "vanguard", "ghost", "medic"]:
		await pick(id)
		await track(1.0, "move_forward", 3.0)
		await portrait("hold_" + id)
		Input.action_press("attack")
		await track(0.35)
		await portrait("use_" + id)
		await shot("own_" + id)
		Input.action_release("attack")
		tap("power_2")
		await track(0.25)
		await shot("power_" + id)
	for page: String in ["class", "talents", "armor"]:
		p.get_node("LoadoutPanel").open(page)
		await wait(0.5)
		await shot("page_" + page)


## Pictures of the elite traits and the creatures by day and night, and of the two forms on the class page.
func _do_elites() -> void:
	const Robot = preload("res://scenes/enemies/robot.gd")
	await pick("umbral")
	var face: Vector3 = p._aim_forward()
	face = Vector3(face.x, 0, face.z).normalized()
	var across := face.cross(Vector3.UP)
	var row := [["strider", "swift"], ["raptor", "armored"], ["shellback", "volatile"], ["gnasher", "leeching"], ["raider", "warding"], ["drifter_moth", ""], ["gnasher", ""], ["skitter", ""], ["brood_giant", ""]]
	for i in row.size():
		var foe := Robot.new()
		foe.name = "Model%d" % i
		foe.kind_id = row[i][0]
		foe.trait_id = row[i][1]
		foe.rank_id = "elite" if not str(row[i][1]).is_empty() else "normal"
		foe.position = p.global_position + face * (9.0 if i < 5 else 14.0) + across * ((i - 2) * 3.4 if i < 5 else (i - 6.5) * 4.0)
		foe.rotation.y = p._yaw + PI
		get_tree().current_scene.add_child(foe)
		foe.set_physics_process(false)
	look_at_point(p.global_position + face * 11.0 + Vector3.UP * 1.0)
	await wait(1.5)
	await shot("day")
	for light in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		light.light_energy *= 0.04
	for sky in get_tree().root.find_children("*", "WorldEnvironment", true, false):
		sky.environment.background_energy_multiplier = 0.03
		sky.environment.ambient_light_energy *= 0.08
	await wait(0.6)
	await shot("night")
	for i in 2:
		p._kit.request_train_power.rpc_id(1, 0)
		await wait(0.3)
	p.get_node("LoadoutPanel").open("class")
	await wait(0.5)
	await shot("forms")
	p._kit.request_power_form.rpc_id(1, 0, 2)
	await wait(0.8)
	await shot("forms_chosen")
	print("LIVE form ", p._kit.power_forms, " ranks ", p._kit.power_ranks)


## The server kills the player after the fight. Says whether they stand up again and can walk and fight.
func _come_back() -> void:
	for i in 300:
		if not p.is_alive():
			break
		await wait(0.1)
	print("LIVE died: ", not p.is_alive(), " at ", p.global_position)
	for i in 100:
		if p.is_alive():
			break
		await wait(0.1)
	await wait(1.5)
	var from: Vector3 = p.global_position
	print("LIVE back: alive ", p.is_alive(), " health ", p._health.current, " at ", from, " on the ground ", p.is_on_floor(), " holds ", p.held_def)
	Input.action_press("move_forward")
	await wait(1.5)
	Input.action_release("move_forward")
	var rounds: int = p.magazine
	var step: int = p._kit.fight.step
	Input.action_press("attack")
	await wait(1.2)
	Input.action_release("attack")
	print("LIVE after coming back: walked %.1f m, rounds %d to %d, action %s, step %d to %d" % [from.distance_to(p.global_position), rounds, p.magazine, p._action_clip, step, p._kit.fight.step])
