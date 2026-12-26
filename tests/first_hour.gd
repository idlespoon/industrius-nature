extends "res://tests/newcomer.gd"

## A new player's first hour, fought like somebody careful: keeps moving sideways, keeps a distance, reloads in
## time and uses Med Gel. Says how long every fight took and what it cost.
## SCRIPT=first_hour tests/newcomer.sh <port> <name> work,forge,station,cinder    CLASS="Play as Vanguard" picks a class.

var _lowest := 9999.0
var _shield_low := 0.0
var _in_guard := false
var _shots := 0
var _aimed := []


func fend_off() -> void:
	await fight(1.0)


## Fights until nobody has been near for this long.
func fight(quiet: float) -> void:
	var began := Time.get_ticks_msec()
	var last_seen := began
	var fought := 0
	var before: float = me._health.current
	var kinds := {}
	var trail: Array[Vector3] = [me.global_position]
	_lowest = before
	_shield_low = me.get_node("Kit").shield
	_shots = 0
	_aimed = []
	var side := "move_left"
	var turn_at := 0
	while me.is_alive() and Time.get_ticks_msec() - last_seen < quiet * 1000.0 and Time.get_ticks_msec() - began < 120000:
		var foe := _closest_foe(24.0)
		if fought > 0 and me._health.current < me._health.max_health * 0.4 and me.inventory.count_def("med_gel") > 0:
			await _heal()
		if foe == null or not _in_sight(foe):
			for action in ["move_left", "move_right", "move_back"]:
				Input.action_release(action)
			if foe != null and fought > 0 and foe.global_position.distance_to(me.global_position) > 5.0:
				await walk_to(foe.global_position, 0.4, 5.0)
			if fought == 0 and foe != null:
				break
			await wait(0.1)
			continue
		last_seen = Time.get_ticks_msec()
		kinds["%s %s" % [foe.get("rank_id"), foe.get("kind_id")]] = true
		if fought == 0:
			await press("hotbar_1")
			await wait(0.4)
		fought += 1
		if trail[-1].distance_to(me.global_position) > 0.8:
			trail.append(me.global_position)
		_lowest = minf(_lowest, me._health.current)
		_shield_low = minf(_shield_low, me.get_node("Kit").shield)
		if Time.get_ticks_msec() > turn_at:
			Input.action_release(side)
			side = "move_right" if side == "move_left" else "move_left"
			turn_at = Time.get_ticks_msec() + randi_range(900, 1700)
		Input.action_press(side)
		var far := foe.global_position.distance_to(me.global_position)
		var blade := str(load("res://game/combat/arsenal.gd").weapon(_in_hand()).get("kind", "gun")) != "gun"
		var reach: float = 1.9 if blade else {"scatter_cannon": 9.0}.get(_in_hand(), 14.0)
		for pair: Array in [["move_back", far < reach * 0.55], ["move_forward", far > reach]]:
			if pair[1]:
				Input.action_press(pair[0])
			else:
				Input.action_release(pair[0])
		_face(foe)
		await process_frame
		if not is_instance_valid(foe):
			continue
		_aimed.append(_miss(foe))
		if me._health.current < me._health.max_health * 0.4 and me.hotbar.any(func(uid: String) -> bool: return not uid.is_empty() and me.inventory.get_item(uid) != null and me.inventory.get_item(uid).def_id == "med_gel"):
			await _heal()
		if not blade and me.magazine <= 0:
			await press("reload")
			await wait(0.8)
		else:
			_shots += 1
			await press("attack", 0.2)
	for action in ["move_left", "move_right", "move_back", "move_forward"]:
		Input.action_release(action)
	if fought > 0:
		# Out again the way it came, because it may have backed behind furniture.
		trail.reverse()
		for step: Vector3 in trail:
			if me.is_alive():
				await walk_to(step, 0.5, 2.0)
		say("FIGHT %s with %s, %d shots: %.0f s, health %d to %d of %d, lowest %d, shield down to %d of %d, alive %s, level %d, gel left %d, shells %d, loaded %d, aim off by %.1f m at the middle" % [kinds.keys(), _in_hand(), _shots, (last_seen - began) / 1000.0, before, me._health.current, me._health.max_health, _lowest, _shield_low, me.get_node("Kit").max_shield, me.is_alive(), me.level, me.inventory.count_def("med_gel"), me.inventory.count_def("scatter_shell"), me.magazine, _middle()])


func _in_hand() -> String:
	var item: ItemInstance = me.inventory.get_item(str(me.hotbar[0]))
	return item.def_id if item != null else ""


func _heal() -> void:
	for uid: String in me.inventory.items.keys():
		if me.inventory.items[uid].item.def_id == "med_gel":
			var had: float = me._health.current
			var slot: int = me.hotbar.find(uid)
			if slot < 0:
				say("Med Gel is not on the hotbar: %s" % [me.hotbar])
				return
			await press("hotbar_%d" % (slot + 1))
			await wait(0.3)
			await press("attack")
			await wait(0.5)
			say("healed %d to %d" % [had, me._health.current])
			await press("hotbar_1")
			await wait(0.3)
			return


func _in_sight(foe: Node3D) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(me.global_position + Vector3.UP * 1.5, _heart(foe), 1)
	return me.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func stage_of(qid: String) -> int:
	var now: Dictionary = journal().mine.get("active", {})
	return int(now[qid].stage) if now.has(qid) else -1


## Waits for a story's fight, and fights it. True when the quest moved on.
func stand_guard(qid: String, seconds := 100.0, way_out: Array = []) -> bool:
	var at := stage_of(qid)
	_in_guard = true
	var told := 0
	var quiet := 0
	var stop := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < stop and stage_of(qid) == at and me.is_alive():
		await fight(2.0)
		quiet = 0 if _shots > 0 else quiet + 1
		if quiet >= 4 and not way_out.is_empty() and stage_of(qid) == at and me.is_alive():
			quiet = 0
			await follow(way_out, 1.0)
			way_out.reverse()
			continue
		# It may stand where it cannot be seen from here, so go and look.
		var foe := _closest_foe(60.0)
		if Time.get_ticks_msec() > told:
			told = Time.get_ticks_msec() + 12000
			say("waiting at %s with %d health, foes %s" % [me.global_position, me._health.current, get_nodes_in_group("enemy").filter(func(e: Node3D) -> bool: return e.global_position.distance_to(me.global_position) < 90.0).map(func(e: Node3D) -> String: return "%s %d hp at %s" % [e.get("kind_id"), e.health.current, e.global_position])])
		if foe != null and stage_of(qid) == at and me.is_alive():
			await go(foe.global_position, 11.0, 3.0)
		await wait(0.2)
	_in_guard = false
	return stage_of(qid) != at


## Only out of the ship and through the first talk, to get to the station sooner.
func part_quick() -> void:
	await _out()
	await talk_to("quartermaster")
	await choose("Finish: ")
	await leave_talk()


func _out() -> void:
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await go(fleet.origin(mine()), 1.0)
	await go(lock.global_position + Vector3(0, 0, -2.0), 0.7)
	look(PI, 0.0)
	await wait(0.4)
	await press("interact")
	note(await until(func() -> bool: return me.global_position.y < 1500.0, 4.0), "left the ship")
	await wait(1.5)


## Mara, the valley and Hob's cart.
func part_work() -> void:
	var began := Time.get_ticks_msec()
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await go(fleet.origin(mine()), 1.0)
	await go(lock.global_position + Vector3(0, 0, -2.0), 0.7)
	look(PI, 0.0)
	await wait(0.4)
	await press("interact")
	note(await until(func() -> bool: return me.global_position.y < 1500.0, 4.0), "left the ship")
	await wait(1.5)
	await talk_to("quartermaster")
	await choose("Finish: ")
	await choose("Back")
	await choose("Job: ")
	await choose("I will do it")
	note(quest_state("honest_work") == "active", "took Honest Work")
	await leave_talk()
	await gather("wood", "hotbar_3", 6)
	await gather("stone", "hotbar_4", 4)
	await gather("iron_ore", "hotbar_4", 2)
	await until(func() -> bool: return stage_of("honest_work") >= 1, 5.0)
	note(stage_of("honest_work") == 1, "gathered everything after %.0f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	note(await at_spot("ind_cart"), "searched Hob's cart, now %d ore" % me.inventory.count_def("iron_ore"))
	await shot("cart")
	await leave_talk()
	note(await stand_guard("honest_work"), "cleared out the cart")


func part_forge() -> void:
	note(await craft("Furnace", "furnace_charcoal", {"wood": 2}, "charcoal", 3), "burnt charcoal")
	note(await craft("Furnace", "furnace_iron_ingot", {"iron_ore": 2, "charcoal": 1}, "iron_ingot", 3), "smelted iron")
	await leave_talk()
	await wait(0.3)
	note(await craft("Workbench", "bench_iron_plate", {"iron_ingot": 2}, "iron_plate"), "pressed an iron plate")
	await leave_talk()
	await wait(0.3)
	await talk_to("quartermaster")
	await choose("Finish: ")
	await shot("weapons")
	say("offered: %s" % [me._dialogue._visible_choices().map(func(c: Dictionary) -> String: return str(c.label))])
	await tap(KEY_1)
	await wait(0.6)
	note(quest_state("honest_work") == "done", "finished Honest Work, level %d, %d credits" % [me.level, me.credits])
	await leave_talk()


func part_station() -> void:
	await talk_to("surveyor")
	await choose("Job: ")
	await choose("I will do it")
	note(quest_state("dead_station") == "active", "took The Dead Station")
	await leave_talk()
	var road := [Vector2(2, 60), Vector2(0, 40), Vector2(0, 20), Vector2(-7, 6), Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57), Vector2(-1.5, -69), Vector2(0, -80), Vector2(0, -92), Vector2(3.5, -101), Vector2(2.5, -111), Vector2(-0.5, -120), Vector2(0, -128), Vector2(0, -134)]
	note(await follow(road, 3.0), "walked the road to the dead station")
	await follow([Vector2(0, -141), Vector2(0, -146.5)], 1.0)
	note(await use_spot("Station log", Vector2(-1.6, -149.2), Vector2(0, -149.2)), "read the station log")
	await leave_talk()
	await follow([Vector2(7, -152), Vector2(10.4, -152)], 0.8)
	note(await use_spot("Relay control", Vector2(12, -153.2), Vector2(12, -151.6)), "read the relay control screen")
	await leave_talk()
	await wait(4.5)
	await fight(3.0)
	await follow([Vector2(10.4, -152), Vector2(7, -152), Vector2(-7, -156), Vector2(-10.4, -156)], 0.8)
	note(await use_spot("dark glass", Vector2(-13.4, -157), Vector2(-12, -156)), "took the shard of dark glass")
	await leave_talk()
	await follow([Vector2(-10.4, -156), Vector2(-7, -156), Vector2(0, -147), Vector2(0, -141)], 0.8)
	note(await stand_guard("dead_station", 200.0, [Vector2(0, -141), Vector2(0, -134), Vector2(0, -127)]), "beat the night watch")
	if not me.is_alive():
		return
	road.reverse()
	await follow(road, 3.0)
	await talk_to("surveyor")
	await choose("Finish: ")
	note(quest_state("dead_station") == "done", "finished The Dead Station, level %d, %d credits" % [me.level, me.credits])
	await leave_talk()


## The fight for the shard once more, in a saved game (KEEP=1) where it was lost.
func part_ring() -> void:
	if me.global_position.y > 1500.0:
		await _out()
	var middle := Vector3.ZERO
	for spot: Node3D in get_nodes_in_group("quest_spot"):
		if str(spot.spot_id) == "cin_shard":
			middle = spot.global_position
	# A saved bag may have given the gel another place.
	for uid: String in me.inventory.items.keys():
		if me.inventory.items[uid].item.def_id == "med_gel" and me.hotbar.find(uid) < 0:
			me.request_hotbar_bind.rpc_id(1, 3, uid)
	await wait(1.0)
	say("back at %s with %d health, stage %d" % [me.global_position, me._health.current, stage_of("cinder_song")])
	await go(middle + Vector3(0, 0, 32), 2.5, 120.0)
	await go(middle + Vector3(0, 0, 4), 1.5, 30.0)
	note(await stand_guard("cinder_song", 180.0), "held the ring against the raiders")
	say("health %d of %d, shield %d" % [me._health.current, me._health.max_health, me.get_node("Kit").shield])


func part_pylons() -> void:
	var middle := Vector3.ZERO
	for spot: Node3D in get_nodes_in_group("quest_spot"):
		if str(spot.spot_id) == "cin_shard":
			middle = spot.global_position
	await go(middle + Vector3(0, 0, 32), 2.5, 120.0)
	await go(middle + Vector3(0, 0, 9), 1.5, 30.0)
	note(await at_spot("cin_log"), "read the maintenance post")
	await leave_talk()
	for id: String in ["cin_violet", "cin_white", "cin_cyan", "cin_amber"]:
		await at_spot(id)
		await leave_talk()
	note(await at_spot("cin_shard"), "took the singing shard")
	await leave_talk()
	note(await stand_guard("cinder_song", 180.0), "held the ring against the raiders")
	if not me.is_alive():
		return
	await go(middle + Vector3(0, 0, 32), 2.5, 40.0)
	await talk_to("oriel")
	await choose("Finish: ")
	note(quest_state("cinder_song") == "done", "finished The Song on Cinder, level %d, %d credits" % [me.level, me.credits])
	await leave_talk()


func go(goal: Vector3, near := 1.6, seconds := 40.0) -> bool:
	if goal.distance_to(me.global_position) > 400.0:
		return false
	var there: bool = await super(goal, near, seconds)
	# Stuck on a corner or behind a desk: step aside, hop and try again, as anybody would.
	for side: float in [1.2, -1.2, 2.4]:
		if there or not me.is_alive() or me.held_by != "" or me._dialogue.visible or me.global_position.y > 1500.0:
			break
		var way := goal - me.global_position
		way.y = 0.0
		if way.length() > 40.0:
			break
		await press("jump")
		await walk_to(me.global_position + way.normalized().rotated(Vector3.UP, side) * 2.5, 1.5, 0.5)
		there = await super(goal, near, 8.0)
	if not there:
		say("stopped at %s: held '%s', riding %s, menu %s, talking %s, alive %s, working %.1f" % [me.global_position, me.held_by, me.riding, me._menu.open, me._dialogue.visible, me.is_alive(), me.harvest_left])
	return there


## The middle of the body, the same one that shots are measured against. Skitters are only knee high.
func _heart(foe: Node3D) -> Vector3:
	var body: Dictionary = foe.combat_body() if foe.has_method("combat_body") else {"low": foe.global_position, "high": foe.global_position + Vector3.UP * 1.4}
	return (body.low + body.high) * 0.5


## Whoever can be seen comes first.
func _closest_foe(reach: float) -> Node3D:
	var best: Node3D = null
	var best_far := INF
	for each: Node3D in get_nodes_in_group("enemy"):
		# Training holograms have no kind.
		if each.get("kind_id") == null or each.get("health") == null or each.health.current <= 0.0:
			continue
		var far := _heart(each).distance_to(me.global_position)
		if far < reach:
			far += 0.0 if _in_sight(each) else 100.0
			# In a story fight its own enemies come first, the way the marker shows them.
			if _in_guard and not str(each.get_parent().name).begins_with("Guard_"):
				if far > 12.0:
					continue
				far += 50.0
			if far < best_far:
				best = each
				best_far = far
	return best


func _face(foe: Node3D) -> void:
	var eye: Vector3 = root.get_camera_3d().global_position
	var way := _heart(foe) - eye
	look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## How far the shot passes from the middle of the body.
func _miss(foe: Node3D) -> float:
	var from: Vector3 = me._muzzle()
	var middle := _heart(foe)
	return Geometry3D.get_closest_point_to_segment_uncapped(middle, from, me._client_aim_point()).distance_to(middle)


func _middle() -> float:
	_aimed.sort()
	return _aimed[_aimed.size() / 2] if not _aimed.is_empty() else -1.0
