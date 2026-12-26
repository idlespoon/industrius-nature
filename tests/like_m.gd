extends "res://tests/newcomer.gd"

## Goes through the test route the way its reader does: PLAY in the main menu with a start file's character, the pod
## down and up, a flight, a landing at a chosen site, a scan, then every console line of the route with a picture.
## PARTS picks from arrive,hold,pod,flight,site,scan,lines. Give it the start file's words behind "--".

var con: Node
var said := []


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	fleet = root.get_node("Fleet")
	con = root.get_node("DevConsole")
	con.said.connect(func(text: String, _kind: String) -> void: said.append(text))
	await process_frame
	change_scene_to_file("res://scenes/boot/boot.tscn")
	var ready := await until(func() -> bool: return current_scene != null and current_scene.get("_continue") != null, 60.0)
	if ready:
		await wait(1.5)
		if OS.has_environment("HOST"):
			await host()
		else:
			current_scene._on_play_pressed()
	var began := Time.get_ticks_msec()
	var inside := await until(func() -> bool:
		me = fleet.player_of(root.multiplayer.get_unique_id()) if fleet.active else null
		if me != null and OS.has_environment("HOST") and str(me.get("class_id")).is_empty():
			return true
		return me != null and not mine().is_empty() and not root.get_node("Journal").mine.is_empty(), 300.0)
	note(inside, "PLAY joins after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	if inside:
		await wait(3.0)
		view = current_scene.get_node_or_null("SpaceView")
		for part in parts.split(","):
			print("== %s" % part)
			await call("part_" + part)
	print("DONE %s failed=%d" % [role, failed])
	await wait(1.0)
	quit(1 if failed else 0)


func part_arrive() -> void:
	var at := me.global_position
	await shot("a1")
	await wait(4.0)
	note(me.global_position.distance_to(at) < 0.5, "stands still at %s, ship %s %s above %s, slot under the feet %d" % [me.global_position, mine().name, mine().mode, mine().site, fleet.Galaxy.ship_slot_at(me.global_position)])
	for i in 4:
		look(me.get_node("CameraRig").rotation.y + PI * 0.5, 0.0)
		await wait(0.5)
		await shot("a2_%d" % i)


func riding() -> bool:
	return not fleet.pods.ride_of(root.multiplayer.get_unique_id()).is_empty()


func ride(label: String) -> void:
	var i := 0
	while riding() and i < 60:
		if i % 4 == 0:
			await shot("%s_%02d" % [label, i])
		await wait(1.0)
		i += 1
	note(not riding(), "%s took %d s" % [label, i])
	await wait(1.0)
	await shot(label + "_there")


func part_pod() -> void:
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await go(fleet.origin(mine()), 1.0)
	note(await go(lock.global_position + Vector3(0, 0, -2.0), 0.8), "walked to the airlock")
	look(PI, 0.0)
	await wait(0.5)
	await shot("lock")
	await press("interact")
	note(await until(riding, 5.0), "the airlock calls a pod, prompt was %s" % [me._focus])
	frames.clear()
	await ride("down")
	speed("pod down")
	note(me.global_position.y < 1500.0, "on the ground at %s, site %s" % [me.global_position, fleet.Galaxy.site_at(me.global_position)])
	for i in 4:
		look(me.get_node("CameraRig").rotation.y + PI * 0.5, 0.0)
		await wait(0.6)
		await shot("ground_%d" % i)
	speed("on the ground")
	var station: Node3D = fleet.pods.station_near(me.global_position)
	if station == null:
		note(false, "a pod station is near")
		return
	var terminal := station.get_node("PodTerminal_0") as Node3D
	await go(terminal.global_position + station.global_basis.z.normalized() * 1.6, 0.7, 25.0)
	var way := terminal.global_position - me.global_position
	look(atan2(-way.x, -way.z), 0.0)
	await wait(0.5)
	await shot("terminal")
	await press("interact")
	await wait(1.0)
	if not riding():
		await shot("terminal_list")
		fleet.pods.request_ride.rpc_id(1, int(mine().slot))
	note(await until(riding, 4.0), "the terminal calls a pod")
	await ride("up")
	note(fleet.ship_at(me.global_position).size() > 0, "aboard again")


func helm() -> void:
	var origin: Vector3 = fleet.origin(mine())
	await go(origin, 1.0)
	note(await go(origin + Vector3(0, 0, -10.0), 0.8), "walked to the cockpit")
	look(0.0, -0.1)
	await wait(0.4)
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == root.multiplayer.get_unique_id(), 4.0), "took the helm")
	await wait(1.0)
	await shot("helm")


## A save can leave the ship in open space. Then it first goes above the world next to it, as the sign at the helm says.
func part_hold() -> void:
	if str(mine().mode) in ["docked", "orbit"]:
		return
	await helm()
	var near := str(fleet.landable(mine()))
	await tap(KEY_L)
	note(await until(func() -> bool: return mine().mode in ["docked", "orbit"], 40.0), "L brings the ship to %s, it is %s now" % [near, mine().mode])
	await wait(1.0)
	await shot("held")
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == 0, 4.0), "left the seat")


func part_flight() -> void:
	await helm()
	await press("jump")
	note(await until(func() -> bool: return mine().mode == "flying", 25.0), "under way, now %s" % mine().mode)
	frames.clear()
	await wait(2.0)
	await shot("space")
	var goal := "cinder" if str(mine().last_site) != "cinder" else "industria"
	var system := str(fleet.Galaxy.SITES[goal].system)
	if str(mine().system) != system:
		fleet.request_flight.rpc_id(1, "jump", system)
		await wait(1.0)
		await shot("jump")
		note(await until(func() -> bool: return str(mine().system) == system and mine().mode == "flying", 20.0), "jumped to %s, fuel left %.0f" % [system, mine().fuel])
	fleet.request_flight.rpc_id(1, "course", goal)
	var began := Time.get_ticks_msec()
	for i in 200:
		if fleet.landable(mine()) == goal:
			break
		if i % 12 == 6:
			await shot("way_%03d" % i)
		await wait(1.0)
	note(fleet.landable(mine()) == goal, "autopilot reached %s after %.0f s" % [goal, (Time.get_ticks_msec() - began) / 1000.0])
	speed("the way there")
	await shot("near")
	await tap(KEY_L)
	note(await until(func() -> bool: return mine().mode in ["docked", "orbit"], 40.0), "arrived, ship is %s at %s" % [mine().mode, mine().site])
	speed("arriving")
	await wait(1.0)
	await shot("arrived")
	await press("interact")
	note(await until(func() -> bool: return int(mine().pilot) == 0, 4.0), "left the seat")


## A free world: the map of landing sites, the third one, and the walk outside.
func part_site() -> void:
	await helm()
	await press("jump")
	await until(func() -> bool: return mine().mode == "flying", 25.0)
	fleet.request_flight.rpc_id(1, "jump", "halcyon")
	note(await until(func() -> bool: return str(mine().system) == "halcyon" and mine().mode == "flying", 20.0), "jumped to Halcyon")
	fleet.request_flight.rpc_id(1, "course", "halcyon_w0")
	var ok := await until(func() -> bool: return fleet.landable(mine()) == "halcyon_w0", 200.0)
	note(ok, "autopilot reached an uncharted world")
	if not ok:
		return
	await tap(KEY_L)
	note(await until(func() -> bool: return view.picker.visible, 6.0), "L opens the map of landing sites")
	await wait(5.0)
	await shot("map")
	view.picker.picked = 3
	view.picker._refresh()
	await wait(0.6)
	await shot("map_third")
	view.picker._choose()
	note(await until(func() -> bool: return str(mine().mode) in ["docked", "orbit"] and str(mine().site) == "halcyon_w0", 90.0), "came down, ship is %s" % mine().mode)
	await wait(1.5)
	await shot("landed_seat")
	await press("interact")
	await until(func() -> bool: return int(mine().pilot) == 0, 4.0)
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await go(fleet.origin(mine()), 1.0)
	await go(lock.global_position + Vector3(0, 0, -2.0), 0.8)
	look(PI, 0.0)
	await wait(0.4)
	await press("interact")
	if await until(riding, 3.0):
		await ride("site_down")
	note(await until(func() -> bool: return me.global_position.y < 1500.0, 15.0), "stands on the world at %s" % me.global_position)
	await wait(2.5)
	for i in 4:
		look(me.get_node("CameraRig").rotation.y + PI * 0.5, 0.0)
		await wait(0.7)
		await shot("site_%d" % i)
	speed("on the world")


func login() -> void:
	if con.admin:
		return
	var word := "route" + str(randi_range(1000, 9999))
	con.open()
	await wait(0.4)
	for text: String in ["admin", word, word]:
		con.panel._entry.text = text
		con.panel._entry.text_submitted.emit(text)
		await wait(2.0)
	note(con.admin, "admin and a password open the console")
	await shot("console")
	con.close()


func type(line: String, seconds := 40.0) -> String:
	said.clear()
	con.send(line)
	await until(func() -> bool: return not said.is_empty(), seconds)
	var answer := " / ".join(said).replace("\n", " | ").left(260)
	print("LINE %s -> %s" % [line, answer if not answer.is_empty() else "NO ANSWER"])
	return answer


func land() -> Node:
	return fleet.structures


func own(type: String) -> int:
	for index: int in land().structures:
		if land().structures[index].type == type and land().structures[index].owner == me.character_id:
			return index
	return -1


func bag(id: String) -> int:
	return me.inventory.count_def(id)


func words() -> String:
	return " | ".join(view.land.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text.replace("\n", " ")))


func click(text: String, row := "") -> bool:
	for button: Button in view.land.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled and button.text == text and (row.is_empty() or button.get_parent().find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with(row))):
			button.pressed.emit()
			await wait(0.8)
			return true
	return false


## Puts a machine at the nearest spot that takes it, with the deed in the bag.
func place(type: String, middle: Vector3) -> void:
	for ring in range(0 if type in ["pumpjack", "mine"] else 3, 26):
		for i in maxi(1, ring * 6):
			var at := middle + Vector3(cos(i * TAU / maxi(1, ring * 6)), 0, sin(i * TAU / maxi(1, ring * 6))) * ring * 2.0
			var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 60, at - Vector3.UP * 60, 1))
			for yaw: int in [0, 90, 180, 270]:
				if hit.is_empty() or not str(land().survey(type, hit.position, yaw).problem).is_empty():
					continue
				root.get_node("Construction").request_place.rpc_id(1, "structure_" + type, hit.position.x, hit.position.y, hit.position.z, float(yaw), "m-" + type, 0)
				note(await until(func() -> bool: return own(type) >= 0, 5.0), "placed the %s, %d m off: %s" % [type, ring * 2, land().works.says(type, hit.position)])
				return
	note(false, "room for the " + type)


func use_machine(type: String) -> void:
	var door: Vector3 = land().door_point(land().structures[own(type)])
	var out: Vector3 = door - land().at(land().structures[own(type)])
	await go(door + Vector3(out.x, 0, out.z).normalized() * 0.8, 0.8, 30.0)
	var way := door - out.normalized() - me.global_position
	look(atan2(-way.x, -way.z), -0.1)
	await wait(0.5)
	await shot("machine_" + type)
	await press("interact")
	note(await until(func() -> bool: return view.land.visible and not words().is_empty(), 3.0), "E opens the panel of the %s" % type)


func part_scan() -> void:
	var title := OS.get_environment("ORE") if OS.has_environment("ORE") else "Crude Oil"
	var id := title.to_snake_case().replace(" ", "_")
	var digger := "pumpjack" if id == "crude_oil" else "mine"
	var product := "Refined Fuel" if id == "crude_oil" else title.replace("Ore", "Ingot")
	await login()
	await type("tp " + (OS.get_environment("SITES").get_slice(",", 0) if OS.has_environment("SITES") else "industria"))
	await wait(4.0)
	await type("prospect " + title.to_lower())
	await wait(3.0)
	var scanner: Node = get_first_node_in_group("scanner_hud")
	var samples := []
	root.get_node("Journal").prospecting.sampled.connect(func(one: Dictionary) -> void: samples.append(one))
	await press("scan")
	await wait(1.0)
	note(scanner._list.visible, "U opens the list the first time")
	await shot("scan_list")
	for button: Button in scanner._rows.get_children():
		if button.text.strip_edges().begins_with(title):
			button.pressed.emit()
	await wait(3.0)
	note(not scanner.result.is_empty(), "choosing crude oil scans, best %s" % scanner.result.get("best"))
	await shot("scan_seen")
	look(2.0, -0.5)
	await wait(2.0)
	scanner.result = {}
	await press("scan")
	note(await until(func() -> bool: return not scanner.result.is_empty(), 4.0), "a tap on U scans again")
	await wait(0.8)
	await shot("scan_ground")
	var had := bag(id)
	await press("scan", 0.8)
	await wait(2.5)
	await shot("scan_drill")
	note(await until(func() -> bool: return samples.any(func(one: Dictionary) -> bool: return one.has("got")), 8.0), "holding U drills: %s" % [samples])
	await wait(0.8)
	await shot("scan_sample")
	note(bag(id) > had, "the sample is in the bag, %d crude oil" % bag(id))
	var spot := me.global_position
	for kind: String in [digger, "generator", "refinery"]:
		await place(kind, spot)
		await wait(1.0)
	await use_machine("generator")
	print("GEN ", words().left(500))
	print("BUTTONS ", view.land.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.is_visible_in_tree()).map(func(one: Button) -> String: return one.text))
	land().request_order.rpc_id(1, own("generator"), "fuel", "refined_fuel", 20)
	await wait(1.0)
	await shot("generator")
	view.land.close()
	await use_machine("refinery")
	note(await click("Always", product), "the refinery works without an end")
	note(await click("Bring materials"), "brings materials by hand: %s" % words().right(200))
	await shot("refinery")
	view.land.close()
	await wait(45.0)
	await use_machine(digger)
	print("PUMP ", words().left(500))
	await shot("pumpjack")
	view.land.close()
	await use_machine("refinery")
	print("REFINERY ", words().left(600))
	await shot("refinery_later")
	view.land.close()
	await type("building finish")
	await wait(1.5)
	await use_machine("refinery")
	print("REFINERY DONE ", words().left(600))
	var fuel := bag(product.to_snake_case())
	await click("Take it")
	note(bag(product.to_snake_case()) > fuel, "took fuel out, %d to %d" % [fuel, bag(product.to_snake_case())])
	await shot("refinery_done")
	view.land.close()


## In front of a terminal, and E.
func at_terminal(path: String) -> bool:
	var desk := find_prop(path) as Node3D
	if desk == null:
		note(false, "a terminal called " + path)
		return false
	var space := me.get_world_3d().direct_space_state
	for i in 8:
		var side := Vector3(sin(i * TAU / 8), 0, cos(i * TAU / 8)) * 2.4
		await type("tp %.2f %.2f %.2f" % [desk.global_position.x + side.x, desk.global_position.y + 0.2, desk.global_position.z + side.z])
		await wait(0.8)
		var way := desk.global_position - me.global_position
		look(atan2(-way.x, -way.z), -0.05)
		await wait(0.5)
		await press("interact")
		if await until(func() -> bool: return view.services.visible, 1.5):
			note(true, "E opens %s" % path)
			return true
		view.land.close()
	note(false, "E opens %s, focus %s" % [path, me._focus])
	return false


func tab(id: String) -> void:
	view.services.tab = id
	view.services._refresh()
	await wait(0.4)
	await shot("trade_" + id)


## Presses a button in the first row that has an open one, and tells what came of it.
func buy(button: String, what: String) -> void:
	var credits := int(view.services.state.credits)
	for one: Button in view.services.find_children("*", "Button", true, false):
		if one.is_visible_in_tree() and not one.disabled and one.text.begins_with(button):
			var row := " ".join(one.get_parent().find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)).left(40)
			one.pressed.emit()
			await wait(1.2)
			note(int(view.services.state.credits) != credits, "%s: %s, %s, credits %d to %d, says '%s'" % [what, row, button, credits, int(view.services.state.credits), view.services.state.said])
			return
	note(false, "%s: no open button '%s'" % [what, button])


func part_trade() -> void:
	await login()
	await type("tp industria")
	await wait(2.0)
	await type("ship industria")
	await wait(2.0)
	await type("tp industria")
	await type("credits 60000")
	await wait(1.5)
	if await at_terminal("/Terminal_industria"):
		await buy("+1", "goods")
		await buy("-1", "goods back")
		await tab("supplies")
		await buy("+1", "supplies")
		await buy("-1", "supplies back")
		await tab("crew")
		await buy("Hire for", "crew")
		view.services.close()
	await type("ship meridian")
	await wait(2.0)
	await type("tp meridian")
	await wait(4.0)
	if await at_terminal("/Shipyard"):
		await buy("Level", "upgrade")
		await tab("paint")
		await buy("Apply for", "paint")
		await tab("hulls")
		await buy("Buy for", "hull")
		view.services.close()
	var fuel := float(mine().fuel)
	await type("ship meridian")
	if find_prop("/Fuel") != null:
		var desk := find_prop("/Fuel") as Node3D
		await type("tp %.2f %.2f %.2f" % [desk.global_position.x, desk.global_position.y + 0.2, desk.global_position.z + 2.4])
		await wait(0.8)
		look(0.0, -0.05)
		await wait(0.5)
		await press("interact")
		await wait(1.5)
		note(float(mine().fuel) > fuel, "refuelled from %.0f to %.0f" % [fuel, mine().fuel])
		await shot("trade_fuel")


## Every line of the route, one picture each.
func part_lines() -> void:
	await login()
	var file := FileAccess.open(OS.get_environment("LINES"), FileAccess.READ)
	var number := 0
	while file != null and not file.eof_reached():
		var line := file.get_line().strip_edges()
		if line.is_empty():
			continue
		number += 1
		var answer := await type(line)
		if answer.contains("is opening"):
			await until(func() -> bool: return said.any(func(one: String) -> bool: return one.begins_with("You are at")), 90.0)
			print("THEN ", " / ".join(said).right(160))
		frames.clear()
		await wait(5.0 if line.begins_with("tp ") or line.begins_with("home") or line.begins_with("rift") else 1.5)
		speed(line)
		await shot("l%02d_%s" % [number, line.validate_filename().replace(" ", "_")])


func part_paint() -> void:
	await login()
	await type("credits 5000")
	await type("ship meridian")
	await wait(2.0)
	await type("tp meridian")
	await wait(4.0)
	if await at_terminal("/Shipyard"):
		await tab("paint")
		await buy("Apply for", "paint")
		await tab("trim")
		await buy("Apply for", "interior finish")
		view.services.close()


## Round the best oil of each world: how far the nearest place for each machine is, and what stands in the way.
func part_room() -> void:
	await login()
	for site: String in OS.get_environment("SITES").split(","):
		await type("tp " + site)
		await wait(4.0)
		await until(func() -> bool: return fleet.Galaxy.site_at(me.global_position) == site, 60.0)
		var material := OS.get_environment("MATERIAL") if OS.has_environment("MATERIAL") else "crude oil"
		await type("prospect " + material)
		await wait(2.0)
		var middle := me.global_position
		for kind: String in ["pumpjack", "generator", "refinery"]:
			var tally := {}
			var places := 0
			var nearest := INF
			for ring in range(2, 17):
				for i in ring * 6:
					var at := middle + Vector3(cos(i * TAU / (ring * 6)), 0, sin(i * TAU / (ring * 6))) * ring * 3.0
					var hit := me.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 90, at - Vector3.UP * 90, 1))
					var problem := "no ground" if hit.is_empty() else str(land().survey(kind, hit.position, (i % 4) * 90).problem)
					tally[problem.left(30)] = int(tally.get(problem.left(30), 0)) + 1
					if problem.is_empty():
						nearest = minf(nearest, ring * 3.0)
						places += 1
				if ring % 4 == 0:
					await process_frame
			print("LINE %s: %s nearest %s m, %d places within 48 m, %s" % [site, kind, nearest, places, tally])


## The same place again and again after visits elsewhere: does the game get slower the more of it was seen?
func part_slower() -> void:
	await login()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for site: String in ["", "industria", "nocturne", "zephyr", "meridian", "tidewater", "cinder", "rustfall", "glowmire", "frosthollow"]:
		if not site.is_empty():
			await type("tp " + site)
			await wait(4.0)
		await type("tp industria")
		await wait(4.0)
		var began := Time.get_ticks_msec()
		var count := Engine.get_frames_drawn()
		var work := [0.0, 0.0]
		for i in 120:
			await process_frame
			work[0] += Performance.get_monitor(Performance.TIME_PROCESS)
			work[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		print("LINE after %s: %.0f fps, process %.1f ms, physics %.1f ms, %d nodes, %d draw calls, %d objects, %d MB, gpu %.1f ms" % [site if not site.is_empty() else "nothing", (Engine.get_frames_drawn() - count) * 1000.0 / (Time.get_ticks_msec() - began), work[0] / 0.12, work[1] / 0.12, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())])


## Light and weather twice at the same place: everything has to come back.
func part_sky() -> void:
	await login()
	for site: String in ["industria", "nocturne", "industria"]:
		await type("tp " + site)
		await wait(4.0)
		var sky: Node = null
		for node: Node in root.find_children("*", "Node", true, false):
			if node.get_script() != null and str(node.get_script().resource_path).ends_with("dev_sky.gd"):
				sky = node
		var air: Environment = view._environment.environment
		var before := [air.fog_enabled, snappedf(air.fog_density, 0.0001), snappedf(air.ambient_light_energy, 0.01)]
		for line: String in ["time night", "time off", "weather storm", "weather off", "weather storm", "time noon", "weather off", "time off"]:
			await type(line)
			await wait(1.2)
			if line.ends_with("off"):
				await shot("sky_%s_%s" % [site, line.replace(" ", "_")])
		await wait(1.0)
		var after := [air.fog_enabled, snappedf(air.fog_density, 0.0001), snappedf(air.ambient_light_energy, 0.01)]
		note(sky != null and sky._was.is_empty() and sky._fall == null and before[0] == after[0] and absf(before[1] - after[1]) < 0.002, "%s: the sky is as before, %s and %s" % [site, before, after])


## The easy chain near the start: what each material of the valley offers.
func part_easy() -> void:
	for material: String in ["water", "iron ore", "copper ore", "silica sand", "raw gas"]:
		OS.set_environment("MATERIAL", material)
		await part_room()


func part_report() -> void:
	await login()
	con.open()
	await wait(0.4)
	said.clear()
	con.panel._entry.text = "report the door is stuck"
	con.panel._entry.text_submitted.emit("report the door is stuck")
	await wait(2.0)
	await shot("report")
	print("LINE report -> ", con.panel.find_children("*", "RichTextLabel", true, false).map(func(one: RichTextLabel) -> String: return one.get_parsed_text().right(300)))
	con.close()


## The new pages of the journal.
func part_pages() -> void:
	await press("quests")
	await wait(1.0)
	for page: String in ["Catalog", "Fabrication", "Gathering", "Materials", "Blueprints"]:
		var found: Button
		for each: Button in root.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and each.text == page:
				found = each
		note(found != null, "the journal has a page " + page)
		if found != null:
			found.pressed.emit()
			await wait(0.9)
			await shot("journal_" + page.to_lower())
	await press("ui_cancel")


## Host a game, Host and play, from the same menu, with a name typed on the Character page. HOST is the port.
func host() -> void:
	var menu: Node = current_scene
	menu._show_page("Host a game")
	await wait(0.8)
	await shot("host_page")
	menu._name.text = ""
	menu._on_here_pressed()
	await wait(0.8)
	note(menu._busy.visible == false, "without a name it asks for one: %s" % menu._status.text)
	await shot("host_no_name")
	menu._name.text = "Newcomer"
	menu._port.text = OS.get_environment("HOST")
	menu._on_here_pressed()
	await wait(6.0)
	await shot("host_loading")


func part_new() -> void:
	await wait(3.0)
	var session := root.get_node("Session")
	note(session.character_id != "alpha", "a character of its own: %s, level %d, at %s, class '%s'" % [session.character_id, me.level, me.global_position, me.get("class_id")])
	await shot("new_1")
	for button: Button in root.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.text.is_empty():
			print("LINE button ", button.text.replace("\n", " ").left(60))
	con.open()
	await wait(0.6)
	con.panel._entry.text = "admin"
	con.panel._entry.text_submitted.emit("admin")
	await wait(1.5)
	await shot("new_console")
	print("LINE console says ", con.panel.find_children("*", "RichTextLabel", true, false).map(func(one: RichTextLabel) -> String: return one.get_parsed_text().right(300)))
	con.close()


## Room in the bag the way the route says it, then the weapons it hands out; the way to Meridian from the pilot's seat.
func part_bag() -> void:
	await login()
	print("LINE stacks ", me.inventory.items.size())
	await press("quests")
	await wait(0.8)
	for page: String in ["Fabrication", "Materials", "Store all from my bag"]:
		for each: Button in root.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and each.text == page:
				each.pressed.emit()
				break
		await wait(1.0)
	await shot("stored")
	await press("ui_cancel")
	print("LINE stacks after storing ", me.inventory.items.size())
	for line: String in ["give arc blade azure", "give gravity maul", "give bond snare 5", "give rime rifle", "give sunroot seeds 5", "give sunroot 3", "give refined fuel 20"]:
		note(not (await type(line)).contains("no room"), line)


func part_meridian() -> void:
	await helm()
	await login()
	await type("jump kestrel")
	await until(func() -> bool: return str(mine().system) == "kestrel" and mine().mode == "flying", 25.0)
	note(int(mine().pilot) == root.multiplayer.get_unique_id(), "still in the seat after the jump, system %s, %s" % [mine().system, mine().mode])
	await press("star_map")
	await wait(1.0)
	await shot("map_kestrel")
	for word: String in ["Meridian Station", "Fly to Meridian"]:
		var found := false
		for each: Button in root.find_children("*", "Button", true, false):
			if each.is_visible_in_tree() and (each.text.contains(word) or each.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == word)):
				each.pressed.emit()
				found = true
				break
		note(found, "a button " + word)
		await wait(0.8)
	await shot("map_chosen")
	note(await until(func() -> bool: return fleet.landable(mine()) == "meridian", 150.0), "the autopilot reaches Meridian")
	await shot("wheel")
	await tap(KEY_L)
	note(await until(func() -> bool: return mine().mode == "orbit", 30.0), "holds beside it")
	await press("interact")
