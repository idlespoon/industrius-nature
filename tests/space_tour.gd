extends SceneTree

## A client that plays through a flight and takes pictures: board, launch, fly, land, jump.
## Run a galaxy server first, then:
##   godot --path . -s tests/space_tour.gd -- --client --world galaxy --port 7801 --character alpha
##     --dev-token dev-alpha --result <report.txt> --ui-capture <picture folder>
## TOUR in the environment picks the parts to play, in order, such as "inside,flight,cinder,jump".

var out := ""
var lines := PackedStringArray()
var fleet: Node
var me: Node3D
var view: Node
var failed := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func note(ok: bool, text: String) -> void:
	lines.append(("PASS " if ok else "FAIL ") + text)
	print(lines[-1])
	if not ok:
		failed += 1
		var link := root.multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if link != null and link.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			var server := link.get_peer(1)
			print("at fps %d, round trip %d ms (varies %d), resend after %d" % [Engine.get_frames_per_second(), server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE), server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) + 4 * server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)])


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
		return # nothing is drawn, and that signal never comes
	await RenderingServer.frame_post_draw
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, label], 0.88)


func look(yaw: float, pitch := -0.15) -> void:
	var rig := me.get_node("CameraRig")
	rig.rotation.y = yaw
	rig.pitch = clampf(pitch, rig.min_pitch, rig.max_pitch)
	rig._arm.rotation.x = rig.pitch


func ship() -> Dictionary:
	return fleet.ship(0)


func use(path: String) -> void:
	get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return str(n.get_path()).ends_with(path))[0].request_interact.rpc_id(1)


func _run() -> void:
	var session := root.get_node("Session")
	fleet = root.get_node("Fleet")
	await process_frame
	var began := Time.get_ticks_msec()
	await until(func() -> bool: return current_scene != null and current_scene.name == "Galaxy", 120.0)
	print("at world loaded after ms ", Time.get_ticks_msec() - began)
	out = OS.get_environment("TOUR_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	var here := func() -> bool:
		me = fleet.player_of(root.multiplayer.get_unique_id())
		return me != null and not fleet.ships.is_empty()
	if not await until(here, 90.0):
		note(false, "joined the world and got a ship")
		await shot("not_joined")
		if current_scene != null and current_scene.get("_loading") != null:
			print("at the menu says '%s', read %.2f, waits %s, fps %d" % [current_scene._status.text, current_scene._loading.value, current_scene._loading_then_connect, Engine.get_frames_per_second()])
		print("DEBUG ", current_scene, " me ", me, " ships ", fleet.ships.size(), " mode ", session.mode, " peers ", root.multiplayer.get_peers(), " fail ", session.last_fail_reason, " active ", fleet.active)
		_finish()
		return
	await wait(2.5)
	if me.has_node("LoadoutPanel"):
		me.request_select_class.rpc_id(1, "trooper")
		await wait(1.0)
		me.get_node("LoadoutPanel").close_panel()
	if DisplayServer.get_name() == "headless":
		me.set_meta("live_check", true)
		me.get_node("CameraRig/SpringArm3D/Camera3D").current = true
		var hands: Node = load("res://tests/hands.gd").new()
		hands.slot = int(ship().slot)
		hands.name = "Hands"
		root.add_child(hands)
	view = current_scene.get_node_or_null("SpaceView")
	if view == null:
		view = root.get_node_or_null("Hands")
	print("at ", me.global_position, " ship ", ship())
	var parts := OS.get_environment("TOUR")
	for part in (parts if not parts.is_empty() else "inside,flight,land,jump").split(","):
		await call("part_" + part)
	_finish()


func _finish() -> void:
	var session := root.get_node("Session")
	session.write_report("\n".join(lines) + "\n" + ("FAIL" if failed else "PASS"))
	quit(1 if failed else 0)


func part_inside() -> void:
	note(fleet.ship_at(me.global_position).size() > 0, "a new player starts aboard their ship")
	for i in 4:
		look(i * PI * 0.5)
		await wait(0.35)
		await shot("inside_%d" % i)


## Buys and sells at a trade terminal, and at Meridian changes the ship. Stand outside first.
func part_trade() -> void:
	var site := str(ship().site)
	var desk: Array = get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return str(n.get_path()).ends_with("Market" if site == "meridian" else "Terminal_" + site))
	var way: Vector3 = desk[0].global_position
	if site == "meridian":
		await _walk([Vector3(way.x, 0, way.z + 8.0), Vector3(way.x, 0, way.z + 2.2)])
	else:
		await _walk([Vector3(way.x + 6.4, 0, way.z), Vector3(way.x + 1.6, 0, way.z)])
	desk[0].request_interact.rpc_id(1)
	note(await until(func() -> bool: return view.services.visible, 4.0), "the trade panel opened at " + site)
	view.services.order("buy_good", load("res://game/market.gd").GOODS.keys().filter(func(id: String) -> bool: return site in load("res://game/market.gd").GOODS[id].home)[0], 1)
	note(await until(func() -> bool: return not (ship().get("cargo", {}) as Dictionary).is_empty(), 3.0), "freight came aboard: %s" % ship().get("cargo", {}))
	await wait(0.4)
	await shot("trade_" + site)
	view.services.tab = "supplies"
	view.services._refresh()
	await wait(0.2)
	await shot("supplies_" + site)
	view.services.close()
	if site != "meridian":
		return
	await _walk([Vector3(way.x - 8.0, 0, way.z + 2.0)])
	use("Shipyard")
	await until(func() -> bool: return view.services.visible and view.services.action == "shipyard", 4.0)
	view.services.order("paint", "1")
	note(await until(func() -> bool: return int(ship().get("paint", 0)) == 1, 3.0), "the hull was repainted")
	for tab in ["upgrades", "hulls", "paint"]:
		view.services.tab = tab
		view.services._refresh()
		await wait(0.2)
		await shot("yard_" + tab)
	view.services.close()


func part_furnish() -> void:
	me.request_dev_cheat.rpc_id(1)
	await wait(0.5)
	var build := root.get_node("Construction")
	var deck: Vector3 = fleet.origin(ship())
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), Vector3(0, 0, 0)])
	var plan := [
		["rug", Vector3(0, 0, 0), 0, 3], ["sofa", Vector3(-3.4, 0, 0), 90, 3], ["holo_map", Vector3(0, 0, -4.5), 0, 0],
		["command_chair", Vector3(2.5, 0, -4), 270, 6], ["desk_corner", Vector3(4.2, 0, 1.6), 180, 7], ["shelf_tall", Vector3(5.2, 0, -2.5), 270, 4],
		["locker", Vector3(5.2, 0, -0.8), 270, 5], ["planter", Vector3(-5.2, 0, -3), 90, 0], ["bunk", Vector3(-4.6, 0, 2.6), 0, 8],
		["crew_fabricator", Vector3(-2.2, 0, -6.6), 0, 0], ["computer", Vector3(1.9, 0, -1.6), 0, 0], ["specimen_cyclop", Vector3(3.4, 0, -2.2), 0, 0],
	]
	var before: int = build.piece_records().size()
	for i in plan.size():
		var row: Array = plan[i]
		var at: Vector3 = deck + row[1]
		build.request_place.rpc_id(1, row[0], at.x, at.y, at.z, float(row[2]), "tour-%d-%d" % [Time.get_ticks_msec(), i], int(row[3]))
		await wait(0.12)
	await wait(1.0)
	note(build.piece_records().size() == before + plan.size(), "placed %d of %d pieces aboard" % [build.piece_records().size() - before, plan.size()])
	for i in 4:
		look(i * PI * 0.5 + 0.3, -0.35)
		await wait(0.4)
		await shot("furnish_%d" % i)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mode: Node = me.get("_build")
	mode.enter_mode()
	mode.select_category(3)
	mode.piece_index = 4
	mode.finish = 6
	for yaw: float in [PI * 0.7, PI * 0.35, PI * 1.35, PI * 1.6]:
		look(yaw, 0.6 if yaw < 5.0 else 0.2)
		await wait(0.4)
		print("at aim ", yaw, " ", mode.last_position - deck, " ", mode.last_error)
		if mode.last_valid:
			break
	note(mode.last_valid, "a print fits on a wall: %s" % mode.last_error)
	await shot("furnish_wall")
	before = build.piece_records().size()
	mode.request_place()
	await wait(0.8)
	note(build.piece_records().size() == before + 1, "hung it on the wall")
	mode.select_category(2)
	mode.piece_index = 1
	look(2.0, -0.7)
	await wait(0.4)
	note(mode.last_valid, "a lamp fits on the ceiling: %s" % mode.last_error)
	mode.request_place()
	await wait(0.8)
	await shot("furnish_ceiling")
	mode.exit_mode()


func _walk_to(origin: Vector3, goals: Array) -> void:
	for goal: Vector3 in goals:
		var arrived := func() -> bool:
			var away: Vector3 = origin + goal - me.global_position
			away.y = 0
			look(atan2(-away.x, -away.z))
			Input.action_press("move_forward")
			return away.length() < 0.5
		note(await until(arrived, 12.0), "walked to %s" % goal)
		Input.action_release("move_forward")


func _sit() -> void:
	if int(ship().pilot) == 0:
		me.global_position = fleet.origin(ship()) + Vector3(0, 0.1, -10.5)
		fleet.move_player_for_test.rpc_id(1, Vector3(0, 0.1, -10.5)) if fleet.has_method("move_player_for_test") else null
		await wait(0.2)


func part_flight() -> void:
	# Walk from the bay to the seat.
	var origin: Vector3 = fleet.origin(ship())
	await _walk_to(origin, [Vector3(0, 0, me.global_position.z - origin.z), Vector3(0, 0, -10.6)])
	await shot("cockpit")
	use("PilotSeat")
	note(await until(func() -> bool: return int(ship().pilot) == root.multiplayer.get_unique_id(), 3.0), "took the pilot seat")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.6)
	await shot("seat_docked")
	fleet.request_flight.rpc_id(1, "launch", "")
	note(await until(func() -> bool: return ship().mode == "flying", 14.0), "launched into orbit")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.8)
	await shot("orbit")
	Input.action_press("move_forward")
	await wait(2.0)
	Input.action_release("move_forward")
	note(float(ship().speed) > 40.0, "the throttle moves the ship, speed %.0f" % float(ship().speed))
	view.chase = true
	await wait(0.4)
	await shot("chase")
	view._stick = Vector2(0.9, 0.2)
	var before: Quaternion = ship().rot
	await wait(0.9)
	note(before.angle_to(ship().rot) > 0.15, "the mouse turns the ship")
	await shot("chase_turn")
	view.chase = false
	view.open_map(0)
	await wait(0.3)
	await shot("map")
	view.map.close()


func _travel(body: String) -> void:
	fleet.request_flight.rpc_id(1, "course", body)
	note(await until(func() -> bool: return fleet.landable(ship()) == body, 240.0), "autopilot reached %s, %s" % [body, fleet.landable(ship())])
	print("at pos ", ship().pos, " speed ", ship().speed, " course ", ship().course, " mode ", ship().mode, " hp ", ship().hp)
	await wait(0.5)
	await shot("near_" + body)
	fleet.request_flight.rpc_id(1, "land", "")
	note(await until(func() -> bool: return ship().mode == "docked", 16.0), "landed at %s" % ship().site)
	await wait(0.8)
	await shot("docked_" + body)
	fleet.request_leave_seat.rpc_id(1)
	await wait(0.4)
	await _walk_out()


func _walk(goals: Array) -> bool:
	for goal: Vector3 in goals:
		var arrived := func() -> bool:
			var away := goal - me.global_position
			away.y = 0
			look(atan2(-away.x, -away.z))
			Input.action_press("move_forward")
			return away.length() < 0.6
		if not await until(arrived, 14.0):
			Input.action_release("move_forward")
			note(false, "could not walk to %s, stuck at %s" % [goal, me.global_position])
			return false
	Input.action_release("move_forward")
	return true


func _walk_out() -> void:
	var origin: Vector3 = fleet.origin(ship())
	var door: Vector3 = fleet.Layout.airlock_point(fleet.hull_spec(ship()))
	# Along the middle first, because the walls beside the cabins stand in the way.
	if not await _walk([Vector3(origin.x, 0, me.global_position.z), origin + Vector3(0, 0, 8), origin + door]):
		return
	use("Airlock")
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 4.0), "walked out onto " + str(ship().site))
	await wait(1.5)
	for i in 4:
		look(i * PI * 0.5 + 0.4)
		await wait(0.5)
		await shot("%s_%d" % [ship().site, i])
	var pad: Vector3 = current_scene.pad_position(str(ship().site), int(ship().pad))
	var way: float = current_scene._hatch_side(str(ship().site))
	await _walk([pad + Vector3(0, 0, 16 * way)])
	if not OS.get_environment("TOUR_STAY").is_empty():
		return
	look(0.0 if way > 0.0 else PI, -0.1)
	await wait(0.6)
	await shot("%s_ship" % ship().site)
	await _walk([pad + Vector3(0, 0, 5 * way)])
	use("Hatch")
	note(await until(func() -> bool: return me.global_position.y > 1000.0, 4.0), "boarded again at " + str(ship().site))
	await _walk([origin + Vector3(0, 0, door.z - 1), origin + Vector3(0, 0, -10.6)])

func _bodies_with_sites(system: String) -> Array:
	var bodies: Dictionary = fleet.Galaxy.SYSTEMS[system].bodies
	return bodies.keys().filter(func(id: String) -> bool: return not str(bodies[id].get("site", "")).is_empty() and str(bodies[id].site) != str(ship().site))


func part_land() -> void:
	if not OS.get_environment("TOUR_BODY").is_empty():
		await _travel(OS.get_environment("TOUR_BODY"))
		return
	var list := _bodies_with_sites(str(ship().system))
	if list.is_empty():
		note(false, "somewhere to land in " + str(ship().system))
		return
	await _travel(list[0])


func part_jump() -> void:
	var goal := OS.get_environment("TOUR_SYSTEM")
	if goal.is_empty():
		goal = "kestrel"
	if ship().mode == "docked":
		if int(ship().pilot) == 0:
			use("PilotSeat")
			await wait(0.5)
		fleet.request_flight.rpc_id(1, "launch", "")
		await until(func() -> bool: return ship().mode == "flying", 14.0)
	fleet.request_flight.rpc_id(1, "jump", goal)
	await until(func() -> bool: return ship().mode == "warping", 3.0)
	await wait(2.4)
	await shot("warp")
	for i in 3: # one after the other, for flicker
		await process_frame
		await shot("warp_%d" % i)
	view.chase = true
	await wait(0.3)
	await shot("warp_outside")
	view.chase = false
	note(await until(func() -> bool: return ship().mode == "flying" and ship().system == goal, 10.0), "jumped to " + goal)
	await wait(1.0)
	await shot("arrived_" + goal)
	view.chase = true
	await wait(0.4)
	await shot("arrived_outside")
	view.chase = false
	await wait(26.0) # the line with the keys gets shorter
	await shot("arrived_later")


## Drives the vehicle on this site's first pad. Runs after part_land with TOUR_STAY set.
func part_ride() -> void:
	var site: Node3D = current_scene.sites[str(ship().site)]
	var vehicles := root.get_node("Vehicles")
	var list: Array = vehicles.all().filter(func(v: Node3D) -> bool: return v.global_position.distance_to(me.global_position) < 200.0)
	note(not list.is_empty(), "%d vehicles wait at %s" % [list.size(), site.site_id])
	if list.is_empty():
		return
	list.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(me.global_position) < b.global_position.distance_to(me.global_position))
	var ride: Node3D = list[0]
	await _walk([Vector3(me.global_position.x, 0, site.position.z - 2.0), ride.global_position + Vector3(4.0, 0, 0)] if site.site_id != "tidewater" else [ride.global_position])
	ride.request_interact.rpc_id(1)
	note(await until(func() -> bool: return me.riding != null, 3.0), "got into the " + str(ride.def.label))
	var from := ride.global_position
	Input.action_press("move_forward")
	if str(ride.def.domain) == "sky":
		Input.action_press("jump")
	await wait(3.0)
	await shot("ride_" + site.site_id)
	Input.action_release("move_forward")
	Input.action_release("jump")
	note(from.distance_to(ride.global_position) > 8.0, "drove %.0f m" % from.distance_to(ride.global_position))


## Flies to the system's belt, mines a rock and fights the raiders there, all through the pilot's own controls.
## Buys a home at the first pad, enlarges and paints it, furnishes it and walks out again.
func part_home() -> void:
	me.request_dev_cheat.rpc_id(1)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var homes: Node = fleet.homes
	var deck: Vector3 = fleet.origin(ship())
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Ship_%d/Airlock" % int(ship().slot))
	note(await until(func() -> bool: return me.global_position.y < 100.0, 6.0), "walked out")
	var door: Vector3 = current_scene.residence_door("industria")
	await _walk([door - Vector3(1.6, 0, 0)])
	look(-PI * 0.5, -0.1)
	await wait(0.4)
	await shot("home_door")
	current_scene.get_node("Residences_industria").request_interact.rpc_id(1)
	note(await until(func() -> bool: return view.services.visible, 4.0), "the residence panel opened")
	await shot("home_panel")
	# Real clicks on the tabs, there and back.
	for title: String in ["Visit", "Your home"]:
		var tab: Button = view.services._tabs.get_children().filter(func(b: Node) -> bool: return b.text == title)[0]
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.position = root.get_final_transform() * tab.get_global_rect().get_center()
		press.global_position = press.position
		for down: bool in [true, false]:
			press = press.duplicate()
			press.pressed = down
			# Both at once: the real mouse pointer may move in between and take the click off the button.
			Input.parse_input_event(press)
		await wait(0.3)
		note(view.services.tab == {"Visit": "visit", "Your home": "rooms"}[title] and view.services._list.get_child_count() > 0, "clicked the tab %s at %s, showing %s" % [title, press.position, view.services.tab])
	view.services.order_home("buy")
	var bought := await until(func() -> bool: return homes.homes.size() == 1, 4.0)
	note(bought, "bought a studio, %s" % view.services.state.said)
	if not bought:
		return
	var index: int = homes.homes.keys()[0]
	view.services.order_home("enter")
	note(await until(func() -> bool: return homes.index_at(me.global_position) == index, 4.0), "went up")
	view.services.close()
	await wait(1.5)
	look(0.0, -0.1)
	await wait(0.5)
	await shot("home_studio")
	var at: Vector3 = homes.origin(index)
	var build := root.get_node("Construction")
	var before: int = build.piece_records().size()
	for row: Array in [["sofa", Vector3(-3.5, 0, -7), 90, 6], ["computer", Vector3(3.5, 0, -7), 270, 0], ["hab_dome", Vector3(0, 0, -7), 0, 0]]:
		build.request_place.rpc_id(1, row[0], at.x + row[1].x, at.y, at.z + row[1].z, float(row[2]), "home-" + str(row[0]), int(row[3]))
		await wait(0.4)
	await until(func() -> bool: return build.piece_records().size() == before + 2, 4.0)
	note(build.piece_records().size() == before + 2, "furnished it, and a dome does not fit: %d placed" % (build.piece_records().size() - before))
	# A bunk to sleep in and a planter that is still empty.
	for row: Array in [["bunk", Vector3(-3.6, 0, -4.4), 90], ["planter", Vector3(3.6, 0, -4.4), 270]]:
		var had: int = build.piece_records().size()
		build.request_place.rpc_id(1, row[0], at.x + row[1].x, at.y, at.z + row[1].z, float(row[2]), "use-" + str(row[0]), 0)
		await until(func() -> bool: return build.piece_records().size() > had, 3.0)
		await _walk([at + Vector3(row[1].x * 0.35, 0, row[1].z)])
		var found: Array = get_nodes_in_group("building").filter(func(n: Node) -> bool: return n.def_id == row[0])
		# The ship has a bunk and a planter of its own.
		found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(me.global_position) < b.global_position.distance_to(me.global_position))
		if found.is_empty():
			note(false, "placed a %s" % row[0])
			continue
		found[0].request_interact.rpc_id(1)
		var want: String = {"bunk": "rested", "planter": "Nothing is ready"}[row[0]]
		note(await until(func() -> bool: return want in me._hud._toast.text, 5.0), "%s: %s" % [found[0].prompt_text, me._hud._toast.text])
	await shot("home_bunk")
	view.services.order_home("trim", 1)
	await wait(1.0)
	view.services.close()
	note(int(homes.homes[index].trim) == 1, "painted the walls, %s" % view.services.state.said)
	look(0.5, -0.15)
	await wait(0.6)
	await shot("home_graphite")
	view.services.order_home("size", 1)
	await wait(1.0)
	note(view.services.visible, "the panel answers inside")
	await shot("home_inside_panel")
	view.services.close()
	look(2.6, -0.2)
	await wait(0.6)
	await shot("home_door_side")
	print("at home ", homes.homes[index], " ", view.services.state.said, " ", view.services.state.credits)
	await _walk([at + Vector3(0, 0, -2)])
	use("Home_%d/Door" % index)
	note(await until(func() -> bool: return me.global_position.y < 100.0, 4.0), "back outside at %s" % me.global_position)


## Counts the enemies this client sees in every camp it is taken to. Needs SERVER=camp_server and CAMP_SITE.
func part_camps() -> void:
	var seen := {}
	var ends := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < ends:
		await wait(0.5)
		for camp: Node3D in get_nodes_in_group("encounter"):
			var here := camp.get_children().filter(func(n: Node) -> bool: return n is CharacterBody3D and n.visible).size()
			if here > 0 and here > int(seen.get(str(camp.get_path()), 0)):
				seen[str(camp.get_path())] = here
				await shot("camp_%s" % camp.name)
	for path: String in seen:
		print("at camp ", path, " client saw ", seen[path])
	note(not seen.is_empty(), "camp enemies reach this client: %d camps" % seen.size())


## Hangs a print in a fresh ship, then builds a small base outside.
func part_base() -> void:
	me.request_dev_cheat.rpc_id(1)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var build := root.get_node("Construction")
	var mode: Node = me.get("_build")
	var deck: Vector3 = fleet.origin(ship())
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), Vector3(0, 0, 0), Vector3(-3.2, 0, 0)])
	mode.enter_mode()
	mode.select_category(3)
	mode.piece_index = 4
	mode.finish = 6
	var said := {}
	for pitch: float in [0.0, 0.15, 0.3, 0.45]:
		for yaw: float in [PI * 0.5, PI * 0.4, PI * 0.6]:
			if not mode.last_valid or said.is_empty():
				look(yaw, pitch)
				await wait(0.3)
				said["%.2f %.2f" % [yaw, pitch]] = mode.last_error
	note(mode.last_valid, "a print fits on the wall, tried %s" % said)
	var before: int = build.piece_records().size()
	mode.request_place()
	await wait(1.0)
	note(build.piece_records().size() == before + 1, "hung it on the wall")
	await shot("wall")
	mode.exit_mode()
	await _walk_to(deck, [Vector3(0, 0, 0), fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Ship_%d/Airlock" % int(ship().slot))
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 6.0), "walked out")
	var pad: Vector3 = current_scene.pad_position("industria", int(ship().pad))
	var site := pad + Vector3(-2, 0, 27)
	await _walk([pad + Vector3(0, 0, 17)])
	var plan := [
		["hab_open", Vector3(-7, 0, 3), 0, 0], ["hab_dome", Vector3(7, 0, 5), 30, 5], ["solar_array", Vector3(-6, 0, -3), 0, 0],
		["solar_small", Vector3(2.5, 0, -2), 0, 0], ["ore_drill", Vector3(-3, 0, 0.6), 0, 0], ["cargo_stack", Vector3(4.5, 0, -5), 15, 2],
		["sofa", Vector3(0, 0, 3), 180, 3], ["planter", Vector3(-2.2, 0, 2.6), 0, 1],
	]
	await _walk([site])
	before = build.piece_records().size()
	for i in plan.size():
		var row: Array = plan[i]
		var at: Vector3 = site + row[1]
		var ground: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0.013, 12, 0.017), at + Vector3(0.013, -12, 0.017), 1))
		at.y = ground.position.y if not ground.is_empty() else me.global_position.y
		var asked: Dictionary = build.plan_place(root.get_node("BuildingRegistry").get_def(row[0]), at, float(row[2]), me.global_position)
		var had: int = build.piece_records().size()
		build.request_place.rpc_id(1, row[0], at.x, at.y, at.z, float(row[2]), "base-%d" % i, int(row[3]))
		var stands := await until(func() -> bool: return build.piece_records().size() > had, 3.0)
		print("at piece ", row[0], " ", "stands" if stands else "refused on %s at %s: %s" % [str(ground.collider.get_path()) if not ground.is_empty() else "nothing", at, str([asked.problem, me._hud._toast.text])])
	note(build.piece_records().size() - before >= plan.size() - 1, "built %d of %d outside" % [build.piece_records().size() - before, plan.size()])
	await _walk([site + Vector3(0, 0, -5)])
	for row: Array in [["base_a", PI], ["base_b", PI * 0.75], ["base_c", PI * 1.25]]:
		look(row[1], -0.12)
		await wait(0.6)
		await shot(row[0])


func part_signals() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	note(await until(func() -> bool: return not fleet.signals.open_to(ship()).is_empty(), 5.0), "signals are known")
	var kinds := OS.get_environment("TOUR_SIGNALS") if OS.has_environment("TOUR_SIGNALS") else "cache,wreck"
	for wanted in kinds.split(","):
		var id := ""
		for one: String in fleet.signals.open_to(ship()):
			if str(fleet.signals.found[one].kind) == wanted:
				id = one
		var at: Vector3 = fleet.signals.found[id].pos
		note(await until(func() -> bool:
			var far: float = at.distance_to(ship().pos)
			_aim_at(at, far, 0.0)
			view._throttle = 1.0 if far > 900.0 else 0.25
			return far < 230.0, 70.0), "flew to a %s" % wanted)
		await shot("near_" + wanted)
		view._throttle = 0.0
		fleet.request_flight.rpc_id(1, "stop", "")
		await until(func() -> bool: return float(ship().speed) < 60.0, 5.0)
		view.order("salvage")
		await wait(1.4)
		await shot("work_" + wanted)
		note(await until(func() -> bool: return not id in fleet.signals.open_to(ship()), 12.0), "the drone finished with the %s, hull %.0f, raiders %d" % [wanted, ship().hp, fleet.combat.raiders.size()])
		await wait(0.6)
		await shot("done_" + wanted)


func part_fight() -> void:
	var system := str(ship().system)
	var belt: String = _belt(system)
	fleet.request_flight.rpc_id(1, "course", belt)
	note(await until(func() -> bool: return str(ship().mode) == "flying" and (ship().pos as Vector3).distance_to(fleet.Galaxy.SYSTEMS[system].bodies[belt].at) < 1100.0, 240.0), "reached the belt")
	fleet.request_flight.rpc_id(1, "stop", "")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var gone: int = fleet.combat.broken.size()
	var mined := await until(func() -> bool:
		var best := {}
		var near := 1e9
		var field: Array = fleet.combat.rocks(system)
		for i in field.size():
			var d: float = (field[i].at as Vector3).distance_to(ship().pos)
			if fleet.combat.rock_there(system, i) and d < near:
				near = d
				best = field[i]
		_aim_at(best.at, near - float(best.radius), 700.0)
		return fleet.combat.broken.size() > gone, 25.0)
	note(mined, "blew up a rock with the lasers")
	await shot("mined")
	var purse := [0]
	var seen := [false]
	var downs := [0]
	var last := [{}]
	var beaten := await until(func() -> bool:
		var best := {}
		var near := 1e9
		for id: int in fleet.combat.raiders:
			var raider: Dictionary = fleet.combat.raiders[id]
			var d: float = (raider.pos as Vector3).distance_to(ship().pos)
			if str(raider.system) == system and d < near:
				near = d
				best = raider
		if best.is_empty():
			if seen[0]:
				downs[0] = 1
			view._throttle = 0.1
			return seen[0]
		seen[0] = true
		last[0] = best
		_aim_at(best.pos, near, 900.0)
		if near < 500.0 and purse[0] == 0:
			purse[0] = 1
			view.chase = true
			shot("raider")
		return ship().mode != "flying", 45.0)
	Input.action_release("attack")
	note(seen[0], "raiders came")
	note(beaten and downs[0] == 1, "beat a raider, hull %.0f shield %.0f, mode %s, last %s" % [ship().hp, ship().shield, ship().mode, last[0]])
	await wait(0.5)
	await shot("after_fight")


func _belt(system: String) -> String:
	for id: String in fleet.Galaxy.SYSTEMS[system].bodies:
		if str(fleet.Galaxy.SYSTEMS[system].bodies[id].kind) == "belt":
			return id
	return ""


## Steers with the same stick the mouse moves and holds the trigger when on target.
func _aim_at(at: Vector3, distance: float, fire_range: float) -> void:
	var way: Vector3 = (ship().rot as Quaternion).inverse() * (at - (ship().pos as Vector3)).normalized()
	view._stick = Vector2(way.x, -way.y).limit_length(1.0) * 1.6 if way.z < 0.0 else Vector2(signf(way.x), 0)
	view._stick = (view._stick as Vector2).limit_length(1.0)
	view._throttle = 0.7 if distance > 500.0 else 0.15
	if way.z < -0.97 and distance < fire_range:
		Input.action_press("attack")
	else:
		Input.action_release("attack")


func _mine() -> Dictionary:
	return fleet.ship_of(str(me.character_id))


## Alpha's half of tests/duo.sh: furnish the ship, repaint nothing, and wait for a visitor.
func part_host() -> void:
	me.request_dev_cheat.rpc_id(1)
	var deck: Vector3 = fleet.origin(_mine())
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), Vector3(0, 0, 0)])
	var build := root.get_node("Construction")
	var sofas := func() -> int:
		return get_nodes_in_group("building").filter(func(p: Node) -> bool: return str(p.def_id) == "sofa" and int(p.finish) == 6).size()
	build.request_place.rpc_id(1, "sofa", deck.x + 3.0, deck.y, deck.z, 270.0, "host-1", 6)
	note(await until(func() -> bool: return sofas.call() == 1, 8.0), "placed a gilded sofa")
	var visitor := func() -> bool:
		return get_nodes_in_group("player").any(func(p: Node3D) -> bool: return p != me and p.global_position.distance_to(deck) < 14.0)
	note(await until(visitor, 40.0), "bravo came aboard")
	look(PI)
	await wait(0.6)
	await shot("visitor")
	await wait(6.0)


## Bravo's half: out of the own ship, over to alpha's, and in through the hatch.
func part_guest() -> void:
	note(fleet.ships.size() == 2 or await until(func() -> bool: return fleet.ships.size() == 2, 10.0), "both ships are known")
	var deck: Vector3 = fleet.origin(_mine())
	var door: Vector3 = fleet.Layout.airlock_point(fleet.hull_spec(_mine()))
	await _walk([deck + door])
	use("Ship_%d/Airlock" % int(_mine().slot))
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 4.0), "walked out")
	var theirs: Dictionary = fleet.ships[1 - int(_mine().slot)]
	var here: Vector3 = current_scene.pad_position("industria", int(_mine().pad))
	var there: Vector3 = current_scene.pad_position("industria", int(theirs.pad))
	await wait(0.5)
	await shot("two_ships")
	await _walk([here + Vector3(0, 0, 17), Vector3(there.x, 0, there.z + 17), there + Vector3(0, 0, 5.6)])
	use("Hull_%d/Hatch" % int(theirs.slot))
	note(await until(func() -> bool: return me.global_position.distance_to(fleet.origin(theirs)) < 20.0, 10.0), "boarded alpha's ship")
	await _walk([fleet.origin(theirs) + Vector3(0, 0, 4)])
	look(0.0)
	await wait(0.8)
	var sofas := get_nodes_in_group("building").filter(func(p: Node) -> bool: return str(p.def_id) == "sofa" and int(p.finish) == 6)
	note(sofas.size() == 1, "sees alpha's gilded sofa")
	await shot("aboard_alpha")


## After the restart.
func part_again() -> void:
	var sofas := get_nodes_in_group("building").filter(func(p: Node) -> bool: return str(p.def_id) == "sofa" and int(p.finish) == 6)
	note(sofas.size() == 1, "the sofa is still there with its finish")
	note(not _mine().is_empty() and fleet.ships.size() == 2, "both ships were saved")
	note(me.global_position.distance_to(fleet.origin(_mine())) < 14.0, "back aboard at %s" % (me.global_position - fleet.origin(_mine())))
	await shot("again")


## What an older save brings back. Run it with SAVE set to a copy.
func part_loaded() -> void:
	await wait(2.0)
	var pieces: Array = get_nodes_in_group("building").filter(func(n: Node) -> bool: return n.owner_character_id == me.character_id)
	print("at loaded level %d, xp %d, class %s, bag %d stacks, pieces of mine %d, homes %d, place %s" % [me.level, me.xp, me.class_id, me.inventory.items.size(), pieces.size(), fleet.homes.homes.size(), me.global_position])
	note(me.inventory.items.size() > 0 and pieces.size() > 0, "the bag and the buildings came back")
	await shot("loaded")


## Hires an engineer at the trade terminal and meets her aboard. Needs SERVER=rich_server.
func part_crew() -> void:
	me.request_dev_cheat.rpc_id(1)
	var deck: Vector3 = fleet.origin(ship())
	fleet.request_trade.rpc_id(1, "crew_hire", "wren", 1)
	await wait(0.5)
	note(ship().crew.is_empty(), "nobody is hired from inside the ship")
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Ship_%d/Airlock" % int(ship().slot))
	note(await until(func() -> bool: return me.global_position.y < 100.0, 6.0), "walked out")
	fleet.request_trade.rpc_id(1, "crew_hire", "wren", 1)
	note(await until(func() -> bool: return fleet.Crew.aboard(ship()).has("wren"), 4.0), "hired the engineer: %s" % ship().crew)
	await until(func() -> bool: return view.services.visible, 3.0)
	view.services.tab = "crew"
	view.services._refresh()
	await wait(0.4)
	await shot("crew_panel")
	view.services.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var side: float = current_scene._hatch_side(str(ship().site))
	await _walk([current_scene.pad_position(str(ship().site), int(ship().pad)) + Vector3(0, 0, 5 * side)])
	use("Hull_%d/Hatch" % int(ship().slot))
	note(await until(func() -> bool: return me.global_position.y > 1000.0, 6.0), "back aboard")
	await wait(1.5)
	var who: Node3D = current_scene.interior(int(ship().slot)).get_node_or_null("Crew_wren")
	note(who != null, "she stands aboard")
	if who == null:
		return
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), Vector3(0.6, 0, who.position.z)])
	look(-PI * 0.5, -0.1)
	await wait(1.0)
	await shot("crew_aboard")
	who.request_interact.rpc_id(1)
	note(await until(func() -> bool: return me._dialogue != null and me._dialogue.visible, 4.0), "she talks")
	await wait(0.4)
	await shot("crew_talk")


## Answers a distress call that is a trap and fights the way out. Needs SERVER=pilot_server, in a system with a call.
func part_trap() -> void:
	var system := str(ship().system)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var calls: Array = fleet.signals.open_to(ship()).filter(func(id: String) -> bool: return str(fleet.signals.found[id].kind) == "distress")
	note(not calls.is_empty(), "there is a distress call in %s" % system)
	if calls.is_empty():
		return
	var at: Vector3 = fleet.signals.found[calls[0]].pos
	note(await until(func() -> bool:
		var far: float = at.distance_to(ship().pos)
		_aim_at(at, far, 0.0)
		view._throttle = 1.0 if far > 900.0 else 0.25
		return far < 230.0, 60.0), "flew to the call")
	view._throttle = 0.0
	fleet.request_flight.rpc_id(1, "stop", "")
	await until(func() -> bool: return float(ship().speed) < 60.0, 6.0)
	var before: int = fleet.combat.raiders.size()
	var freight: int = int(ship().cargo.get("medicine", 0))
	view.order("salvage")
	note(await until(func() -> bool: return fleet.combat.raiders.size() >= before + 2, 4.0), "it was a trap, raiders %d then %d" % [before, fleet.combat.raiders.size()])
	await shot("trap")
	var most := [fleet.combat.raiders.size()]
	var told := [0]
	var over := await until(func() -> bool:
		var best := {}
		var near := 1e9
		for id: int in fleet.combat.raiders:
			var raider: Dictionary = fleet.combat.raiders[id]
			var d: float = (raider.pos as Vector3).distance_to(ship().pos)
			if str(raider.system) == system and d < near:
				near = d
				best = raider
		most[0] = maxi(most[0], fleet.combat.raiders.size())
		if Time.get_ticks_msec() > told[0]:
			told[0] = Time.get_ticks_msec() + 4000
			print("at fight %d s: hull %.0f shield %.0f speed %.0f, %d raiders, nearest %.0f m with %.0f%%" % [Time.get_ticks_msec() / 1000, ship().hp, ship().shield, ship().speed, fleet.combat.raiders.size(), near, 100.0 * float(best.get("hp", 0.0))])
		if best.is_empty():
			return true
		_aim_at(best.pos, near, 900.0)
		return ship().mode != "flying", 75.0)
	Input.action_release("attack")
	view._throttle = 0.0
	print("at trap end: mode %s, hull %.0f, shield %.0f, raiders left %d of %d, medicine %d" % [ship().mode, ship().hp, ship().shield, fleet.combat.raiders.size(), most[0], int(ship().cargo.get("medicine", 0)) - freight])
	note(over, "the ambush ended, one way or the other")


## Visits every star system and lands once in each. Needs SERVER=pilot_server, because no tank lasts that long.
func part_circuit() -> void:
	for system: String in (["kestrel", "vesper", "ashmere", "tidewater", "veil", "halcyon"] if OS.get_environment("TOUR_SYSTEMS").is_empty() else Array(OS.get_environment("TOUR_SYSTEMS").split(","))):
		var began := Time.get_ticks_msec()
		if ship().mode == "docked":
			if int(ship().pilot) == 0:
				use("PilotSeat")
				await until(func() -> bool: return int(ship().pilot) != 0, 3.0)
			fleet.request_flight.rpc_id(1, "launch", "")
			await until(func() -> bool: return ship().mode == "flying", 14.0)
		fleet.request_flight.rpc_id(1, "jump", system)
		var there := await until(func() -> bool: return ship().mode == "flying" and ship().system == system, 14.0)
		note(there, "jumped to %s" % system)
		if not there:
			return
		var goals := _bodies_with_sites(system)
		fleet.request_flight.rpc_id(1, "course", goals[0])
		var close := await until(func() -> bool: return fleet.landable(ship()) == goals[0], 240.0)
		await shot("circuit_" + system)
		fleet.request_flight.rpc_id(1, "land", "")
		note(close and await until(func() -> bool: return ship().mode == "docked", 16.0), "landed on %s, hull %.0f, %d s after launch" % [goals[0], ship().hp, (Time.get_ticks_msec() - began) / 1000])
		if ship().mode != "docked":
			return
		if system.begins_with("far_"):
			await _set_foot(goals[0])
		elif not left_world.is_empty():
			note(await until(func() -> bool: return not current_scene.sites.has(left_world), 60.0), "%s closed behind us" % left_world)


var left_world := ""


## Out of the ship and onto an uncharted world, and back aboard.
func _set_foot(site: String) -> void:
	note(await until(func() -> bool: return current_scene.sites.has(site) and current_scene.sites[site].built, 8.0), "%s is there, %s" % [site, fleet.Galaxy.SITES[site].name])
	var hull: Node3D = current_scene.get_node("Ships/Hull_%d" % int(ship().slot))
	note(hull.visible and fleet.Galaxy.site_at(hull.global_position) == site, "the ship stands on its pad")
	if int(ship().pilot) != 0:
		fleet.request_leave_seat.rpc_id(1)
		await wait(1.0)
	await _walk_out()
	var rides: Array = root.get_node("Vehicles").all().filter(func(one: Node3D) -> bool: return fleet.Galaxy.site_at(one.global_position) == site)
	note(rides.size() == 3, "vehicles beside the pads: %s" % [rides.map(func(one: Node3D) -> String: return "%s %s" % [one.kind, (one.global_position - fleet.Galaxy.SITES[site].at).snapped(Vector3.ONE)])])
	note(fleet.wilds.found.has(site), "first landing: %s" % fleet.wilds.found.get(site, {}))
	print("at strain %.3f, hazard %s" % [fleet.wilds.strain.get(root.multiplayer.get_unique_id(), 0.0), load("res://game/hazards.gd").at(self, me.global_position)])
	left_world = site


## Collects from a solar panel and a drill, and uses a wall med kit. Needs SERVER=works_server.
func part_works() -> void:
	me.request_dev_cheat.rpc_id(1)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var build := root.get_node("Construction")
	var mode: Node = me.get("_build")
	var deck: Vector3 = fleet.origin(ship())
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), Vector3(0, 0, 0), Vector3(-3.2, 0, 0)])
	mode.enter_mode()
	mode.select_category(mode.categories().find("living"))
	mode.piece_index = root.get_node("BuildingRegistry").ids_in_category("living").find("med_kit_wall")
	for pitch: float in [0.0, 0.15, 0.3]:
		for yaw: float in [PI * 0.5, PI * 0.4, PI * 0.6]:
			if not mode.last_valid:
				look(yaw, pitch)
				await wait(0.4)
	mode.request_place()
	await wait(1.0)
	mode.exit_mode()
	await _use_piece("med_kit_wall", "patches you up")
	note(float(me._health.current) > 30.0, "health is %.0f after the med kit" % float(me._health.current))
	await _use_piece("med_kit_wall", "It refills")
	await _walk_to(deck, [Vector3(0, 0, 0), fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Ship_%d/Airlock" % int(ship().slot))
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 6.0), "walked out")
	var pad: Vector3 = current_scene.pad_position("industria", int(ship().pad))
	var site := pad + Vector3(-2, 0, 27)
	await _walk([pad + Vector3(0, 0, 17), site])
	for row: Array in [["solar_small", Vector3(2.5, 0, -2), "Collected 40"], ["ore_drill", Vector3(-3, 0, 0.6), "Collected 12"]]:
		var at: Vector3 = site + row[1]
		var ground: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0.013, 12, 0.017), at + Vector3(0.013, -12, 0.017), 1))
		build.request_place.rpc_id(1, row[0], at.x, ground.position.y, at.z, 0.0, "works-" + str(row[0]), 0)
		await wait(1.2)
		await _use_piece(row[0], row[2])
		await _use_piece(row[0], "Nothing is ready")


func _use_piece(id: String, want: String) -> void:
	var found: Array = get_nodes_in_group("building").filter(func(n: Node) -> bool: return str(n.def_id) == id)
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(me.global_position) < b.global_position.distance_to(me.global_position))
	if found.is_empty():
		note(false, "there is a %s" % id)
		return
	found[0].request_interact.rpc_id(1)
	note(await until(func() -> bool: return want in me._hud._toast.text, 5.0), "%s: %s" % [id, me._hud._toast.text])
	await shot("use_" + id)


## Buys illegal freight on Glowmire and flies it into a patrolled system. Start in ashmere, SERVER=works_server.
func part_smuggle() -> void:
	var deck: Vector3 = fleet.origin(ship())
	if ship().mode == "flying":
		fleet.request_flight.rpc_id(1, "course", "glowmire")
		await until(func() -> bool: return fleet.landable(ship()) == "glowmire", 240.0)
		fleet.request_flight.rpc_id(1, "land", "")
		await until(func() -> bool: return ship().mode == "docked", 16.0)
	note(str(ship().site) == "glowmire", "docked on %s" % ship().site)
	if int(ship().pilot) != 0:
		fleet.request_leave_seat.rpc_id(1)
		await wait(1.0)
	await _walk_to(deck, [Vector3(0, 0, 0), fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Ship_%d/Airlock" % int(ship().slot))
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 6.0), "walked out")
	fleet.request_trade.rpc_id(1, "buy_good", "ghost_cores", 2)
	note(await until(func() -> bool: return int(ship().cargo.get("ghost_cores", 0)) == 2, 4.0), "bought two ghost cores, cargo %s" % ship().cargo)
	await until(func() -> bool: return view.services.visible, 2.0)
	await shot("smuggle_buy")
	view.services.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var side: float = current_scene._hatch_side("glowmire")
	await _walk([current_scene.pad_position("glowmire", int(ship().pad)) + Vector3(0, 0, 5 * side)])
	use("Hull_%d/Hatch" % int(ship().slot))
	await until(func() -> bool: return me.global_position.y > 1000.0, 6.0)
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), Vector3(0, 0, 0), Vector3(0, 0, -10.6)])
	use("PilotSeat")
	await until(func() -> bool: return int(ship().pilot) != 0, 4.0)
	fleet.request_flight.rpc_id(1, "launch", "")
	await until(func() -> bool: return ship().mode == "flying", 14.0)
	var heard := []
	fleet.ship_event.connect(func(_slot: int, kind: String, text: String) -> void: heard.append(kind + ": " + text))
	for system: String in ["kestrel", "halcyon"]:
		fleet.request_flight.rpc_id(1, "jump", system)
		await until(func() -> bool: return ship().mode == "flying" and ship().system == system, 14.0)
	note(await until(func() -> bool: return not ship().cargo.has("ghost_cores"), 4.0), "the patrol took them: %s" % [heard])
	await shot("smuggle_caught")


## After a restart: the ship still stands on the uncharted world it was left on. Needs SAVE from a circuit that ended there.
func part_back() -> void:
	var where := str(ship().site)
	note(fleet.Galaxy.is_wild(where), "the ship is still on %s" % where)
	note(await until(func() -> bool: return current_scene.sites.has(where) and current_scene.sites[where].built, 15.0), "the world is there again")
	note(fleet.wilds.found.has(where), "it remembers who came first: %s" % fleet.wilds.found.get(where, {}))
	await _walk_out()


## Stays where it is until it is stopped. For tests that a server script leads.
func part_idle() -> void:
	await wait(600.0)
## Goes and stands somewhere, looking at something. Needs SERVER=look_server.
func _go(label: String, at: Vector3, target: Vector3) -> void:
	var order := FileAccess.open(out + "/part.txt", FileAccess.WRITE)
	order.store_string("%f %f %f" % [at.x, at.y, at.z])
	order.close()
	DirAccess.rename_absolute(out + "/part.txt", out + "/goto.txt")
	if not await until(func() -> bool: return Vector2(me.global_position.x - at.x, me.global_position.z - at.z).length() < 4.0, 8.0):
		note(false, "went to %s" % label)
		return
	for i in 12:
		var way := target - me.global_position - Vector3(0, 1.6, 0)
		look(atan2(-way.x, -way.z), clampf(atan2(way.y, Vector2(way.x, way.z).length()), -0.6, 0.6))
		await wait(0.25)
	await shot("look_" + label)
	print("at %s stands at %s, floor %s, camera %s" % [label, me.global_position, me.is_on_floor(), root.get_camera_3d().global_position])


## What M saw wrong and what replaced it, one picture each.
func part_look() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var pad: Vector3 = current_scene.pad_position("industria", int(ship().pad))
	await _go("docked", pad + Vector3(11, 0.5, 12), pad + Vector3(0, 2, 0))
	for id: String in ["ind_board", "cin_board"]:
		var board: Array = get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return str(n.name) == id or str(n.get("spot_id")) == id or str(n.get("npc_id")) == id)
		if board.is_empty():
			note(false, "found " + id)
			continue
		var front: Vector3 = board[0].global_transform.basis.z.normalized()
		await _go(id, board[0].global_position + front * 5.0 + Vector3(1.0, 0.6, 0), board[0].global_position + Vector3(0, 1.2, 0))
	var solids := current_scene.get_node_or_null("Outpost/SkylineSolids")
	if solids != null:
		for i in [0, 2, 4]:
			var body: Node3D = solids.get_child(i)
			await _go("valley_%d" % i, body.global_position + Vector3(-signf(body.global_position.x) * 16.0, 3, 6), body.global_position + Vector3(0, 3, 0))
	var sites: Dictionary = fleet.Galaxy.SITES
	await _go("cinder", (sites.cinder.at as Vector3) + Vector3(20, 2, 0), (sites.cinder.at as Vector3) + Vector3(0, 3, -20))
	await _go("cinder_east", (sites.cinder.at as Vector3) + Vector3(20, 2, -24), (sites.cinder.at as Vector3) + Vector3(0, 3, -24))
	await _go("yara", (sites.meridian.at as Vector3) + Vector3(22, 0.3, 5.0), (sites.meridian.at as Vector3) + Vector3(22, 1.2, 0))
	await _go("yara_near", (sites.meridian.at as Vector3) + Vector3(23.4, 0.3, 2.6), (sites.meridian.at as Vector3) + Vector3(22, 1.4, -1.2))
	# The blade, then the seat, the engines and a jump.
	await _go("aboard", fleet.origin(ship()) + Vector3(0, 0.2, -9.5), fleet.origin(ship()) + Vector3(0, 1.6, -16))
	use("PilotSeat")
	note(await until(func() -> bool: return int(ship().pilot) != 0, 4.0), "sits in the seat")
	view.chase = true
	await wait(0.8)
	await shot("look_docked_out")
	fleet.request_flight.rpc_id(1, "launch", "")
	await until(func() -> bool: return ship().mode == "flying", 14.0)
	view._throttle = 0.0
	await wait(1.5)
	await shot("look_still")
	view._throttle = 0.5
	await wait(1.5)
	await shot("look_half")
	view._throttle = 1.0
	Input.action_press("sprint")
	await wait(2.0)
	await shot("look_boost")
	Input.action_release("sprint")
	view._stick = Vector2(0.8, 0.3)
	await wait(1.2)
	fleet.request_flight.rpc_id(1, "jump", "kestrel")
	await wait(3.6)
	await shot("look_jump_out")
	view.chase = false
	await wait(0.6)
	await shot("look_jump")


## The rooms above and below the ship, the lift, and the teleporter pad with its menu. Needs SERVER=look_server.
func part_decks() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var order := FileAccess.open(out + "/goto.txt", FileAccess.WRITE)
	order.store_string("decks")
	order.close()
	var deck: Vector3 = fleet.origin(ship())
	note(await until(func() -> bool: return int(ship().upgrades.get("decks", 0)) == 2, 6.0), "the ship has more decks")
	await wait(1.0)
	await _go("deck_main", deck + Vector3(0, 0.2, 2), deck + Vector3(0, 1.6, -7))
	for y: float in [-8.0, 8.0]:
		await _go("deck_%d" % int(y), deck + Vector3(0, y + 0.2, 4), deck + Vector3(0, y + 1.6, -7))
		look(PI, -0.1)
		await wait(0.6)
		await shot("look_deck_%d_back" % int(y))
	await _go("deck_main2", deck + Vector3(0, 0.2, 2), deck + Vector3(0, 1.6, -7))
	me.request_dev_cheat.rpc_id(1)
	var mode: Node = me.get("_build")
	mode.enter_mode()
	mode.select_category(mode.categories().find("living"))
	mode.piece_index = root.get_node("BuildingRegistry").ids_in_category("living").find("teleporter")
	for pitch: float in [-0.35, -0.5, -0.25]:
		for yaw: float in [0.0, PI * 0.5, PI, -PI * 0.5]:
			if not mode.last_valid:
				look(yaw, pitch)
				await wait(0.4)
	await shot("look_pad_ghost")
	mode.request_place()
	await wait(1.2)
	mode.exit_mode()
	var pads: Array = get_nodes_in_group("building").filter(func(n: Node) -> bool: return str(n.def_id) == "teleporter")
	note(pads.size() == 1, "a teleporter pad stands aboard")
	if pads.is_empty():
		return
	pads[0].request_interact.rpc_id(1)
	note(await until(func() -> bool: return view.services.visible, 4.0), "its menu opened")
	await wait(0.6)
	await shot("look_pad_menu")
	view.services.close()
	await wait(0.3)
	await shot("look_pad")


## The launch and the landing from the seat, from outside and from beside the pad. BODY is where to land first.
func part_launch() -> void:
	var body := OS.get_environment("BODY")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if int(ship().pilot) == 0:
		var origin: Vector3 = fleet.origin(ship())
		await _walk_to(origin, [Vector3(0, 0, me.global_position.z - origin.z), Vector3(0, 0, -10.6)])
		look(0.0, 0.0)
		await wait(0.3)
		await shot("la_before")
		use("PilotSeat")
		await until(func() -> bool: return view._was_pilot, 3.0)
		for i in 4:
			await shot("la_seat_%d" % i)
			await wait(0.3)
	if not body.is_empty():
		if ship().mode == "docked":
			fleet.request_flight.rpc_id(1, "launch", "")
			await until(func() -> bool: return ship().mode == "flying", 25.0)
		var system := OS.get_environment("TOUR_SYSTEM")
		if not system.is_empty() and ship().system != system:
			fleet.request_flight.rpc_id(1, "jump", system)
			note(await until(func() -> bool: return ship().mode == "flying" and ship().system == system, 25.0), "jumped to %s" % system)
		fleet.request_flight.rpc_id(1, "course", body)
		await until(func() -> bool: return fleet.landable(ship()) == body, 240.0)
		await _sequence("land", "la_%s_in" % body, false)
	await wait(1.0)
	await shot("la_%s_docked" % body)
	view.chase = true
	await wait(0.5)
	await shot("la_%s_docked_out" % body)
	view.chase = false
	await _sequence("launch", "la_%s_up" % body, false)
	note(ship().mode == "flying", "launched from %s" % body)
	await _sequence("land", "la_%s_down_out" % body, true)
	note(ship().mode == "docked", "landed at %s" % ship().site)
	await _sequence("launch", "la_%s_up_out" % body, true)
	view.chase = false
	fleet.request_flight.rpc_id(1, "land", "")
	await wait(2.0)
	var from := Time.get_ticks_msec()
	fleet.request_flight.rpc_id(1, "skip", "")
	await until(func() -> bool: return ship().mode == "docked", 16.0)
	note(Time.get_ticks_msec() - from < 3500, "the landing was skipped in %d ms" % (Time.get_ticks_msec() - from))
	fleet.request_leave_seat.rpc_id(1)
	await until(func() -> bool: return not view._was_pilot, 3.0)
	for i in 3:
		await shot("la_leave_%d" % i)
		await wait(0.3)
	await _walk_to(fleet.origin(ship()), [Vector3(0, 0, 0), fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Ship_%d/Airlock" % int(ship().slot))
	await until(func() -> bool: return me.global_position.y < 1000.0, 6.0)
	# Somebody else's ship on the same pads, as a person beside them sees it.
	var site := str(ship().site)
	var other: Dictionary = ship().duplicate(true)
	other.merge({"slot": 9, "pad": 1 - mini(1, int(ship().pad)), "mode": "docked", "pilot": 0, "name": "Neighbour"}, true)
	fleet.ships[9] = other
	fleet.ships_changed.emit()
	var pad: Vector3 = current_scene.pad_position(site, int(other.pad))
	for mode: String in ["launching", "landing"]:
		other.mode = mode
		other.timer = 10.0
		fleet.ships_changed.emit()
		var next := 0.8
		while float(other.timer) > 0.0:
			other.timer = float(other.timer) - root.get_process_delta_time()
			# The server knows nothing of this ship and takes it off the list now and then.
			if not is_same(fleet.ships.get(9), other):
				fleet.ships[9] = other
				fleet.ships_changed.emit()
			if current_scene.hull(9) == null:
				await process_frame
				continue
			var hull: Node3D = current_scene.hull(9)
			var way := hull.global_position + Vector3(0, 2, 0) - me.global_position
			look(atan2(-way.x, -way.z), clampf(atan2(way.y - 1.6, Vector2(way.x, way.z).length()), -0.5, 1.3))
			if 10.0 - float(other.timer) > next:
				await shot("la_%s_beside_%s_%.1f" % [body, mode, next])
				next += 1.4
			await process_frame
		other.mode = "docked"
		fleet.ships_changed.emit()
		await wait(0.6)
	await shot("la_%s_beside_end" % body)
	note(pad.distance_to(current_scene.hull(9).global_position) < 0.01, "the neighbour stands on the pad again")
	fleet.ships.erase(9)


func _sequence(order: String, label: String, outside: bool) -> void:
	view.chase = outside
	fleet.request_flight.rpc_id(1, order, "")
	var mode := "launching" if order == "launch" else "landing"
	if not await until(func() -> bool: return ship().mode == mode, 3.0):
		note(false, "%s began" % order)
		return
	var began := Time.get_ticks_msec()
	var next := 0.6
	while ship().mode == mode and Time.get_ticks_msec() - began < 25000:
		if (Time.get_ticks_msec() - began) * 0.001 > next:
			await shot("%s_%04.1f" % [label, next])
			next += 1.2
		await process_frame
	await wait(0.4)
	await shot(label + "_end")


## An energy blade out, lit by the first swing, and put out by itself. Needs SERVER=look_server.
func part_blade() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_order("blade")
	var held := func() -> bool: return str(me.get("held_def")).begins_with("arc_blade")
	note(await until(held, 6.0), "holds the blade")
	var pad: Vector3 = current_scene.pad_position("industria", 0)
	await _go("blade_off", pad + Vector3(11, 0.5, 14), pad + Vector3(30, 1.2, 40))
	var lit := func() -> bool: return int(me.combat_flags) & 512 != 0
	note(not lit.call(), "it starts switched off")
	Input.action_press("attack")
	await wait(0.15)
	Input.action_release("attack")
	note(await until(lit, 2.0), "the first swing lights it")
	await wait(0.7)
	await shot("look_blade_on")
	await _front("blade_front_on")
	var from := Time.get_ticks_msec()
	note(await until(func() -> bool: return not lit.call(), 30.0), "it goes out by itself after %d s" % ((Time.get_ticks_msec() - from) / 1000))
	await wait(0.8)
	await shot("look_blade_out")
	await _front("blade_front_out")


## The player from the front.
func _front(label: String) -> void:
	var mine := root.get_camera_3d()
	var eye := Camera3D.new()
	eye.fov = 45.0
	root.add_child(eye)
	var ahead: Vector3 = -mine.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var chest: Vector3 = me.global_position + Vector3.UP
	eye.look_at_from_position(chest + ahead * 2.6 + ahead.cross(Vector3.UP) * 1.2 + Vector3.UP * 0.4, chest)
	eye.current = true
	await wait(0.1)
	await shot(label)
	mine.current = true
	eye.queue_free()


func _order(text: String) -> void:
	var file := FileAccess.open(out + "/part.txt", FileAccess.WRITE)
	file.store_string(text)
	file.close()
	DirAccess.rename_absolute(out + "/part.txt", out + "/goto.txt")


## Nocturne and the hour on the older worlds, with the frame rate at each spot. Needs SERVER=look_server.
func part_worlds() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var spots := {
		"nocturne": [[Vector2(-15, 12), Vector2(0, -20)], [Vector2(0, -20), Vector2(0, -60)], [Vector2(0, -56), Vector2(0, -95)], [Vector2(27, -45), Vector2(27, -66)], [Vector2(56, 14), Vector2(86, 26)], [Vector2(-60, -39), Vector2(-88, -42)], [Vector2(62, 78), Vector2(80, 84)], [Vector2(-14, 83), Vector2(0, 88)]],
		"rustfall": [[Vector2(0, 16), Vector2(0, -20)]], "frosthollow": [[Vector2(0, 16), Vector2(0, -20)]], "glowmire": [[Vector2(0, 16), Vector2(0, -20)]], "cinder": [[Vector2(0, 16), Vector2(0, -20)]],
	}
	for site: String in spots:
		var i := 0
		for pair: Array in spots[site]:
			var world: Node3D = current_scene.sites[site]
			var at := Vector3(pair[0].x, world.height(pair[0].x, pair[0].y) + 0.6, pair[0].y)
			var to := Vector3(pair[1].x, world.height(pair[1].x, pair[1].y) + 1.6, pair[1].y)
			await _go("%s_%d" % [site, i], world.to_global(at), world.to_global(to))
			if i == 0:
				await wait(3.0)
				await shot("look_%s_%d" % [site, i])
			print("at %s %d: %d fps" % [site, i, Engine.get_frames_per_second()])
			i += 1


## Jumps from star to star, always to the nearest one not seen yet, until all have been visited.
func part_grand() -> void:
	var systems: Dictionary = fleet.Galaxy.SYSTEMS
	_wish("fly halcyon_w0")
	await until(func() -> bool: return str(ship().mode) == "flying", 20.0)
	view.chase = true
	var left := systems.keys()
	left.erase(str(ship().system))
	var seen := 1
	while not left.is_empty():
		var here := str(ship().system)
		left.sort_custom(func(a: String, b: String) -> bool: return fleet.Galaxy.jump_cost(here, a) < fleet.Galaxy.jump_cost(here, b))
		var goal: String = left.pop_front()
		_wish("fuel")
		await until(func() -> bool: return float(ship().fuel) > 500.0, 5.0)
		fleet.request_flight.rpc_id(1, "jump", goal)
		if seen == 1:
			await wait(2.5)
			await shot("grand_warp")
		var came := await until(func() -> bool: return ship().mode == "flying" and ship().system == goal, 15.0)
		note(came, "jumped to " + goal)
		seen += int(came)
		await wait(1.2)
		await shot("grand_%02d_%s" % [seen, goal])
	note(seen >= 25, "%d star systems visited in one flight" % seen)


## Goes to a place, looks at its pod station and rides both ways with a picture every second.
## POD_SITES lists the places. Needs SERVER=pod_host. CROWD=1 watches others come and go first.
func part_pods() -> void:
	var pods: Node = fleet.pods
	if OS.has_environment("PICK"):
		for pick in OS.get_environment("PICK").split(","):
			await _pick_site(pick)
	for site: String in (OS.get_environment("POD_SITES") if OS.has_environment("POD_SITES") else "industria").split(","):
		_wish(site)
		note(await until(func() -> bool: return str(ship().site) == site, 20.0), "the ship is above " + site)
		await wait(1.0)
		await shot("pod_%s_window" % site)
		var lock: Node3D = get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return str(n.name) == "Airlock" and fleet.Galaxy.ship_slot_at(n.global_position) == int(ship().slot))[0]
		await _put(lock.global_position + Vector3(0, -1.4, -1.6), PI)
		await shot("pod_%s_lock" % site)
		lock.request_interact.rpc_id(1)
		note(await until(func() -> bool: return not pods.ride_of(root.multiplayer.get_unique_id()).is_empty(), 10.0), "a pod down to " + site)
		await _ride_pictures("pod_%s_down" % site)
		var station: Node3D = pods.station(site)
		if station == null:
			note(false, "no station at " + site)
			continue
		note(me.global_position.distance_to(station.global_position) < 12.0, "stands at the station of " + site)
		look(station.global_rotation.y, -0.1)
		await wait(0.6)
		await shot("pod_%s_arrived" % site)
		me.get_node("CameraRig").rotation.y = station.global_rotation.y + PI
		await wait(0.4)
		await shot("pod_%s_out" % site)
		await _pod_views(station, site)
		if OS.get_environment("TOWN") == site:
			await _town_beacon(site)
		if OS.get_environment("CROWD") == site:
			_wish("crowd")
			await wait(2.0)
			for i in 12:
				await _from(station, Vector3(9.0, 2.6, 9.0) if i < 6 else Vector3(-2.0, 1.7, 14.0), Vector3(0, 4.0 if i < 6 else 9.0, -4.0), "pod_%s_crowd_%02d" % [site, i])
				await wait(1.3)
		await _put(station.global_transform * Vector3(-2.6 if station.tubes.size() > 2 else 0.0, 0.2, 2.8), station.global_rotation.y)
		await wait(1.2)
		await shot("pod_%s_terminal" % site)
		station.get_node("PodTerminal_0").request_interact.rpc_id(1)
		if ship().size() > 0 and view.pod.panel_open() or OS.has_environment("CROWD"):
			await wait(1.0)
			await shot("pod_%s_list" % site)
			pods.request_ride.rpc_id(1, int(ship().slot))
			view.pod.close_panel()
		note(await until(func() -> bool: return not pods.ride_of(root.multiplayer.get_unique_id()).is_empty(), 4.0), "the terminal at %s calls a pod" % site)
		await _ride_pictures("pod_%s_up" % site)
		note(fleet.ship_at(me.global_position).size() > 0, "back aboard from " + site)
		await wait(0.6)
		await shot("pod_%s_aboard" % site)


## The screen where the pilot picks a landing site, and the ship on the ground there.
func _pick_site(site: String) -> void:
	_wish("fly " + site)
	note(await until(func() -> bool: return str(ship().mode) == "flying" and str(ship().system) == str(fleet.Galaxy.SITES[site].system), 20.0), "in front of " + site)
	await wait(3.0)
	view.picker.open(site)
	await wait(6.0)
	await shot("pick_%s_open" % site)
	view.picker.picked = 3
	view.picker._refresh()
	await wait(0.6)
	await shot("pick_%s_third" % site)
	note(not view.picker._land.disabled and str(view.picker._land.text).begins_with("Land at"), "the button says: %s" % view.picker._land.text)
	view.picker._choose()
	await until(func() -> bool: return str(ship().mode) == "landing", 60.0)
	for i in 20: # half of the way from the seat, half from outside
		if str(ship().mode) != "landing":
			break
		view.chase = i % 4 > 1
		await wait(0.35)
		await shot("down_%s_%02d" % [site, i])
	view.chase = false
	note(await until(func() -> bool: return str(ship().mode) == "docked", 90.0), "the ship comes down on " + site)
	var Sites: GDScript = load("res://game/landing_sites.gd")
	note(ship().has("spot") and Sites.nearest(site, ship().get("spot", Vector3.ZERO)) == 3, "beside the third site: %s" % [ship().get("spot")])
	if not ship().has("spot"):
		return
	await wait(2.0)
	var at: Vector3 = fleet.Galaxy.SITES[site].at + ship().spot
	_wish("to %f %f %f 0" % [at.x + 22.0, at.y + 3.0, at.z + 26.0])
	await wait(3.0)
	var stand := Node3D.new()
	root.add_child(stand)
	stand.global_position = at
	await _from(stand, Vector3(22, 9, 30), Vector3(0, 3, 0), "pick_%s_landed" % site)
	await _from(stand, Vector3(-30, 14, -26), Vector3(0, 2, 0), "pick_%s_landed_back" % site)
	stand.queue_free()


## The pod beacon behind the mast of a settlement, from all sides.
func _town_beacon(site: String) -> void:
	_wish("town")
	var land: Node = fleet.structures
	var mark := func() -> Node3D:
		for index: int in land.structures:
			if str(land.structures[index].type) == "settlement" and str(land.structures[index].site) == site and land.outside_of(index) != null:
				return land.outside_of(index)
		return null
	note(await until(func() -> bool: return mark.call() != null, 10.0), "a settlement at " + site)
	if mark.call() == null:
		return
	await wait(1.0)
	view.land.visible = false # founding a settlement opens its panel
	var beacon: Node3D = (mark.call() as Node3D).get_node_or_null("PodBeacon")
	note(beacon != null, "its beacon is there for the client")
	if beacon == null:
		return
	await _put(beacon.global_transform * Vector3(0.0, 0.4, 2.6), beacon.global_rotation.y)
	await wait(1.0)
	await shot("pod_%s_town_arrived" % site)
	await _from(beacon, Vector3(6.0, 2.6, 9.0), Vector3(0, 1.6, 0), "pod_%s_town_side" % site)
	await _from(beacon, Vector3(0, 2.4, 15.0), Vector3(0, 1.8, 0), "pod_%s_town_front" % site)
	await _from(beacon, Vector3(-12, 7.0, 18), Vector3(0, 1.0, 3.0), "pod_%s_town_wide" % site)
	await _from(beacon, Vector3(3, 3.0, -9), Vector3(0, 1.6, 0), "pod_%s_town_back" % site)


func _put(at: Vector3, yaw: float) -> void:
	_wish("to %f %f %f %f" % [at.x, at.y, at.z, yaw])
	await wait(1.6)
	look(yaw, -0.1)
	await wait(0.4)


func _wish(what: String) -> void:
	var file := FileAccess.open(OS.get_environment("TOUR_OUT") + "/go.txt", FileAccess.WRITE)
	file.store_string(what)
	file.close()


func _ride_pictures(label: String) -> void:
	var i := 0
	while not fleet.pods.ride_of(root.multiplayer.get_unique_id()).is_empty() and i < 40:
		await shot("%s_%02d" % [label, i])
		await wait(1.0)
		i += 1
	await wait(0.8)


func _pod_views(station: Node3D, site: String) -> void:
	for high: float in [3.0, 6.0]:
		var spot := station.global_transform * Vector3(0, high, 9.0)
		for node: Node in current_scene.find_children("*", "VisualInstance3D", true, false):
			var box: AABB = node.global_transform * node.get_aabb()
			if node.is_visible_in_tree() and box.grow(0.5).has_point(spot) and box.size.length() < 200.0:
				print("at %.0f m over the deck: %s" % [high, node.get_path()])
	await _from(station, Vector3(0, 2.2, 13.0), Vector3(0, 2.0, -4.0), "pod_%s_front" % site)
	await _from(station, Vector3(9.5, 3.2, 5.0), Vector3(-1.0, 1.6, -4.0), "pod_%s_side" % site)
	await _from(station, Vector3(-4.7, 1.7, -0.6), Vector3(-4.75, 1.7, -4.6), "pod_%s_tube" % site)
	await _from(station, Vector3(-18, 9.0, 22), Vector3(0, 1.0, 0), "pod_%s_wide" % site)
	await _from(station, Vector3(0, 6.0, -20), Vector3(0, 2.0, 0), "pod_%s_back" % site)


func _from(station: Node3D, at: Vector3, to: Vector3, label: String) -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 65.0
	camera.global_position = station.global_transform * at
	camera.look_at(station.global_transform * to)
	camera.current = true
	await wait(0.35)
	await shot(label)
	camera.queue_free()
	me.get_node("CameraRig/SpringArm3D/Camera3D").current = true
	await process_frame


## From one planet to the next as a passenger sees it: orbit, the long way, the approach. BODY is where it goes.
func part_voyage() -> void:
	var goal := OS.get_environment("BODY") if OS.has_environment("BODY") else "cinder"
	var view := current_scene.get_node("SpaceView")
	var deck: Vector3 = fleet.origin(ship())
	await _walk_to(deck, [Vector3(0, 0, me.global_position.z - deck.z), Vector3(0, 0, -10.6)])
	use("PilotSeat")
	note(await until(func() -> bool: return int(ship().pilot) != 0, 4.0), "sits in the seat")
	await wait(1.0)
	fleet.request_flight.rpc_id(1, "launch", "")
	await until(func() -> bool: return ship().mode == "flying", 25.0)
	var system := OS.get_environment("TOUR_SYSTEM")
	if not system.is_empty() and ship().system != system:
		fleet.request_flight.rpc_id(1, "jump", system)
		note(await until(func() -> bool: return ship().mode == "flying" and ship().system == system, 25.0), "jumped to %s" % system)
		await wait(1.0)
		await shot("vo_arrived")
	else:
		await wait(1.0)
		await shot("vo_orbit")
		view.chase = true
		await wait(1.0)
		await shot("vo_orbit_out")
		view.chase = false
	var from := Time.get_ticks_msec()
	fleet.request_flight.rpc_id(1, "course", goal)
	note(await until(func() -> bool: return str(ship().course) == goal, 4.0), "the course is set")
	var i := 0
	while str(ship().course) == goal and Time.get_ticks_msec() - from < 240000:
		view.chase = i % 2 == 1
		await wait(5.0)
		print("at voyage %d: %d m/s, %.1f km to go, %d fps, raiders %d" % [i, ship().speed, (fleet.Galaxy.body(str(ship().system), goal).at as Vector3).distance_to(ship().pos) / 1000.0, Engine.get_frames_per_second(), fleet.combat.raiders.size()])
		await shot("vo_%02d" % i)
		i += 1
	note(str(ship().course).is_empty() and fleet.landable(ship()) == goal, "reached %s after %d s" % [goal, (Time.get_ticks_msec() - from) / 1000])
	view.chase = false
	await wait(2.0)
	await shot("vo_there")
	view.chase = true
	await wait(1.0)
	await shot("vo_there_out")


## The cockpit from places of its own, in the light of the real game, and the pilot as others aboard see them.
func part_cockpit() -> void:
	var origin: Vector3 = root.get_node("Fleet").origin(ship())
	var cam := Camera3D.new()
	cam.near = 0.03
	root.get_node("Fleet").get_parent().add_child(cam)
	var views: Dictionary = load("res://tests/cockpit_stage.gd").VIEWS
	var mine := root.get_viewport().get_camera_3d()
	for view: String in views:
		cam.fov = views[view][2]
		cam.position = origin + (views[view][0] as Vector3)
		cam.look_at(origin + (views[view][1] as Vector3))
		cam.make_current()
		await wait(0.5)
		await shot("real_" + view)
	for spot: Array in [[Vector3(0.8, 1.8, -4.5), Vector3(-2.6, 1.6, -8.4)], [Vector3(-2.5, 1.8, -3.5), Vector3(-2.4, 1.8, -8.0)], [Vector3(1.0, 1.8, -10.5), Vector3(-2.0, 1.6, -8.0)], [Vector3(0, 1.8, -3.0), Vector3(3.0, 1.8, -8.0)], [Vector3(-0.8, 1.8, 0.0), Vector3(3.0, 1.8, 4.0)], [Vector3(-0.5, 1.8, 7.0), Vector3(-3.0, 1.8, 4.0)]]:
		cam.fov = 70.0
		cam.position = origin + (spot[0] as Vector3)
		cam.look_at(origin + (spot[1] as Vector3))
		await wait(0.5)
		await shot("door_%d" % int(spot[0].z * -10.0))
	mine.make_current()
	await _walk_to(origin, [Vector3(0, 0, me.global_position.z - origin.z), Vector3(0, 0, -10.6)])
	use("PilotSeat")
	note(await until(func() -> bool: return int(ship().pilot) == root.multiplayer.get_unique_id(), 3.0), "took the pilot seat")
	var see := func() -> void: # as the others aboard do
		me.get_node("Visual").visible = true
		cam.make_current()
	RenderingServer.frame_pre_draw.connect(see)
	var spots := {"side": [Vector3(1.9, 1.5, -12.9), Vector3(0, 0.9, -12.7)], "front": [Vector3(-1.0, 1.6, -13.9), Vector3(0, 1.0, -12.6)], "behind": [Vector3(0.9, 1.9, -10.6), Vector3(0, 1.0, -12.8)], "hole": [Vector3(0.6, 2.0, -7.2), Vector3(-5.0, 2.0, -10.6)]}
	for spot: String in spots:
		cam.fov = 60.0
		cam.position = origin + (spots[spot][0] as Vector3)
		cam.look_at(origin + (spots[spot][1] as Vector3))
		await wait(1.0)
		await shot("pilot_" + spot)
	RenderingServer.frame_pre_draw.disconnect(see)
	mine.make_current()
	cam.queue_free()
