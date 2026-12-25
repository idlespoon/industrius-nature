extends "res://tests/space_tour.gd"

## Plays the start of the story as a real client and takes pictures. Use SCRIPT=quest_tour tests/tour.sh <port> <name> start,journal,board.

var journal: Node


func _ready_up() -> void:
	journal = root.get_node("Journal")
	if me.class_id != "trooper" or not me._kit.granted.has("trooper"):
		me.request_select_class.rpc_id(1, "trooper")
		note(await until(func() -> bool: return me.class_id == "trooper" and me.inventory.count_def("pulse_rifle") > 0, 20.0), "became a trooper with a rifle")
	me.find_child("LoadoutPanel", true, false).close_panel()
	print("at class ", me.class_id, " hotbar ", me.hotbar.map(func(uid: String) -> String: return _held(uid)))


## Out of the airlock and over to Mara on foot, then through the first quest.
func part_start() -> void:
	await _ready_up()
	note(await until(func() -> bool: return not journal.mine.is_empty(), 5.0), "the journal reached the client")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.5)
	look(PI)
	await shot("aboard")
	var origin: Vector3 = fleet.origin(ship())
	var door: Vector3 = fleet.Layout.airlock_point(fleet.hull_spec(ship()))
	await _walk([origin + door])
	use("Airlock")
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 10.0), "left the ship")
	await wait(1.0)
	look(PI)
	await wait(0.4)
	await shot("valley_marker")
	await _walk([Vector3(0, 0, 56), Vector3(0, 0, 74), Vector3(2, 0, 88), Vector3(2, 0, 97.6), Vector3(4.8, 0, 98.2)])
	look(PI)
	await wait(0.4)
	await shot("near_mara")
	_talk("quartermaster")
	var panel: Node = me.get("_dialogue")
	note(await until(func() -> bool: return panel.visible, 3.0), "Mara answers")
	await wait(0.4)
	await shot("mara")
	await press("Finish: ")
	note(await until(func() -> bool: return journal.mine.done.has("wake_up"), 3.0), "the first quest can be handed in")
	await wait(0.8)
	await shot("mara_done")
	await press("Back")
	await wait(0.4)
	await press("Job: ")
	await wait(0.4)
	await shot("mara_offer")
	await press("I will do it")
	note(await until(func() -> bool: return journal.mine.active.has("honest_work"), 3.0), "the next quest was taken")
	panel.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.6)
	await shot("after_mara")


func part_journal() -> void:
	await _ready_up()
	var pages: GDScript = load("res://scenes/quests/journal_pages.gd")
	for page in ["Quests", "Codex", "Standing", "Fabrication"]:
		pages.page = page
		me._open_systems("quests")
		await wait(0.3)
		await shot("journal_" + page.to_lower())
	me._systems.close_panel()


func part_board() -> void:
	await _ready_up()
	await _walk([Vector3(2, 0, 97.6), Vector3(2, 0, 88), Vector3(5.6, 0, 88.8)])
	use("ind_board")
	await wait(0.6)
	await shot("board")
	me._dialogue.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	journal.request_scan.rpc_id(1)
	await wait(0.5)
	await shot("scan")


func _talk(id: String) -> void:
	for npc in get_nodes_in_group("town_npc"):
		if npc.npc_id == id:
			npc.request_interact.rpc_id(1)


func press(words: String) -> void:
	for choice: Dictionary in me._dialogue._payload.get("choices", []):
		if str(choice.label).begins_with(words):
			me._dialogue._on_choice(str(choice.id))
			await wait(0.4)
			return
	note(false, "a button that starts with '%s'" % words)


## Tidewater, after part_jump: out on the pier, into a boat, round the course.
func part_sea() -> void:
	await _ready_up()
	fleet.request_flight.rpc_id(1, "course", "pelagos")
	note(await until(func() -> bool: return fleet.landable(ship()) == "pelagos", 40.0), "autopilot reached Tidewater")
	fleet.request_flight.rpc_id(1, "land", "")
	note(await until(func() -> bool: return ship().mode == "docked", 10.0), "landed")
	fleet.request_leave_seat.rpc_id(1)
	await wait(0.4)
	await _walk([fleet.origin(ship()) + fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Airlock")
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 10.0), "walked out")
	await wait(1.0)
	var home: Vector3 = current_scene.sites.tidewater.position
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _walk([home + Vector3(0, 0, 18), home + Vector3(0, 0, 44)])
	look(PI)
	await wait(0.4)
	await shot("harbour")
	await _walk([home + Vector3(0, 0, 70), home + Vector3(1.8, 0, 90)])
	await shot("pier")
	var vehicles := root.get_node("Vehicles")
	var boat: Node3D = vehicles.all().filter(func(v: Node3D) -> bool: return v.kind == "wave_runner" and v.global_position.distance_to(me.global_position) < 60.0)[0]
	note(boat.can_reach(me.global_position), "the boat can be reached from the pier, %s to %s" % [me.global_position - home, boat.global_position - home])
	await _walk([Vector3(boat.global_position.x - 2.6, 0, boat.global_position.z)])
	boat.request_interact.rpc_id(1)
	note(await until(func() -> bool: return me.riding == boat, 3.0), "boarded the boat")
	var course: Node3D = get_nodes_in_group("race_course").filter(func(c: Node) -> bool: return c.course_id == "tidewater_harbor_run")[0]
	vehicles.use_scripted = true
	var began := false
	var far := 0
	var stop := Time.get_ticks_msec() + 60000
	var seen := {}
	while Time.get_ticks_msec() < stop:
		var next: int = course._next
		var to: Vector3 = course.next_gate() - boat.global_position
		if not began and boat.global_position.z < home.z + 112:
			to = home + Vector3(14, 0, 130) - boat.global_position
		var turn := wrapf(atan2(-to.x, -to.z) - boat.yaw, -PI, PI)
		vehicles.scripted = Vector4(clampf(-turn * 2.5, -1, 1), 1.0 if absf(turn) < 0.6 else 0.45, 0, 1.0 if absf(turn) < 0.25 else 0.0)
		if next < far:
			far = -1
			break # over, or already on the next lap
		far = next
		began = next > 0
		if not seen.has(next) and next in [0, 1, 4]:
			seen[next] = true
			shot("race_%d" % next)
		await process_frame
	vehicles.scripted = Vector4.ZERO
	await wait(0.8)
	await shot("race_done")
	note(far == -1, "finished the race")
	vehicles.use_scripted = false


## Fly to a wild world and settle whatever is singing there.
func part_anomaly() -> void:
	await _ready_up()
	if ship().mode == "docked":
		use("PilotSeat")
		await wait(0.5)
		fleet.request_flight.rpc_id(1, "launch", "")
		await until(func() -> bool: return ship().mode == "flying", 8.0)
	var site := OS.get_environment("TOUR_SITE") if OS.has_environment("TOUR_SITE") else "cinder"
	var planet: String = fleet.Galaxy.SITES[site].body
	fleet.request_flight.rpc_id(1, "course", planet)
	note(await until(func() -> bool: return fleet.landable(ship()) == planet, 40.0), "autopilot reached " + site)
	fleet.request_flight.rpc_id(1, "land", "")
	note(await until(func() -> bool: return ship().mode == "docked", 10.0), "landed")
	fleet.request_leave_seat.rpc_id(1)
	await wait(0.4)
	await _walk([fleet.origin(ship()) + fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Airlock")
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 10.0), "walked out")
	await wait(1.0)
	var spot: Dictionary = journal.anomalies.here.get(site, {})
	note(spot.has("at"), "the client knows where the anomaly is")
	if not spot.has("at"):
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	print("at anomaly ", spot.kind, " ", spot.at, " from ", me.global_position)
	var way: Vector3 = spot.at - me.global_position
	look(atan2(-way.x, -way.z))
	journal.request_scan.rpc_id(1)
	await wait(1.0)
	await shot("far")
	var legs := []
	var far := way.length() - 16.0
	for i in ceili(far / 25.0):
		legs.append(me.global_position + way.normalized() * minf(far, (i + 1) * 25.0))
	await _hike(legs)
	look(atan2(-way.x, -way.z))
	await wait(0.5)
	await shot("near")
	await _fight(site)


## Hold the ground: shoot whatever comes until the anomaly is settled or time runs out.
func _fight(site: String) -> void:
	var purse: int = me.inventory.count_def("choir_fragment")
	var xp_before: Array = [me.level, me.xp]
	var most := 0
	var fallen := {}
	var pictures := 0
	var gun := 1 + maxi(0, range(5).filter(func(i: int) -> bool: return _held(me.hotbar[i]) in ["pulse_rifle", "pulse_pistol", "plasma_smg"]).reduce(func(a: int, b: int) -> int: return mini(a, b), 4))
	Input.action_press("hotbar_%d" % gun)
	await wait(0.1)
	Input.action_release("hotbar_%d" % gun)
	var stop := Time.get_ticks_msec() + 85000
	while Time.get_ticks_msec() < stop and not bool(journal.anomalies.here[site].done) and me.is_alive():
		var near := 45.0
		var foe: Node3D = null
		var count := 0
		for enemy: Node3D in get_nodes_in_group("enemy"):
			var gap := enemy.global_position.distance_to(me.global_position)
			# Counted only when they are close enough to matter.
			if gap > 60.0:
				continue
			if enemy.health.current <= 0.0:
				fallen[enemy.get_instance_id()] = true
				continue
			count += 1
			if gap < near:
				near = gap
				foe = enemy
		most = maxi(most, count)
		if foe != null:
			var eye: Vector3 = root.get_camera_3d().global_position
			var way := foe.global_position + Vector3.UP * 0.9 - eye
			look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
			if pictures < 2 and near < 16.0:
				pictures += 1
				await wait(0.1)
				await shot("fight_%d" % pictures)
			Input.action_press("attack")
			await wait(0.5)
			Input.action_release("attack")
		var spot_now: Dictionary = journal.anomalies.here[site]
		var goal: Vector3 = spot_now.at
		if spot_now.kind == "catch" and not (spot_now.left as Array).is_empty():
			goal = spot_now.lights[spot_now.left[0]]
		var off := goal - me.global_position
		off.y = 0
		if (foe == null or near > 22.0) and off.length() > 1.0:
			look(atan2(-off.x, -off.z))
			Input.action_press("move_forward")
			await wait(0.25)
			Input.action_release("move_forward")
		else:
			await wait(0.05)
	var spot: Dictionary = journal.anomalies.here[site]
	note(most > 0, "%d enemies came" % most)
	note(not fallen.is_empty(), "%d fell" % fallen.size())
	note(me.is_alive(), "still standing")
	note(bool(spot.done), "the anomaly is calm, %.2f" % float(spot.charge))
	await wait(1.0)
	await shot("calm")
	note(me.inventory.count_def("choir_fragment") > purse, "it left %d fragments" % (me.inventory.count_def("choir_fragment") - purse))
	print("at xp ", xp_before, " to ", [me.level, me.xp])


## Walks like a person: jumps when something low is in the way, and steps aside when that does not help.
func _hike(goals: Array) -> bool:
	for goal: Vector3 in goals:
		var stop := Time.get_ticks_msec() + 25000
		var last := me.global_position
		var stuck := 0
		var gap := 99.0
		while gap > 0.8 and Time.get_ticks_msec() < stop:
			var away := goal - me.global_position
			away.y = 0
			gap = away.length()
			look(atan2(-away.x, -away.z) + (0.9 if stuck > 3 else 0.0))
			Input.action_press("move_forward")
			await wait(0.2)
			stuck = stuck + 1 if me.global_position.distance_to(last) < 0.25 else maxi(0, stuck - 1)
			last = me.global_position
			if stuck > 0:
				Input.action_press("jump")
				await wait(0.1)
				Input.action_release("jump")
		Input.action_release("move_forward")
		if gap > 0.8:
			note(false, "could not walk to %s, stuck at %s" % [goal, me.global_position])
			return false
	return true


func _held(uid: String) -> String:
	return str(me.inventory.items[uid].item.def_id) if me.inventory.items.has(uid) else ""


## Prints what arrives each second after joining, and how long the server's answer to a class choice takes.
func part_link() -> void:
	var link := root.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	link.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
	link.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_PACKETS)
	var asked := Time.get_ticks_msec()
	me.request_select_class.rpc_id(1, "trooper")
	var heard := -1
	for i in 20:
		var stop := Time.get_ticks_msec() + 1000
		var frames := 0
		var worst := 0
		var last := Time.get_ticks_msec()
		while Time.get_ticks_msec() < stop:
			await process_frame
			frames += 1
			worst = maxi(worst, Time.get_ticks_msec() - last)
			last = Time.get_ticks_msec()
			if heard < 0 and me.class_id == "trooper":
				heard = Time.get_ticks_msec() - asked
		var server := link.get_peer(1)
		print("at link %2d s: %6d bytes %4d packets, %3d frames, worst %4d ms, round trip %d, loss %d" % [i + 1, link.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA), link.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_PACKETS), frames, worst, server.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), server.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)])
	note(heard >= 0 and heard < 3000, "the class choice was answered after %d ms" % heard)
