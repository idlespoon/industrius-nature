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
		current_scene._on_play_pressed()
	var began := Time.get_ticks_msec()
	var inside := await until(func() -> bool:
		me = fleet.player_of(root.multiplayer.get_unique_id()) if fleet.active else null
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


func part_scan() -> void:
	await login()
	await type("tp industria")
	await wait(3.0)
	await type("prospect crude oil")
	await wait(3.0)
	await shot("scan_before")
	await tap(KEY_U)
	await wait(1.2)
	await shot("scan_list")
	var hud: Node = root.find_child("ScannerHud", true, false)
	if hud == null:
		root.get_node("Journal").prospecting.request_scan.rpc_id(1, "crude_oil")
	else:
		await tap(KEY_1)
	await wait(2.5)
	await shot("scan_seen")
	await press("scan", 7.5)
	await wait(1.0)
	await shot("scan_sample")
	note(root.get_node("Journal").mine.get("assays", []).size() > 0, "a sample names its variety: %s" % [root.get_node("Journal").mine.get("assays", [])])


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
		await type(line)
		frames.clear()
		await wait(5.0 if line.begins_with("tp ") or line.begins_with("home") or line.begins_with("rift") else 1.5)
		speed(line)
		await shot("l%02d_%s" % [number, line.validate_filename().replace(" ", "_")])
