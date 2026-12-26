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
var keep_frames := false # the stall meter wants those of joining as well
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
			say("a freeze of %d ms%s" % [(now - _last_frame) / 1000, ", at %s" % me.global_position if me != null else ""])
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
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var began := Time.get_ticks_msec()
	var picture := root.get_texture().get_image()
	if Time.get_ticks_msec() - began > 200:
		say("  the test took %d ms to copy the picture %s" % [Time.get_ticks_msec() - began, label])
	# The disk can take seconds. On its own thread that does not look like a stop of the game.
	WorkerThreadPool.add_task(func() -> void:
		var writing := Time.get_ticks_msec()
		picture.save_jpg("%s/%s_%s.jpg" % [out, role, label], 0.88)
		if Time.get_ticks_msec() - writing > 400:
			print("NOTE writing %s took %d ms" % [label, Time.get_ticks_msec() - writing]))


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
	await _join("Nova" if role == "host" else OS.get_environment("GUEST_NAME") if OS.has_environment("GUEST_NAME") else "Rook")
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
	for button: Button in root.find_children("*", "Button", true, false):
		if button.text == "Credits":
			button.pressed.emit()
			await wait(0.4)
			await shot("credits")
			current_scene._show_page("")
	var menu := current_scene
	menu._name.text = who
	menu._port.text = port
	var began := Time.get_ticks_msec()
	if role == "host":
		menu._host.pressed.emit()
	else:
		menu._address.text = OS.get_environment("JOIN_ADDRESS") if OS.has_environment("JOIN_ADDRESS") else "127.0.0.1"
		menu._connect.pressed.emit()
	var inside := await until(func() -> bool:
		me = fleet.player_of(root.multiplayer.get_unique_id()) if fleet.active else null
		return me != null and not mine().is_empty(), float(OS.get_environment("JOIN_WAIT")) if OS.has_environment("JOIN_WAIT") else 90.0)
	note(inside, "joined from the menu in %.1f s, status %s" % [(Time.get_ticks_msec() - began) / 1000.0, menu._status.text if is_instance_valid(menu) else "gone"])
	if not inside:
		me = null
		await shot("stuck")
		return
	await wait(2.5)
	await pick_class()
	view = current_scene.get_node_or_null("SpaceView")
	if not keep_frames:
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
		note(me._systems.visible or key in ["class_menu", "skills"] and button_with("Talents") != null, key + " opens a panel")
		await shot("panel_" + key)
		await press("ui_cancel")
		await wait(0.2)
		note(not me._systems.visible, "Esc closes it")
	await press("ui_cancel")
	await wait(0.3)
	note(me._menu.open, "Esc opens the menu")
	await press("ui_cancel")
	await wait(0.3)
	note(not me._menu.open and root.get_node("Session").steering(), "Esc closes it and the mouse steers again")
	await press("free_cursor")
	await wait(0.1)
	note(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Alt frees the pointer")
	await press("free_cursor")
	await press("chat")
	await wait(0.2)
	note(me._chat.open, "T opens chat")
	me._chat._entry.text_submitted.emit("hello from " + role)
	await wait(0.3)


## Free building must be off for a friend (CHEATS=no) and on for somebody at the server's own computer (CHEATS=yes).
func part_cheat() -> void:
	me.request_dev_cheat.rpc_id(1)
	await wait(1.5)
	note(me.dev_cheat == (OS.get_environment("CHEATS") == "yes"), "free building is %s from %s: %s" % ["on" if me.dev_cheat else "off", OS.get_environment("JOIN_ADDRESS"), me._hud._toast.text if me._hud != null else ""])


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
	look(1.1, -0.5) # Beside the walkway, so the way to the cockpit stays open.
	await wait(0.3)
	await shot("build")
	var before := pieces_aboard()
	var tried := PackedStringArray()
	for step in 4:
		await press("attack")
		if await until(func() -> bool: return pieces_aboard() > before, 1.5):
			break
		tried.append(str(me._build.last_error))
		look(1.1 + 0.35 * (step + 1), -0.5)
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
	note(await until(func() -> bool: return mine().mode == "flying", 20.0), "Space launches")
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
	note(await until(func() -> bool: return fleet.landable(mine()) == goal, 240.0), "autopilot reached " + goal)
	var key := InputEventKey.new()
	key.keycode = KEY_L
	key.physical_keycode = KEY_L
	key.pressed = true
	Input.parse_input_event(key)
	note(await until(func() -> bool: return mine().mode == "docked", 40.0), "L lands")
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
	await walk_to(hatch.global_position + Vector3(0, 0, 9), 60.0, 1.5)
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
	await wait(float(OS.get_environment("STAYS")) if OS.has_environment("STAYS") else 3.0)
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


# --- the story, played on foot -------------------------------------------------------------------

func journal() -> Node:
	return root.get_node("Journal")


func quest_state(id: String) -> String:
	if journal().mine.get("done", {}).has(id):
		return "done"
	return "active" if journal().mine.get("active", {}).has(id) else "none"


func tap(code: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
		await wait(0.06)


## Walks like a person who cannot see the map: round whatever blocks the way.
func go(goal: Vector3, near := 1.6, seconds := 40.0) -> bool:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	var side := 1.0
	while Time.get_ticks_msec() < stop:
		var from := me.global_position
		if await walk_to(goal, 1.2, near):
			return true
		if from.distance_to(me.global_position) < 1.2:
			# Stuck: step back and round, a little further each time.
			var away := (goal - me.global_position).normalized()
			var beside := Vector3(-away.z, 0, away.x) * side * 4.0 - away * 1.5
			side = -side * 1.3
			if absf(side) > 3.0:
				side = 1.0
			await press("jump")
			await walk_to(me.global_position + beside * 1.6, 2.0, 0.5)
	return false


## Picks an answer in a conversation with its number key.
func choose(words: String) -> bool:
	var panel: Node = me._dialogue
	var choices: Array = panel._visible_choices()
	for i in choices.size():
		if str(choices[i].label).begins_with(words) or str(choices[i].get("tag", "")).begins_with(words):
			await tap(KEY_1 + i)
			await wait(0.5)
			return true
	say("no answer starts with '%s', only %s" % [words, choices.map(func(c: Dictionary) -> String: return str(c.label))])
	return false


## Esc, but only when there is something to close.
func leave_talk() -> void:
	if me._dialogue.visible or me._ui.is_blocking():
		await press("ui_cancel")
		await wait(0.3)


func talk_to(id: String) -> bool:
	for npc in get_nodes_in_group("town_npc"):
		if str(npc.npc_id) != id:
			continue
		await go(npc.global_position, 2.0, 80.0)
		var way: Vector3 = npc.global_position - me.global_position
		look(atan2(-way.x, -way.z), 0.0)
		await wait(0.4)
		if me._focus == null:
			say("no prompt in front of %s from %.1f m" % [id, way.length()])
			await shot("no_prompt_" + id)
		var asked := Time.get_ticks_msec()
		await press("interact")
		var answered := await until(func() -> bool: return me._dialogue.visible, 15.0)
		var link: ENetPacketPeer = root.multiplayer.multiplayer_peer.get_peer(1)
		say("%s answered %s after %.1f s, round trip %d ms" % [id, answered, (Time.get_ticks_msec() - asked) / 1000.0, link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) if link else -1])
		return answered
	say("nobody called " + id)
	return false


## Finds the nearest thing that gives this material and works it until there is enough.
func gather(def_id: String, tool_slot: String, need: int, seconds := 90.0) -> bool:
	var data := root.get_node("GameData")
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	var useless := []
	await press(tool_slot)
	await wait(0.4)
	while me.inventory.count_def(def_id) < need and Time.get_ticks_msec() < stop:
		var best: Node3D = null
		for node: Node3D in get_nodes_in_group("resource_node"):
			var def: Variant = data.get_resource(node.resource_id)
			if node.depleted or def == null or def.yield_def_id != def_id or useless.has(node):
				continue
			if best == null or node.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position):
				best = node
		if best == null:
			say("nothing left that gives " + def_id)
			return false
		if not await go(best.global_position, 2.0, 40.0):
			say("could not reach %s at %s from %s" % [best.resource_id, best.global_position, me.global_position])
			useless.append(best)
			continue
		var misses := 0
		while is_instance_valid(best) and not best.depleted and me.inventory.count_def(def_id) < need and misses < 3:
			var had: int = me.inventory.count_def(def_id)
			await press("attack")
			if not await until(func() -> bool: return me.inventory.count_def(def_id) > had or best.depleted, 4.5):
				misses += 1
		if misses >= 3:
			say("%s at %.1f m did not answer, prompt '%s'" % [best.resource_id, best.global_position.distance_to(me.global_position), me._focus.prompt_text if me._focus else "none"])
			await shot("no_harvest_" + def_id)
			useless.append(best)
	return me.inventory.count_def(def_id) >= need


## Puts the ingredients in, starts the recipe and takes the result, through the station's own window.
func craft(path: String, recipe: String, inputs: Dictionary, result: String, times := 1) -> bool:
	var station := find_prop(path) as Node3D
	if not me._ui.is_blocking():
		await go(station.global_position + station.global_basis.z.normalized() * 1.9, 0.7, 60.0)
		var way := station.global_position - me.global_position
		look(atan2(-way.x, -way.z), -0.1)
		await wait(0.4)
		await press("interact")
		if not await until(func() -> bool: return me._ui.is_blocking(), 3.0):
			say("%s did not open, focus %s" % [path, me._focus])
			await shot("no_station")
			return false
		await wait(0.4)
	var panel: Node = find_child_with(me, "_start_recipe")
	for def_id: String in inputs:
		for uid: String in me.inventory.items.keys():
			if me.inventory.items[uid].item.def_id == def_id:
				panel._quick("bag", uid, int(inputs[def_id]) * times)
				break
		await wait(0.4)
	await shot("station_" + recipe)
	var had: int = me.inventory.count_def(result)
	for i in times:
		panel._start_recipe(recipe)
		await wait(0.3)
	var stop := Time.get_ticks_msec() + 45000
	while me.inventory.count_def(result) < had + times and Time.get_ticks_msec() < stop:
		for uid: String in station.output_inventory.items.keys():
			panel._quick("output", uid)
		await wait(0.5)
	return me.inventory.count_def(result) >= had + times


func find_child_with(parent: Node, method: String) -> Node:
	for child in parent.get_children():
		if child.has_method(method):
			return child
		var deeper := find_child_with(child, method)
		if deeper != null:
			return deeper
	return null


func part_story() -> void:
	var began := Time.get_ticks_msec()
	var origin: Vector3 = fleet.origin(mine())
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await go(origin, 1.0)
	await go(lock.global_position + Vector3(0, 0, -2.0), 0.7)
	look(PI, 0.0)
	await wait(0.4)
	await press("interact")
	note(await until(func() -> bool: return me.global_position.y < 1500.0, 4.0), "left the ship")
	await wait(1.5)
	await shot("valley")
	note(await talk_to("quartermaster"), "found Mara and she answers, %.0f s after leaving bed" % ((Time.get_ticks_msec() - began) / 1000.0))
	await shot("mara")
	await choose("Finish: ")
	note(quest_state("wake_up") == "done", "handed in the first quest")
	await shot("mara_paid")
	await choose("Back")
	await choose("Job: ")
	await shot("mara_offer")
	await choose("I will do it")
	note(quest_state("honest_work") == "active", "took Honest Work")
	await leave_talk()
	await wait(0.3)
	note(not me._dialogue.visible and root.get_node("Session").steering(), "Esc ends the conversation")
	note(await gather("wood", "hotbar_3", 12), "chopped wood, have %d" % me.inventory.count_def("wood"))
	await shot("after_wood")
	note(await gather("stone", "hotbar_4", 6), "mined stone, have %d" % me.inventory.count_def("stone"))
	note(await gather("iron_ore", "hotbar_4", 8), "mined iron ore, have %d" % me.inventory.count_def("iron_ore"))
	await shot("after_ore")
	say("gathering done after %.0f s" % ((Time.get_ticks_msec() - began) / 1000.0))


func part_forge() -> void:
	note(await craft("Furnace", "furnace_charcoal", {"wood": 2}, "charcoal", 5), "burnt charcoal, have %d" % me.inventory.count_def("charcoal"))
	note(await craft("Furnace", "furnace_iron_ingot", {"iron_ore": 2, "charcoal": 1}, "iron_ingot", 3), "smelted iron, have %d" % me.inventory.count_def("iron_ingot"))
	await leave_talk()
	await wait(0.3)
	note(await craft("Workbench", "bench_iron_plate", {"iron_ingot": 2}, "iron_plate"), "pressed an iron plate")
	await leave_talk()
	await wait(0.3)
	note(await talk_to("quartermaster"), "back at Mara")
	await choose("Finish: ")
	note(quest_state("honest_work") == "done", "finished Honest Work, level %d, %d credits" % [me.level, me.credits])
	await shot("honest_done")
	await leave_talk()


func part_station() -> void:
	note(await talk_to("surveyor"), "found Bram")
	await shot("bram")
	await choose("Job: ")
	await choose("I will do it")
	note(quest_state("dead_station") == "active", "took The Dead Station")
	await leave_talk()
	var road := [Vector2(2, 60), Vector2(0, 40), Vector2(0, 20), Vector2(-7, 6), Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57), Vector2(-1.5, -69), Vector2(0, -80), Vector2(0, -92), Vector2(3.5, -101), Vector2(2.5, -111), Vector2(-0.5, -120), Vector2(0, -128), Vector2(0, -134)]
	if not await follow(road, 3.0):
		note(false, "walked the road to the dead station")
		return
	note(true, "walked the road to the dead station")
	await shot("dead_station")
	await follow([Vector2(0, -141), Vector2(0, -146.5)], 1.0)
	note(await use_spot("Station log", Vector2(-1.6, -149.2), Vector2(0, -149.2)), "read the station log")
	await shot("station_log")
	note(me._dialogue.visible, "the log opens as a note")
	await follow([Vector2(7, -152), Vector2(10.4, -152)], 0.8)
	note(await use_spot("Relay control", Vector2(12, -153.2), Vector2(12, -151.6)), "read the relay control screen")
	note(me._dialogue.visible, "the control screen opens as a note")
	await shot("station_order")
	await leave_talk()
	await follow([Vector2(10.4, -152), Vector2(7, -152), Vector2(-7, -156), Vector2(-10.4, -156)], 0.8)
	note(await use_spot("dark glass", Vector2(-13.4, -157), Vector2(-12, -156)), "took the shard of dark glass")
	await shot("station_shard")
	await leave_talk()
	say("journal %s" % [journal().mine.get("active", {}).get("dead_station")])
	speed("the dead station")
	await follow([Vector2(-10.4, -156), Vector2(-7, -156), Vector2(0, -147), Vector2(0, -141)], 0.8)
	road.reverse()
	note(await follow(road, 3.0), "walked back to the outpost")
	note(await talk_to("surveyor"), "back at Bram")
	await choose("Finish: ")
	note(quest_state("dead_station") == "done", "finished The Dead Station, level %d, %d credits" % [me.level, me.credits])
	await shot("dead_done")
	await leave_talk()


## Walks from point to point and fights whatever comes close on the way.
func follow(points: Array, near: float) -> bool:
	for at: Vector2 in points:
		await fend_off()
		if not await go(Vector3(at.x, 0, at.y), near, 40.0):
			say("could not get to %s, stopped at %s, health %d" % [at, me.global_position, me._health.current])
			await shot("blocked")
			return false
	return true


## Shoots the closest enemy until none is near.
func fend_off() -> void:
	var stop := Time.get_ticks_msec() + 40000
	var fought := false
	var told := 0
	while Time.get_ticks_msec() < stop and me.is_alive():
		var foe: Node3D = null
		for each: Node3D in get_nodes_in_group("enemy"):
			var far := each.global_position.distance_to(me.global_position)
			if far < 16.0 and each.get("health") != null and each.health.current > 0.0 and (foe == null or far < foe.global_position.distance_to(me.global_position)):
				foe = each
		if foe == null:
			break
		if not fought:
			fought = true
			say("enemy %s at %.0f m, my health %d" % [foe.name, foe.global_position.distance_to(me.global_position), me._health.current])
			await press("hotbar_1")
			await wait(0.4)
		var eye: Vector3 = root.get_camera_3d().global_position
		var way := foe.global_position + Vector3.UP * 0.7 - eye
		look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		await process_frame
		if way.length() < 6.0:
			Input.action_press("move_back")
		else:
			Input.action_release("move_back")
		await press("attack", 0.25)
		if Time.get_ticks_msec() > told:
			told = Time.get_ticks_msec() + 4000
			say("  shooting: enemy health %.0f at %.1f m, in world %s, holding %s, rounds %d, shell reserve %d" % [foe.health.current if is_instance_valid(foe) else 0.0, way.length(), me.get_node("CombatControl").in_world(), me._equipped_def().id if me._equipped_def() != null else "nothing", me.magazine, me.inventory.count_def("scatter_shell")])
		if me.magazine <= 0:
			await press("reload")
			await wait(1.0)
	Input.action_release("move_back")
	if fought:
		say("fight over, my health %d, alive %s" % [me._health.current, me.is_alive()])


## Goes to where a quest object can be used and presses E on it.
func use_spot(words: String, at: Vector2, stand: Vector2) -> bool:
	await fend_off()
	await go(Vector3(stand.x, 0, stand.y), 0.6, 15.0)
	var way := at - Vector2(me.global_position.x, me.global_position.z)
	look(atan2(-way.x, -way.y), -0.1)
	await wait(0.5)
	var before := str(journal().mine.get("active", {}).get("dead_station"))
	if me._focus == null or not str(me._focus.prompt_text).to_lower().contains(words.to_lower()):
		say("wanted '%s', prompt is '%s' at %s" % [words, me._focus.prompt_text if me._focus else "none", me.global_position])
		await shot("no_spot")
	await press("interact")
	var worked := await until(func() -> bool: return str(journal().mine.get("active", {}).get("dead_station")) != before, 3.0)
	await wait(0.4)
	return worked


## Bram's next job: back aboard, up to Cinder, down again, and the song of the pylons.
func part_cinder() -> void:
	await talk_to("surveyor")
	if quest_state("cinder_song") != "active":
		await choose("Job: ")
		await choose("I will do it")
	note(quest_state("cinder_song") == "active", "took The Song on Cinder")
	await leave_talk()
	var hatch := find_prop("Hull_%d/Hatch" % int(mine().slot)) as Node3D
	var out_front := hatch.global_position + hatch.global_basis.z.normalized() * 2.2
	await go(hatch.global_position + hatch.global_basis.z.normalized() * 9.0, 2.0, 90.0)
	await go(out_front, 0.8, 20.0)
	var away := hatch.global_position - me.global_position
	look(atan2(-away.x, -away.z), 0.0)
	await wait(0.4)
	await press("interact")
	note(await until(func() -> bool: return me.global_position.y > 1500.0, 5.0), "went back aboard")
	await wait(1.0)
	var origin: Vector3 = fleet.origin(mine())
	await go(origin, 1.0)
	note(await go(origin + Vector3(0, 0, -10.0), 0.7), "walked to the cockpit")
	look(0.0, -0.1)
	await wait(0.4)
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == root.multiplayer.get_unique_id(), 20.0), "took the helm")
	await wait(0.6)
	await press("jump")
	note(await until(func() -> bool: return mine().mode == "flying", 40.0), "launched")
	await wait(1.0)
	await part_land()
	await shot("cinder")
	note(str(mine().site) == "cinder", "stands on Cinder")
	note(await talk_to("oriel"), "Oriel answers")
	await shot("oriel")
	await leave_talk()
	await part_pylons()


## The song of the pylons. Their platform has one ramp, on the side of the camp.
func part_pylons() -> void:
	var middle := Vector3.ZERO
	for spot: Node3D in get_nodes_in_group("quest_spot"):
		if str(spot.spot_id) == "cin_shard":
			middle = spot.global_position
	await go(middle + Vector3(0, 0, 32), 2.5, 120.0)
	note(await go(middle + Vector3(0, 0, 9), 1.5, 30.0), "walked up the ramp to the pylons, at %s, middle %s" % [me.global_position, middle])
	await shot("pylons")
	note(await at_spot("cin_log"), "read the maintenance post")
	await shot("cinder_log")
	await leave_talk()
	for id: String in ["cin_violet", "cin_white", "cin_cyan", "cin_amber"]:
		say("played %s, journal moved: %s" % [id, await at_spot(id)])
		await leave_talk()
	await shot("song")
	note(await at_spot("cin_shard"), "took the singing shard")
	await leave_talk()
	await go(middle + Vector3(0, 0, 9), 1.5, 40.0)
	await go(middle + Vector3(0, 0, 32), 2.5, 40.0)
	note(await talk_to("oriel"), "back at Oriel")
	await choose("Finish: ")
	await until(func() -> bool: return quest_state("cinder_song") == "done", 5.0)
	note(quest_state("cinder_song") == "done", "finished The Song on Cinder, level %d, %d credits" % [me.level, me.credits])
	await shot("song_done")
	await leave_talk()
	say("journal %s" % [journal().mine.get("active", {}).get("cinder_song")])


## Walks to a quest object by its name in the story and uses it.
func at_spot(id: String) -> bool:
	for spot: Node3D in get_nodes_in_group("quest_spot"):
		if str(spot.spot_id) != id:
			continue
		await fend_off()
		await go(spot.global_position, 2.2, 80.0)
		say("%s is at %s, stopped at %s" % [id, spot.global_position, me.global_position])
		var way := spot.global_position - me.global_position
		look(atan2(-way.x, -way.z), -0.1)
		await wait(0.5)
		var before := str(journal().mine)
		if me._focus != spot:
			say("wanted %s, focus is %s, %.1f m away" % [id, me._focus, way.length()])
			await shot("no_" + id)
		await press("interact")
		return await until(func() -> bool: return str(journal().mine) != before, 5.0)
	say("no spot called " + id)
	return false


## Only checks the start: joining and the class.
func part_nothing() -> void:
	await shot("start")


## The class picker opens by itself for a new character. Takes the first class with its own button.
func pick_class() -> void:
	if not me._kit.granted.is_empty():
		return
	var button: Button = null
	for i in 20:
		for each: Button in root.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and each.text.begins_with("Play as"):
				button = each
		if button != null:
			break
		await wait(0.3)
	note(button != null, "the class picker opens by itself")
	if button == null:
		return
	var wanted := OS.get_environment("CLASS")
	if not wanted.is_empty():
		for each: Button in root.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and each.text == wanted:
				each.pressed.emit()
				break
		await wait(0.4)
		for each: Button in root.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and each.text == "Play as " + wanted:
				button = each
	await shot("class")
	say("choosing: " + button.text)
	button.pressed.emit()
	note(await until(func() -> bool: return not me._kit.granted.is_empty(), 12.0), "took a class")
	await wait(0.5)
	var tools := 0
	for uid: String in me.hotbar:
		var item: ItemInstance = me.inventory.get_item(uid)
		if item != null and item.def_id in ["primitive_axe", "primitive_pickaxe"]:
			tools += 1
	note(tools == 2, "axe and pickaxe are still on the hotbar")
	await press("ui_cancel")
	await wait(0.4)
	if me._menu.open:
		await press("ui_cancel")
		await wait(0.3)


## Leaves room for someone who wants to board.
func part_aside() -> void:
	await go(me.global_position + Vector3(-9, 0, 4), 1.5, 15.0)


## Back through the hatch, to the helm, up, over to another place and down again.
func travel(system: String, goal: String) -> bool:
	if me.global_position.y < 1500.0 and not await board():
		return false
	await wait(1.0)
	var origin: Vector3 = fleet.origin(mine())
	await go(origin, 1.0)
	note(await go(origin + Vector3(0, 0, -10.0), 0.7), "walked to the cockpit")
	look(0.0, -0.1)
	await wait(0.4)
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == root.multiplayer.get_unique_id(), 20.0), "took the helm")
	await wait(0.6)
	await press("jump")
	note(await until(func() -> bool: return mine().mode == "flying", 20.0), "launched")
	await wait(1.0)
	if str(mine().system) != system:
		fleet.request_flight.rpc_id(1, "jump", system)
		note(await until(func() -> bool: return str(mine().system) == system and mine().mode == "flying", 15.0), "jumped to " + system)
	fleet.request_flight.rpc_id(1, "course", goal)
	note(await until(func() -> bool: return fleet.landable(mine()) == goal, 240.0), "autopilot reached %s, hull %.0f" % [goal, mine().hp])
	await tap(KEY_L)
	note(await until(func() -> bool: return mine().mode == "docked", 25.0), "landed")
	await wait(1.0)
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == 0, 3.0), "left the seat")
	await part_outside()
	return str(mine().site) == goal


## Oriel's next job: steel for Sable on Meridian Station.
func part_meridian() -> void:
	say("starts at %s, %s, ship %s" % [me.global_position, quest_state("meridian_price"), mine().site])
	if str(mine().site) == "meridian":
		if me.global_position.y > 1500.0 and me.global_position.distance_to(fleet.origin(mine())) < 60.0:
			await part_outside()
	else:
		note(await talk_to("oriel"), "Oriel answers")
		if quest_state("meridian_price") != "active":
			await choose("Job: ")
			await choose("I will do it")
		note(quest_state("meridian_price") == "active", "took The Price of a Map")
		await leave_talk()
		if not await travel("kestrel", "meridian"):
			return
	note(await talk_to("sable"), "Sable answers")
	await shot("sable")
	await leave_talk()
	say("carrying %d steel ingots, needs 4" % me.inventory.count_def("steel_ingot"))
	await talk_to("sable")
	say("answers: %s" % [me._dialogue._visible_choices().map(func(c: Dictionary) -> String: return str(c.label))])
	for i in 3:
		if quest_state("meridian_price") == "done":
			break
		if not await choose("Hand over"):
			await choose("Finish: ")
	note(quest_state("meridian_price") == "done", "finished The Price of a Map, level %d, %d credits" % [me.level, me.credits])
	await shot("sable_done")
	await leave_talk()


## Sable's next job: Juno, the three wrecks and the vault on Rustfall.
func part_rustfall() -> void:
	if str(mine().site) == "meridian":
		note(await talk_to("sable"), "Sable has more work")
		if quest_state("red_ledger") != "active":
			await choose("Job: ")
			await choose("I will do it")
		note(quest_state("red_ledger") == "active", "took The Red Ledger")
		await leave_talk()
		if not await travel("kestrel", "rustfall"):
			return
	await shot("rustfall")
	var base: Vector3 = current_scene.sites["rustfall"].global_position
	var off := Vector2(base.x, base.z)
	note(await follow([off + Vector2(0, 15), off + Vector2(0, -8)], 2.5), "walked through the gate of Sandgate")
	note(await talk_to("juno"), "Juno answers")
	await shot("juno")
	await leave_talk()
	await follow([off + Vector2(12, -28), off + Vector2(40, -29), off + Vector2(56, -36)], 3.0)
	note(await at_spot("rus_vane"), "read the log of the Vane")
	await shot("vane")
	await leave_talk()
	note(await at_spot("rus_iron"), "read the log of the Ironside")
	await leave_talk()
	await follow([off + Vector2(0, -78), off + Vector2(-34, -78)], 3.0)
	note(await at_spot("rus_solace"), "read the log of the Solace")
	await leave_talk()
	await follow([off + Vector2(-60, -40), off + Vector2(-92, -20)], 3.0)
	await at_spot("rus_lock")
	await shot("vault")
	for symbol in ["Turn the rings", "Heron", "Anvil", "Thorn"]:
		await choose(symbol)
	await shot("vault_open")
	await leave_talk()
	note(await at_spot("rus_shard"), "took the red shard")
	await leave_talk()
	await follow([off + Vector2(-92, -20), off + Vector2(-70, -26), off + Vector2(-36, -30), off + Vector2(-12, -28)], 3.0)
	note(await talk_to("juno"), "back at Juno")
	await choose("Finish: ")
	await shot("ledger_choice")
	await choose("Publish the ledger")
	note(quest_state("red_ledger") == "done", "finished The Red Ledger, level %d, %d credits" % [me.level, me.credits])
	speed("Rustfall")
	await leave_talk()


## Presses a button of a console window by what is written on it, on the row that holds these words.
func press_row(words: String, on_button: String) -> bool:
	for button: Button in view.services.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled and button.text.begins_with(on_button):
			var row := button.get_parent()
			var texts := row.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
			if words.is_empty() or " ".join(texts).contains(words):
				button.pressed.emit()
				await wait(0.8)
				return true
	say("no button '%s' for '%s', window says '%s'" % [on_button, words, view.services.state.get("said", "")])
	await shot("no_button")
	return false


func pieces_at_home(index: int) -> int:
	return root.get_node("Construction").piece_records().filter(func(piece: Dictionary) -> bool:
		var at: Variant = piece.get("position", piece.get("pos"))
		return fleet.homes.index_at(at if at is Vector3 else Vector3(at[0], at[1], at[2])) == index).size()


func residences() -> bool:
	var door: Vector3 = current_scene.residence_door(str(mine().site))
	await go(door + Vector3(-6, 0, 0), 2.0, 120.0)
	var there := await go(door + Vector3(-1.8, 0, 0), 0.7, 20.0)
	look(-PI * 0.5, -0.1)
	await wait(0.4)
	await shot("residences")
	var opened := false
	for attempt in 3:
		say("at %s, %.1f m from the door, focus %s, walked there %s" % [me.global_position, me.global_position.distance_to(door), me._focus, there])
		await press("interact")
		opened = await until(func() -> bool: return view.services.visible, 3.0)
		if opened:
			break
		await shot("no_window_%d" % attempt)
		await go(door + Vector3(-1.8, 0, 0), 0.7, 10.0)
		look(-PI * 0.5, -0.1)
		await wait(0.4)
	note(opened, "the residence window opens")
	return opened


func use_here(at: Vector3, stand: Vector3) -> void:
	await go(stand, 0.5, 12.0)
	var way := at - me.global_position
	look(atan2(-way.x, -way.z), -0.15)
	await wait(0.5)
	await press("interact")
	await wait(0.8)


## Buys a home, furnishes it, opens it to visitors, waits inside, then locks it.
func part_home() -> void:
	if not await residences():
		return
	await shot("home_window")
	await press_row("Studio", "Buy")
	var cid := str(root.get_node("Session").character_id)
	var home: Dictionary = fleet.homes.home_of(cid, str(mine().site))
	note(not home.is_empty(), "bought a home, %d credits left, %s" % [me.credits, view.services.state.said])
	if home.is_empty():
		return
	await press_row("", "Enter")
	var index := int(home.index)
	note(await until(func() -> bool: return fleet.homes.index_at(me.global_position) == index, 4.0), "went up to it")
	if view.services.visible:
		await press("ui_cancel")
	await wait(2.0)
	look(0.0, -0.1)
	await wait(0.4)
	await shot("home")
	speed("at home")
	var before := pieces_at_home(index)
	await press("build")
	await wait(0.6)
	for turn in 5:
		look(0.5 + 0.3 * turn, -0.5)
		await wait(0.4)
		await press("attack")
		if await until(func() -> bool: return pieces_at_home(index) > before, 1.5):
			break
	note(pieces_at_home(index) > before, "furnished it with a click, %d pieces, last answer '%s'" % [pieces_at_home(index), me._build.last_error])
	await press("build")
	await wait(0.4)
	var at: Vector3 = fleet.homes.origin(index)
	await use_here(at + Vector3(2.4, 0.85, -0.9), at + Vector3(2.0, 0, -2.6))
	note(view.services.visible, "the panel inside opens")
	await press_row("Front door", "Open")
	note(bool(fleet.homes.homes[index].open), "opened the door to visitors, %s" % view.services.state.said)
	if view.services.visible:
		await press("ui_cancel")
	await wait(0.3)
	await go(at + Vector3(3, 0, -9), 0.8, 10.0)
	look(2.6, -0.1)
	say("waiting for a visitor")
	var came := await until(func() -> bool: return get_nodes_in_group("player").any(func(p: Node3D) -> bool: return p != me and fleet.homes.index_at(p.global_position) == index), 100.0)
	note(came, "a visitor came in")
	await wait(1.0)
	await shot("visitor")
	await wait(25.0)
	say("pieces at home after the visit: %d" % pieces_at_home(index))
	var kept := pieces_at_home(index)
	me._menu._disconnect()
	await wait(3.0)
	await _join("Nova")
	if me == null:
		return
	await wait(2.0)
	note(pieces_at_home(index) == kept, "furniture is still there after leaving and returning, %d" % pieces_at_home(index))
	note(fleet.homes.index_at(me.global_position) == index, "woke up at home, at %s" % me.global_position)
	await shot("home_again")


## Visits the open home of the other player.
func part_homevisit() -> void:
	note(await until(func() -> bool: return fleet.homes.homes.values().any(func(h: Dictionary) -> bool: return bool(h.open)), 90.0), "somebody opened a home")
	if not await residences():
		return
	await press_row("", "Visit")
	await shot("visit_window")
	await press_row("home", "Visit")
	var index: int = fleet.homes.index_at(me.global_position)
	note(index >= 0, "came into the other player's home")
	if index < 0:
		return
	if view.services.visible:
		await press("ui_cancel")
	await wait(2.0)
	look(0.0, -0.1)
	await wait(0.4)
	await shot("visiting_home")
	var at: Vector3 = fleet.homes.origin(index)
	var before := pieces_at_home(index)
	await press("build")
	await wait(0.6)
	for turn in 3:
		look(-0.6 - 0.4 * turn, -0.5)
		await wait(0.4)
		await press("attack")
		await wait(0.8)
	note(pieces_at_home(index) == before, "a visitor can not furnish somebody else's home, told '%s'" % me._build.last_error)
	await press("build")
	await wait(0.3)
	await use_here(at + Vector3(2.4, 0.85, -0.9), at + Vector3(2.0, 0, -2.6))
	note(not view.services.visible, "the owner's panel stays closed for a visitor")
	await use_here(at + Vector3(-2.6, 0.6, -1.0), at + Vector3(-2.2, 0, -2.6))
	note(await until(func() -> bool: return me._ui.is_blocking(), 5.0), "the vault opens for a visitor")
	await shot("vault")
	await leave_talk()
	await use_here(at + Vector3(0, 1.4, -0.5), at + Vector3(0, 0, -2.2))
	note(await until(func() -> bool: return me.global_position.y < 300.0, 4.0), "went outside again, at %s" % me.global_position)
	await shot("left_home")


## Walks out to the nearest enemies, uses every power on them and fights with the class weapon.
func part_powers() -> void:
	await part_outside()
	for at: Vector2 in [Vector2(2, 60), Vector2(0, 40), Vector2(0, 20), Vector2(-7, 6), Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57), Vector2(-1.5, -69), Vector2(0, -80), Vector2(0, -92), Vector2(3.5, -101), Vector2(2.5, -111), Vector2(-0.5, -120), Vector2(0, -128)]:
		if _closest_foe(22.0) != null:
			break
		await go(Vector3(at.x, 0, at.y), 3.0, 40.0)
	var foe := _closest_foe(40.0)
	note(foe != null, "met an enemy, %s at %s, I am at %s, %d enemies known" % [foe, foe.global_position if foe else "nowhere", me.global_position, get_nodes_in_group("enemy").size()])
	if foe == null:
		return
	var kit: Node = me._kit
	var keys := [KEY_Q, KEY_6, KEY_7]
	for i in 3:
		foe = _closest_foe(60.0)
		if foe != null:
			await go(foe.global_position, 9.0, 10.0)
			_face(foe)
		await wait(0.3)
		var flux: float = kit.flux
		await tap(keys[i])
		await wait(0.35)
		await shot("power_%d" % (i + 1))
		note(kit.cooldowns[i] > 0.0, "power %d %s works, flux %.0f to %.0f" % [i + 1, kit.power(i).get("title", kit.power(i).get("id", "?")), flux, kit.flux])
		await wait(1.6)
	var began := Time.get_ticks_msec()
	var blade: bool = str(kit.held().get("kind", "")) in ["blade", "melee", "saber", "staff", "maul"] or not kit.held().has("magazine")
	foe = _closest_foe(60.0)
	var pictured := false
	while foe != null and is_instance_valid(foe) and foe.health.current > 0.0 and me.is_alive() and Time.get_ticks_msec() - began < 45000:
		var far := foe.global_position.distance_to(me.global_position)
		if far > (2.0 if blade else 14.0):
			await walk_to(foe.global_position, 0.5, 1.8 if blade else 12.0)
		_face(foe)
		await press("attack", 0.2)
		if not pictured and far < (2.5 if blade else 15.0):
			pictured = true
			await shot("fighting")
		if not blade and me.magazine <= 0:
			await press("reload")
			await wait(1.0)
	var won: bool = foe == null or not is_instance_valid(foe) or foe.health.current <= 0.0
	note(won and me.is_alive(), "beat it with %s in %.0f s, health %d of %d" % [kit.held().get("id", me.hotbar), (Time.get_ticks_msec() - began) / 1000.0, me._health.current, me._health.max_health])


func _closest_foe(reach: float) -> Node3D:
	var best: Node3D = null
	for each: Node3D in get_nodes_in_group("enemy"):
		if each.get("health") == null or each.health.current <= 0.0:
			continue
		var far := each.global_position.distance_to(me.global_position)
		if far < reach and (best == null or far < best.global_position.distance_to(me.global_position)):
			best = each
	return best


func _face(foe: Node3D) -> void:
	var eye: Vector3 = root.get_camera_3d().global_position
	var way := foe.global_position + Vector3.UP * 0.7 - eye
	look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## Calm against the worst storm from the same spot: frame rate, and how well an enemy shows.
func part_storm() -> void:
	if me.global_position.y > 1500.0:
		await part_outside()
	var site := str(mine().site)
	say("on %s at %s, level %d" % [site, me.global_position, me.level])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for force: String in ["0", "1", "0", "1"]:
		OS.set_environment("LIFE_STORM", force)
		await wait(3.0)
		frames.clear()
		await wait(5.0)
		speed("settlement, storm " + force)
		await shot("storm_town_" + force)
	var foe := _closest_foe(400.0)
	say("%d enemies known, nearest %s" % [get_nodes_in_group("enemy").size(), foe.global_position.distance_to(me.global_position) if foe else -1.0])
	if foe == null:
		return
	for far: float in [35.0, 20.0, 10.0]:
		if not is_instance_valid(foe) or foe.health.current <= 0.0:
			foe = _closest_foe(120.0)
		if foe == null:
			break
		await go(foe.global_position, far, 60.0)
		for force: String in ["0", "1"]:
			OS.set_environment("LIFE_STORM", force)
			await wait(1.2)
			if is_instance_valid(foe):
				_face(foe)
				await wait(0.1)
				say("enemy at %.0f m, storm %s, health %d" % [foe.global_position.distance_to(me.global_position), force, me._health.current])
			await shot("storm_%d_%s" % [int(far), force])
	OS.unset_environment("LIFE_STORM")


## The first-steps card: H hides it for a new player, and it never shows for an experienced one.
func part_card() -> void:
	var card: CanvasLayer = null
	for each: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		if each.get_script() != null and str(each.get_script().resource_path).ends_with("first_steps.gd"):
			card = each
	note(card != null, "the card exists, level %d" % me.level)
	if card == null:
		return
	await wait(1.5)
	if me.level >= 5:
		note(not card.visible and card._at >= card._steps.size(), "level %d sees no card" % me.level)
		return
	note(card.visible, "a new player sees the card, step %d" % (card._at + 1))
	await shot("card")
	await tap(KEY_H)
	await wait(1.2)
	note(not card.visible, "H hides it")
	var cfg := ConfigFile.new()
	cfg.load(root.get_node("Session").settings_path())
	note(int(cfg.get_value("first_steps", card._who(), 0)) >= card._steps.size(), "and it stays hidden the next time")


## Walks a wide loop around the landing field without taking pictures, to find stops of the game itself.
func part_loop() -> void:
	if me.global_position.y > 1500.0:
		await part_outside()
	var site := str(mine().site)
	frames.clear()
	var base: Vector3 = current_scene.sites[site].global_position if site != "industria" else Vector3.ZERO
	var stops := [Vector2(0, 15), Vector2(0, -20), Vector2(45, -35), Vector2(70, 20), Vector2(0, -20), Vector2(-45, -35), Vector2(-70, 10), Vector2(0, 15)]
	for at: Vector2 in stops:
		await go(base + Vector3(at.x, 0, at.y), 4.0, 25.0)
		say("at %s of %s" % [me.global_position - base, site])
	speed("a walk around " + site)


## Goes to a desk from the side that is open and presses E on it.
func use_desk(desk: Node3D) -> void:
	for side: Vector3 in [Vector3(0, 0, 2), Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, -2)]:
		await go(desk.global_position + side, 0.9, 40.0 if side.z > 0.0 else 8.0)
		var way := desk.global_position - me.global_position
		look(atan2(-way.x, -way.z), -0.15)
		await wait(0.5)
		if me._focus == desk:
			break
	say("in front of %s, focus %s, desk at %s, I am at %s" % [desk.name, me._focus, desk.global_position, me.global_position])
	await press("interact")
	await wait(1.2)


func button_with(words: String) -> Button:
	for each: Button in root.find_children("*", "Button", true, false):
		if each.is_visible_in_tree() and each.text.contains(words):
			return each
	return null


## Buys and sells something at the trade terminal of the field.
func part_shop() -> void:
	var desk := find_prop("Terminal_industria") as Node3D
	note(desk != null, "there is a trade terminal")
	if desk == null:
		return
	await use_desk(desk)
	note(view.services.visible, "the trade window opens")
	await shot("shop")
	var supplies := button_with("Supplies")
	if supplies != null:
		supplies.pressed.emit()
		await wait(0.8)
	await shot("shop_supplies")
	var had: int = me.credits
	var buy := button_with("Buy ")
	if buy == null:
		for each: Button in view.services.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and not each.disabled and each.text in ["Buy", "+1", "1"]:
				buy = each
				break
	say("buying with '%s'" % (buy.text if buy else "nothing"))
	if buy != null:
		buy.pressed.emit()
		await wait(1.0)
	note(me.credits < had, "bought something, %d to %d credits, says '%s'" % [had, me.credits, view.services.state.get("said", "")])
	await press("ui_cancel")
	await wait(0.4)
	note(not view.services.visible, "Esc closes the shop")


## Founds a company from the journal.
func part_company() -> void:
	await press("quests")
	await wait(0.6)
	var tab := button_with("People")
	note(tab != null, "the journal has a page for people")
	if tab == null:
		return
	tab.pressed.emit()
	await wait(0.6)
	for each: LineEdit in root.find_children("*", "LineEdit", true, false):
		if each.is_visible_in_tree() and each.placeholder_text.begins_with("Name of your company"):
			each.text = "Night Shift"
	await shot("people")
	var had: int = me.credits
	var found := button_with("Found a company")
	if found == null:
		note(false, "there is a button to found a company")
		return
	found.pressed.emit()
	await wait(1.5)
	await shot("company")
	var crew: String = journal().company.crew_of(str(root.get_node("Session").character_id)) if journal().company.has_method("crew_of") else ""
	var shown := false
	for each: Label in root.find_children("*", "Label", true, false):
		shown = shown or each.is_visible_in_tree() and each.text.contains("Company: Night Shift")
	note(shown, "the company is listed, %d to %d credits %s" % [had, me.credits, crew])
	await press("quests")
	await wait(0.4)


## Takes a job at the vehicle terminal, calls the free vehicle and drives off towards the first stop.
func part_job() -> void:
	var desk: Node3D = null
	for each: Node3D in get_nodes_in_group("vehicle_terminal"):
		if desk == null or each.global_position.distance_to(me.global_position) < desk.global_position.distance_to(me.global_position):
			desk = each
	await use_desk(desk)
	var jobs := button_with("Jobs")
	note(jobs != null, "the vehicle terminal opens")
	if jobs == null:
		return
	await shot("vehicles")
	var bring := button_with("Bring it to the bay")
	if bring != null:
		bring.pressed.emit()
		await wait(1.5)
	jobs = button_with("Jobs")
	if jobs != null:
		jobs.pressed.emit()
		await wait(1.0)
	await shot("jobs")
	var vehicles := root.get_node("Vehicles")
	var row: Button = null
	for each: Button in root.find_children("*", "Button", true, false):
		if each.is_visible_in_tree() and each.text.begins_with("  ") and row == null:
			row = each
	note(row != null, "jobs are listed: %s" % (row.text.strip_edges() if row else ""))
	if row == null:
		return
	row.pressed.emit()
	await wait(0.5)
	var take := button_with("Take the job")
	if take != null:
		take.pressed.emit()
	await wait(1.5)
	await shot("job_taken")
	note(is_instance_valid(vehicles.jobs.tracker), "the job is running")
	await press("ui_cancel")
	await wait(0.5)
	var ride: Node3D = null
	for each: Node3D in get_nodes_in_group("vehicle"):
		if ride == null or each.global_position.distance_to(me.global_position) < ride.global_position.distance_to(me.global_position):
			ride = each
	say("nearest vehicle %s" % ride)
	if ride == null:
		return
	await go(ride.global_position, 2.6, 25.0)
	for i in 6:
		if me._focus != null and str(me._focus.prompt_text if "prompt_text" in me._focus else "").length() > 0:
			break
		var way := ride.global_position - me.global_position
		look(atan2(-way.x, -way.z) + (i - 2) * 0.2, -0.25)
		await wait(0.3)
	var from := ride.global_position
	await press("interact")
	await wait(1.5)
	Input.action_press("move_forward")
	await wait(4.0)
	Input.action_release("move_forward")
	await shot("driving")
	note(ride.global_position.distance_to(from) > 4.0, "drove %.0f m" % ride.global_position.distance_to(from))


## After coming back: the class and its powers on this screen are the ones that were saved.
func part_class() -> void:
	var wanted := OS.get_environment("CLASS")
	var shown: String = str(me._kit.power(0).get("id", ""))
	note(me._kit.granted.has(me.class_id), "class on screen is %s, powers start with %s, class saved %s, playing %s" % [me.class_id, shown, me._kit.granted, wanted])
	await shot("class_after")


## Back aboard, up, and down again on Cinder.
func part_trip() -> void:
	note(await travel("halcyon", "cinder"), "flew to Cinder and stepped out")


## From the first ship straight to Meridian Station: launch, jump, autopilot, landing, out of the airlock.
func part_hop() -> void:
	note(await travel("kestrel", "meridian"), "arrived at Meridian Station, at %s" % me.global_position)
	speed("Meridian")
	await shot("meridian")


func board() -> bool:
	var hatch := find_prop("Hull_%d/Hatch" % int(mine().slot)) as Node3D
	var ahead := hatch.global_basis.z.normalized()
	await go(hatch.global_position + ahead * 9.0, 2.5, 120.0)
	await go(hatch.global_position + ahead * 2.2, 0.8, 20.0)
	var way := hatch.global_position - me.global_position
	look(atan2(-way.x, -way.z), 0.0)
	await wait(0.4)
	await press("interact")
	if await until(func() -> bool: return me.global_position.y > 1500.0, 5.0):
		return true
	note(false, "went back aboard, stopped at %s, hatch %s, focus %s" % [me.global_position, hatch.global_position, me._focus])
	await shot("no_hatch")
	return false
