extends SceneTree

## Groups and crews: who may do what, what is shared, what happens when people leave or drop out, and that the
## shared store neither copies nor loses anything.

var _failures := 0
var _journal: Node
var _company: Node
var _economy: Node
var Story: GDScript
var Crafting: GDScript
var Quality: GDScript
var _folk := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_journal = root.get_node("Journal")
	_company = _journal.company
	_economy = root.get_node("Economy")
	Story = load("res://game/quests/story.gd")
	Crafting = load("res://game/quests/crafting.gd")
	Quality = load("res://game/combat/quality.gd")
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 40:
		await physics_frame
	_journal.set_process(false)
	_company.set_process(false)
	for i in 7:
		_join("p%d" % i, 10 + i)
	await physics_frame
	_test_group()
	_test_sharing()
	await _test_dropping_out()
	_test_crew()
	_test_store()
	_test_ventures()
	_test_saving()
	_test_captain_leaves()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _join(cid: String, peer: int) -> Node3D:
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = peer
	player.character_id = cid
	player.display_name = cid.to_upper()
	current_scene.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	player.global_position = Vector3(1480, 2, 20)
	_folk[cid] = player
	_journal.state_of(cid)
	return player


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _do(cid: String, what: String, arg := "", qty := 0) -> bool:
	return _company.act(_folk[cid], what, arg, qty)


func _pair(a: String, b: String) -> void:
	_check(_do(a, "invite", b), "%s invites %s" % [a, b])
	_check(_do(b, "accept"), "%s accepts" % b)


func _empty(cid: String) -> void:
	_folk[cid].inventory.from_dict({"width": 8, "height": 10, "items": []})
	_journal.state_of(cid)["case"] = {}


func _test_group() -> void:
	_check(not _do("p0", "invite", "p0") and not _do("p0", "invite", "nobody"), "only real other people can be invited")
	_check(not _do("p0", "accept"), "nothing to accept yet")
	_check(_do("p0", "invite", "p1") and not _do("p2", "invite", "p1"), "one invitation at a time")
	_check(_company.sight(_folk.p1).invite.by == "P0" and _company.sight(_folk.p2).invite.is_empty(), "only the invited one sees it")
	_check(_do("p1", "decline") and _company.group_of("p1") == 0, "no is no")
	_check(_do("p0", "invite", "p1"), "asking again")
	_company.step(61.0)
	_check(not _do("p1", "accept"), "an invitation runs out")
	_pair("p0", "p1")
	for cid: String in ["p2", "p3", "p4"]:
		_pair("p1" if cid == "p2" else "p0", cid)
	_check(_company.groups.size() == 1 and _company.sight(_folk.p4).group.size() == 5, "five play together")
	_check(not _do("p0", "invite", "p5"), "five is the most")
	_check(not _do("p1", "kick", "p2") and _company.group_of("p2") != 0, "only the leader removes people")
	_check(_do("p0", "kick", "p2") and _company.group_of("p2") == 0, "the leader can")
	_check(_do("p0", "leave") and str(_company.sight(_folk.p1).lead) == "p1", "the next one leads")
	_check(_do("p3", "leave") and _do("p4", "leave") and _company.groups.is_empty(), "one alone is no group")


func _test_sharing() -> void:
	_pair("p0", "p1")
	var near: Node3D = _folk.p0
	var mate: Node3D = _folk.p1
	near.global_position = Vector3(1480, 2, 20)
	mate.global_position = near.global_position + Vector3(70, 0, 0)
	_folk.p5.global_position = mate.global_position
	_check(_company.together(near, mate) and not _company.together(near, _folk.p5), "group members in reach, and nobody else")
	for cid: String in ["p0", "p1", "p5"]:
		_journal.states[cid].done["wake_up"] = "x"
		_journal.states[cid].active = {}
		_journal._start(cid, "honest_work")
		_journal.states[cid].goals = {}
	var have := func(cid: String) -> int: return int(_journal.state_of(cid).active.honest_work.have[0])
	_journal.note_harvest(near, "wood", 3)
	_check(have.call("p0") == 3 and have.call("p1") == 3 and have.call("p5") == 0, "harvesting counts for the group: %d %d %d" % [have.call("p0"), have.call("p1"), have.call("p5")])
	var goals: Dictionary = _journal.state_of("p1").goals.get("daily", {})
	_check(not goals.has("d_harvest") or int(goals.d_harvest) == 0, "but the goals of the day are one's own work")
	_check(int((_journal.state_of("p1").mastery as Dictionary).get("foraging", 0)) == 0, "and so is mastery")
	mate.global_position = near.global_position + Vector3(150, 0, 0)
	_journal.note_harvest(near, "wood", 3)
	_check(have.call("p0") == 6 and have.call("p1") == 3, "too far away shares nothing")
	mate.global_position = near.global_position + Vector3(70, 0, 0)
	# Places, puzzles and scans.
	_journal._find(near, "cin_grave")
	_check(_journal.state_of("p1").found.has("cin_grave") and not _journal.state_of("p5").found.has("cin_grave"), "what one finds the group finds")
	_journal._find(near, "cin_cache")
	_check(not _journal.state_of("p1").found.has("cin_cache"), "a hidden cache is everybody's own to open")
	_journal._solve(near, "pylons")
	_check(_journal.state_of("p1").found.has("pylons"), "a puzzle solved together")
	_journal._find(near, "cin_shard")
	_check(_journal.state_of("p1").found.has("cin_shard"), "and what it kept locked")
	# One kill counts once for everybody.
	for cid: String in ["p0", "p1"]:
		_journal.state_of(cid).goals = {"day": 0, "daily": {}, "week": 0, "weekly": {}}
		_journal.renew_goals(_folk[cid])
		_journal.state_of(cid).goals.daily = {"d_kill": 0}
	var foe := Node3D.new()
	foe.set_script(_foe_script())
	current_scene.add_child(foe)
	foe.global_position = near.global_position
	_journal.note_kill(foe, near)
	_check(int(_journal.state_of("p0").goals.daily.d_kill) == 1 and int(_journal.state_of("p1").goals.daily.d_kill) == 1, "one kill counts once each")
	# Handing a quest round.
	_journal.states.p0.active["first_kit"] = {"stage": 0, "have": [0]}
	_check(not _do("p0", "share", "first_kit"), "nobody gets a quest they are not ready for")
	_journal.states.p1.done["honest_work"] = "x"
	_journal.states.p1.active.erase("honest_work")
	_check(_do("p0", "share", "first_kit") and _journal.state_of("p1").active.has("first_kit"), "a quest can be shared")
	_check(not _do("p0", "share", "first_kit"), "but not twice")
	var job := {"id": "job-x-1-1", "title": "Test", "kind": "contract", "summary": "", "finish": "board", "stages": [{"text": "", "do": [{"type": "kill", "target": "", "need": 5, "title": "x"}]}], "done": "", "reward": {"credits": 10}}
	_journal.states.p0.contracts["job-x-1-1"] = job
	_journal._start("p0", "job-x-1-1")
	_check(_do("p0", "share", "job-x-1-1") and _journal.state_of("p1").contracts.has("job-x-1-1"), "a contract too")
	job["cargo"] = 1
	_journal.states.p1.active.erase("job-x-1-1")
	_journal.states.p1.contracts.erase("job-x-1-1")
	_check(not _do("p0", "share", "job-x-1-1"), "but there is only one crate of cargo")
	# Leaving in the middle keeps what was done, and shares nothing more.
	_journal.state_of("p1").active["honest_work"] = {"stage": 0, "have": [4, 0, 0]}
	_do("p1", "leave")
	_journal.note_harvest(near, "wood", 1)
	_check(have.call("p1") == 4, "who leaves keeps their progress and gets no more")


func _foe_script() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends Node3D\nvar kind_id := \"watcher\"\nvar rank_id := \"normal\"\n"
	script.reload()
	return script


func _test_dropping_out() -> void:
	_pair("p2", "p3")
	_pair("p2", "p4")
	_folk.p2.free()
	_company.step(0.5)
	_check(_company.group_of("p2") != 0 and str(_company.sight(_folk.p3).lead) == "p3", "who drops out keeps the place, and somebody else leads")
	_check(_company.sight(_folk.p3).group.any(func(r: Dictionary) -> bool: return r.id == "p2" and not r.here and r.name == "P2"), "the others see that they are gone")
	_company.step(300.0)
	_join("p2", 40)
	_company.step(0.5)
	_check(_company.sight(_folk.p2).group.size() == 3 and _company.sight(_folk.p2).group.all(func(r: Dictionary) -> bool: return r.here), "and coming back is enough")
	_company.step(400.0)
	_check(_company.group_of("p2") != 0, "the time away does not add up")
	_folk.p2.free()
	_company.step(0.5)
	_company.step(601.0)
	_check(_company.group_of("p2") == 0 and _company.group_of("p3") != 0, "after ten minutes the place is gone")
	_folk.p3.free()
	_folk.p4.free()
	_company.step(0.5)
	_company.step(601.0)
	_check(_company.groups.is_empty(), "no ghosts are left behind")
	_join("p2", 41)
	_join("p3", 42)
	_join("p4", 43)
	await physics_frame


func _test_crew() -> void:
	_economy.set_credits(10, 249)
	_check(not _do("p0", "crew_new", "Night Shift"), "a crew costs credits")
	_economy.set_credits(10, 500)
	_check(not _do("p0", "crew_new", " a "), "a name needs letters")
	_check(_do("p0", "crew_new", "  Night [b]Shift  ") and _economy.credits_of(10) == 250, "a crew is founded")
	_check(str(_company.sight(_folk.p0).crew.name) == "Night bShift", "without markup in the name: %s" % _company.sight(_folk.p0).crew.name)
	_check(not _do("p0", "crew_new", "Second") and _economy.credits_of(10) == 250, "one crew each")
	_economy.set_credits(11, 500)
	_check(not _do("p1", "crew_new", "night bshift"), "names are taken once")
	_check(not _do("p1", "crew_invite", "p2"), "strangers cannot invite")
	for cid: String in ["p1", "p2", "p3"]:
		_check(_do("p0", "crew_invite", cid) and _do(cid, "accept"), cid + " joins the crew")
	_check(not _do("p1", "crew_invite", "p4"), "recruits cannot invite")
	_check(not _do("p1", "crew_rank", "p1", 0) and not _do("p1", "crew_rank", "p2", 1), "nobody promotes themselves")
	_check(_do("p0", "crew_rank", "p1", 1) and _do("p0", "crew_rank", "p2", 2), "the captain gives ranks")
	_check(_do("p1", "crew_invite", "p4") and _do("p4", "accept"), "officers invite")
	_check(not _do("p1", "crew_kick", "p0") and not _do("p2", "crew_kick", "p4") and _do("p1", "crew_kick", "p4"), "officers remove those below them")
	_check(not _do("p0", "crew_rank", "p2", -1) and not _do("p0", "crew_rank", "p2", 9), "only real ranks")
	var id: String = _company.crew_of("p1")
	_check(_company.crew_exists(id) and _company.is_in_crew("p2", id) and not _company.is_in_crew("p5", id) and not _company.is_in_crew("p2", "x"), "halls can ask who belongs")
	_check(_company.rank_in("p0", id) == 0 and _company.rank_in("p1", id) == 1 and _company.rank_in("p5", id) == 99 and _company.crew_name(id) == "Night bShift", "and which rank")
	_check(_company.sight(_folk.p1).crew.id == id, "the client knows the id too")


## Everything in the store plus everything people carry stays the same, whatever they try.
func _sum(def_id: String) -> int:
	var out := 0
	for id: String in _company.crews:
		out += int(_company.crews[id].goods.get(def_id, 0))
	for cid: String in ["p0", "p1", "p2", "p3"]:
		out += _journal.held(_folk[cid], def_id)
	return out


func _test_store() -> void:
	for cid: String in ["p0", "p1", "p2", "p3"]:
		_empty(cid)
	_folk.p0.inventory.add_or_stack(Items.catalog().make_instance("iron_ore", 20))
	_journal.state_of("p0")["case"] = {"iron_ore": 30, "wood": 7}
	_check(_do("p0", "put", "iron_ore", 45) and _sum("iron_ore") == 50 and _journal.held(_folk.p0, "iron_ore") == 5, "bag and case go into the store")
	_check(not _do("p0", "put", "iron_ore", -5) and not _do("p0", "take", "iron_ore", -5) and _sum("iron_ore") == 50, "less than nothing does nothing")
	_check(_do("p0", "put_all") and _journal.held(_folk.p0, "wood") == 0 and _sum("wood") == 7, "everything at once")
	_check(not _do("p3", "take", "iron_ore", 5), "recruits do not take")
	_check(_do("p2", "take", "iron_ore", 9999) and _journal.held(_folk.p2, "iron_ore") == 50 and _sum("iron_ore") == 50, "no more comes out than is in")
	_check(not _do("p2", "take", "iron_ore", 1), "empty is empty")
	# Varieties stay what they are, lie side by side and survive a save.
	var named: Array = preload("res://items/variety.gd").all_ids().filter(func(one: String) -> bool: return one.begins_with("copper_ore~"))
	_journal.state_of("p0")["case"] = {named[0]: 4, named[1]: 6, "copper_ore": 2}
	_check(_do("p0", "put", "copper_ore", 12) and _company.crews[_company.crew_of("p0")].goods == {named[0]: 4, named[1]: 6, "copper_ore": 2, "wood": 7}, "the store keeps varieties apart: %s" % _company.crews[_company.crew_of("p0")].goods)
	_company.restore(JSON.parse_string(JSON.stringify(_company.snapshot())))
	_check(_do("p2", "take", named[1], 50) and int(_journal._case_of(_folk.p2).get(named[1], 0)) == 6 and int(_company.crews[_company.crew_of("p0")].goods[named[0]]) == 4, "and gives back the one that was asked for, also after a restart")
	_do("p2", "take", named[0], 50)
	_do("p2", "take", "copper_ore", 50)
	_check(not _do("p5", "put_all") and not _do("p5", "take", "wood", 1), "strangers do not reach the store")
	_do("p2", "put", "iron_ore", 50)
	_journal.state_of("p2")["case"] = {"iron_ore": _journal.case_room(_journal.state_of("p2")) - 3}
	var before := _sum("iron_ore")
	_check(_do("p2", "take", "iron_ore", 50) and _sum("iron_ore") == before and int(_journal.state_of("p2")["case"].iron_ore) == _journal.case_room(_journal.state_of("p2")), "a full case takes only what fits")
	# Credits.
	_economy.set_credits(10, 300)
	_check(not _do("p0", "put_credits", "", 301) and not _do("p0", "put_credits", "", -100) and _economy.credits_of(10) == 300, "only one's own money")
	_check(_do("p0", "put_credits", "", 200) and not _do("p1", "take_credits", "", 201) and not _do("p1", "take_credits", "", -1), "only what is there")
	_economy.set_credits(11, 0)
	_check(_do("p1", "take_credits", "", 150) and _economy.credits_of(11) == 150 and int(_company.sight(_folk.p0).crew.credits) == 50, "money moves")
	# Gear keeps its quality, and exists once.
	var rifle: ItemInstance = Quality.make("pulse_rifle", 3, 5)
	rifle.uid = "test_rifle"
	_folk.p0.inventory.add_or_stack(rifle)
	_check(_do("p0", "put_gear", "test_rifle") and _folk.p0.inventory.count_def("pulse_rifle") == 0, "a rifle goes in")
	_check(not _do("p0", "put_gear", "test_rifle"), "once")
	_check(_do("p1", "take_gear", "test_rifle") and not _do("p2", "take_gear", "test_rifle"), "and comes out once")
	_check(int(_folk.p1.inventory.get_item("test_rifle").traits.q) == 3, "as good as it was")
	_folk.p1.equipped_uid = "test_rifle"
	_check(not _do("p1", "put_gear", "test_rifle"), "not out of somebody's hands")
	_folk.p1.equipped_uid = ""


## The week's work together, renown, and what levels are good for.
func _test_ventures() -> void:
	var Ventures: GDScript = load("res://game/quests/ventures.gd")
	for week in 60:
		var ids: Array = Ventures.pick(week)
		_check(ids.size() == 3 and ids[0] != ids[1] and ids[1] != ids[2] and ids[0] != ids[2] and ids == Ventures.pick(week), "three ventures, the same for everybody")
	_check(Ventures.need("v_kill", 1) == 120 and Ventures.need("v_kill", 4) == 300, "more people, more to do, but less for each")
	var id: String = _company.crew_of("p0")
	var crew: Dictionary = _company.crews[id]
	Ventures.Pursuits.now_override = 86400.0 * 21000
	crew.renown = 0
	_company._new_week(id)
	_check(crew.ventures.size() == 3 and crew.ventures.values().all(func(r: Array) -> bool: return int(r[0]) == 0), "a new week")
	crew.ventures = {"v_kill": [0, 3], "v_harvest": [0, 10]}
	for cid: String in ["p0", "p1", "p2", "p5"]:
		_folk[cid].global_position = Vector3(1480, 2, 20)
	var foe := Node3D.new()
	foe.set_script(_foe_script())
	current_scene.add_child(foe)
	foe.global_position = Vector3(1480, 2, 20)
	_journal.note_kill(foe, _folk.p0)
	_check(int(crew.ventures.v_kill[0]) == 1, "one kill counts once for the company: %s" % crew.ventures)
	_pair("p0", "p5")
	_journal.note_kill(foe, _folk.p5)
	_do("p0", "leave")
	var at := int(crew.ventures.v_kill[0])
	_check(at == 2, "and so does one with a friend from outside")
	var purse := int(crew.credits)
	crew.ventures.v_kill = [2, 3]
	_journal.note_kill(foe, _folk.p1)
	_check(int(crew.ventures.v_kill[0]) == 3 and int(crew.renown) == 100 and int(crew.credits) == purse + 300 * crew.members.size(), "finishing one pays renown and credits: %d, %d" % [crew.renown, crew.credits - purse])
	_check(_company.crew_level(id) == 2 and Ventures.store_room(2) > Ventures.store_room(1) and Ventures.member_room(2) > Ventures.member_room(1), "a level up makes room")
	_journal.note_kill(foe, _folk.p1)
	_check(int(crew.renown) == 100 and int(crew.credits) == purse + 300 * crew.members.size(), "and is paid once")
	_journal.event(_folk.p2, "contract", "x")
	_check(int(crew.renown) == 105, "contracts add a little")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(_company.snapshot()))
	_company.restore(copy)
	_check(int(_company.crews[id].renown) == 105 and int(_company.crews[id].ventures.v_kill[0]) == 3, "renown and the week survive a restart")
	Ventures.Pursuits.now_override += 86400.0 * 7
	_journal.event(_folk.p2, "scan", "")
	_check(int(_company.crews[id].week) == Ventures.Pursuits.week() and int(_company.crews[id].renown) == 105, "a new week starts over, renown stays")
	Ventures.Pursuits.now_override = -1.0
	foe.queue_free()


func _test_saving() -> void:
	_do("p1", "put_gear", "test_rifle")
	var before: Dictionary = _company.snapshot()
	var text := JSON.stringify(before)
	_company.restore(JSON.parse_string(text))
	_check(JSON.stringify(_company.snapshot()) == text.replace(".0,", ",") or _company.snapshot().hash() == before.hash() or _same(before, _company.snapshot()), "a crew survives saving")
	_check(_company.crew_of("p2") == _company.crew_of("p0") and _do("p1", "take_gear", "test_rifle"), "and works afterwards")
	_company.restore({"a": 5, "b": {"members": {}}, "c": {"members": {"x": {"rank": 77}}, "goods": {"nonsense": 5, "wood": -3}, "gear": ["x", {}]}})
	_check(_company.crews.size() == 1 and int(_company.crews.c.members.x.rank) == 3 and _company.crews.c.goods.is_empty() and _company.crews.c.gear.is_empty(), "a broken save does no harm")
	_company.restore(null)
	_check(_company.crews.is_empty(), "no save, no crews")
	_company.restore(before)


func _same(a: Dictionary, b: Dictionary) -> bool:
	for id: String in a:
		if not b.has(id) or a[id].goods != b[id].goods or a[id].members != b[id].members or int(a[id].credits) != int(b[id].credits) or a[id].gear.size() != b[id].gear.size():
			return false
	return a.size() == b.size()


func _test_captain_leaves() -> void:
	var id: String = _company.crew_of("p0")
	_check(_do("p0", "crew_leave") and int(_company.crews[id].members.p1.rank) == 0, "the officer becomes captain")
	_check(_do("p1", "crew_rank", "p2", 0) and int(_company.crews[id].members.p1.rank) == 1 and int(_company.crews[id].members.p2.rank) == 0, "a crew can be handed over, and has one captain")
	_check(_do("p1", "crew_leave") and _do("p3", "crew_leave"), "others leave")
	_check(not _do("p2", "crew_leave"), "the last one does not walk away from a full store")
	_company.crews[id].goods.clear()
	_company.crews[id].gear.clear()
	_company.crews[id].credits = 0
	var ended := []
	_company.crew_ended.connect(func(gone: String) -> void: ended.append(gone))
	_check(_do("p2", "crew_leave") and _company.crews.is_empty() and ended == [id], "an empty crew is gone")
