extends SceneTree

## The worlds that classes begin on: every home is complete, its places can be reached, its missions can be finished,
## and the yard counts what it should.

const Data = preload("res://game/quests/origins.gd")
const Homes = preload("res://game/class_homes.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const Galaxy = preload("res://game/galaxy.gd")

var _failures := 0
var _journal: Node
var _origins: Node


func _initialize() -> void:
	_run()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _run() -> void:
	await process_frame
	_journal = root.get_node("Journal")
	_origins = _journal.origins
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 90:
		await physics_frame
	_test_data()
	_test_hits()
	for class_id: String in Homes.HOMES:
		_test_ground(class_id)
	for class_id: String in Homes.HOMES:
		await _test_play(class_id)
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


## What strikes real enemies also strikes holograms: everything that a hit asks of an enemy must be there.
func _test_hits() -> void:
	var source := FileAccess.get_file_as_string("res://scenes/combat/combat_kit.gd")
	var deal := source.substr(source.find("func deal("))
	deal = deal.substr(0, deal.find("\n\n\n"))
	var calls := RegEx.create_from_string("enemy\\.(\\w+)\\(")
	var target: Node3D = _origins.yards.values()[0].targets[0]
	for call: RegExMatch in calls.search_all(deal):
		_check(target.has_method(call.get_string(1)), "a hologram answers %s, which every hit asks for" % call.get_string(1))


func _first(class_id: String) -> Array:
	var out := []
	for qid: String in _journal.Story.QUESTS:
		if str(_journal.Story.QUESTS[qid].get("class", "")) == class_id:
			out.append(qid)
	return out


func _test_data() -> void:
	for class_id: String in Homes.HOMES:
		var home: Dictionary = Homes.HOMES[class_id]
		_check(Abilities.CLASSES.has(class_id), "%s is a class" % class_id)
		_check(Data.YARDS.has(class_id) and str(Data.YARDS[class_id].site) == str(home.site), "%s trains on its world" % class_id)
		_check(str(home.line).length() < 90, "the line for %s is short" % class_id)
		var quests := _first(class_id)
		_check(quests.size() >= 2, "%s has two missions" % class_id)
		_check(quests.filter(func(q: String) -> bool: return bool(_journal.Story.QUESTS[q].get("first", false))).size() == 1, "%s has one first mission" % class_id)
		_check(quests.any(func(q: String) -> bool: return "wake_up" in _journal.Story.QUESTS[q].get("settles", [])), "%s joins the story" % class_id)
		var used := {}
		for qid: String in quests:
			for stage: Dictionary in _journal.Story.QUESTS[qid].stages:
				for do: Dictionary in stage.do:
					match str(do.type):
						"train":
							_check(Data.DRILLS.has(do.target) and str(Data.DRILLS[do.target].yard) == class_id, "%s is a drill of %s" % [do.target, class_id])
							if Data.DRILLS.get(do.target, {}).has("power"):
								used[int(Data.DRILLS[do.target].power)] = true
								_check(str(stage.text).contains("{power_%d}" % (int(Data.DRILLS[do.target].power) + 1)) or str(Data.DRILLS[do.target].do) == "at", "%s names the key of its power" % do.target)
						"course":
							_check(Data.COURSES.has(do.target), "%s is a course" % do.target)
						"use", "visit":
							_check(_journal.Story.SPOTS.has(do.target), "%s is a spot" % do.target)
						"guard":
							_check(_journal.Guards.GUARDS.has(do.target), "%s is a fight" % do.target)
			for stage: Dictionary in _journal.Story.QUESTS[qid].stages:
				if str(stage.text).contains("{power_3}"):
					used[2] = true
		_check(used.size() == 3, "%s learns all three powers" % class_id)


## Nothing stands where the holograms, the trainer and the player should, and there is floor under them.
func _test_ground(class_id: String) -> void:
	if not _origins.yards.has(class_id):
		_check(false, "%s has a yard in the world" % class_id)
		return
	var yard: Dictionary = _origins.yards[class_id]
	var space := root.get_world_3d().direct_space_state
	var spots := {}
	for target: Node3D in yard.targets:
		spots[str(target.name)] = target.global_position
	spots["middle"] = (yard.at as Node3D).global_position
	var spec: Dictionary = Data.YARDS[class_id]
	var base: Vector3 = Galaxy.SITES[spec.site].at
	var gate := Vector3(base.x + spec.gate.x, 0, base.z + spec.gate.y)
	for i in range(1, 9): # the way in
		var on_way: Vector3 = (spots.middle as Vector3).lerp(Vector3(gate.x, spots.middle.y, gate.z), i / 9.0)
		spots["way %d" % i] = on_way
	for npc: Node3D in get_nodes_in_group("town_npc"):
		if str(npc.get("npc_id")) == str(spec.trainer):
			spots["trainer"] = npc.global_position + npc.global_basis * Vector3(0, 0, -1.2)
	_check(spots.has("trainer"), "%s has a trainer" % class_id)
	for id: String in _journal.Story.SPOTS:
		if Data.SPOTS.has(id) and str(Data.SPOTS[id].site) == str(spec.site) and str(Data.SPOTS[id].kind) != "terminal":
			spots[id] = _journal.spots[id].global_position
	for id: String in Data.DRILLS:
		if Data.DRILLS[id].has("at") and str(Data.DRILLS[id].yard) == class_id:
			spots[id] = _origins._drill_at(Data.DRILLS[id]) + Vector3(2.0, 0, 0)
	for course: String in Data.COURSES:
		if str(Data.COURSES[course].yard) == class_id:
			for i in (Data.COURSES[course].gates as Array).size():
				var at: Vector3 = _origins.gate_at(course, i)
				spots["ring %d" % i] = at - Vector3(0, float(Data.COURSES[course].gates[i][1]), 0)
	for node: Node3D in get_nodes_in_group("resource_node") + get_nodes_in_group("vehicle") + get_nodes_in_group("world_item"):
		var off := Vector2(node.global_position.x - spots.middle.x, node.global_position.z - spots.middle.z).length()
		_check(off > float(spec.radius), "%s: nothing stands in the yard, but %s does (%s)" % [class_id, node.name, node.get_path()])
	for label: String in spots:
		var at: Vector3 = spots[label]
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.6, 0), at + Vector3(0, -8.0, 0), 1))
		if down.is_empty():
			_check(false, "%s: there is floor at %s" % [class_id, label])
			continue
		_check(absf(down.position.y - at.y) < (3.0 if label.begins_with("way") else 0.6) or label.begins_with("way") and str(down.collider.get_path()).contains("PodStation"), "%s: %s is on the floor, off by %.1f (%s)" % [class_id, label, down.position.y - at.y, down.collider.get_path()])
		var body := PhysicsShapeQueryParameters3D.new()
		body.shape = CapsuleShape3D.new()
		body.shape.radius = 0.35
		body.shape.height = 1.7
		body.collision_mask = 1
		body.transform.origin = down.position + Vector3(0, 1.05, 0)
		var hits := space.intersect_shape(body, 1)
		_check(hits.is_empty() or label.begins_with("way") and str(hits[0].collider.get_path()).contains("PodStation"), "%s: room for a person at %s (%s)" % [class_id, label, hits[0].collider.get_path() if not hits.is_empty() else ""])


## Goes through both missions with the events that the game would send.
func _test_play(class_id: String) -> void:
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 40 + Homes.HOMES.keys().find(class_id)
	player.character_id = "origin_" + class_id
	current_scene.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	await physics_frame
	var cid := str(player.character_id)
	_check(_origins.begins(player, class_id), "%s begins on its world" % class_id)
	player.class_id = class_id
	player.get_node("Kit").class_changed()
	_check(_journal.start_path(cid, class_id), "the first mission of %s starts" % class_id)
	_origins._arm(player)
	var weapon: ItemInstance = player.inventory.get_item(player.equipped_uid)
	_check(weapon != null and Abilities.CLASSES[class_id].loadout.has(weapon.def_id), "%s holds its weapon" % class_id)
	_check(not _origins.begins(player, class_id), "%s does not begin twice" % class_id)
	var state: Dictionary = _journal.state_of(cid)
	for qid: String in _first(class_id):
		if not state.active.has(qid):
			_check(_journal.offered(state, qid), "%s is offered" % qid)
			_journal._start(cid, qid)
		for step in 40:
			var stage: Dictionary = _journal.current_stage(state, qid)
			if stage.is_empty():
				break
			for do: Dictionary in stage.do:
				if str(do.type) == "train":
					await _drill(player, class_id, str(do.target), int(do.need), qid)
				else:
					_journal.event(player, str(do.type), str(do.target), int(do.need))
		_check(_journal.ready_to_finish(state, qid), "%s can be finished, stuck at %s" % [qid, state.active.get(qid, {})])
		_journal._finish(cid, qid, "")
	_check(state.done.has("wake_up") and not state.active.has("wake_up"), "%s has the first quest of the valley behind it" % class_id)
	_check(_journal.offered(state, "dead_station"), "%s can take The Dead Station from Bram" % class_id)
	player.queue_free()
	await physics_frame


## Uses the power or strikes the holograms as a player would.
func _drill(player: Node3D, class_id: String, id: String, need: int, qid: String) -> void:
	var drill: Dictionary = Data.DRILLS[id]
	var kit: Node = player.get_node("Kit")
	var peer := int(player.owner_peer_id)
	var targets: Array = _origins.yards[class_id].targets
	var state: Dictionary = _journal.state_of(str(player.character_id))
	var before := str(state.active[qid])
	player.global_position = _origins._drill_at(drill) + Vector3(1, 1, 0) if drill.has("at") else (_origins.yards[class_id].at as Node3D).global_position + Vector3(0, 1.0, 0)
	kit.cooldowns = [0.0, 0.0, 0.0, 0.0]
	_origins._here[peer] = {"class": class_id, "cool": [0.0, 0.0, 0.0, 0.0], "casts": [], "shot": 1.0, "struck": []}
	for i in need:
		match str(drill.do):
			"hits":
				if drill.has("buff"):
					kit.buffs[drill.buff] = 5.0
				_origins.struck(targets[i % targets.size()], peer, false)
			"endure":
				if str(drill.buff) == "dome":
					_journal.event(player, "train", id)
				else:
					kit.buffs[drill.buff] = 5.0
					_origins._shoot(player, class_id)
			"use", "at", "catch":
				kit.cooldowns[int(drill.power)] = 9.0
				_origins._watch(player, _origins._here[peer], 0.016)
				if str(drill.do) == "catch":
					for k in int(drill.many):
						_origins.struck(targets[k], peer, false)
				kit.cooldowns[int(drill.power)] = 0.0
				_origins._watch(player, _origins._here[peer], 0.016)
	kit.buffs.clear()
	_check(str(state.active[qid]) != before, "%s counts" % id)
