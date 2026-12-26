extends "res://tests/space_tour.gd"

## Plays the start of the story as a real client and takes pictures. Use SCRIPT=quest_tour tests/tour.sh <port> <name> start,journal,board.

var journal: Node


func _ready_up() -> void:
	journal = root.get_node("Journal")
	if me.class_id != "trooper" or not me._kit.granted.has("trooper"):
		me.request_select_class.rpc_id(1, "trooper")
		note(await until(func() -> bool: return me.class_id == "trooper" and me.inventory.count_def("pulse_rifle") > 0, 20.0), "became a trooper with a rifle")
	var picker := me.find_child("LoadoutPanel", true, false)
	if picker != null:
		picker.close_panel()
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
	for page in ["Quests", "Goals", "Codex", "Catalog", "Standing", "Fabrication"]:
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
		if str(choice.label).begins_with(words) or str(choice.get("tag", "")).begins_with(words):
			me._dialogue._on_choice(str(choice.id))
			await wait(0.4)
			return
	note(false, "a button that starts with '%s'" % words)


## Tidewater, after part_jump: out on the pier, into a boat, round the course.
func part_sea() -> void:
	await _ready_up()
	fleet.request_flight.rpc_id(1, "course", "pelagos")
	note(await until(func() -> bool: return fleet.landable(ship()) == "pelagos", 240.0), "autopilot reached Tidewater")
	fleet.request_flight.rpc_id(1, "land", "")
	note(await until(func() -> bool: return ship().mode == "docked", 16.0), "landed")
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
	vehicles.use_scripted = true
	for id: String in ["tid_east", "tid_south"]:
		var stop := Time.get_ticks_msec() + 60000
		var goal: Vector3 = journal.stop_point(id)
		var ways: Array = [home + Vector3(14, 0, 135)] + ([home + Vector3(140, 0, 128)] if id == "tid_east" else [home + Vector3(130, 0, 175), home + Vector3(60, 0, 225)]) + [goal]
		while Time.get_ticks_msec() < stop and not ways.is_empty():
			var to: Vector3 = ways[0] - boat.global_position
			if Vector2(to.x, to.z).length() < 11.0:
				ways.pop_front()
				continue
			var turn := wrapf(atan2(-to.x, -to.z) - boat.yaw, -PI, PI)
			vehicles.scripted = Vector4(clampf(-turn * 2.5, -1, 1), 1.0 if absf(turn) < 0.6 else 0.45, 0, 0)
			await process_frame
		note(ways.is_empty(), "drove the boat to %s" % id)
		await shot("mail_" + id)
	vehicles.scripted = Vector4.ZERO
	vehicles.use_scripted = false


## Fly to a wild world and settle whatever is singing there.
func part_anomaly() -> void:
	await _ready_up()
	if ship().mode == "docked":
		use("PilotSeat")
		await wait(0.5)
		fleet.request_flight.rpc_id(1, "launch", "")
		await until(func() -> bool: return ship().mode == "flying", 14.0)
	var site := OS.get_environment("TOUR_SITE") if OS.has_environment("TOUR_SITE") else "cinder"
	var planet: String = fleet.Galaxy.SITES[site].body
	fleet.request_flight.rpc_id(1, "course", planet)
	note(await until(func() -> bool: return fleet.landable(ship()) == planet, 240.0), "autopilot reached " + site)
	fleet.request_flight.rpc_id(1, "land", "")
	note(await until(func() -> bool: return ship().mode == "docked", 16.0), "landed")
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
			await _aim(foe)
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


## After part_start: Bram's job, on foot through the north pass to the dead station, its records and its shard.
func part_station() -> void:
	if journal == null:
		await _ready_up()
	var panel: Node = me.get("_dialogue")
	await _hike([Vector3(2, 0, 97.6), Vector3(2, 0, 88), Vector3(3, 0, 76), Vector3(5.6, 0, 74.4)])
	_talk("surveyor")
	note(await until(func() -> bool: return panel.visible, 3.0), "Bram answers")
	await press("Job: ")
	await press("I will do it")
	note(await until(func() -> bool: return journal.mine.active.has("dead_station"), 3.0), "The Dead Station was taken")
	panel.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var stage := func(n: int) -> bool: return int(journal.mine.active.get("dead_station", {}).get("stage", -1)) >= n
	var points: Array = load("res://tests/terrain_hill_walker.gd").ROUTES.valley.slice(2, -1)
	for point: Vector2 in points:
		var at := Vector3(point.x, 0, point.y)
		if not await _road(at):
			await shot("blocked")
			return
		if points.find(point) % 5 == 4:
			await shot("road_%d" % points.find(point))
	note(await until(func() -> bool: return stage.call(1), 4.0), "reached the station")
	var rooms := {"ind_log": [Vector2(0, -147.6)], "ind_order": [Vector2(1, -150.4), Vector2(6.4, -150.8), Vector2(8.6, -152)], "ind_shard": [Vector2(8.4, -152), Vector2(4, -151), Vector2(0, -152.2), Vector2(-2.2, -153.4), Vector2(-6, -155), Vector2(-8.5, -156)]}
	for id: String in ["ind_log", "ind_order", "ind_shard"]:
		for point: Vector2 in rooms[id]:
			await _road(Vector3(point.x, 0, point.y), 0.8)
		var to: Vector3 = journal.spots[id].global_position
		var got := await _road(to, 2.4)
		note(got, "walked to " + id)
		look(atan2(-(to.x - me.global_position.x), -(to.z - me.global_position.z)))
		await wait(0.3)
		await shot(id)
		journal.spots[id].request_interact.rpc_id(1)
		note(await until(func() -> bool: return journal.mine.found.has(id), 3.0), "used " + id)
		panel.close()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	note(await until(func() -> bool: return str(journal.mine.active.get("dead_station", {})).contains("ready") or stage.call(3), 3.0), "everything is found: %s" % [journal.mine.active.get("dead_station")])
	print("at level ", me.level, " xp ", me.xp, " health ", me._health.current)


## Walks to a place, shoots what comes close, and goes round what is in the way.
func _road(goal: Vector3, near := 2.0, quiet := false, patience := 60.0) -> bool:
	var stop := Time.get_ticks_msec() + int(patience * 1000.0)
	var last := me.global_position
	var stuck := 0
	var side := 1.0
	var tried := {} # enemy -> [shots without effect, its health]
	while Time.get_ticks_msec() < stop:
		if not me.is_alive():
			Input.action_release("move_forward")
			if quiet:
				return false
			note(false, "died at %s on the way to %s" % [me.global_position, goal])
			return false
		var foes := get_nodes_in_group("enemy").filter(func(e: Node3D) -> bool: return e.health.current > 0.0 and e.global_position.distance_to(me.global_position) < 22.0 and e.get("calm") != true and int(tried.get(e, [0])[0]) < 8 and _sees(e))
		if not foes.is_empty():
			foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(me.global_position) < b.global_position.distance_to(me.global_position))
			Input.action_release("move_forward")
			await _aim(foes[0])
			Input.action_press("attack")
			await wait(0.4)
			Input.action_release("attack")
			if is_instance_valid(foes[0]):
				var seen: Array = tried.get(foes[0], [0, INF])
				var left: float = foes[0].health.current
				if Time.get_ticks_msec() > _said + 6000:
					_said = Time.get_ticks_msec()
					print("at foe ", foes[0].get("kind_id"), " ", foes[0].get("rank_id"), " hp ", snappedf(left, 1.0), " at ", snappedf(foes[0].global_position.distance_to(me.global_position), 0.1), " m, of ", foes.size(), ", own hp ", me._health.current, " cells ", me.inventory.count_def("energy_cell"), " magazine ", me.magazine)
				tried[foes[0]] = [0 if left < float(seen[1]) else int(seen[0]) + 1, left]
			last = me.global_position + Vector3.UP * 9.0
			stop += 400 # fighting is not dawdling
			continue
		var away := goal - me.global_position
		away.y = 0
		if away.length() < near:
			Input.action_release("move_forward")
			return true
		look(atan2(-away.x, -away.z))
		Input.action_press("move_forward")
		await wait(0.2)
		stuck = stuck + 1 if me.global_position.distance_to(last) < 0.25 else 0
		if not quiet or patience != 5.0:
			if _crumbs.is_empty() or (_crumbs[-1] as Vector3).distance_to(me.global_position) > 1.6:
				_crumbs.append(me.global_position)
		last = me.global_position
		if stuck > 2:
			look(atan2(-away.x, -away.z) + side * 1.7)
			Input.action_press("jump")
			await wait(0.1)
			Input.action_release("jump")
			await wait(0.9)
			side = -side
			stuck = 0
	Input.action_release("move_forward")
	if quiet:
		var bump: Variant = me.move_and_collide((goal - me.global_position).normalized() * 0.5, true)
		print("at stuck %s on the way to %s" % [me.global_position, goal], " against ", bump.get_collider().get_path() if bump != null else "nothing", bump.get_position() if bump != null else "")
		return false
	note(false, "could not walk to %s, stuck at %s" % [goal, me.global_position])
	return false


var _said := 0


func _sees(foe: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(me.global_position + Vector3.UP * 1.6, _chest(foe), 1)
	return me.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# --- the rest of the main story, from a save made after part_station: SAVE=<save folder> TOUR parts "saga" ---

const Galaxy = preload("res://game/galaxy.gd")
var deaths := 0
var _began := 0


func _clock() -> String:
	return "[%d s, level %d, %d credits, fuel %d, %d deaths]" % [(Time.get_ticks_msec() - _began) / 1000, me.level, me.credits, int(ship().fuel), deaths]


func part_saga() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	note(await until(func() -> bool: return not journal.mine.is_empty(), 8.0), "the journal came back from the save")
	print("at start ", me.global_position, " active ", journal.mine.active.keys(), " done ", journal.mine.done.keys())
	if me.global_position.z < -130.0 and me.global_position.y < 1000.0:
		for point: Vector2 in [Vector2(-8.5, -156), Vector2(-6, -155), Vector2(-2.2, -153.4), Vector2(0, -152.2), Vector2(0, -147.6), Vector2(0, -140)]:
			await _road(Vector3(point.x, 0, point.y), 0.8)
	for qid: String in ["dead_station", "cinder_song", "meridian_price", "red_ledger", "ice_remembers", "last_relay", "the_answer"]:
		if journal.mine.done.has(qid):
			continue
		if not await _do_quest(qid):
			await shot("stopped_" + qid)
			return


## Puts on whatever armor is in the bag for a slot that has none, or has plain starter armor.
var _had := {} # armor that was worn or tried before


func _dress() -> void:
	for slot: String in me._kit.worn:
		_had[str(me._kit.worn[slot].uid)] = true
	for uid: String in me.inventory.items.keys():
		if not _had.has(uid) and me.inventory.items.has(uid) and str(me.inventory.items[uid].item.def_id).begins_with("armor_"):
			_had[uid] = true
			print("at wears ", me.inventory.items[uid].item.def_id)
			me._kit.request_wear.rpc_id(1, uid)
			await wait(0.5)


func _do_quest(qid: String) -> bool:
	await _dress()
	if me.inventory.count_def("energy_cell") < 240 and me.credits >= 60:
		fleet.request_trade.rpc_id(1, "buy_ammo", "energy_cell", 5)
		await wait(0.8)
		for panel in root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() != null and n.get_script().resource_path.ends_with("service_panel.gd")):
			panel.close()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		print("at ammo ", me.inventory.count_def("energy_cell"), " credits ", me.credits)
	var def: Dictionary = journal.quest_def(journal.mine, qid)
	if not journal.mine.active.has(qid):
		if not await _speak_to(str(def.giver)):
			return false
		await press("Job: " + str(def.title))
		await press("I will do it")
		if not await until(func() -> bool: return journal.mine.active.has(qid), 4.0):
			note(false, "%s could not be taken %s" % [qid, _clock()])
			return false
		_shut()
		if WAYS.has(str(def.giver)):
			await _come_out(str(def.giver))
	note(true, "%s is under way %s" % [qid, _clock()])
	for turn in 14:
		var stage: Dictionary = journal.current_stage(journal.mine, qid)
		if stage.is_empty():
			break
		for i in (stage.do as Array).size():
			if journal.current_stage(journal.mine, qid) != stage:
				break
			var do: Dictionary = stage.do[i]
			if int(journal.mine.active[qid].have[i]) >= int(do.need):
				continue
			if str(do.type) == "craft":
				if OS.get_environment("SERVER") != "core_server":
					print("at %s needs crafting next, run with SERVER=core_server %s" % [qid, _clock()])
					return false
				if not await _go_site("industria") or not await _reach("industria", func() -> Vector3: return Vector3(-20.0, 0, 83), 2.5):
					note(false, "could not get to the workshop %s" % _clock())
					return false
				for station: Node3D in get_nodes_in_group("production_station"):
					if not station.output_inventory.items.is_empty() and station.global_position.distance_to(me.global_position) < 12.0:
						await _road(station.global_position, 2.4, true, 20.0)
						for uid: String in station.output_inventory.items.keys():
							station.request_take.rpc_id(1, "output", uid, -1, -1, -1, "")
						await wait(1.0)
				if not await _make(str(do.target), int(do.need)):
					return false
				await wait(1.0)
				await shot("core_made")
				continue
			_quest = qid
			_do = i
			_stage = int(journal.mine.active[qid].stage)
			await _do_job(do)
			await wait(0.8)
			print("at %s: %s, %s %s" % [qid, do.title, journal.mine.active.get(qid), _clock()])
	if not journal.current_stage(journal.mine, qid).is_empty():
		note(false, "%s is not finished: %s %s" % [qid, journal.mine.active.get(qid), _clock()])
		return false
	if not await _speak_to(str(def.finish)):
		return false
	await press("Finish: " + str(def.title))
	if def.has("options"):
		await press(str(def.options[int(OS.get_environment("ENDING"))].label))
	note(await until(func() -> bool: return journal.mine.done.has(qid), 4.0), "%s is done %s" % [qid, _clock()])
	await shot("done_" + qid)
	_shut()
	if WAYS.has(str(def.finish)):
		await _come_out(str(def.finish))
	return journal.mine.done.has(qid)


# What _do_job is working on.
var _quest := ""
var _stage := 0
var _do := 0


func _shut() -> void:
	me._dialogue.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _do_job(do: Dictionary) -> void:
	var target := str(do.target)
	match str(do.type):
		"land":
			await _go_site(target)
		"warp":
			await _go_site("meridian" if target == "kestrel" else target)
		"talk":
			await _speak_to(target)
			_shut()
			if WAYS.has(target):
				await _come_out(target)
		"kill":
			var have := func() -> int: return int(journal.mine.active[_quest].have[_do]) if journal.mine.active.has(_quest) and int(journal.mine.active[_quest].stage) == _stage else int(do.need)
			for lair: Vector2 in {"nocturne": [Vector2(-86, -41)] if target == "syndicate_trooper" else [Vector2(76, 80)]}.get(str(do.site), []):
				var base: Vector3 = Galaxy.SITES[do.site].at
				for tries in 3:
					if have.call() < int(do.need):
						await _reach(str(do.site), func() -> Vector3: return Vector3(base.x + lair.x, current_scene.ground_height(str(do.site), base.x + lair.x, base.z + lair.y), base.z + lair.y), 24.0)
						await _hunt(func() -> bool: return have.call() >= int(do.need), 60.0)
			await shot("fight_" + _quest)
		"use":
			await _use_spot(target)
			_shut()
		"bring":
			await _speak_to(str(do.to))
			await press("Hand over")
			_shut()
		"salvage", "logs":
			await _comb_space(str(do.type), int(do.need))
		"raider":
			await _chase_raiders(int(do.need))
		"scan":
			var site := str(do.site)
			var base: Vector3 = Galaxy.SITES[site].at
			for off: Vector2 in [Vector2(0, 22), Vector2(48, 0), Vector2(-48, 0), Vector2(0, -50), Vector2(50, 50), Vector2(-50, 50)]:
				if not journal.mine.active.has(_quest) or int(journal.mine.active[_quest].stage) != _stage or journal.mine.active[_quest].have[_do] >= int(do.need):
					break
				await _reach(site, func() -> Vector3: return Vector3(base.x + off.x, current_scene.ground_height(site, base.x + off.x, base.z + off.y), base.z + off.y), 6.0)
				journal.request_scan.rpc_id(1)
				await wait(4.5)
		"anomaly":
			for site: String in ["cinder", "rustfall", "frosthollow", "glowmire"]:
				if not journal.mine.active.has(_quest) or int(journal.mine.active[_quest].stage) != _stage:
					break
				if not await _go_site(site) or not journal.anomalies.here.get(site, {}).has("at") or bool(journal.anomalies.here[site].done):
					continue
				if await _reach(site, func() -> Vector3: return journal.anomalies.here[site].at, 9.0):
					await _fight(site)
		"solve":
			await _solve(target)
			_shut()
		"guard":
			await _stand_guard(target)
		"harvest":
			await _pick_wild(target, int(do.need))
		"plant", "water":
			await _tend("Plant " if str(do.type) == "plant" else "Water")
		"cook", "eat":
			if str(do.type) == "cook":
				await _pick_wild("sunroot", 3)
			await _at_pot("Cook " if str(do.type) == "cook" else "Eat ")
		"dig":
			await _dig_all("industria", int(do.need))
		"build":
			await _show_off()


func _stand_guard(id: String) -> void:
	var place: Vector3 = journal.guardians.place_of(id)
	var won := func() -> bool: return not journal.mine.active.has(_quest) or int(journal.mine.active[_quest].stage) != _stage
	for tries in 3:
		if won.call():
			return
		await _reach(Galaxy.site_at(place), func() -> Vector3: return place, 12.0)
		await wait(float(journal.guardians.Guards.GUARDS[id].delay) + 1.0)
		await _hunt(won, 90.0)


func _solve(puzzle: String) -> void:
	var spec: Dictionary = load("res://game/quests/story.gd").PUZZLES[puzzle]
	match puzzle:
		"pylons":
			for key: String in spec.answer:
				await _use_spot("cin_" + key)
		"crystals":
			for i in 5:
				await _use_spot("fro_cry_%d" % (i + 1))
		"vault":
			await _use_spot("rus_lock")
			await press("Turn the rings")
			for mark: String in spec.answer:
				await press(mark)
		"minute":
			await _use_spot("noc_signal", false)
			await press("Set the lamps")
			for mark: String in spec.answer:
				await press(mark)
			await shot("signal_box")
			_shut()
			await _come_out("noc_signal")
		"choir":
			await _use_spot("glo_relay")
			await press("Put your hand on the relay")
			for ask: Dictionary in spec.questions:
				await press(str(ask.options[ask.answer]))
	note(await until(func() -> bool: return journal.mine.found.has(puzzle), 3.0), "solved %s %s" % [puzzle, _clock()])
	await shot("solved_" + puzzle)


func _use_spot(id: String, leave := true) -> bool:
	var site := str(load("res://game/quests/story.gd").SPOTS[id].site)
	if WAYS.has(id):
		if not await _go_inside(id, func() -> Vector3: return journal.spots[id].global_position):
			await _come_out(id)
			return false
		journal.spots[id].request_interact.rpc_id(1)
		await wait(1.0)
		await shot("at_" + id)
		if leave:
			_shut()
			await _come_out(id)
		return true
	if DOORS.has(id):
		if not await _through(DOORS[id][0]):
			return false
		if id == "fro_room":
			for way: Vector2 in [Vector2(0, 8), Vector2(2, -6), Vector2(-12, -23), Vector2(-32, -26), Vector2(-30, -4)]:
				await _road(Vector3(4480 + way.x, -46, -20 + way.y), 1.6, true, 40.0)
		var there: bool = await _road(journal.spots[id].global_position, 2.6, true, 90.0)
		note(there, "reached %s from the door, at %s %s" % [id, me.global_position, _clock()])
		journal.spots[id].request_interact.rpc_id(1)
		await wait(1.0)
		await shot("below_" + id)
		_shut()
		return await _through(DOORS[id][1])
	if not await _reach(site, func() -> Vector3: return journal.spots[id].global_position, 2.3):
		note(false, "could not get to %s %s" % [id, _clock()])
		return false
	var to: Vector3 = journal.spots[id].global_position
	look(atan2(-(to.x - me.global_position.x), -(to.z - me.global_position.z)))
	journal.spots[id].request_interact.rpc_id(1)
	await wait(0.6)
	return true


func _speak_to(who: String) -> bool:
	if load("res://game/quests/story.gd").SPOTS.has(who):
		return await _use_spot(who)
	var npc: Node3D = null
	for each: Node3D in get_nodes_in_group("town_npc"):
		if str(each.npc_id) == who:
			npc = each
	if npc == null:
		note(false, "%s is nowhere" % who)
		return false
	if WAYS.has(who):
		if not await _go_site(Galaxy.site_at(npc.global_position)) or not await _go_inside(who, func() -> Vector3: return npc.global_position):
			return false
		_talk(who)
		var said := await until(func() -> bool: return me._dialogue.visible, 4.0)
		note(said, who + " answers")
		await wait(0.4)
		await shot("with_" + who)
		return said
	if not await _reach(Galaxy.site_at(npc.global_position), func() -> Vector3: return npc.global_position, 2.2):
		note(false, "could not get to %s %s" % [who, _clock()])
		return false
	_talk(who)
	var open := await until(func() -> bool: return me._dialogue.visible, 4.0)
	note(open, who + " answers")
	await wait(0.4)
	return open


## Gets to a place on a site, by ship when needed. Dying costs a try and starts again from wherever that leaves the player.
func _reach(site: String, goal: Callable, near: float) -> bool:
	for tries in 4:
		if not await _go_site(site):
			return false
		var arrived := false
		if site != "industria":
			arrived = await _find_way(goal.call(), near)
		for leg in (40 if site == "industria" else 0):
			var next: Dictionary = journal.along_road(site, me.global_position, goal.call())
			if next.is_empty():
				arrived = await _road(goal.call(), near, true)
				break
			if not await _road(next.at, 3.0, true):
				break
		if arrived:
			return true
		if not me.is_alive():
			deaths += 1
			print("at died near %s on %s %s" % [me.global_position, site, _clock()])
			await shot("death_%d" % deaths)
			if not await until(func() -> bool: return me.is_alive(), 25.0):
				return false
			await wait(1.0)
			print("at woke at ", me.global_position)
	return false


func _go_site(site: String) -> bool:
	if me.global_position.y < 1000.0 and Galaxy.site_at(me.global_position) == site:
		return true
	if me.global_position.y < 1000.0:
		var here := Galaxy.site_at(me.global_position)
		if str(ship().site) != here:
			note(false, "the ship is at '%s' and the player at '%s'" % [ship().site, here])
			return false
		var pad: Vector3 = current_scene.pad_position(here, int(ship().pad))
		var way: float = current_scene._hatch_side(here)
		for i in 40:
			var next: Dictionary = journal.along_road(here, me.global_position, pad)
			if next.is_empty():
				break
			await _road(next.at, 3.0, true)
		if here == "industria":
			await _road(pad + Vector3(0, 0, 17 * way), 2.0, true)
		else:
			await _find_way(pad + Vector3(0, 0, 17 * way), 2.0)
		await _road(pad + Vector3(0, 0, 4.6 * way), 0.7, true)
		use("Hatch")
		if not await until(func() -> bool: return me.global_position.y > 1000.0, 5.0):
			note(false, "the hatch did not let the player in, at %s, pad %s" % [me.global_position, pad])
			await shot("hatch")
			return false
		await wait(0.6)
	if str(ship().site) != site or ship().mode != "docked":
		if int(ship().pilot) != root.multiplayer.get_unique_id():
			use("PilotSeat")
			if not await until(func() -> bool: return int(ship().pilot) == root.multiplayer.get_unique_id(), 2.0):
				var middle: Vector3 = fleet.origin(ship())
				await _walk([middle + Vector3(0, 0, me.global_position.z - middle.z), middle + Vector3(0, 0, -10.6)])
				use("PilotSeat")
				await wait(0.8)
		if ship().mode == "docked":
			fleet.request_flight.rpc_id(1, "launch", "")
			await until(func() -> bool: return ship().mode == "flying", 10.0)
		var system := str(Galaxy.SITES[site].system)
		if str(ship().system) != system:
			fleet.request_flight.rpc_id(1, "jump", system)
			if not await until(func() -> bool: return ship().mode == "flying" and str(ship().system) == system, 20.0):
				note(false, "could not jump to %s from %s %s" % [system, ship().system, _clock()])
				return false
			await wait(0.6)
		var body := str(Galaxy.SITES[site].body)
		fleet.request_flight.rpc_id(1, "course", body)
		if not await until(func() -> bool: return fleet.landable(ship()) == body, 240.0):
			note(false, "could not fly to %s, mode %s hull %s %s" % [site, ship().mode, ship().hp, _clock()])
			return false
		fleet.request_flight.rpc_id(1, "land", "")
		await until(func() -> bool: return ship().mode == "docked", 16.0)
		fleet.request_leave_seat.rpc_id(1)
		await wait(0.6)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _walk([fleet.origin(ship()) + fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	var out_there := false
	for attempt in 3:
		use("Airlock")
		out_there = await until(func() -> bool: return me.global_position.y < 1000.0, 6.0)
		if out_there:
			break
		print("at airlock again, ship ", ship().mode, " ", ship().site, " me ", me.global_position, " ", _clock())
	note(out_there and str(ship().site) == site, "stepped out on %s %s" % [site, _clock()])
	await wait(1.0)
	await shot("on_" + site)
	return out_there and str(ship().site) == site


## A way round walls and rocks to a place on the same site: points to walk to, or nothing when no way was found.
func _plan(goal: Vector3) -> Array:
	const CELL := 1.5
	var site := Galaxy.site_at(me.global_position)
	var from := Vector2(me.global_position.x, me.global_position.z)
	var to := Vector2(goal.x, goal.z)
	var low := from.min(to) - Vector2.ONE * 30.0
	var size := Vector2i(((from.max(to) + Vector2.ONE * 30.0 - low) / CELL).ceil())
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var floors := {}
	var space := me.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = CapsuleShape3D.new()
	body.shape.radius = 0.55
	body.shape.height = 1.4
	body.collision_mask = 1
	var through: Array[RID] = [me.get_rid()]
	for open: PhysicsBody3D in me.get_collision_exceptions():
		through.append(open.get_rid())
	body.exclude = through
	for x in size.x:
		for y in size.y:
			var at := low + Vector2(x, y) * CELL
			var ground: float = current_scene.ground_height(site, at.x, at.y)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, maxf(ground, goal.y) + 1.8, at.y), Vector3(at.x, ground - 2.0, at.y), 1, through)
			var hit := space.intersect_ray(ray)
			var floor_at: float = hit.position.y if not hit.is_empty() else ground
			body.transform.origin = Vector3(at.x, floor_at + 1.3, at.y)
			floors[Vector2i(x, y)] = floor_at
			if not space.intersect_shape(body, 1).is_empty():
				grid.set_point_solid(Vector2i(x, y))
	# Edges that are too high to step up or fall down are walls too. A ramp climbs less than this in one cell.
	for cell: Vector2i in floors:
		for side in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			if floors.has(cell + side) and absf(float(floors[cell]) - float(floors[cell + side])) > 1.25:
				grid.set_point_solid(cell if float(floors[cell]) > float(floors[cell + side]) else cell + side)
	var start := Vector2i(((from - low) / CELL).round())
	var end := Vector2i(((to - low) / CELL).round())
	grid.set_point_solid(start, false)
	grid.set_point_solid(end, false)
	var cells := grid.get_id_path(start, end, true)
	var out := []
	for i in range(3, cells.size(), 3):
		var at := low + Vector2(cells[i]) * CELL
		out.append(Vector3(at.x, goal.y, at.y))
	return out


var _crumbs: Array = [] # where we walked


func _find_way(goal: Vector3, near: float) -> bool:
	# Down from a deck by the way we came up.
	var floor_at := func(at: Vector3) -> float:
		var land := current_scene.get_node_or_null("Terrain3D")
		return land.data.get_height(at) if land != null else 0.0
	while me.global_position.y < 1000.0 and me.global_position.y - floor_at.call(me.global_position) > 2.0 and me.global_position.distance_to(goal) > 20.0 and not _crumbs.is_empty():
		await _road(_crumbs.pop_back(), 0.9, true, 5.0)
	for tries in 3:
		if not me.is_alive():
			return false
		var on_track := true
		for point: Vector3 in _plan(goal):
			if Vector2(me.global_position.x - goal.x, me.global_position.z - goal.z).length() < near:
				break
			if not await _road(point, 1.3, true, 9.0):
				on_track = false
				break
		if on_track and await _road(goal, near, true, 9.0):
			return true
	return false


# --- making something from the ground up, at the machines in the first town ---

var _craft_runs := 0


func _make(item: String, count: int, depth := 0) -> bool:
	var known: Node = root.get_node("RecipeRegistry")
	var recipe := {}
	for id: String in known.all_ids():
		if str(known.get_recipe(id).outputs[0].def_id) == item:
			recipe = known.get_recipe(id)
			break
	if recipe.is_empty() or depth > 8:
		note(false, "%d %s are missing and cannot be made" % [count, item])
		return false
	var runs := ceili(float(count) / int(recipe.outputs[0].qty))
	for need: Dictionary in recipe.inputs:
		var short: int = int(need.qty) * runs - journal.held(me, str(need.def_id))
		if short > 0 and not await _make(str(need.def_id), short, depth + 1):
			return false
	# Making one part can use up another part's materials.
	for need: Dictionary in recipe.inputs:
		var short: int = int(need.qty) * runs - journal.held(me, str(need.def_id))
		if short > 0 and not await _make(str(need.def_id), short, depth + 1):
			return false
	var station: Node3D = null
	for node: Node3D in get_nodes_in_group("production_station"):
		if str(node.station_type) == str(recipe.station_type) and (station == null or node.global_position.distance_to(me.global_position) < station.global_position.distance_to(me.global_position)):
			station = node
	if station == null or not await _road(station.global_position, 2.4, true, 20.0) and not station.can_reach(me.global_position):
		note(false, "could not reach a %s, at %s" % [recipe.station_type, me.global_position])
		return false
	while runs > 0:
		var batch := mini(runs, 3)
		var goal: int = journal.held(me, item) + batch * int(recipe.outputs[0].qty)
		for i in batch:
			_craft_runs += 1
			station.request_start.rpc_id(1, str(recipe.id), "tour_%d_%d" % [Time.get_ticks_msec(), _craft_runs])
		var stop := Time.get_ticks_msec() + int((float(recipe.duration_sec) * batch + 12.0) * 1000.0)
		while journal.held(me, item) < goal and Time.get_ticks_msec() < stop:
			for uid: String in station.output_inventory.items.keys():
				station.request_take.rpc_id(1, "output", uid, -1, -1, -1, "")
			await wait(0.5)
		if journal.held(me, item) < goal:
			note(false, "%s x%d never came out of the %s, block '%s' %s" % [item, batch, station.name, journal.recipe_block(journal.mine, str(recipe.id)), _clock()])
			await shot("stuck_" + item)
			return false
		runs -= batch
	print("at made %s, run %d %s" % [item, _craft_runs, _clock()])
	return true


# --- the places under the ground and the bell flowers, from a save made after red_ledger and ice_remembers ---

const DOORS := {"cin_room": ["StationThreeHatch", "StationThreeLadder"], "rus_room": ["OldWell", "WellRungs"], "fro_room": ["TheSplit", "SplitUp"], "glo_room": ["SleepersDoor", "WakeUp"], "mer_room": ["LooseVent", "VentOut"],
	"rus_twelfth": ["TwelfthHatch", "TwelfthOut"], "fro_bore": ["BoreLift", "BoreLiftUp"]}


## Places in Nocturne that are up a lift or under the street: the way in, and the way out again.
const WAYS := {"noc_log": [["LineStairs"], ["LineStairsUp"]], "noc_signal": [["LineStairs"], ["LineStairsUp"]], "noc_call": [["LineStairs", "TunnelOn"], ["TunnelBack", "LineStairsUp"]],
	"osk": [["FireLadder"], ["RoofLadder"]], "bastian": [["LongLift"], ["LongLiftDown"]]}


func _go_inside(id: String, at: Callable) -> bool:
	for label: String in WAYS[id][0]:
		if not await _through(label):
			return false
	var there: bool = await _road(at.call(), 2.3, true, 40.0)
	note(there, "reached %s, at %s %s" % [id, me.global_position, _clock()])
	return there


func _come_out(id: String) -> void:
	for label: String in WAYS[id][1]:
		await _through(label)


func part_quests() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	await wait(1.5)
	for qid: String in OS.get_environment("QUESTS").split(","):
		if not journal.mine.done.has(qid):
			await _do_quest(qid)


func _through(label: String) -> bool:
	var door: Node3D = null
	for node: Node3D in get_nodes_in_group("interactable"):
		if str(node.name) == label:
			door = node
	if door == null:
		note(false, "there is no %s" % label)
		return false
	var under := me.global_position.y < -20.0 or Galaxy.site_at(me.global_position) == "nocturne" and me.global_position.y > 20.0 and me.global_position.y < 1000.0
	var there: bool = await _road(door.global_position, 2.2, true, 30.0) if under else await _reach(Galaxy.site_at(door.global_position), func() -> Vector3: return door.global_position, 3.2 if label == "OldWell" else 2.4)
	var was := me.global_position
	door.request_interact.rpc_id(1)
	var through := await until(func() -> bool: return me.global_position.distance_to(was) > 15.0, 3.0)
	note(through, "%s takes the player through, stood %.1f m away (%s) %s" % [label, was.distance_to(door.global_position), there, _clock()])
	await wait(0.8)
	return through


func part_below() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	for qid: String in ["turned_back", "one_turn"]:
		if not journal.mine.done.has(qid):
			await _do_quest(qid)
	await _bells()


func _bells() -> void:
	var stone: Node3D = journal.spots.glo_choir
	if not await _reach("glowmire", func() -> Vector3: return stone.global_position, 2.0):
		note(false, "could not reach the singing stone %s" % _clock())
		return
	await shot("bells")
	stone.request_interact.rpc_id(1)
	for long in [3, 4, 5]:
		await wait(1.1) # the bell rung last goes dark first
		var heard: Array[String] = []
		var lit := {}
		var stop := Time.get_ticks_msec() + 9000
		while heard.size() < long and Time.get_ticks_msec() < stop:
			for i in range(1, 8):
				var id := "glo_bell_%d" % i
				var on: bool = float(journal.spots[id]._lit) > 0.05
				if on and not lit.get(id, false):
					heard.append(id)
				lit[id] = on
			await process_frame
		if long == 3:
			await shot("bell_lit")
		await wait(0.9)
		print("at heard ", heard)
		for id in heard:
			await _road(journal.spots[id].global_position, 2.4, true, 9.0)
			journal.spots[id].request_interact.rpc_id(1)
			await wait(0.4)
	note(await until(func() -> bool: return journal.mine.done.has("seven_bells"), 3.0), "sang back all three phrases %s" % _clock())
	await shot("bells_done")


## The bells, then the last quest with the ending that ENDING names (0 to 2). From save_answer.
func part_answer() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	if not journal.mine.done.has("seven_bells"):
		await _bells()
	_shut()
	await _do_quest("the_answer")
	print("at ending ", journal.mine.ending, " rep ", journal.mine.rep, " offers ", journal.offers if "offers" in journal else "")


## The workshop as a player sees it: the case, a crafted weapon, a calling. Run with SERVER=core_server.
func part_craft() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	if not await _go_site("industria") or not await _reach("industria", func() -> Vector3: return Vector3(-20.0, 0, 83), 2.5):
		note(false, "could not get to the workshop %s" % _clock())
		return
	var ore: int = me.inventory.count_def("iron_ore")
	journal.request_case.rpc_id(1, "stow", "")
	note(await until(func() -> bool: return me.inventory.count_def("iron_ore") == 0 and journal.held(me, "iron_ore") == ore, 4.0), "%d ore in the case, bag empty of it" % ore)
	await wait(4.0)
	journal.request_calling.rpc_id(1, "gunsmith")
	note(await until(func() -> bool: return journal.mine.get("calling", "") == "gunsmith", 3.0), "a gunsmith now")
	await wait(4.0)
	for type: String in ["furnace", "workbench", "fabricator"]:
		for node: Node3D in get_nodes_in_group("production_station"):
			if str(node.station_type) == type and await _road(node.global_position, 2.0, true, 20.0):
				node.request_interact.rpc_id(1)
				await wait(1.2)
				await shot("panel_" + type)
				me._prod_ui.close()
				break
	note(await _make("iron_plate", 4), "four plates from the case %s" % _clock())
	var scenes: GDScript = load("res://scenes/quests/journal_pages.gd")
	scenes.page = "Fabrication"
	me._open_systems("quests")
	await wait(0.4)
	await shot("journal_fabrication")
	for scroll: Node in me._systems.find_children("*", "ScrollContainer", true, false):
		scroll.scroll_vertical = 420
	await wait(0.3)
	await shot("journal_fabrication_2")
	for scroll: Node in me._systems.find_children("*", "ScrollContainer", true, false):
		scroll.scroll_vertical = 840
	await wait(0.3)
	await shot("journal_fabrication_3")
	me._systems.close_panel()


## Calls up an anomaly from the depth in TUNE and fights for it, on the world in TOUR_SITE. From a save past level 10.
func part_deep() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	if int(OS.get_environment("TUNE")) < 2:
		await part_journal()
	var site := OS.get_environment("TOUR_SITE") if OS.has_environment("TOUR_SITE") else "cinder"
	var deep := int(OS.get_environment("TUNE"))
	journal.request_tune.rpc_id(1, deep)
	note(await until(func() -> bool: return int(journal.mine.get("tune", 0)) == deep, 3.0), "depth %d is set" % deep)
	if not await _go_site(site):
		return
	if not journal.anomalies.here.get(site, {}).has("at"):
		note(false, "no anomaly on %s" % site)
		return
	if not await _reach(site, func() -> Vector3: return journal.anomalies.here[site].at, 9.0):
		note(false, "could not reach the anomaly %s" % _clock())
		return
	await _fight(site)
	print("at depth ", journal.mine.get("depth"), " goals ", journal.mine.get("goals"), " ", _clock())
	print("at bag ", me.inventory.items.values().map(func(p: Object) -> String: return "%s x%d q%d" % [p.item.def_id, p.item.quantity, int(p.item.traits.get("q", 0))]))


## The five letters of The Next Shift, each behind a door on another world.
func part_rooms() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	for id: String in ["cin_room", "rus_room", "fro_room", "glo_room", "mer_room"]:
		if journal.mine.found.has(id):
			continue
		var ok := await _use_spot(id)
		note(ok and journal.mine.found.has(id), "read %s: %s %s" % [id, journal.mine.active.get("rooms_below"), _clock()])
		if not ok:
			await shot("stopped_" + id)
			return
	note(journal.mine.done.has("rooms_below"), "The Next Shift is done %s" % _clock())


## Takes a bounty from the nearest board that has one, clears camps for it, and hands it in.
func part_bounty() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	var contracts: GDScript = load("res://game/quests/contracts.gd")
	var story: GDScript = load("res://game/quests/story.gd")
	var board := ""
	for each: String in ["cin_board", "ind_board", "rus_board", "fro_board", "glo_board"]:
		if contracts.offers(each, me.level).any(func(j: Dictionary) -> bool: return str(j.title).begins_with("Bounty")) and board.is_empty():
			board = each
	if board.is_empty():
		note(true, "no bounty is posted this half hour")
		return
	if not await _use_spot(board):
		return
	await shot("bounty_board")
	await press("Bounty: ")
	await shot("bounty_offer")
	await press("Take the contract")
	_shut()
	var ids: Array = journal.mine.contracts.keys()
	note(ids.size() == 1, "signed %s" % ids)
	if ids.is_empty():
		return
	var id: String = ids[0]
	var need := int(journal.mine.contracts[id].stages[0].do[0].need)
	var site := str(story.SPOTS[board].site)
	var have := func() -> int: return int(journal.mine.active[id].have[0]) if journal.mine.active.has(id) and not (journal.mine.active[id].have as Array).is_empty() else need
	for camp: String in story.CAMPS:
		var spec: Dictionary = story.CAMPS[camp]
		if str(spec.site) != site or have.call() >= need or (spec.members as Array).any(func(m: String) -> bool: return m.ends_with("boss")):
			continue
		var base: Vector3 = Galaxy.SITES[site].at
		var at := Vector3(base.x + spec.at.x, 0, base.z + spec.at.y)
		at.y = current_scene.ground_height(site, at.x, at.z)
		print("at going to ", camp, " ", _clock())
		await _reach(site, func() -> Vector3: return at, 22.0)
		await _hunt(func() -> bool: return have.call() >= need, 60.0)
		print("at after ", camp, " ", have.call(), " of ", need, " ", _clock())
		await shot("bounty_" + camp)
	note(have.call() >= need, "the bounty is filled, %d of %d %s" % [have.call(), need, _clock()])
	var purse := int(me.credits) if me.get("credits") != null else 0
	if not await _use_spot(board):
		return
	await press("Finish: ")
	await shot("bounty_paid")
	_shut()
	note(not journal.mine.contracts.has(id) and int(journal.mine.contract_count) > 0, "the bounty is paid, purse %d before %s" % [purse, _clock()])


## Shoots whatever comes, closest first, and walks up to what stays away.
func _hunt(enough: Callable, seconds: float) -> void:
	for i in 5:
		if _held(me.hotbar[i]) in ["pulse_rifle", "pulse_pistol", "plasma_smg"]:
			Input.action_press("hotbar_%d" % (i + 1))
			await wait(0.1)
			Input.action_release("hotbar_%d" % (i + 1))
			break
	var stop := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < stop and me.is_alive() and not enough.call():
		var foe: Node3D = null
		var near := 60.0
		for enemy: Node3D in get_nodes_in_group("enemy"):
			var gap := enemy.global_position.distance_to(me.global_position)
			if enemy.health.current > 0.0 and gap < near:
				near = gap
				foe = enemy
		if foe == null:
			return
		await _aim(foe)
		if near > 24.0:
			Input.action_press("move_forward")
			await wait(0.3)
			Input.action_release("move_forward")
		else:
			Input.action_press("attack")
			await wait(0.5)
			Input.action_release("attack")
			await wait(0.05)


## Where to aim. A skitter is only 70 cm tall.
func _chest(foe: Node3D) -> Vector3:
	if foe.get("_def") == null or foe.get("_hover") == null:
		return foe.global_position + Vector3.UP * 0.9
	return foe.global_position + Vector3.UP * (float(foe._hover) + float(foe._def.height) * float(foe._size) * 0.5)


## The quests for people a faction trusts, and what their traders sell to them. QUESTS picks which ones.
func part_trust() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty() and not (journal.mine.rep as Dictionary).is_empty(), 8.0)
	await wait(1.5)
	print("at standing ", journal.mine.rep, " credits ", me.credits)
	var crafting: GDScript = load("res://game/quests/crafting.gd")
	for who: String in ["dax", "sable", "quill"]:
		var want := ""
		var best := -1
		for row: Array in crafting.SHOPS[{"dax": "compact", "sable": "freehold", "quill": "wayfinders"}[who]]:
			if str(row[0]).begins_with("gear:"):
				want = str(row[0]).get_slice(":", 1)
				best = int(row[1])
				break
		if want.is_empty() or not await _speak_to(who):
			note(false, "%s sells no gear" % who)
			continue
		var had: int = me.inventory.count_def(want)
		await press("Show me what you sell")
		await shot("shop_" + who)
		var title := str(root.get_node("ItemCatalog").get_def(want).display_name)
		for choice: Dictionary in me._dialogue._payload.get("choices", []):
			print("at shop ", who, ": ", choice.label)
			if title in str(choice.label):
				me._dialogue._on_choice(str(choice.id))
				await wait(0.8)
				break
		note(me.inventory.count_def(want) > had, "bought %s from %s, listed at %d, credits left %d %s" % [title, who, best, me.credits, _clock()])
		_shut()
	for qid: String in (OS.get_environment("QUESTS") if OS.has_environment("QUESTS") else "thirty_percent,blank_spaces").split(","):
		if not journal.mine.done.has(qid):
			await _do_quest(qid)


## The camera looks past the shoulder and swings round the player as it turns, so the direction has to be taken again from where it ends up.
func _aim(foe: Node3D) -> void:
	for i in 4:
		if not is_instance_valid(foe):
			return
		var eye := root.get_camera_3d()
		var way: Vector3 = _chest(foe) - eye.project_ray_origin(eye.get_viewport().get_visible_rect().size * 0.5)
		look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		await process_frame


## Says what is in the line of fire, from the eye and from the hand.
func _blocked(foe: Node3D) -> void:
	var space := me.get_world_3d().direct_space_state
	for from: Vector3 in [root.get_camera_3d().global_position, me.global_position + Vector3.UP * 1.4]:
		var ray := PhysicsRayQueryParameters3D.create(from, _chest(foe), 0xFFFFFFFF, [me.get_rid()])
		var hit := space.intersect_ray(ray)
		print("at line of fire: ", "nothing" if hit.is_empty() else "%s at %.1f m, layer %d" % [(hit.collider as Node).get_path(), from.distance_to(hit.position), hit.collider.collision_layer], ", me ", me.global_position, " foe ", foe.global_position)


## The quests that are flown: signals, the five lost ships, raiders.
func part_space() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 8.0)
	for qid: String in (OS.get_environment("QUESTS") if OS.has_environment("QUESTS") else "salvage_rights,five_ships,polite_pirates").split(","):
		if not journal.mine.done.has(qid) and not await _do_quest(qid):
			return


func _still(need: int) -> bool:
	var run: Dictionary = journal.mine.active.get(_quest, {})
	return not run.is_empty() and int(run.stage) == _stage and int(run.have[_do]) < need


## Into the pilot's seat and off the ground, or on to another system.
func _take_off(system := "") -> bool:
	if me.global_position.y < 1000.0:
		var here := Galaxy.site_at(me.global_position)
		var pad: Vector3 = current_scene.pad_position(here, int(ship().pad))
		var way: float = current_scene._hatch_side(here)
		if not await _reach(here, func() -> Vector3: return pad + Vector3(0, 0, 17 * way), 2.0):
			return false
		await _road(pad + Vector3(0, 0, 4.6 * way), 0.7, true)
		use("Hatch")
		if not await until(func() -> bool: return me.global_position.y > 1000.0, 6.0):
			note(false, "could not board at %s %s" % [here, _clock()])
			return false
		await wait(0.6)
	if int(ship().pilot) != root.multiplayer.get_unique_id():
		var middle: Vector3 = fleet.origin(ship())
		await _walk([middle + Vector3(0, 0, me.global_position.z - middle.z), middle + Vector3(0, 0, -10.6)])
		use("PilotSeat")
		await until(func() -> bool: return int(ship().pilot) == root.multiplayer.get_unique_id(), 3.0)
	if ship().mode == "docked":
		fleet.request_flight.rpc_id(1, "launch", "")
		if not await until(func() -> bool: return ship().mode == "flying", 12.0):
			note(false, "could not launch, fuel %d %s" % [int(ship().fuel), _clock()])
			return false
	if not system.is_empty() and str(ship().system) != system:
		fleet.request_flight.rpc_id(1, "jump", system)
		if not await until(func() -> bool: return ship().mode == "flying" and str(ship().system) == system, 25.0):
			print("at no jump to ", system, ", fuel ", ship().fuel, " ", _clock())
			return false
	return true


func _fly_to(at: Vector3, seconds := 80.0) -> bool:
	var there := await until(func() -> bool:
		var far: float = at.distance_to(ship().pos)
		_aim_at(at, far, 0.0)
		view._throttle = 1.0 if far > 900.0 else 0.25
		return far < 230.0 or ship().mode != "flying", seconds)
	view._throttle = 0.0
	fleet.request_flight.rpc_id(1, "stop", "")
	await until(func() -> bool: return float(ship().speed) < 60.0, 6.0)
	return there and ship().mode == "flying"


func _comb_space(what: String, need: int) -> void:
	var order := [str(ship().system) if not str(ship().system).is_empty() else "halcyon"]
	for system: String in fleet.Galaxy.SYSTEMS:
		if not order.has(system):
			order.append(system)
	for system: String in order:
		if not _still(need):
			return
		if what == "logs" and system in ship().get("logs", []):
			continue
		if not await _take_off(system):
			continue
		await wait(1.5)
		for tries in 6:
			var id := ""
			var near := INF
			for one: String in fleet.signals.open_to(ship()):
				var kind := str(fleet.signals.found[one].kind)
				var gap: float = (fleet.signals.found[one].pos as Vector3).distance_to(ship().pos)
				if (kind == "lost") == (what == "logs") and kind != "distress" and gap < near:
					near = gap
					id = one
			if id.is_empty() or not _still(need):
				break
			var kind := str(fleet.signals.found[id].kind)
			if not await _fly_to(fleet.signals.found[id].pos):
				print("at did not get to a ", kind, " in ", system, ", ship ", ship().mode, " hull ", ship().hp, " ", _clock())
				break
			view.order("salvage")
			await until(func() -> bool: return not id in fleet.signals.open_to(ship()), 14.0)
			await wait(0.6)
			print("at worked ", kind, " in ", system, " ", journal.mine.active.get(_quest), " hull ", int(ship().hp), " ", _clock())
		if fleet.combat.raiders.size() > 0:
			await _dogfight(40.0)


## Raiders come to ships that work in the belts.
func _chase_raiders(need: int) -> void:
	if not await _take_off():
		return
	for round_nr in 8:
		if not _still(need) or ship().mode != "flying":
			return
		var belt := _belt(str(ship().system))
		if not belt.is_empty():
			fleet.request_flight.rpc_id(1, "course", belt)
			await until(func() -> bool: return ship().mode != "flying" or (ship().pos as Vector3).distance_to(fleet.Galaxy.SYSTEMS[str(ship().system)].bodies[belt].at) < 1100.0, 240.0)
			fleet.request_flight.rpc_id(1, "stop", "")
		await _dogfight(75.0)
		print("at raiders ", journal.mine.active.get(_quest), " hull ", int(ship().hp), " shield ", int(ship().shield), " mode ", ship().mode, " ", _clock())


func _dogfight(seconds: float) -> void:
	var system := str(ship().system)
	var seen := [false]
	var quiet := [0]
	await until(func() -> bool:
		var best := {}
		var near := 1e9
		for id: int in fleet.combat.raiders:
			var raider: Dictionary = fleet.combat.raiders[id]
			var gap: float = (raider.pos as Vector3).distance_to(ship().pos)
			if str(raider.system) == system and gap < near:
				near = gap
				best = raider
		if best.is_empty():
			view._throttle = 0.1
			Input.action_release("attack")
			quiet[0] += 1
			return seen[0] and quiet[0] > 120
		seen[0] = true
		quiet[0] = 0
		_aim_at(best.pos, near, 900.0)
		return ship().mode != "flying", seconds)
	Input.action_release("attack")
	view._throttle = 0.0


## Through a rift from its door to the way out. Needs SERVER=company_server and RIFT=<depth>.
func part_rift() -> void:
	await _ready_up()
	_began = Time.get_ticks_msec()
	var site := OS.get_environment("SITE") if OS.has_environment("SITE") else "cinder"
	var rifts: Node = journal.rifts
	if not await _go_site(site):
		return
	note(await until(func() -> bool: return rifts.door_open(site), 10.0), "a door stands open on %s" % site)
	var door: Node3D = rifts.doors[site]
	await wait(1.0)
	if not await _reach(site, func() -> Vector3: return door.global_position, 2.0):
		note(false, "could not get to the door %s" % _clock())
		return
	await shot("rift_door")
	await _through_rift(door, true)


## In by the door, through every room, and out again.
func _through_rift(door: Node3D, leave: bool) -> void:
	var rifts: Node = journal.rifts
	var before := me.global_position
	door.request_interact.rpc_id(1)
	note(await until(func() -> bool: return not rifts.mine.is_empty() and rifts.up_here(me.global_position), 6.0), "went in %s" % _clock())
	if rifts.mine.is_empty():
		return
	await wait(1.0)
	var middle: Vector3 = rifts.mine.rooms.position
	var plan: Dictionary = rifts.mine.plan
	print("at rift %d, %s, rooms %s, art took %d ms, fps %d" % [int(rifts.mine.number), plan.family, plan.rooms.map(func(r: Dictionary) -> String: return r.kind), 0, Engine.get_frames_per_second()])
	await shot("rift_start")
	var been := 0
	var shots := {}
	var stop := Time.get_ticks_msec() + 600000
	while not bool(rifts.mine.done) and Time.get_ticks_msec() < stop:
		var at := int(rifts.mine.at)
		var room: Dictionary = plan.rooms[at]
		if not me.is_alive() or me.global_position.distance_to(middle + plan.rooms[0].at) < 5.0 and been > 0:
			print("at fell in room %d, falls %d %s" % [at, int(rifts.mine.falls), _clock()])
			await until(func() -> bool: return me.is_alive(), 5.0)
			await wait(1.0)
			been = 0
		while been < at:
			var here: Dictionary = plan.rooms[been]
			await _road(middle + Layout.doorway(here, here.way), 1.0, true, 25.0)
			await _road(middle + plan.rooms[been + 1].at, 2.0, true, 30.0)
			if not me.is_alive():
				break
			been += 1
		if not me.is_alive():
			continue
		if not shots.has(at):
			shots[at] = true
			await shot("rift_%d_%s" % [at, room.kind])
		match str(room.kind):
			"lock":
				for clue: Array in plan.clues:
					print("at clue ", Layout.say(clue))
				for lamp: int in plan.order:
					await _road(middle + rifts.mine.rooms.lamp_spot(room, lamp), 1.8, true, 20.0)
					rifts.mine.rooms._things["Lamp_%d" % lamp].request_interact.rpc_id(1)
					await wait(0.5)
				print("at lamps lit ", rifts.mine.lit, " room ", rifts.mine.at)
			"hold":
				await _road(middle + room.at, 2.0, true, 3.0)
				await wait(0.3)
			_:
				await _road(middle + room.at + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4)), 1.5, true, 5.0)
		if int(rifts.mine.at) > at:
			note(true, "room %d, %s, is done %s" % [at, room.kind, _clock()])
	note(bool(rifts.mine.done), "the keeper is down, falls %d %s" % [int(rifts.mine.falls), _clock()])
	if not bool(rifts.mine.done):
		return
	await wait(0.5)
	await _road(middle + plan.rooms.back().at, 1.6, true, 20.0)
	await shot("rift_hoard")
	rifts.mine.rooms._things.Hoard.request_interact.rpc_id(1)
	note(await until(func() -> bool: return int(journal.mine.rifts.get("count", 0)) > 0, 4.0), "took a share: %s %s" % [journal.mine.rifts, _clock()])
	if not leave:
		return
	# Back for the loose plate and the hidden room.
	for goal: int in [int(plan.panel_room), int(plan.vault.host)]:
		while been != goal:
			var step := signi(goal - been)
			var from: Dictionary = plan.rooms[mini(been, been + step)]
			await _road(middle + Layout.doorway(from, from.way), 1.0, true, 25.0)
			been += step
			await _road(middle + plan.rooms[been].at, 1.6, true, 25.0)
		if goal == int(plan.panel_room) and not bool(rifts.mine.vault):
			await _road(middle + plan.panel[0], 1.7, true, 20.0)
			await shot("rift_panel")
			rifts.mine.rooms._things.Panel.request_interact.rpc_id(1)
			note(await until(func() -> bool: return bool(rifts.mine.vault), 3.0), "the loose plate opens a wall %s" % _clock())
			await _road(middle + plan.rooms[goal].at, 1.6, true, 20.0)
	await _road(middle + Layout.doorway(plan.rooms[plan.vault.host], plan.vault_way), 1.0, true, 20.0)
	await _road(middle + plan.vault.at, 1.6, true, 20.0)
	await shot("rift_vault")
	rifts.mine.rooms._things.VaultHoard.request_interact.rpc_id(1)
	note(await until(func() -> bool: return int(journal.mine.rifts.get("vaults", 0)) > 0, 4.0), "the hidden room had something %s" % _clock())
	while been > 0:
		var from: Dictionary = plan.rooms[been - 1]
		if been == int(plan.vault.host):
			await _road(middle + plan.rooms[been].at, 1.6, true, 20.0)
		await _road(middle + Layout.doorway(from, from.way), 1.0, true, 25.0)
		been -= 1
		await _road(middle + plan.rooms[been].at, 1.6, true, 25.0)
	await _road(middle + rifts.mine.rooms.way_out(), 1.6, true, 20.0)
	rifts.mine.rooms._things.WayOut.request_interact.rpc_id(1)
	note(await until(func() -> bool: return rifts.mine.is_empty() and me.global_position.distance_to(before) < 3.0, 5.0), "back on the hill %s" % _clock())
	await wait(1.0)


const Layout = preload("res://game/quests/rift_layout.gd")


# --- farming, cooking and digging ----------------------------------------------------------------

func _to_thing(id: String) -> bool:
	var thing: Node3D = journal.homestead.things[id]
	if not await _reach(Galaxy.site_at(thing.global_position), func() -> Vector3: return thing.global_position, 1.8):
		note(false, "could not get to %s %s" % [id, _clock()])
		return false
	thing.request_interact.rpc_id(1)
	await wait(0.8)
	return true


func _pick_wild(crop: String, need: int) -> void:
	for id: String in journal.homestead.things.keys():
		if journal.held(me, crop) >= need:
			break
		if journal.homestead.things[id].crop == crop and journal.homestead.rests(journal.mine, id) <= 0:
			await _to_thing(id)
	note(journal.held(me, crop) >= need, "picked %d %s, %d seeds %s" % [journal.held(me, crop), crop, journal.held(me, "seed_" + crop), _clock()])
	await shot("picked_" + crop)


func _dig_all(site: String, need: int) -> void:
	for i in need:
		if await _to_thing("dig_%s_%d" % [site, i]):
			note(journal.homestead.rests(journal.mine, "dig_%s_%d" % [site, i]) > 0, "dug at place %d %s" % [i, _clock()])
	await shot("dug_" + site)


func _at_pot(words: String) -> void:
	var site := Galaxy.site_at(me.global_position) if me.global_position.y < 1000.0 else str(ship().site)
	if await _to_thing("pot_" + site):
		note(await until(func() -> bool: return me._dialogue.visible, 3.0), "the pot opens")
		await shot("pot")
		await press(words)
		await wait(0.6)
		_shut()


func _aboard() -> bool:
	if me.global_position.y > 1000.0:
		return true
	var here := Galaxy.site_at(me.global_position)
	var pad: Vector3 = current_scene.pad_position(here, int(ship().pad))
	var way: float = current_scene._hatch_side(here)
	if not await _reach(here, func() -> Vector3: return pad + Vector3(0, 0, 17 * way), 2.0):
		return false
	await _road(pad + Vector3(0, 0, 4.6 * way), 0.7, true)
	use("Hatch")
	return await until(func() -> bool: return me.global_position.y > 1000.0, 6.0)


func _tend(words: String) -> void:
	if not await _aboard():
		note(false, "could not board %s" % _clock())
		return
	await wait(1.0)
	var planter: Node3D = null
	for piece: Node in get_nodes_in_group("building"):
		if piece.def_id == "planter" and piece.global_position.distance_to(me.global_position) < 40.0:
			planter = piece
	note(planter != null, "there is a planter on the ship")
	if planter == null:
		return
	var middle: Vector3 = fleet.origin(ship())
	await _walk([Vector3(middle.x, me.global_position.y, planter.global_position.z), planter.global_position + Vector3(-1.4, 0, 0)])
	planter.request_interact.rpc_id(1)
	note(await until(func() -> bool: return me._dialogue.visible, 3.0), "the planter answers")
	await wait(0.4)
	await shot("planter")
	await press(words)
	await wait(0.6)
	note(journal.homestead.crops.has(str(planter.entity_id)), "something grows in it: %s" % [journal.homestead.crops])
	_shut()
	await wait(1.5)
	await shot("planted")


func _show_off() -> void:
	if not await _aboard():
		return
	var relic := ""
	for id: String in journal.homestead.Data.RELICS:
		if me.inventory.count_def(id) > 0:
			relic = id
	note(not relic.is_empty(), "carries a relic: " + relic)
	var before: int = get_nodes_in_group("building").size()
	root.get_node("Construction").request_place.rpc_id(1, relic + "_shown", me.global_position.x, me.global_position.y, me.global_position.z - 1.8, 0.0, "tour_%d" % Time.get_ticks_msec(), 0)
	note(await until(func() -> bool: return get_nodes_in_group("building").size() > before and me.inventory.count_def(relic) == 0, 4.0), "the relic stands on the ship %s" % _clock())
	await wait(1.0)
	await shot("trophy")
