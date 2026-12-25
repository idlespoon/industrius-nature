extends SceneTree

## Plays the game the way a new player would, starting in the start menu, and takes pictures.
## Run it through tests/newcomer.sh, which gives it an empty user folder. ROLE is host or guest.

var out := OS.get_environment("NEW_OUT")
var role := OS.get_environment("ROLE")
var parts := OS.get_environment("PARTS")
var port := OS.get_environment("NEW_PORT")
var lines := PackedStringArray()
var failed := 0
var fleet: Node
var me: Node3D
var view: Node
var frames: Array[float] = []
var _last_frame := 0
var shots := {}


func _initialize() -> void:
	process_frame.connect(_count_frame)
	if OS.has_environment("TRACE"):
		node_added.connect(_seen)
	_run()


func _count_frame() -> void:
	var now := Time.get_ticks_usec()
	if _last_frame > 0 and now - _last_frame > 400000 and OS.has_environment("TRACE"):
		say("  frame: process %d ms, physics %d ms, last node at %d ms (%s), pipelines %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, (_seen_at - _last_frame) / 1000, _seen_name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH)])
	if _last_frame > 0:
		frames.append((now - _last_frame) / 1000.0)
		if now - _last_frame > 400000:
			say("a freeze of %d ms" % ((now - _last_frame) / 1000))
	_last_frame = now


var _seen_at := 0
var _seen_name := ""

## Names what was being built when the game stood still.
func _seen(node: Node) -> void:
	var now := Time.get_ticks_usec()
	if maxi(_seen_at, _last_frame) > 0 and now - maxi(_seen_at, _last_frame) > 250000:
		say("  %d ms before %s, after %s" % [(now - maxi(_seen_at, _last_frame)) / 1000, node.get_path(), _seen_name if _seen_at > _last_frame else "the frame began"])
	_seen_at = now
	_seen_name = str(node.get_path())


func note(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + role + ": " + text)
	if not ok:
		failed += 1


func say(text: String) -> void:
	print("NOTE %s %.1fs: %s" % [role, Time.get_ticks_msec() / 1000.0, text])


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func until(check: Callable, seconds: float) -> bool:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < stop:
		if check.call():
			return true
		await process_frame
	return false


func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, role, label], 0.88)


## Frame times since the last call.
func speed(label: String) -> void:
	if frames.size() > 10:
		var sorted := frames.duplicate()
		sorted.sort()
		var sum := 0.0
		for ms in frames:
			sum += ms
		say("%s: %d fps, 1%% worst %.0f ms, longest %.0f ms, %d draw calls" % [label, int(1000.0 * frames.size() / sum), sorted[int(sorted.size() * 0.99)], sorted[-1], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	frames.clear()


func press(action: String, seconds := 0.08) -> void:
	if OS.has_environment("TRACE"):
		say("press " + action)
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await wait(seconds if down else 0.05)


func look(yaw: float, pitch := -0.15) -> void:
	var rig := me.get_node("CameraRig")
	rig.rotation.y = yaw
	rig.pitch = pitch
	rig.get_node("SpringArm3D").rotation.x = pitch


func walk_to(goal: Vector3, seconds := 15.0, near := 0.6) -> bool:
	var there := await until(func() -> bool:
		var away := goal - me.global_position
		away.y = 0
		look(atan2(-away.x, -away.z))
		Input.action_press("move_forward")
		return away.length() < near, seconds)
	Input.action_release("move_forward")
	return there


func find_prop(path: String) -> Node:
	for node in get_nodes_in_group("interactable"):
		if str(node.get_path()).ends_with(path):
			return node
	return null


func mine() -> Dictionary:
	return fleet.ship_of(root.get_node("Session").character_id)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	fleet = root.get_node("Fleet")
	await _join("Nova" if role == "host" else "Rook")
	if me != null:
		for part in parts.split(","):
			await call("part_" + part)
	print("DONE %s failed=%d" % [role, failed])
	quit(1 if failed else 0)


func _join(who: String) -> void:
	me = null
	if current_scene == null or current_scene.name != "Boot" or current_scene.get("_host") == null:
		change_scene_to_file("res://scenes/boot/boot.tscn")
	await until(func() -> bool: return current_scene != null and current_scene.get("_host") != null, 20.0)
	await wait(1.0)
	await shot("menu")
	var menu := current_scene
	menu._name.text = who
	menu._port.text = port
	var began := Time.get_ticks_msec()
	if role == "host":
		menu._host.pressed.emit()
	else:
		menu._address.text = "127.0.0.1"
		menu._connect.pressed.emit()
	var inside := await until(func() -> bool:
		me = fleet.player_of(root.multiplayer.get_unique_id()) if fleet.active else null
		return me != null and not mine().is_empty(), 90.0)
	note(inside, "joined from the menu in %.1f s, status %s" % [(Time.get_ticks_msec() - began) / 1000.0, menu._status.text if is_instance_valid(menu) else "gone"])
	if not inside:
		me = null
		await shot("stuck")
		return
	await wait(2.5)
	view = current_scene.get_node_or_null("SpaceView")
	frames.clear()


func part_aboard() -> void:
	note(not fleet.ship_at(me.global_position).is_empty(), "wakes up aboard a ship")
	await wait(1.0)
	await shot("aboard")
	speed("aboard")
	await press("inventory")
	await wait(0.6)
	note(me._ui.is_blocking(), "Tab opens the bag")
	await shot("bag")
	await press("inventory")
	await wait(0.2)
	note(not me._ui.is_blocking(), "Tab closes the bag")
	for key in ["quests", "skills", "class_menu", "craft_menu"]:
		await press(key)
		await wait(0.4)
		note(me._systems.visible, key + " opens a panel")
		await shot("panel_" + key)
		await press("ui_cancel")
		await wait(0.2)
		note(not me._systems.visible, "Esc closes it")
	await press("ui_cancel")
	await wait(0.3)
	note(me._menu.open, "Esc opens the menu")
	await press("ui_cancel")
	await wait(0.3)
	note(not me._menu.open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Esc closes it and the mouse steers again")
	await press("free_cursor")
	await wait(0.1)
	note(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Alt frees the pointer")
	await press("free_cursor")
	await press("chat")
	await wait(0.2)
	note(me._chat.open, "T opens chat")
	me._chat._entry.text_submitted.emit("hello from " + role)
	await wait(0.3)


func pieces_aboard() -> int:
	var count := 0
	for piece: Dictionary in root.get_node("Construction").piece_records():
		var at: Variant = piece.get("position", piece.get("pos"))
		var point: Vector3 = at if at is Vector3 else Vector3(at[0], at[1], at[2])
		if int(fleet.ship_at(point).get("slot", -1)) == int(mine().slot):
			count += 1
	return count


func part_furnish() -> void:
	var origin: Vector3 = fleet.origin(mine())
	note(await walk_to(origin + Vector3(0, 0, 4)), "walked into the bay")
	look(0.0, -0.5)
	await press("build")
	await wait(0.6)
	note(me._build.active, "B opens build mode")
	await shot("build")
	var before := pieces_aboard()
	var tried := PackedStringArray()
	for step in 4:
		await press("attack")
		if await until(func() -> bool: return pieces_aboard() > before, 1.5):
			break
		tried.append(str(me._build.last_error))
		look(0.35 * (step + 1), -0.5)
		await wait(0.3)
	note(pieces_aboard() > before, "a click places furniture, %d aboard, refused: %s, scrap left %d" % [pieces_aboard(), tried, me.inventory.count_def("scrap_metal")])
	await shot("furnished")
	await press("build")
	speed("in the bay")


func part_fly() -> void:
	var origin: Vector3 = fleet.origin(mine())
	await walk_to(origin + Vector3(0, 0, 0))
	note(await walk_to(origin + Vector3(0, 0, -10.0)), "walked to the cockpit")
	look(0.0, -0.1)
	await wait(0.4)
	note(me._focus != null and str(me._focus.name) == "PilotSeat", "the seat offers itself, focus is %s" % [me._focus])
	await shot("cockpit")
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == root.multiplayer.get_unique_id(), 3.0), "E takes the helm")
	await wait(1.0)
	await shot("helm")
	await press("jump")
	note(await until(func() -> bool: return mine().mode == "flying", 8.0), "Space launches")
	await wait(1.5)
	await shot("orbit")
	speed("launch and orbit")
	await press("star_map")
	await wait(0.6)
	note(view.map.visible, "M opens the star map")
	await shot("map")
	await press("ui_cancel")
	await wait(0.3)
	note(not view.map.visible, "Esc closes the star map")


func part_fight() -> void:
	fleet.combat.shot_fired.connect(func(_s: String, _a: Vector3, _b: Vector3, hostile: bool, hit: bool) -> void:
		shots[("raider " if hostile else "mine ") + ("hit" if hit else "miss")] = int(shots.get(("raider " if hostile else "mine ") + ("hit" if hit else "miss"), 0)) + 1)
	fleet.request_flight.rpc_id(1, "jump", "kestrel")
	note(await until(func() -> bool: return mine().system == "kestrel" and mine().mode == "flying", 12.0), "jumped to Kestrel Reach")
	fleet.request_flight.rpc_id(1, "course", "kestrel_belt")
	var foe := func() -> Dictionary:
		var best := {}
		for id: int in fleet.combat.raiders:
			var raider: Dictionary = fleet.combat.raiders[id]
			if str(raider.system) == "kestrel" and (best.is_empty() or raider.pos.distance_to(mine().pos) < best.pos.distance_to(mine().pos)):
				best = raider
		return best
	note(await until(func() -> bool: return not foe.call().is_empty() and foe.call().pos.distance_to(mine().pos) < 1300.0, 40.0), "raiders come within range")
	fleet.request_flight.rpc_id(1, "stop", "")
	var money: int = me.credits
	var low: float = mine().shield
	var began := Time.get_ticks_msec()
	var pictured := false
	var told := 0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var deadline := began + 45000
	while Time.get_ticks_msec() < deadline and me.credits == money and mine().mode == "flying":
		var target: Dictionary = foe.call()
		if target.is_empty():
			await process_frame
			continue
		var way: Vector3 = mine().rot.inverse() * (target.pos - mine().pos)
		var aim := way.normalized()
		# The same input path as the mouse: right is +x, up is -y.
		var steer := Vector2(atan2(aim.x, -aim.z), -atan2(aim.y, Vector2(aim.x, aim.z).length()))
		view._stick = (steer * 1.6).limit_length(1.0)
		Input.action_press("attack")
		low = minf(low, mine().shield)
		if Time.get_ticks_msec() > told:
			told = Time.get_ticks_msec() + 3000
			say("raider %.0f m away, %.0f degrees off, health %.0f, my speed %.0f" % [way.length(), rad_to_deg(aim.angle_to(Vector3.FORWARD)), target.get("hp", -1.0), mine().speed])
		if not pictured and way.length() < 700.0 and aim.z < -0.9:
			pictured = true
			await shot("fight")
		await process_frame
	Input.action_release("attack")
	view._stick = Vector2.ZERO
	say(str(shots))
	say("fight lasted %.0f s, shield low %.0f, hull %.0f, credits %d to %d" % [(Time.get_ticks_msec() - began) / 1000.0, low, mine().hp, money, me.credits])
	note(me.credits > money, "shot down a raider and got the bounty")
	await shot("after_fight")
	speed("space combat")


func part_land() -> void:
	var goal := "meridian" if str(mine().system) == "kestrel" else "cinder"
	fleet.request_flight.rpc_id(1, "course", goal)
	note(await until(func() -> bool: return fleet.landable(mine()) == goal, 60.0), "autopilot reached " + goal)
	var key := InputEventKey.new()
	key.keycode = KEY_L
	key.physical_keycode = KEY_L
	key.pressed = true
	Input.parse_input_event(key)
	note(await until(func() -> bool: return mine().mode == "docked", 12.0), "L lands")
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	await wait(1.0)
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == 0, 3.0), "E leaves the seat")
	await part_outside()


func part_outside() -> void:
	var origin: Vector3 = fleet.origin(mine())
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await walk_to(origin + Vector3(0, 0, 0))
	note(await walk_to(lock.global_position + Vector3(0, 0, -2.0), 20.0), "walked to the airlock")
	look(PI, 0.0)
	await wait(0.4)
	await shot("airlock")
	note(me._focus != null and str(me._focus.name) == "Airlock", "the airlock offers itself, focus is %s" % [me._focus])
	await press("interact")
	note(await until(func() -> bool: return me.global_position.y < 1500.0, 4.0), "E steps outside")
	await wait(2.0)
	await shot("outside_%s" % mine().site)
	speed("arriving at %s" % mine().site)
	for i in 4:
		look(me.get_node("CameraRig").rotation.y + PI * 0.5)
		await wait(0.7)
		await shot("outside_%s_%d" % [mine().site, i])
	speed("standing at %s" % mine().site)
	note(me.global_position.y > -50.0, "stands on the ground at %s" % me.global_position)


## The guest walks up to the host's ship on the same landing field, boards it and looks around.
func part_visit() -> void:
	var host: Dictionary = {}
	for slot: int in fleet.ships:
		if str(fleet.ships[slot].owner) != str(mine().owner):
			host = fleet.ships[slot]
	note(not host.is_empty(), "sees another player's ship on the list")
	if host.is_empty():
		return
	note(str(host.site) == str(mine().site) and host.mode == "docked", "the other ship is parked on the same field")
	var hatch := find_prop("Hull_%d/Hatch" % int(host.slot)) as Node3D
	var start := me.global_position
	await walk_to(hatch.global_position + Vector3(0, 0, 9), 25.0, 1.5)
	note(await walk_to(hatch.global_position + Vector3(0, 0, 2.2), 12.0, 0.8), "walked %.0f m to its hatch" % start.distance_to(me.global_position))
	var away := hatch.global_position - me.global_position
	look(atan2(-away.x, -away.z), 0.0)
	await wait(0.4)
	await shot("hatch")
	await press("interact")
	note(await until(func() -> bool: return int(fleet.ship_at(me.global_position).get("slot", -1)) == int(host.slot), 4.0), "boarded the other player's ship")
	await wait(1.0)
	await shot("visiting")


func part_players() -> void:
	note(get_nodes_in_group("player").size() >= 2, "both players are in the world")
	await shot("players")


## Leaves and comes back: the ship, bag and money must be as they were.
func part_return() -> void:
	var before := _state()
	say("before leaving " + str(before))
	me._menu._disconnect()
	await wait(3.0)
	await _join("Nova" if role == "host" else "Rook")
	if me == null:
		return
	await wait(1.0)
	var after := _state()
	say("after returning " + str(after))
	for key: String in before:
		note(str(before[key]) == str(after[key]), "%s kept: %s, was %s" % [key, after[key], before[key]])
	await shot("returned")


func _state() -> Dictionary:
	var pieces := pieces_aboard()
	var bag := {}
	for uid: String in me.inventory.items:
		var item: ItemInstance = me.inventory.items[uid].item
		bag[item.def_id] = int(bag.get(item.def_id, 0)) + item.quantity
	var data := mine()
	return {"furniture": pieces, "character": root.get_node("Session").character_id, "bag": bag, "credits": me.credits, "level": me.level, "ship": data.name, "system": data.system, "site": data.site, "hull": int(data.hp), "fuel": int(data.fuel)}


func part_wait() -> void:
	await wait(float(OS.get_environment("HOLD")) if not OS.get_environment("HOLD").is_empty() else 20.0)
