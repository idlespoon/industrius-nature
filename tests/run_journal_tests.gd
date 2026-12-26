extends SceneTree

## Quests, secrets, contracts and crafting progression: checks the story's data, then plays the whole story
## in the real galaxy world, through the same calls a player's key presses make.

## Loaded late: these scripts use autoloads, which do not exist yet when this file is read.
var Story: GDScript
var Crafting: GDScript
var Contracts: GDScript
const Galaxy = preload("res://game/galaxy.gd")
const Guards = preload("res://game/quests/guards.gd")

var _failures := 0
var _journal: Node
var _fleet: Node
var _player: Node3D
var _cid := "journal_tester"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Story = load("res://game/quests/story.gd")
	Crafting = load("res://game/quests/crafting.gd")
	Contracts = load("res://game/quests/contracts.gd")
	_journal = root.get_node("Journal")
	_fleet = root.get_node("Fleet")
	_test_data()
	_test_contracts()
	await _enter_world()
	_test_places()
	_test_paths()
	_test_story()
	_test_side_stories()
	_test_secrets()
	_test_board()
	_test_races()
	_test_counters()
	_test_fragments()
	_test_trade()
	_test_crafting()
	_test_way_to_the_core()
	_test_gear()
	_test_anomaly_waits()
	_test_roads()
	_test_levels()
	_test_core_can_be_finished()
	_test_ammo_market()
	_test_case()
	_test_professions()
	_test_pursuits()
	_test_trust()
	_test_spare_gear()
	_test_bells()
	await _test_many_drops()
	await _test_camps()
	_test_saving()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _item(id: String) -> bool:
	return Items.catalog().has_def(id)


func _test_data() -> void:
	var talkers: Array = Story.NPCS.keys() + ["quartermaster", "surveyor", "banker"]
	for id: String in Story.SPOTS:
		var spec: Dictionary = Story.SPOTS[id]
		_check(Galaxy.SITES.has(spec.site), id + " is on a real site")
		_check(not spec.has("codex") or Story.CODEX.has(spec.codex), id + " codex exists")
		for entry: Array in spec.get("loot", []):
			_check(_item(entry[0]), "%s loot %s exists" % [id, entry[0]])
	for qid: String in Story.QUESTS:
		var def: Dictionary = Story.QUESTS[qid]
		_check(not def.has("giver") or talkers.has(def.giver), qid + " giver exists")
		_check(def.finish == "" or talkers.has(def.finish) or Story.SPOTS.has(def.finish), qid + " finish exists")
		for need: String in def.get("after", []):
			_check(Story.QUESTS.has(need), qid + " needs a real quest")
		var rewards := [def.reward]
		for option: Dictionary in def.get("options", []):
			rewards.append(option.reward)
		for reward: Dictionary in rewards:
			for entry: Array in reward.get("items", []):
				_check(_item(entry[0]), "%s reward %s exists" % [qid, entry[0]])
			for id: String in reward.get("blueprints", []):
				_check(Crafting.BLUEPRINTS.has(id), "%s blueprint %s exists" % [qid, id])
			for id: String in reward.get("rep", {}):
				_check(Story.FACTIONS.has(id), "%s faction exists" % qid)
		for stage: Dictionary in def.stages:
			for do: Dictionary in stage.do:
				var target := str(do.target)
				match str(do.type):
					"use", "visit":
						if target.begins_with("*"):
							_check(Story.spots_of(target.substr(1)).size() >= int(do.need), qid + " has enough places to find")
						else:
							_check(Story.SPOTS.has(target), "%s target %s exists" % [qid, target])
					"harvest", "craft", "bring":
						_check(_item(target), "%s item %s exists" % [qid, target])
					"talk":
						_check(talkers.has(target), "%s talks to %s" % [qid, target])
					"drive":
						_check(Story.STOPS.has(target) and str(Story.STOPS[target].get("domain", "")) == str(do.domain), qid + " drives to a real place")
					"ride":
						_check(load("res://game/vehicle_catalog.gd").has_kind(target), qid + " vehicle exists")
					"train", "course":
						_check(_journal.origins.Data.DRILLS.has(target) or _journal.origins.Data.COURSES.has(target), qid + " drill exists")
					"guard":
						_check(Guards.GUARDS.has(target), qid + " guard exists")
					"solve":
						_check(Story.PUZZLES.has(target) and Story.SPOTS.has(do.spot), qid + " puzzle exists")
	var icons := root.get_node("IconRegistry")
	for data: Dictionary in Crafting.ITEMS:
		_check(icons.has_icon(data.icon_id), "icon %s exists" % data.icon_id)
	for row: Dictionary in Crafting.RECIPES:
		_check(row.blueprint == "" or Crafting.BLUEPRINTS.has(row.blueprint), row.id + " blueprint exists")
		for entry: Array in row["in"] + [row.out]:
			_check(_item(entry[0]), "%s uses %s" % [row.id, entry[0]])
	for shop: String in Crafting.SHOPS:
		for row: Array in Crafting.SHOPS[shop]:
			var id := str(row[0])
			_check(Crafting.BLUEPRINTS.has(id.substr(3)) if id.begins_with("bp:") else _item(id.trim_prefix("gear:").get_slice(":", 0)), "shop %s sells %s" % [shop, id])
			_check(int(row[1]) > int(Crafting.VALUES.get(id, 0)), "%s cannot be resold at a profit" % id)
	# Making something must never lose value, or nobody would craft for money; bought parts must not print money.
	for id: String in Crafting.VALUES:
		_check(_item(id), "value of %s is for a real item" % id)


func _test_contracts() -> void:
	var kinds := {}
	for slot in 400:
		Contracts.now_override = slot * Contracts.SLOT_SEC
		for board: String in Contracts.BOARDS:
			var jobs: Array = Contracts.offers(board, 1 + slot % 20)
			_check(jobs.size() == 4, "a board posts four jobs")
			_check(str(jobs) == str(Contracts.offers(board, 1 + slot % 20)), "everyone sees the same jobs")
			for job: Dictionary in jobs:
				kinds[job.title.get_slice(":", 0)] = int(kinds.get(job.title.get_slice(":", 0), 0)) + 1
				var do: Dictionary = job.stages[0].do[0]
				_check(int(do.need) > 0 and int(job.reward.credits) >= 30 and int(job.reward.credits) <= 1500, "%s is worth doing: %s" % [job.title, job.reward])
				_check(job.finish == "board" or job.finish != board, "cargo goes somewhere else")
				if do.type in ["bring", "harvest"]:
					_check(_item(do.target), "job item %s exists" % do.target)
	_check(kinds.size() == 10, "all kinds of jobs come up: %s" % kinds)
	Contracts.now_override = -1.0


func _enter_world() -> void:
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 40:
		await physics_frame
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.owner_peer_id = 4
	_player.character_id = _cid
	current_scene.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_journal.set_process(false)
	_fleet.create_ship(_cid, "Test ship")
	await physics_frame


## Settlements, rocks and trees must leave the vehicle terminals and their bays free.
func _bays(world: World3D) -> void:
	for spot: Dictionary in load("res://game/vehicle_layout.gd").terminals_for("res://scenes/world/galaxy.tscn"):
		for part: String in ["at", "bay"]:
			var room := PhysicsShapeQueryParameters3D.new()
			room.shape = BoxShape3D.new()
			room.shape.size = Vector3(4.5, 1.5, 6.0) if part == "bay" else Vector3(1.6, 1.5, 1.6)
			room.transform.origin = (spot[part] as Vector3) + Vector3(0, 2.2, 1.6 if part == "at" else 0.0)
			room.collision_mask = 1
			var found := []
			for hit: Dictionary in world.direct_space_state.intersect_shape(room, 6):
				if not "/Vehicles/terminal_" in str(hit.collider.get_path()):
					found.append(str(hit.collider.get_path()))
			_check(found.is_empty(), "room at the %s of %s: %s" % [part, spot.key, found])


func _test_places() -> void:
	_bays(_player.get_world_3d())
	_check(_journal.active, "the journal runs in the galaxy")
	_check(_journal.spots.size() == Story.SPOTS.size(), "every place is in the world")
	for id: String in _journal.spots:
		var spot: Node3D = _journal.spots[id]
		var at := spot.global_position
		_check(Galaxy.site_at(at) == str(Story.SPOTS[id].site), id + " stands on its own site")
		var space := spot.get_world_3d().direct_space_state
		var own: Array[RID] = []
		for body in spot.find_children("*", "CollisionObject3D", true, false):
			own.append(body.get_rid())
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.5, 1)
		query.exclude = own
		_check(Story.SPOTS[id].has("lift") or Story.SPOTS[id].kind == "landmark" or not space.intersect_ray(query).is_empty(), "%s has ground under it at %s" % [id, at])
		# Something solid around it would make it impossible to see or reach.
		var ball := SphereShape3D.new()
		ball.radius = 0.35
		var room := PhysicsShapeQueryParameters3D.new()
		room.shape = ball
		room.collision_mask = 1
		room.exclude = own
		var free := 0
		for i in 8:
			room.transform.origin = at + Vector3(sin(i * PI / 4) * 1.7, 1.1, cos(i * PI / 4) * 1.7)
			if space.intersect_shape(room, 1).is_empty():
				free += 1
		_check(free >= 3, "%s can be reached (%d of 8 sides free) at %s" % [id, free, at])
	for who: String in Story.NPCS:
		var same := get_nodes_in_group("town_npc").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion() and n.display_name == Story.NPCS[who].name)
		_check(same.size() == 1 and Galaxy.site_at(same[0].global_position) == str(Story.NPCS[who].site), "%s is there once" % who)
	for site: String in Story.DEPOSITS:
		var count := get_nodes_in_group("resource_node").filter(func(n: Node) -> bool: return Story.DEPOSITS[site].has(str(n.resource_id))).size()
		_check(count >= 6, "%s has %d rare deposits" % [site, count])


func _look() -> void:
	_journal._look_around()


func _stand_at(who: String) -> void:
	if _journal.spots.has(who):
		_player.global_position = _journal.spots[who].global_position + Vector3(0, 0.1, 1.5)
	else:
		for npc: Node3D in get_nodes_in_group("town_npc"):
			if npc.npc_id == who:
				_player.global_position = npc.global_position + Vector3(0, 0.1, 1.5)
	_look()


func _speak(who: String) -> void:
	_stand_at(who)
	if _journal.spots.has(who):
		_journal.use_spot(_player, who)
	else:
		_journal.talk(_player, who)


## Presses the first button that starts with these words.
func _press(words: String) -> bool:
	for choice: Dictionary in _journal.last_shown.get("choices", []):
		if str(choice.label).begins_with(words) or str(choice.get("tag", "")).begins_with(words):
			_journal.pick(_player, choice.id)
			return true
	return false


func _state() -> Dictionary:
	return _journal.state_of(_cid)


func _solve(puzzle: String) -> void:
	match puzzle:
		"pylons":
			_speak("cin_shard")
			_check(not _state().found.has("cin_shard"), "the shard is locked before the song")
			for id in ["cin_amber", "cin_cyan"]:
				_speak(id)
			_check(not _state().found.has("pylons"), "a wrong song does nothing")
			for id in ["cin_violet", "cin_white", "cin_cyan", "cin_amber"]:
				_speak(id)
		"vault":
			_speak("rus_lock")
			_press("Turn")
			_press("Anvil")
			_press("Anvil")
			_press("Anvil")
			_check(not _state().found.has("vault"), "wrong rings stay shut")
			_press("Try again")
			_press("Heron")
			_press("Anvil")
			_press("Thorn")
		"minute":
			_speak("noc_signal")
			_press("Set the lamps")
			_press("Noon Park")
			_press("The market court")
			_press("The Stacks")
			_check(not _state().found.has("minute"), "the wrong order keeps the line closed")
			_press("Try again")
			_press("Noon Park")
			_press("The Stacks")
			_press("The market court")
		"crystals":
			for i in 5:
				_speak("fro_cry_%d" % (i + 1))
		"lamps":
			var order: Array = _journal.lamp_order()
			var heights := order.map(func(id: String) -> float: return _journal.spots[id].global_position.y)
			print("lamp heights ", heights)
			_check(heights[1] - heights[0] > 1.2 and heights[2] - heights[1] > 1.2, "the lamps stand at clearly different depths")
			_stand_at("tid_log")
			_check(not _state().found.has("tid_log"), "the log is shut before the lamps burn")
			for id: String in [order[1], order[0], order[2]] + order:
				_stand_at(id)
		"choir":
			_speak("glo_relay")
			_press("Put your hand")
			_press("The people who ran them")
			_press("You asked them")
			_press("A harmony")
	_check(_state().found.has(puzzle), puzzle + " can be solved")


## Does what a quest asks and hands it in. Fails when a step cannot be finished.
func _play(qid: String, option := "") -> void:
	var def: Dictionary = Story.QUESTS[qid]
	if option.is_empty() and def.has("options"):
		option = str(def.options[0].id)
	if def.has("trust"):
		_state().rep[def.trust[0]] = maxi(int(_state().rep.get(def.trust[0], 0)), int(Story.REP_STEPS[int(def.trust[1])]))
	if not _state().active.has(qid) and def.has("giver"):
		_speak(def.giver)
		_check(_press("Job: " + def.title), "%s is offered by %s" % [qid, def.giver])
		_check(_press("I will do it"), qid + " can be taken")
	_check(_state().active.has(qid), qid + " is active")
	for stage: Dictionary in def.stages:
		for do: Dictionary in stage.do:
			var target := str(do.target)
			if bool(do.get("again", false)):
				_check(_state().active[qid].stage == def.stages.find(stage), "%s still asks to go back to %s" % [qid, target])
			match str(do.type):
				"talk":
					_speak(target)
				"use", "visit":
					if target.begins_with("*"):
						for id: String in Story.spots_of(target.substr(1)):
							_speak(id)
					else:
						_speak(target)
				"train", "course":
					_journal.event(_player, str(do.type), target, int(do.need))
				"guard":
					_journal.event(_player, "guard", target)
				"solve":
					_solve(target)
				"land":
					_player.global_position = Galaxy.SITES[target].at + Vector3(0, 2, 0)
					_look()
				"warp":
					_player.global_position = Galaxy.SITES.meridian.at + Vector3(0, 2, 0)
					_look()
				"harvest":
					_journal.note_harvest(_player, target, int(do.need))
				"craft":
					for recipe: Dictionary in _recipes_for(target):
						for i in int(do.need):
							_journal.note_craft(_cid, recipe)
					if target == "resonance_core":
						_journal.give(_player, target, 1)
				"plant", "water", "eat", "cook", "dig":
					_journal.event(_player, str(do.type), target, int(do.need))
				"build":
					_journal.event(_player, "build", "", int(do.need))
				"kill":
					_player.global_position = Galaxy.SITES[do.site].at + Vector3(0, 2, 0)
					_journal.event(_player, "kill", "watcher" if str(do.target).is_empty() or str(do.target).begins_with("rank:") else str(do.target), int(do.need), {"rank": "boss"})
				"anomaly":
					_calm_anomalies(int(do.need))
				"rift", "vault":
					_journal.event(_player, str(do.type), "cinder", int(do.need))
				"ride":
					_journal.event(_player, "ride", target)
				"drive":
					_journal.event(_player, "drive", target, 1, {"domain": "none"})
					_check(int(_state().active[qid].have[(stage.do as Array).find(do)]) == 0, "the wrong kind of vehicle does not count")
					var car := Node3D.new()
					car.set_script(load("res://tests/fake_vehicle.gd"))
					car.kind = {"water": "wave_runner", "sky": "hover_jet"}.get(str(do.domain), "hover_bike")
					_player.global_position = _journal.stop_point(target)
					_look()
					_check(int(_state().active[qid].have[(stage.do as Array).find(do)]) == 0, "nor does walking there")
					_player.riding = car
					_look()
					_player.riding = null
					car.free()
				"salvage":
					_fleet.signals.salvaged.emit(int(_fleet.ship_of(_cid).slot), "halcyon", "wreck", "x")
					_check(int(_state().active[qid].have[(stage.do as Array).find(do)]) == 0, "salvage counts for who is on board")
					_player.global_position = _fleet.origin(_fleet.ship_of(_cid)) + Vector3.UP
					for i in int(do.need):
						root.get_node("Fleet").signals.salvaged.emit(int(_fleet.ship_of(_cid).slot), "halcyon", "wreck", "x")
				"logs":
					_fleet.ship_of(_cid).logs = ["halcyon", "kestrel", "vesper", "tidewater", "ashmere"]
					_journal._look_around()
					_check(_state().codex.has("fleet_vesper"), "the logs can be read again")
				"raider":
					for i in int(do.need):
						_journal.event(_player, "raider", "kestrel", 1, {"site": ""})
				"scan":
					for i in int(do.need):
						_player.global_position = Galaxy.SITES[do.site].at + Vector3(i * 60 - 60, 2, 40)
						_journal._scan_at.clear()
						_journal.scan(_player)
				"bring":
					_journal.give(_player, target, int(do.need))
					_speak(do.to)
					_check(_press("Hand over"), "%s accepts %s" % [do.to, target])
	if str(def.finish).is_empty():
		_check(_state().done.has(qid), qid + " finishes by itself")
		return
	_check(_journal.ready_to_finish(_state(), qid), "%s is ready to finish: %s" % [qid, _state().active.get(qid)])
	_speak(def.finish)
	_check(_press("Finish: "), "%s can be handed in to %s" % [qid, def.finish])
	if Guards.CHOICES.has(qid):
		var arms: Array = Guards.choices(qid, str(_player.class_id))
		_check(not _state().done.has(qid), qid + " waits for the choice of a weapon")
		_journal.pick(_player, "jn|%s|pick|%s:nova_launcher" % [def.finish, qid])
		_check(not _state().done.has(qid), "only what is offered can be picked")
		_check(_press(Story.item_name(arms[1])), "%s offers %s" % [qid, arms[1]])
		_check(_player.inventory.count_def(arms[1]) == 1 or not _player.has_node("Kit"), "and hands it over")
	if not option.is_empty():
		_check(not _state().done.has(qid), qid + " waits for the choice")
		for entry: Dictionary in def.options:
			if entry.id == option:
				_check(_press(entry.label), "%s offers %s" % [qid, option])
	_check(_state().done.has(qid), qid + " is done")
	# Handing in twice must not pay twice.
	var before: int = _player.xp
	_journal.pick(_player, "jn|%s|end|%s" % [def.finish, qid])
	_journal.pick(_player, "jn|%s|take|%s" % [str(def.get("giver", def.finish)), qid])
	_check(_player.xp == before and not _state().active.has(qid), qid + " pays once")
	_empty_bag()


func _calm_anomalies(count: int) -> void:
	var anomalies: Node = _journal.anomalies
	var kinds := {}
	var calmed := 0
	var tries := 0
	while (calmed < count or kinds.size() < 2) and tries < 30:
		tries += 1
		anomalies.now_override = 5000000.0 + tries * anomalies.SLOT_SEC
		anomalies.step(0.1)
		var site: String = anomalies.SITES.keys()[tries % 4]
		var spot: Dictionary = anomalies.here[site]
		_check(spot.has("at"), "an anomaly finds a place on " + site)
		if not spot.has("at"):
			continue
		kinds[spot.kind] = true
		if spot.kind == "hold":
			_player.global_position = spot.at + Vector3(30, 0, 0)
			anomalies.step(20.0)
			_check(float(spot.charge) == 0.0, "watching from outside the ring does nothing")
			_player.global_position = spot.at
			for i in 100:
				anomalies.step(0.5)
		else:
			_player.global_position = spot.lights[0]
			anomalies.step(0.5)
			anomalies.step(100.0)
			_check(spot.left.size() == 6, "slow hands lose the lights")
			for at: Vector3 in spot.lights:
				_player.global_position = at
				anomalies.step(0.5)
		_check(bool(spot.done), "the %s anomaly on %s can be calmed" % [spot.kind, site])
		calmed += 1
		var held: int = _player.inventory.count_def("choir_fragment")
		anomalies.step(1.0)
		_check(_player.inventory.count_def("choir_fragment") == held and held > 0, "it pays once")
	_check(kinds.size() == 2, "both kinds of anomaly appear")
	anomalies.now_override = -1.0


func _test_fragments() -> void:
	_empty_bag()
	_journal.give(_player, "choir_fragment", 4)
	_speak("quill")
	_check(_press("Trade Choir Fragments") and _press("1 Lumen Gel"), "fragments can be traded")
	_check(_player.inventory.count_def("lumen_gel") == 1 and _player.inventory.count_def("choir_fragment") == 1, "for the asking price")
	_press("1 Resonance Core")
	_check(_player.inventory.count_def("resonance_core") == 0, "and not for less")


func _test_races() -> void:
	# Races are gone. A save from before, with race work in it, must go on.
	var old := {"id": "job-tid_board-1-2", "title": "Race: Harbor Run", "kind": "contract", "summary": "x", "finish": "board", "done": "x", "reward": {"credits": 170, "xp": 90, "rep": {}},
		"stages": [{"text": "x", "do": [{"type": "race", "target": "tidewater_harbor_run", "medal": 1, "need": 1, "title": "x"}]}]}
	_journal.load_blob("racer", {"active": {old.id: {"stage": 0, "have": [0]}, "sea_legs": {"stage": 1, "have": [0]}, "above_it_all": {"stage": 0, "have": [1, 0]}}, "contracts": {old.id: old}, "goals": {"day": _today(), "daily": {"d_race": 1, "d_kill": 3}}})
	var state: Dictionary = _journal.state_of("racer")
	_check(state.active.sea_legs.have == [0, 0] and state.active.above_it_all.have == [1, 0], "the quests of Naila go on: %s" % state.active)
	var jobs: Array = _journal.current_stage(state, old.id).get("do", [])
	_check(jobs.size() == 2 and jobs.all(func(d: Dictionary) -> bool: return d.type == "drive" and Story.STOPS.has(d.target)) and state.active[old.id].have.size() == 2 and int(state.contracts[old.id].reward.credits) == 170, "a race contract becomes a delivery round: %s" % [jobs])
	var Pursuits: GDScript = load("res://game/quests/pursuits.gd")
	Pursuits.renew(state.goals, 5)
	_check(not state.goals.daily.has("d_race") and state.goals.daily.size() == 2 and int(state.goals.daily.d_kill) == 3 and not Pursuits.all_done(state.goals.daily), "a race goal gives way to another: %s" % state.goals)
	_journal.states.erase("racer")
	for id: String in Story.STOPS:
		var at: Vector3 = _journal.stop_point(id)
		var ball := PhysicsShapeQueryParameters3D.new()
		ball.shape = SphereShape3D.new()
		ball.shape.radius = 1.5
		ball.transform.origin = at + Vector3.UP * 0.5
		ball.collision_mask = 1
		_check(Galaxy.site_at(at) == str(Story.STOPS[id].site) and _player.get_world_3d().direct_space_state.intersect_shape(ball, 1).is_empty(), "%s is free at %s" % [id, at])


func _today() -> int:
	return load("res://game/quests/pursuits.gd").day()


## Everybody whose label promises food or goods hands them over.
func _test_counters() -> void:
	var Counters: GDScript = load("res://game/quests/counters.gd")
	var economy: Node = root.get_node("Economy")
	var kit: Node = _player.get_node("Kit")
	for who: String in Counters.COUNTERS:
		var npc: Node = _journal.counters._npc(who)
		_check(npc != null, "%s is in the world" % who)
		if npc == null:
			continue
		var spec: Dictionary = Counters.COUNTERS[who]
		_empty_bag()
		_player.global_position = npc.global_position + Vector3(0, 0, 1.5)
		economy.add_credits(4, 500 - economy.credits_of(4))
		npc._open_for(4)
		_check(str(_journal.last_shown.name) == str(npc.display_name) and str(_journal.last_shown.role) == str(npc.role), "%s has a name on the page: %s" % [who, _journal.last_shown.name])
		_check(Story.NPCS.has(who) or _press("Go on") == (npc._lines().size() > 1), who + " tells the rest too")
		_check(_press(str(spec.ask)), who + " can be asked")
		for id: String in spec.get("menu", []):
			var dish: Dictionary = Counters.DISHES[id]
			var before: int = economy.credits_of(4)
			_player._health.current = 1.0
			_check(_press(str(dish.name)), "%s serves %s" % [who, dish.name])
			_check(economy.credits_of(4) == before - int(dish.price) and _player._health.current > _player._health.max_health * 0.15, "%s is paid and helps" % dish.name)
			for key: String in dish.bonus:
				_check(is_equal_approx(float(_journal.homestead.bonus_for(_player).get(key, 0.0)), float(dish.bonus[key])) and float(kit._bonus.get(key, 0.0)) >= float(dish.bonus[key]), "%s gives %s" % [dish.name, key])
		for row: Array in spec.get("goods", []):
			var before: int = economy.credits_of(4)
			_check(_press(str(Story.item_name(row[0]))) and _player.inventory.count_def(row[0]) == 1 and economy.credits_of(4) == before - int(row[1]), "%s sells %s" % [who, row[0]])
		if bool(spec.get("buys", false)):
			_player.inventory.add_or_stack(Items.catalog().make_instance("iron_ore", 5))
			var before: int = economy.credits_of(4)
			_check(_press("I have materials") and _press(str(Story.item_name("iron_ore"))) and economy.credits_of(4) == before + 10 and _player.inventory.count_def("iron_ore") == 0, who + " buys ore")
	_check(_journal.homestead.meal_in(_state()) != "", "a meal is still felt")
	var blob: Dictionary = JSON.parse_string(JSON.stringify(_state()))
	_journal.load_blob("eater", blob)
	_check(_journal.homestead.meal_in(_journal.state_of("eater")) == _journal.homestead.meal_in(_state()), "and it is kept in the save")
	_journal.states.erase("eater")
	_state().meal.until = 5
	_journal.homestead.step()
	_check(_journal.homestead.bonus_for(_player).is_empty() and _state().meal.id != "", "a meal wears off")
	economy.add_credits(4, 1 - economy.credits_of(4))
	var yara: Node = _journal.counters._npc("meridian_yarafinch")
	_player.global_position = yara.global_position + Vector3(0, 0, 1.5)
	yara._open_for(4)
	_press("What is hot")
	_press("House Noodles")
	_check(economy.credits_of(4) == 1 and _journal.homestead.meal_in(_state()).is_empty(), "nobody eats for nothing")
	_player.global_position += Vector3(0, 0, 30)
	economy.add_credits(4, 100)
	_press("House Noodles")
	_check(economy.credits_of(4) == 101, "or from across the hall")


func _empty_bag() -> void:
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})


func _recipes_for(def_id: String) -> Array:
	for station in ["furnace", "workbench", "fabricator"]:
		for recipe: Dictionary in root.get_node("RecipeRegistry").recipes_for_station(station):
			if str(recipe.outputs[0].def_id) == def_id:
				return [recipe]
	_check(false, "something makes " + def_id)
	return []


func _test_paths() -> void:
	var state: Dictionary = _journal.fresh_state()
	_check(not _journal.offered(state, "dead_station"), "The Dead Station waits for A Cold Start")
	state.active["wake_up"] = {"stage": 0, "have": [0]}
	_journal.skip(state, ["wake_up", "honest_work"])
	_check(state.active.is_empty() and _journal.offered(state, "dead_station") and _journal.offered(state, "first_kit"), "a class mission can stand in for the first two quests")
	_check(not _journal.offered(state, "honest_work"), "and they are not offered again")
	# Bram has something for the way: shells for a shotgun, a gel for a blade.
	for case: Array in [["scatter_cannon", "scatter_shell", 40], ["arc_blade_azure", "med_gel", 1]]:
		_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
		_journal.give(_player, case[0], 1)
		_journal._supply(_player, "dead_station")
		_check(_player.inventory.count_def(case[1]) == case[2] and _player.inventory.count_def("energy_cell") == 0, "%s gets %s for the dead station" % [case[0], case[1]])
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_check(not _journal.start_path("nobody_yet", "no_such_class") and _journal.states["nobody_yet"].active.has("wake_up"), "a class without its own world starts with A Cold Start")
	_journal.states.erase("nobody_yet")


func _test_story() -> void:
	_check(_state().active.has("wake_up"), "a new character starts with the first quest")
	_check(_state().tracked == "wake_up", "and it is tracked")
	_journal.pick(_player, "jn|surveyor|take|cinder_song")
	_journal.pick(_player, "jn|tamsin|take|the_answer")
	_check(_state().active.size() == 1, "quests cannot be taken early or from far away")
	for qid in ["wake_up", "honest_work", "dead_station", "cinder_song", "meridian_price"]:
		_play(qid)
	_play("red_ledger", "publish")
	_play("ice_remembers")
	_play("last_relay")
	_play("the_answer", "wake")
	_check(_state().ending == "wake", "the ending is remembered")
	_check(_state().codex.has("choir"), "the truth is in the codex")
	print("after the main story: level %d, xp %d, credits %d, standing %s, fabrication %d" % [_player.level, _player.xp, root.get_node("Economy").credits_of(4), _state().rep, Crafting.rank(_state().craft_xp)])


func _test_side_stories() -> void:
	for qid: String in Story.QUESTS:
		if Story.QUESTS[qid].kind == "side" and (not Story.QUESTS[qid].has("camp") or ResourceLoader.exists("res://scenes/enemies/encounter.gd")):
			_play(qid)


func _test_secrets() -> void:
	for id: String in Story.spots_of("echo") + Story.spots_of("cache") + Story.spots_of("room"):
		_player.global_position = _journal.spots[id].global_position + Vector3(12, 1, 0)
		_journal._scan_at.clear()
		var echoes: Array = _journal.scan(_player)
		_check(_state().found.has(id) or echoes.any(func(e: Dictionary) -> bool: return (e.at as Vector3).distance_to(_journal.spots[id].global_position) < 0.1), "the scanner finds " + id)
		_speak(id)
	_check(_state().done.has("echoes") and _state().done.has("buried_past") and _state().done.has("rooms_below"), "finding everything completes the three mysteries")
	_journal._scan_at.clear()
	_player.global_position = Galaxy.SITES.cinder.at + Vector3(0, 2, 0)
	_journal.scan(_player)
	_check(_journal.scan(_player).is_empty(), "the scanner needs a moment between pulses")


func _test_board() -> void:
	_empty_bag()
	var economy := root.get_node("Economy")
	_speak("cin_board")
	var jobs: Array = _journal.last_shown.choices.filter(func(c: Dictionary) -> bool: return str(c.id).contains("|job|"))
	_check(jobs.size() == 4, "four jobs on the board")
	for i in 4:
		var offer: Dictionary = Contracts.offers("cin_board", _player.level)[i]
		_journal.pick(_player, "jn|cin_board|sign|" + offer.id)
	_check(_state().contracts.size() == 3, "no more than three contracts at a time")
	for id: String in _state().contracts.keys():
		var do: Dictionary = _state().contracts[id].stages[0].do[0]
		var credits: int = economy.credits_of(4)
		var to: String = "cin_board" if _state().contracts[id].finish == "board" else _state().contracts[id].finish
		if do.type == "bring":
			if do.target != "sealed_cargo":
				_journal.give(_player, do.target, do.need)
			_speak(to)
			_check(_press("Hand over"), "goods can be handed in")
		else:
			# A delivery round has several stops.
			for goal: Dictionary in _state().contracts[id].stages[0].do:
				_journal.event(_player, goal.type, goal.target, goal.need, {"site": goal.get("site", ""), "domain": goal.get("domain", "")})
		_speak(to)
		_check(_press("Finish: "), "a contract can be finished: %s %s %s" % [id, do, _state().active.get(id)])
		_check(economy.credits_of(4) > credits, "and pays")
	_check(_state().contracts.is_empty() and _state().contract_count == 3, "contracts are cleared away")
	_speak("cin_board")
	jobs = _journal.last_shown.choices.filter(func(c: Dictionary) -> bool: return str(c.id).contains("|job|"))
	_check(jobs.size() == 1, "finished jobs are not offered again")


func _test_trade() -> void:
	_empty_bag()
	var economy := root.get_node("Economy")
	economy.set_credits(4, 100)
	_speak("sable")
	_press("Show me what you sell")
	_press("Fuel Cell")
	_check(_player.inventory.count_def("fuel_cell") == 1 and economy.credits_of(4) == 100 - _journal.price(_state(), 38, "freehold"), "buying costs credits")
	economy.set_credits(4, 5)
	_journal.pick(_player, "jn|sable|buy|fuel_cell")
	_check(_player.inventory.count_def("fuel_cell") == 1, "no credit without credits")
	var ship: Dictionary = _fleet.ship_of(_cid)
	ship.fuel = 40.0
	_check(_journal.use_item(_player, "fuel_cell") and int(ship.fuel) == 65, "a fuel cell fills the tank")
	_check(not _journal.use_item(_player, "fuel_cell"), "and is used up")
	_journal.give(_player, "iron_plate", 5)
	_journal.pick(_player, "jn|sable|sell|iron_plate")
	_check(economy.credits_of(4) == 5 + 5 * int(Crafting.VALUES.iron_plate) and _player.inventory.count_def("iron_plate") == 0, "selling pays by the piece")
	_player.global_position = Vector3(0, 2, 0)
	_journal.pick(_player, "jn|sable|sell|iron_plate")
	_journal.states["stranger"] = _journal.fresh_state()
	_check(not _journal.recipe_block(_journal.states.stranger, "fab_resonance_core").is_empty(), "a stranger cannot make a resonance core")


func _test_crafting() -> void:
	var fresh: Dictionary = _journal.fresh_state()
	for id in ["furnace_iron_ingot", "workbench_iron_plate"]:
		_check(_journal.recipe_block(fresh, id) == "", id + " needs nothing")
	_check(_journal.recipe_block(fresh, "furnace_steel_ingot").contains("Steelwork"), "steel needs its blueprint")
	fresh.blueprints.append("steelwork")
	_check(_journal.recipe_block(fresh, "furnace_steel_ingot") == "", "and nothing else")
	_check(_journal.recipe_block(fresh, "bench_steel_axe").contains("rank 3"), "a steel axe needs rank 3")
	fresh.craft_xp = 120
	_check(_journal.recipe_block(fresh, "bench_steel_axe") == "", "which practice gives")
	# Every rank on the way must be reachable with what is unlocked before it.
	for row: Dictionary in Crafting.RECIPES:
		_check(int(row.rank) <= Crafting.RANK_XP.size(), row.id + " rank exists")


## JSON turns whole numbers into floats and may reorder keys.
func _plain(value: Variant) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(value)), "", true)


func _test_saving() -> void:
	var blob: Dictionary = JSON.parse_string(JSON.stringify(_player.to_persist_blob()))
	var before: Dictionary = _state().duplicate(true)
	_journal.states.clear()
	_player.apply_persist_blob(blob)
	var after := _state()
	for key in ["done", "rep", "craft_xp", "blueprints", "found", "codex", "ending", "contract_count"]:
		_check(_plain(before[key]) == _plain(after[key]), "%s survives saving: %s / %s" % [key, str(before[key]).left(80), str(after[key]).left(80)])
	_journal.load_blob(_cid, {})
	_check(_state().active.has("wake_up"), "an old save without a journal starts the story")
	_journal.load_blob(_cid, {"active": {"gone": {"stage": 4}, "honest_work": {"stage": 0.0, "have": [3.0]}}, "tracked": "gone"})
	_check(not _state().active.has("gone") and _state().active.honest_work.have == [3, 0, 0], "damaged saves are repaired: %s" % _state().active)


## The main story asks for a resonance core. Count the jobs a new maker needs before that is possible.
func _test_way_to_the_core() -> void:
	var cid := "core_maker"
	var state: Dictionary = _journal.state_of(cid)
	for id: String in Crafting.BLUEPRINTS:
		_journal.teach(cid, id)
	var jobs := [0, 0] # needed for the core, extra practice
	_make_all(cid, state, "resonance_core", 1, jobs, 0)
	print("a resonance core takes %d jobs and %d more for practice, ending at fabrication rank %d" % [jobs[0], jobs[1], Crafting.rank(int(state.craft_xp))])
	_check(jobs[1] <= 12, "the core does not ask for much practice: %d jobs" % jobs[1])
	_check(jobs[0] > 10, "but it is a project")


func _make_all(cid: String, state: Dictionary, item: String, count: int, jobs: Array, depth: int) -> void:
	var known: Node = root.get_node("RecipeRegistry")
	var recipes := []
	for id: String in known.all_ids():
		if str(known.get_recipe(id).outputs[0].def_id) == item:
			recipes.append(known.get_recipe(id))
	if recipes.is_empty() or depth > 8:
		return
	var recipe: Dictionary = recipes[0]
	for _i in ceili(float(count) / int(recipe.outputs[0].qty)):
		for need: Dictionary in recipe.inputs:
			_make_all(cid, state, str(need.def_id), int(need.qty), jobs, depth + 1)
		while _journal.recipe_block(state, str(recipe.id)) != "" and jobs[1] < 500:
			_journal.note_craft(cid, _recipes_for("iron_plate")[0])
			jobs[1] += 1
		_journal.note_craft(cid, recipe)
		jobs[0] += 1


## Quests hand out weapons and armor through the weapons system.
func _test_gear() -> void:
	var quality: GDScript = load("res://game/combat/quality.gd")
	for qid: String in Story.GEAR:
		_check(Story.QUESTS.has(qid), qid + " with gear exists")
		for entry: Array in Story.GEAR[qid]:
			_check(quality.applies(str(entry[0])) and _item(str(entry[0])), "%s is a weapon or armor" % entry[0])
	for qid: String in Story.GEAR_AMMO:
		for id: String in Story.GEAR_AMMO[qid]:
			_check(_item(id), id + " exists")
	_empty_bag()
	var kit: Node = _player.get_node("Kit")
	_journal._gear(_cid, "red_ledger", "", 100)
	var found: Array = _player.inventory.items.values().map(func(slot: Dictionary) -> ItemInstance: return slot.item).filter(func(i: ItemInstance) -> bool: return i.def_id == "arc_revolver")
	_check(found.size() == 1 and quality.of(found[0].traits) == 2, "a quest gives a refined revolver")
	_check(_player.inventory.count_def("energy_cell") == 60, "with cells for it")
	for level in [1, 8, 20]:
		for i in 30:
			var crate: Dictionary = Crafting.arms_crate(level)
			_check(quality.applies(str(crate.id)), "an arms crate holds equipment")
	_check(kit != null, "the player has a combat kit")


## Every camp of the story and every anomaly wave fills with enemies that exist and stand on something.
func _test_camps() -> void:
	var bestiary: GDScript = load("res://game/combat/bestiary.gd")
	var lists := {}
	for id: String in Story.CAMPS:
		lists[id] = Story.CAMPS[id].members
	for site: String in _journal.anomalies.SITES:
		lists["anomaly on " + site] = _journal.anomalies.SITES[site].wave
	for id: String in lists:
		for entry: String in lists[id]:
			_check(bestiary.KINDS.has(entry.get_slice(":", 0)) and (not entry.contains(":") or bestiary.RANKS.has(entry.get_slice(":", 1))), "%s: %s is in the bestiary" % [id, entry])
	var camps := get_nodes_in_group("encounter")
	_check(camps.size() >= Story.CAMPS.size() + _journal.anomalies.SITES.size(), "%d camps stand in the world" % camps.size())
	await physics_frame
	await physics_frame
	var fallen_through := []
	var calm_ones := 0
	for camp: Node3D in camps:
		if camp.members.is_empty():
			continue
		camp.fill()
		_check(camp._alive.size() == camp.members.size(), "%s fills" % camp.name)
		if camp.members[0].ends_with(":calm"):
			calm_ones += 1
			var keeper: Node3D = camp._alive.values()[0]
			_player.global_position = keeper.global_position + Vector3(8, 1, 0)
			keeper._update_ai(0.1)
			_check(keeper._target == null, "%s leaves people alone" % camp.name)
			keeper._last_source = int(_player.owner_peer_id)
			keeper._update_ai(0.1)
			_check(keeper._target == _player, "%s fights back" % camp.name)
		for enemy: Node3D in camp._alive.values():
			var ray := PhysicsRayQueryParameters3D.create(enemy.global_position + Vector3.UP * 2.0, enemy.global_position + Vector3.DOWN * 4.0, 1)
			if root.world_3d.direct_space_state.intersect_ray(ray).is_empty():
				fallen_through.append("%s %s at %s" % [camp.name, enemy.kind_id, enemy.global_position])
		for enemy: Node in camp._alive.values():
			enemy.queue_free()
		camp._alive.clear()
	_check(calm_ones == 1, "the vault keeper on Rustfall is calm: %d" % calm_ones)
	_check(fallen_through.is_empty(), "ground under every enemy: %s" % ", ".join(fallen_through))


## The quarter hour ends while somebody stands in the ring.
func _test_anomaly_waits() -> void:
	var anomalies: Node = _journal.anomalies
	anomalies.now_override = 9000000.0
	anomalies.step(0.1)
	var spot: Dictionary = anomalies.here.cinder
	_check(spot.has("at"), "an anomaly for the waiting test")
	_player.global_position = spot.at
	anomalies.now_override += anomalies.SLOT_SEC
	anomalies.step(0.1)
	_check(anomalies.here.cinder.at == spot.at, "it stays while somebody works on it")
	_player.global_position = spot.at + Vector3(400, 0, 0)
	anomalies.step(0.1)
	_check(int(anomalies.here.cinder.slot) == anomalies.slot_of("cinder"), "and moves on when they leave")
	anomalies.now_override = -1.0


## The marker leads round the hill by road, and points straight at what is close or on a world without a road.
func _test_roads() -> void:
	var goal := Vector3(0, 0, -143)
	var at := Vector3(5, 0, 74)
	var longest := 0.0
	var steps := 0
	while steps < 60:
		var next: Dictionary = _journal.along_road("industria", at, goal)
		if next.is_empty():
			break
		if steps == 0:
			longest = float(next.left)
		longest = maxf(longest, at.distance_to(next.at))
		_check(at.distance_to(next.at) < 30.0, "the next bend is near, %s from %s" % [next.at, at])
		at = at.move_toward(next.at, 6.0)
		steps += 1
	_check(steps > 20 and steps < 60 and at.distance_to(goal) < 32.0, "the road ends at the station: %d steps, %s" % [steps, at])
	_check(longest > 217.0 and longest < 320.0, "the way by road is longer than the straight one: %d m" % int(longest))
	_check(not _journal.along_road("industria", goal, Vector3(5, 0, 90)).is_empty(), "the road leads back as well")
	_check(_journal.along_road("industria", Vector3(0, 0, 97), Vector3(7, 0, 74)).is_empty(), "people in the outpost are marked directly")
	_check(_journal.along_road("cinder", Vector3(1500, 0, 90), Vector3(1500, 0, -90)).is_empty(), "no road, no detour")


## Somebody who does the main story, its side quests and two contracts on each world is strong enough for the next one.
func _test_levels() -> void:
	var data: Node = root.get_node("GameData")
	var level_at := func(xp: int) -> int:
		var level := 1
		while level < 20 and xp >= data.xp_to_reach(level + 1):
			level += 1
		return level
	var steps := [
		[["wake_up", "honest_work", "dead_station", "first_kit", "iris_ledger", "cold_eyes"], "ind_board", 3, "cinder"],
		[["cinder_song", "brothers_marker", "moon_metal"], "cin_board", 5, "rustfall"],
		[["meridian_price", "station_dues", "red_ledger", "dead_reckoning", "bone_yard"], "rus_board", 7, "frosthollow"],
		[["ice_remembers", "small_warmth", "sea_legs", "cove_cleaning"], "fro_board", 10, "glowmire"],
	]
	var xp := 0
	for step: Array in steps:
		for qid: String in step[0]:
			xp += int(Story.QUESTS[qid].reward.xp)
		var level: int = level_at.call(xp)
		for i in 2:
			xp += int(Contracts.offers(step[1], level)[i].reward.xp)
		xp += 80 # landing there for the first time
		print("level %d with %d xp on arrival at %s" % [level_at.call(xp), xp, step[3]])
		_check(level_at.call(xp) >= int(step[2]), "strong enough for %s: level %d of %d" % [step[3], level_at.call(xp), step[2]])
	for qid: String in Story.QUESTS:
		_check(int(Story.QUESTS[qid].get("level", 0)) <= 11, qid + " asks for a level that can be reached")
	_check(_journal._level_hint(7, 4).contains("Suggested level 7") and _journal._level_hint(7, 7).is_empty(), "offers warn only those who are too weak")


## Everything the resonance core needs, down to the ground it comes from: can it be had when the story asks for it?
func _test_core_can_be_finished() -> void:
	var known: Node = root.get_node("RecipeRegistry")
	var makes := {}
	for id: String in known.all_ids():
		var recipe: Dictionary = known.get_recipe(id)
		if not makes.has(str(recipe.outputs[0].def_id)):
			makes[str(recipe.outputs[0].def_id)] = recipe
	var need := {"resonance_core": 1}
	var raw := {}
	var stations := {}
	var prints := {}
	var seconds := 0.0
	var spare := {}
	while not need.is_empty():
		var item: String = need.keys()[0]
		var count: int = need[item]
		need.erase(item)
		var used := mini(count, int(spare.get(item, 0)))
		spare[item] = int(spare.get(item, 0)) - used
		count -= used
		if count <= 0:
			continue
		if not makes.has(item):
			raw[item] = int(raw.get(item, 0)) + count
			continue
		var recipe: Dictionary = makes[item]
		var runs := ceili(float(count) / int(recipe.outputs[0].qty))
		spare[item] = int(spare.get(item, 0)) + runs * int(recipe.outputs[0].qty) - count
		seconds += runs * float(recipe.duration_sec)
		stations[str(recipe.station_type)] = int(stations.get(str(recipe.station_type), 0)) + runs
		if not str(Crafting.recipe_row(str(recipe.id)).get("blueprint", "")).is_empty():
			prints[str(Crafting.recipe_row(str(recipe.id)).blueprint)] = true
		for part: Dictionary in recipe.inputs:
			need[str(part.def_id)] = int(need.get(str(part.def_id), 0)) + int(part.qty) * runs
	print("the core needs %s, %d s of crafting at %s, blueprints %s" % [raw, int(seconds), stations, prints.keys()])
	# Taught by a main quest that is over by then.
	for id: String in prints:
		var taught := false
		for qid in ["dead_station", "cinder_song", "meridian_price", "red_ledger", "ice_remembers"]:
			taught = taught or id in (Story.QUESTS[qid].reward.get("blueprints", []) as Array)
		_check(taught, "the main story teaches %s before the core" % id)
	var nodes := get_nodes_in_group("resource_node")
	var where := {}
	for node: Node in nodes:
		var gives := str(root.get_node("GameData").get_resource(str(node.resource_id)).yield_def_id)
		if not where.has(gives):
			where[gives] = {}
		var site := Galaxy.site_at((node as Node3D).global_position)
		where[gives][site] = int(where[gives].get(site, 0)) + 1
	for item: String in raw:
		print("  %s x%d: %s" % [item, raw[item], where.get(item, {})])
		_check(where.has(item), "%s grows somewhere" % item)
	for type: String in stations:
		var spots := []
		for node: Node in get_nodes_in_group("interactable"):
			if str(node.get("station_type")) == type:
				spots.append("%s %s" % [Galaxy.site_at((node as Node3D).global_position), (node as Node3D).global_position.snapped(Vector3.ONE)])
		print("  %s: %s" % [type, spots])
		_check(not spots.is_empty() or type == "inventory", "there is a %s to use" % type)


## A gun that runs dry can be filled again at any market.
func _test_ammo_market() -> void:
	var economy: Node = root.get_node("Economy")
	var fleet: Node = root.get_node("Fleet")
	var peer := int(_player.owner_peer_id)
	var purse: int = economy.credits_of(peer)
	economy.set_credits(peer, 30)
	var before: int = _player.inventory.count_def("energy_cell")
	var said: String = fleet._market_order(_player, {"cargo": {}, "hull_id": "wayfarer", "upgrades": {}}, "industria", "buy_ammo", "energy_cell", 5)
	_check(_player.inventory.count_def("energy_cell") == before + 120 and economy.credits_of(peer) == 6, "two boxes for 30 credits: %s" % said)
	fleet._market_order(_player, {"cargo": {}}, "industria", "sell_item", "energy_cell", 60)
	_check(_player.inventory.count_def("energy_cell") == before + 120 and economy.credits_of(peer) == 6, "markets do not buy ammunition")
	_player.inventory.consume_def("energy_cell", 120)
	economy.set_credits(peer, purse)


## A long fight leaves a lot behind, and the newest of it must still reach the players.
func _test_many_drops() -> void:
	var spawner: Node = get_first_node_in_group("world_item_spawner")
	var host: Node = spawner.get_parent().get_node("WorldItems")
	_check(spawner._spawner.spawn_limit == 0, "the spawner shows everything that lies around")
	var mine: Node = spawner.spawn_item("scrap_metal", 1, Vector3(0.0, -50.0, 0.0))
	var newest: Node
	for i in spawner.KEEP + 20:
		newest = spawner.spawn_loot(Items.catalog().make_instance("scrap_metal", 1), Vector3(0.0, -50.0, 0.0))
	await process_frame
	await process_frame
	var loot := get_nodes_in_group("enemy_loot")
	_check(loot.size() == spawner.KEEP and loot.has(newest), "old loot makes room for new loot: %d" % loot.size())
	_check(is_instance_valid(mine) and mine.is_inside_tree(), "what a player dropped stays")
	for item: Node in host.get_children():
		item.queue_free()
	await process_frame


## Listen, then ring the same flowers: a wrong note asks for a new phrase, three right ones solve it.
func _test_bells() -> void:
	var cid := str(_player.character_id)
	for i in range(1, 8):
		_check(_journal.spots["glo_bell_%d" % i].global_position.distance_to(_journal.spots.glo_choir.global_position) < 14.0, "flower %d stands round the stone" % i)
	_speak("glo_choir")
	_check(_state().active.has("seven_bells"), "touching the stone starts the mystery")
	var run: Dictionary = _journal._progress(cid, "bells")
	_check(run.phrase.size() == 3, "the first phrase has three notes")
	_speak("glo_bell_%d" % int(run.phrase[0]))
	_check(run.keys.is_empty(), "the flowers do not listen while they sing")
	run.until = 0
	_speak("glo_bell_%d" % (int(run.phrase[0]) % 7 + 1))
	_check(run.phrase.is_empty(), "a wrong note ends the phrase")
	_speak("glo_choir")
	for long in [3, 4, 5]:
		_check(run.phrase.size() == long, "a phrase of %d" % long)
		run.until = 0
		for note: int in run.phrase.duplicate():
			_speak("glo_bell_%d" % note)
	_check(_state().found.has("bells") and _state().done.has("seven_bells"), "three phrases solve it and finish the mystery")
	_speak("glo_choir")
	_check(_state().codex.has("bell_word"), "the word is in the codex")


## Traders take spare weapons and armor, never what is in hand, and never for more than the parts are worth.
func _test_spare_gear() -> void:
	var economy: Node = root.get_node("Economy")
	var peer := int(_player.owner_peer_id)
	var spare: ItemInstance = load("res://game/combat/quality.gd").make("armor_nomad_legs", 2)
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_player.inventory.add_or_stack(spare)
	var held: ItemInstance = Items.catalog().make_instance("pulse_rifle", 1)
	_player.inventory.add_or_stack(held)
	_player.hotbar[0] = held.uid
	_check(_journal._spare_gear(_player).map(func(i: ItemInstance) -> String: return i.uid) == [spare.uid], "only spare gear is for sale")
	var purse: int = economy.credits_of(peer)
	_journal._sell_gear(_player, "dax", held.uid)
	_journal._sell_gear(_player, "dax", spare.uid)
	_journal._sell_gear(_player, "dax", spare.uid)
	_check(economy.credits_of(peer) == purse + _journal.gear_price(spare) and _player.inventory.get_item(held.uid) != null, "sold once for %d, the rifle stays" % _journal.gear_price(spare))
	var known: Node = root.get_node("RecipeRegistry")
	for id: String in known.all_ids():
		var recipe: Dictionary = known.get_recipe(id)
		var made := str(recipe.outputs[0].def_id)
		if _journal._is_gear(made):
			var parts := 0
			for need: Dictionary in recipe.inputs:
				parts += int(Crafting.VALUES.get(str(need.def_id), 0)) * int(need.qty)
			_check(_journal.gear_price(Items.catalog().make_instance(made, 1)) <= parts, "%s sells for %d, its parts for %d" % [made, _journal.gear_price(Items.catalog().make_instance(made, 1)), parts])


## The materials case: in, out, full, paying a machine and handing over from it. Nothing appears or gets lost.
func _test_case() -> void:
	var cid := str(_player.character_id)
	var state: Dictionary = _state()
	state["case"] = {}
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_player.inventory.add_or_stack(Items.catalog().make_instance("iron_ore", 20))
	_player.inventory.add_or_stack(Items.catalog().make_instance("pulse_pistol", 1))
	_journal.use_case(_player, "stow")
	_check(_player.inventory.count_def("iron_ore") == 0 and int(state["case"].iron_ore) == 20, "materials go into the case")
	_check(_player.inventory.count_def("pulse_pistol") == 1, "a pistol is not a material")
	_journal.use_case(_player, "stow", "pulse_pistol")
	_check(not state["case"].has("pulse_pistol"), "even when asked for by name")
	state["case"].iron_ore = _journal.case_room(state) - 5
	_player.inventory.add_or_stack(Items.catalog().make_instance("iron_ore", 20))
	_journal.use_case(_player, "stow")
	_check(int(state["case"].iron_ore) == _journal.case_room(state) and _player.inventory.count_def("iron_ore") == 15, "what does not fit stays in the bag")
	_check(not _journal.spend(_player, "iron_ore", 5000) and _journal.held(_player, "iron_ore") == _journal.case_room(state) + 15, "too much is refused whole")
	_check(_journal.spend(_player, "iron_ore", 20) and _player.inventory.count_def("iron_ore") == 0 and int(state["case"].iron_ore) == _journal.case_room(state) - 5, "the bag pays first")
	_journal.use_case(_player, "take", "iron_ore")
	_check(_player.inventory.count_def("iron_ore") == 20 and int(state["case"].iron_ore) == _journal.case_room(state) - 25, "a stack comes back")
	# A furnace takes one ore from the machine, the rest from its maker.
	var furnace: Node3D = null
	for node: Node3D in get_nodes_in_group("production_station"):
		if str(node.station_type) == "furnace":
			furnace = node
	_player.global_position = furnace.global_position + Vector3(1, 0, 0)
	state["case"] = {"iron_ore": 4, "charcoal": 9, "wood": 9}
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	var production: Node = root.get_node("Production")
	var before: int = furnace.queue.size()
	var recipe: Dictionary = root.get_node("RecipeRegistry").recipes_for_station("furnace")[0]
	var need := {}
	for entry: Dictionary in recipe.inputs:
		need[str(entry.def_id)] = int(entry.qty)
		state["case"][str(entry.def_id)] = int(entry.qty)
	var said: Dictionary = production.submit_job(furnace, int(_player.owner_peer_id), str(recipe.id), "case_1")
	_check(bool(said.ok) and furnace.queue.size() == before + 1, "a job starts from the case alone: %s" % said)
	_check(need.keys().all(func(id: String) -> bool: return not state["case"].has(id)), "and it is paid for")
	said = production.submit_job(furnace, int(_player.owner_peer_id), str(recipe.id), "case_2")
	_check(not bool(said.ok), "a second one has nothing left to use")
	furnace.queue.clear()
	# Full bag: the finished part goes to the case instead of staying in the machine.
	var bag := []
	while _player.inventory.add_or_stack(Items.catalog().make_instance("sealed_cargo", 1)) == null and bag.size() < 200:
		bag.append(1)
	while _player.inventory.add_or_stack(Items.catalog().make_instance("frag_grenade", 1)) == null and bag.size() < 900:
		bag.append(1)
	furnace.output_inventory.from_dict({"width": 8, "height": 6, "items": []})
	furnace.output_inventory.add_or_stack(Items.catalog().make_instance("lumen_gel", 2))
	said = production.take(furnace, int(_player.owner_peer_id), "output", furnace.output_inventory.items.keys()[0])
	_check(bool(said.ok) and int(state["case"].get("lumen_gel", 0)) + _player.inventory.count_def("lumen_gel") == 2 and furnace.output_inventory.count_def("lumen_gel") == 0, "a full bag does not hold up the machine: %s" % said)
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_check(_journal.fresh_state().has("case") and cid != "", "new characters have a case")


## Gathering ranks, the quality of made gear, callings and prisms.
func _test_professions() -> void:
	var Professions: GDScript = load("res://game/quests/professions.gd")
	var cid := str(_player.character_id)
	var state: Dictionary = _state()
	for id: String in Professions.MASTERIES:
		for def_id: String in Professions.MASTERIES[id].items:
			_check(Items.catalog().get_def(def_id) != null and Crafting.VALUES.has(def_id), "%s is gathered by %s" % [def_id, id])
	state["mastery"] = {}
	for i in 30:
		_journal.note_harvest(_player, "iron_ore", 2)
	_check(int(state.mastery.mining) == 60 and _journal.mastery_rank(state, "mining") == 3 and _journal.mastery_rank(state, "foraging") == 1, "mining grows by mining")
	state.mastery.mining = 99999
	var more := 0
	for i in 400:
		more += _journal.harvest_bonus(_player, "iron_ore") - _journal.harvest_bonus(_player, "")
	_check(more > 130 and more < 230, "a master brings home nearly half again: %d of 400" % more)
	# Quality of 400 pieces each: a plain maker, a gunsmith, and a gunsmith with prisms.
	var mean := func(calling: String, prism: bool, def_id: String) -> float:
		var sum := 0.0
		for i in 400:
			var q: int = Professions.quality(def_id, 5, calling, prism)
			_check(q >= (2 if prism else (1 if calling == "gunsmith" and def_id == "pulse_rifle" else 0)) and q <= 4, "quality in range")
			sum += q
		return sum / 400.0
	var plain: float = mean.call("", false, "pulse_rifle")
	var own: float = mean.call("gunsmith", false, "pulse_rifle")
	var best: float = mean.call("gunsmith", true, "pulse_rifle")
	print("mean quality at rank 5: %.2f, gunsmith %.2f, with a prism %.2f" % [plain, own, best])
	_check(plain < own and own < best and absf(mean.call("gunsmith", false, "armor_nomad_legs") - plain) < 0.35, "each step helps, and only where it should")
	# Callings: not before rank 4, first one free, a change is paid for.
	var economy: Node = root.get_node("Economy")
	var peer := int(_player.owner_peer_id)
	state["calling"] = ""
	state.craft_xp = 0
	_check(not _journal.choose_calling(_player, "gunsmith"), "a beginner has no calling")
	state.craft_xp = Crafting.RANK_XP[3]
	economy.set_credits(peer, 499)
	_check(_journal.choose_calling(_player, "gunsmith") and economy.credits_of(peer) == 499, "the first one is free")
	_check(not _journal.choose_calling(_player, "armorer") and state.calling == "gunsmith", "a change needs 500 credits")
	economy.set_credits(peer, 500)
	_check(_journal.choose_calling(_player, "armorer") and economy.credits_of(peer) == 0, "and costs them")
	_check(not _journal.choose_calling(_player, "king"), "a made-up calling is refused")
	# A made piece uses up one prism and does not sell for more than its parts.
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_player.inventory.add_or_stack(Items.catalog().make_instance("echo_prism", 2))
	state["prism"] = true
	var piece: ItemInstance = _journal.crafted(cid, "pulse_rifle", 1)
	_check(load("res://game/combat/quality.gd").of(piece.traits) >= 2 and _player.inventory.count_def("echo_prism") == 1, "a prism is used up")
	_check(_journal.gear_price(piece) == _journal.gear_price(Items.catalog().make_instance("pulse_rifle", 1)), "made gear sells for its parts only")
	_check(ItemInstance.from_dict(piece.to_dict()).traits.hash() == piece.traits.hash(), "and it survives saving")
	_journal.crafted(cid, "iron_plate", 3)
	_check(_player.inventory.count_def("echo_prism") == 1, "materials use no prism")
	state["prism"] = false
	state["calling"] = ""
	state.craft_xp = 0


## Goals of the day and week, crates past the last rank, and anomalies at a depth.
func _test_pursuits() -> void:
	var P: GDScript = load("res://game/quests/pursuits.gd")
	var state: Dictionary = _state()
	var level: int = _player.level
	for day in 400:
		for part: Array in [[P.DAILY, 1], [P.WEEKLY, 1], [P.DAILY, 20], [P.WEEKLY, 20]]:
			var ids: Array = P.pick(part[0], day, part[1])
			_check(ids.size() == 3 and ids[0] != ids[1] and ids[1] != ids[2] and ids[0] != ids[2], "three different goals")
			_check(ids.all(func(id: String) -> bool: return int(P.goal(id).level) <= int(part[1])), "goals fit the level")
	P.now_override = 86400.0 * 21000
	state["goals"] = {}
	_player.level = 20
	_journal.renew_goals(_player)
	var today: Dictionary = state.goals.daily
	_check(today.size() == 3 and state.goals.weekly.size() == 3, "goals are set")
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	var peer := int(_player.owner_peer_id)
	root.get_node("Economy").set_credits(peer, 0)
	for id: String in today.keys():
		var goal: Dictionary = P.goal(id)
		var more := {"rank": str(goal.get("target", "")).trim_prefix("rank:"), "site": "cinder"}
		for i in int(goal.need) + 3:
			_journal.event(_player, str(goal.type), "anything", 1, more)
	_check(P.all_done(today) and _player.inventory.count_def("echo_prism") == 1, "a finished day pays one prism, once")
	var paid: int = root.get_node("Economy").credits_of(peer)
	_check(paid >= 3 * int(P.reward("d_kill", 20).credits), "and three rewards: %d" % paid)
	# Jobs from the vehicle terminals count too.
	_journal._look_around()
	state.goals.daily = {"d_drive": 0}
	root.get_node("Vehicles").jobs.job_finished.emit(peer, "freight", 50)
	_check(int(state.goals.daily.d_drive) == 1, "a vehicle job counts for the day")
	P.now_override += 86400.0
	_journal.renew_goals(_player)
	_check(state.goals.daily.values().all(func(have: int) -> bool: return have == 0), "a new day starts empty")
	# Crates.
	state["honors"] = {}
	state.rep["compact"] = 1390
	_journal.add_rep(str(_player.character_id), "compact", 1020)
	_check(int(state.honors.get("compact", 0)) == 2, "two crates for 1010 points past the last rank: %s" % state.honors)
	_journal.add_rep(str(_player.character_id), "compact", 5)
	_check(int(state.honors.get("compact", 0)) == 2, "and no third")
	# Depth.
	_player.level = 5
	state.ending = ""
	state["depth"] = 0
	_check(not _journal.tune(_player, 1), "not before level 10 or the end of the story")
	_player.level = 10
	_check(_journal.tune(_player, 1) and not _journal.tune(_player, 2) and not _journal.tune(_player, -1), "one step at a time")
	var anomalies: Node = _journal.anomalies
	for deep in [1, 3, 5]:
		state["depth"] = deep - 1
		_check(_journal.tune(_player, deep), "depth %d can be chosen" % deep)
		anomalies.now_override = 90000000.0 + deep * 9000.0
		anomalies.step(0.1)
		var spot: Dictionary = anomalies.here.cinder
		_check(spot.has("at"), "an anomaly for depth %d" % deep)
		_player.global_position = spot.at
		spot.kind = "hold"
		anomalies.step(3.0)
		_check(int(spot.depth) == deep and anomalies._camps.cinder.level == 3 + deep, "depth %d is set when it starts" % deep)
		_check(_journal.tune(_player, 0) and int(spot.depth) == deep, "and does not change afterwards")
		var ranks := []
		for i in 60:
			for foe: Node in anomalies._camps.cinder._alive.values():
				if is_instance_valid(foe):
					ranks.append(str(foe.rank_id))
					foe.queue_free()
			anomalies._camps.cinder._alive.clear()
			_player.global_position = spot.at
			anomalies.step(1.0)
		_check(bool(spot.done) and int(state.depth) == deep, "calming depth %d opens the next: %s" % [deep, state.depth])
		_check(ranks.has("boss") == (deep == 5) and (deep < 3 or ranks.has("elite") or ranks.has("boss")), "the third wave at depth %d: %s" % [deep, ranks])
	anomalies.now_override = -1.0
	P.now_override = -1.0
	state["tune"] = 0
	state["depth"] = 0
	state.rep["compact"] = 0
	_player.level = level
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})


## What standing with a faction is good for: prices, pay, private jobs, weapons and gifts.
func _test_trust() -> void:
	var state: Dictionary = _state()
	var kept := state.duplicate(true)
	state.ending = ""
	for faction: String in Story.FACTIONS:
		var last := 1 << 30
		for i in Story.REP_STEPS.size():
			state.rep[faction] = int(Story.REP_STEPS[i])
			var cost: int = _journal.price(state, 1000, faction)
			_check(cost <= last and cost >= 880, "%s rank %d costs %d" % [faction, i, cost])
			last = cost
		state.rep[faction] = 0
	_check(is_equal_approx(_journal.contract_pay(state, ["compact"]), 1.0), "strangers get the plain pay")
	state.rep["compact"] = 700
	_check(is_equal_approx(_journal.contract_pay(state, ["compact"]), 1.1) and is_equal_approx(_journal.contract_pay(state, ["freehold"]), 1.0), "allies get a tenth more, from their friends only")
	state.rep["freehold"] = 1400
	_check(is_equal_approx(_journal.contract_pay(state, ["wayfinders"]), 1.1), "Honored Freeholders get a tenth more from everybody")
	var reach: float = _journal.scan_reach(state, _player.inventory)
	state.rep["wayfinders"] = 1400
	_check(is_equal_approx(_journal.scan_reach(state, _player.inventory), reach * 1.25), "the pathkeepers' gift")
	# Private jobs.
	for qid: String in Story.QUESTS:
		var trust: Array = Story.QUESTS[qid].get("trust", [])
		if trust.is_empty():
			continue
		_check(Story.FACTIONS.has(trust[0]) and Story.NPCS[Story.QUESTS[qid].giver].faction == trust[0], qid + " is given by one of theirs")
		state.active.erase(qid)
		state.done.erase(qid)
		for need: String in Story.QUESTS[qid].after:
			state.done[need] = "x"
		state.rep[trust[0]] = int(Story.REP_STEPS[int(trust[1])]) - 1
		_check(not _journal.offered(state, qid), qid + " is not for strangers")
		state.rep[trust[0]] += 1
		_check(_journal.offered(state, qid), qid + " is for trusted people")
	# The weapons they keep under the counter.
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	root.get_node("Economy").set_credits(int(_player.owner_peer_id), 99999)
	for who: String in ["dax", "sable", "quill"]:
		var faction := str(Story.NPCS[who].shop)
		for row: Array in Crafting.SHOPS[faction]:
			if not str(row[0]).begins_with("gear:"):
				continue
			var id := str(row[0]).get_slice(":", 1)
			_check(_item(id), "%s sells a real %s" % [who, id])
			_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
			state.rep[faction] = int(Story.REP_STEPS[int(row[2])]) - 1
			_journal._buy(_player, who, str(row[0]))
			_check(_player.inventory.count_def(id) == 0, "%s does not sell %s to just anybody" % [who, id])
			state.rep[faction] += 1
			_journal._buy(_player, who, str(row[0]))
			var got: Array = _player.inventory.items.values().filter(func(p: Variant) -> bool: return p.item.def_id == id)
			if got.size() != 1 or int(got[0].item.traits.get("q", 0)) != 3:
				print("DBG ", _player.inventory.items, " ", root.get_node("Economy").credits_of(int(_player.owner_peer_id)), " ", state.rep)
			_check(got.size() == 1 and int(got[0].item.traits.get("q", 0)) == 3, "%s sells one %s of quality 3" % [who, id])
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	for key: String in kept:
		state[key] = kept[key]
