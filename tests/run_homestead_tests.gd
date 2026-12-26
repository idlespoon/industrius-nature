extends SceneTree

## Farming, cooking, digging and the catalog, on the server side of the real galaxy.

const Data = preload("res://game/quests/homestead.gd")

var _failures := 0
var _journal: Node
var _home: Node
var _player: Node3D
var _cid := "farmer"


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", what)


func _run() -> void:
	_journal = root.get_node("Journal")
	_home = _journal.homestead
	var Crafting: GDScript = load("res://game/quests/crafting.gd")
	var catalog: Object = Items.catalog()
	var icons := root.get_node("IconRegistry")
	for data: Dictionary in Data.items():
		_check(catalog.has_def(data.id) and icons.has_icon(data.icon_id), "item %s with icon %s" % [data.id, data.icon_id])
	for meal: String in Data.MEALS:
		var worth := 0
		for id: String in Data.MEALS[meal]["in"]:
			worth += int(Crafting.VALUES[id]) * int(Data.MEALS[meal]["in"][id])
		_check(int(Crafting.VALUES["meal_" + meal]) > worth, "%s is worth more than what is in it (%d)" % [meal, worth])
	for row: Array in Data.furniture():
		_check(str(row[3]).begins_with("make:") or not DirAccess.dir_exists_absolute("res://assets/scifi_runtime") or ResourceLoader.exists(row[3]), "model of %s" % row[0])
	for set_id: String in Data.SETS:
		for id: String in Data.members(set_id):
			_check(not Data.entry_name(set_id, id).is_empty() and not Data.entry_text(set_id, id).is_empty(), "%s %s has a page" % [set_id, id])
		for entry: Array in Data.SETS[set_id].reward.items:
			_check(catalog.has_def(entry[0]), "%s pays a real item %s" % [set_id, entry[0]])

	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 60:
		await physics_frame
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.owner_peer_id = 4
	_player.character_id = _cid
	current_scene.add_child(_player)
	_player.set_physics_process(false)
	_player.set_process(false)
	_journal.set_process(false)
	_home.set_process(false)
	root.get_node("Fleet").create_ship(_cid, "Test ship")
	await physics_frame
	_test_field()
	_test_picking()
	_test_planter()
	_test_cooking()
	_test_digging()
	_test_catalog()
	_test_full_bag()
	_test_taken_down()
	_test_saving()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _state() -> Dictionary:
	return _journal.state_of(_cid)


func _press(words: String) -> bool:
	for choice: Dictionary in _journal.last_shown.get("choices", []):
		if str(choice.label).begins_with(words):
			_journal.pick(_player, choice.id)
			return true
	return false


func _thing(kind: String, site: String) -> Node3D:
	for id: String in _home.things:
		if _home.things[id].kind == kind and id.contains(site):
			return _home.things[id]
	return null


func _test_field() -> void:
	for crop: String in Data.CROPS:
		var site := str(Data.CROPS[crop].site)
		var rows: Array = _home.field.get(site, [])
		var count := {"plant": 0, "dig": 0, "pot": 0}
		for row: Array in rows:
			count[row[0]] += 1
		print("%s: %s %s" % [site, count, rows.map(func(r: Array) -> Vector3: return ((r[3] as Vector3) - _journal.Galaxy.SITES[site].at).snapped(Vector3.ONE))])
		_check(count.plant >= 5 and count.dig == 3 and count.pot == 1, "%s has plants, buried things and a pot: %s" % [site, count])


func _test_picking() -> void:
	var plant := _thing("plant", "industria")
	_player.global_position = plant.global_position
	plant.apply_interact_for_test(4, plant.global_position)
	var got: int = _journal.held(_player, "sunroot")
	_check(got >= 1 and _journal.held(_player, "seed_sunroot") >= 1, "a wild plant gives food and seeds")
	_check(_state().catalog.has("greens:sunroot"), "and is recorded")
	plant.apply_interact_for_test(4, plant.global_position)
	_check(_journal.held(_player, "sunroot") == got, "not twice")
	_check(not plant.apply_interact_for_test(4, plant.global_position + Vector3(9, 0, 0)), "not from far away")
	_home.now_override = _home.now() + Data.REGROW + 1
	plant.apply_interact_for_test(4, plant.global_position)
	_check(_journal.held(_player, "sunroot") > got, "it grows back")


func _test_planter() -> void:
	var ship: Dictionary = root.get_node("Fleet").ship_of(_cid)
	var planter: Node3D = root.get_node("Construction").furnish(_cid, "planter", root.get_node("Fleet").origin(ship) + Vector3(5.25, 0, 5.5), 270)
	_check(planter != null, "the ship has a planter")
	if planter == null:
		return
	_player.global_position = planter.global_position + Vector3(0, 0, 1)
	var build: Node = root.get_node("Construction")
	var id := str(planter.entity_id)
	planter.worked_unix = int(Time.get_unix_time_from_system()) - 1300
	build.handle_interact(planter, 4, false)
	var seeds: int = _journal.held(_player, "seed_sunroot")
	_check(_press("Plant Sunroot"), "seeds can be planted: %s" % [_journal.last_shown])
	_check(_home.crops.has(id) and _journal.held(_player, "seed_sunroot") == seeds - 1, "one seed is used")
	_check(_journal.held(_player, "ration_pack") >= 2, "the finished rations are not lost")
	_check(not _press("Harvest"), "it is not ripe at once")
	_home.pick(_player, "hs:" + id, "harvest", "")
	_check(_home.crops.has(id), "and cannot be tricked")
	_check(_press("Water"), "it can be watered")
	_check(not _press("Water"), "once")
	_home.now_override = _home.now() + int(8 * 60 * 0.8) - 5
	build.handle_interact(planter, 4, false)
	_check(not _press("Harvest"), "not before its time")
	_home.now_override += 10
	var before: int = _journal.held(_player, "sunroot")
	seeds = _journal.held(_player, "seed_sunroot")
	build.handle_interact(planter, 4, false)
	_check(_press("Harvest"), "watering makes it ready a fifth sooner")
	_check(_journal.held(_player, "sunroot") - before in [3, 4, 5] and _journal.held(_player, "seed_sunroot") > seeds and not _home.crops.has(id), "a harvest brings food and its seed back")
	# Somebody else may water, and nothing more.
	_journal.pick(_player, "jn|hs:%s|plant|sunroot" % id)
	var owner: String = planter.owner_character_id
	planter.owner_character_id = "neighbour"
	planter.permission_mode = "PRIVATE"
	_home.now_override += 9000
	if not planter.can_modify(_cid):
		_home.pick(_player, "hs:" + id, "harvest", "")
		_home.pick(_player, "hs:" + id, "clear", "")
		_check(_home.crops.has(id), "a stranger cannot take the harvest")
	planter.owner_character_id = owner
	_check(_home.crops.has(id), "planted again")


func _test_cooking() -> void:
	var pot := _thing("pot", "industria")
	_player.global_position = pot.global_position + Vector3(0, 0, 1)
	for id: String in Data.CROPS:
		_journal.spend(_player, id, _journal.held(_player, id))
	pot.apply_interact_for_test(4, _player.global_position)
	_check(not _press("Cook"), "nothing comes from nothing")
	_journal.give(_player, "sunroot", 4)
	_journal.give(_player, "ashbean", 4)
	pot.apply_interact_for_test(4, _player.global_position)
	_check(_press("Cook Ash and Sunroot Stew"), "a stew can be cooked: %s" % [_journal.last_shown])
	_check(_journal.held(_player, "sunroot") == 2 and _journal.held(_player, "ashbean") == 2 and _journal.held(_player, "meal_ash_stew") == 1, "for its price")
	var health: Object = _player._health
	var most: float = health.max_health
	_check(_journal.use_item(_player, "meal_ash_stew"), "and eaten")
	_check(is_equal_approx(health.max_health, most + 40.0) and _home.meal_in(_state()) == "ash_stew", "it fills: %s to %s" % [most, health.max_health])
	_check(not _journal.use_item(_player, "meal_ash_stew"), "only once")
	_journal.give(_player, "meal_rime_tart", 1)
	_journal.use_item(_player, "meal_rime_tart")
	_check(is_equal_approx(health.max_health, most) and _player.get_node("Kit").max_shield >= 30.0, "a new meal takes the place of the old one")
	_home.now_override += Data.MEAL_MINUTES * 60 + 1
	_home.step()
	_check(_home.meal_in(_state()).is_empty() and _player.get_node("Kit").mod("shield") == 0.0, "and wears off")


func _test_digging() -> void:
	var site := "industria"
	for i in 3:
		var hole: Node3D = _home.things["dig_%s_%d" % [site, i]]
		_player.global_position = hole.global_position
		hole.apply_interact_for_test(4, hole.global_position)
	for relic: String in Data.relics_of(site):
		_check(_player.inventory.count_def(relic) == 1 or not get_nodes_in_group("world_item").is_empty(), relic + " was found")
	_check(_state().sets.has("relics_industria"), "all relics of a world pay once")
	_home.now_override += Data.SETTLE + 1
	var hole: Node3D = _home.things["dig_industria_0"]
	hole.apply_interact_for_test(4, hole.global_position)
	_check(_journal.held(_player, "fossil_shard") >= 2 and _player.inventory.count_def("relic_grazer") <= 1, "later there are only shards")
	var def: Dictionary = root.get_node("BuildingRegistry").get_def("relic_grazer_shown")
	_check(def.get("costs", []).any(func(c: Dictionary) -> bool: return c.def_id == "relic_grazer" and c.qty == 1) and def.category == "trophies", "a relic can stand on a shelf")


func _test_catalog() -> void:
	var state := _state()
	var plant := _thing("plant", "cinder")
	_player.global_position = plant.global_position + Vector3(4, 0, 0)
	_journal._scan_at.clear()
	var echoes: Array = _journal.scan(_player)
	_check(state.catalog.has("greens:ashbean") and echoes.any(func(e: Dictionary) -> bool: return e.label == "Ashbean"), "a pulse records and shows plants")
	_journal._scan_at.clear()
	_player.global_position = _journal.spots.cin_rim.global_position
	_journal.scan(_player)
	_check(state.catalog.has("buildings:cin_rim"), "and places")
	var xp: int = _player.xp
	_check(_home.record(_player, [["beasts", "skitter"], ["beasts", "skitter"], ["beasts", "nobody"], ["beasts", "watcher"]]) == 1 and _player.xp > xp, "only real and new things count")
	_home.record(_player, Data.SETS.beasts.of.map(func(id: String) -> Array: return ["beasts", id]))
	_check(state.sets.has("beasts"), "a full page pays")
	xp = _player.xp
	_home.record(_player, Data.SETS.beasts.of.map(func(id: String) -> Array: return ["beasts", id]))
	_check(_player.xp == xp, "once")


func _test_saving() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_home.snapshot()))
	var crops: Dictionary = _home.crops.duplicate(true)
	_home.restore(saved)
	var grows: String = crops.keys()[0]
	_check(crops.size() == 1 and str(crops.values()[0].crop) == "sunroot" and _home.crops == crops, "crops survive a restart: %s %s" % [crops, _home.crops])
	_check(_home.ripeness(grows) >= 1.0, "and grew on while the server was off")
	_home.restore({"bldg_999": {"crop": "sunroot", "at": 1}})
	_check(_home.crops.is_empty(), "a crop without its planter is gone, because the number is used again")
	_home.restore({"x": 4, "y": {"crop": "gone"}, "z": []})
	_check(_home.crops.is_empty(), "a damaged save does no harm")
	var blob: Dictionary = JSON.parse_string(JSON.stringify(_player.to_persist_blob()))
	var before: Dictionary = _state().duplicate(true)
	_journal.states.clear()
	_player.apply_persist_blob(blob)
	for key in ["catalog", "sets"]:
		_check(_state()[key].size() == before[key].size() and not before[key].is_empty(), key + " survives saving")
	_check(_state().garden.size() == before.garden.size() and _state().garden.has("dig_cinder_1"), "and so does what was dug up")


func _fill_bag() -> void:
	for i in 200:
		if _player.inventory.add_or_stack(Items.catalog().make_instance("ration_pack", Items.catalog().get_def("ration_pack").max_stack)) != null:
			return


func _planter(def_id := "planter") -> Node3D:
	var fleet := root.get_node("Fleet")
	return root.get_node("Construction").furnish(_cid, def_id, fleet.origin(fleet.ship_of(_cid)) + Vector3(5.25, 0, 5.5), 270)


## Nothing is lost when the bag is full, and nothing lands on the floor while the case has room.
func _test_full_bag() -> void:
	var planter := _planter()
	var id := str(planter.entity_id)
	_player.global_position = planter.global_position + Vector3(0, 0, 1)
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_state()["case"] = {}
	_journal.give(_player, "seed_rimeberry", 1)
	_home.pick(_player, "hs:" + id, "plant", "rimeberry")
	_check(_home.crops.has(id), "planted for the full bag")
	_fill_bag()
	_home.now_override += 14 * 60
	_home.pick(_player, "hs:" + id, "harvest", "")
	_check(int(_state().case.get("rimeberry", 0)) >= 3 and int(_state().case.get("seed_rimeberry", 0)) >= 1, "a harvest with a full bag goes into the case: %s" % [_state().case])
	# A relic needs room, and can be found again when it was lost.
	var hole: Node3D = _home.things["dig_cinder_1"]
	_player.global_position = hole.global_position
	hole.apply_interact_for_test(4, hole.global_position)
	_check(_home.rests(_state(), "dig_cinder_1") == 0 and not _state().catalog.has("relics:relic_mine"), "a relic waits until there is room for it")
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	hole.apply_interact_for_test(4, hole.global_position)
	_check(_player.inventory.count_def("relic_mine") == 1, "then it can be dug up")
	_home.now_override += Data.SETTLE + 1
	hole.apply_interact_for_test(4, hole.global_position)
	_check(_player.inventory.count_def("relic_mine") == 1 and _journal.held(_player, "fossil_shard") > 0, "who has it finds shards")
	_player.inventory.consume_def("relic_mine", 1)
	_home.now_override += Data.SETTLE + 1
	hole.apply_interact_for_test(4, hole.global_position)
	_check(_player.inventory.count_def("relic_mine") == 1, "who lost it finds it again")


func _test_taken_down() -> void:
	var build: Node = root.get_node("Construction")
	var planter := _planter()
	var id := str(planter.entity_id)
	_player.global_position = planter.global_position + Vector3(0, 0, 1)
	_state()["case"] = {}
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_journal.give(_player, "seed_nightcap", 1)
	_home.pick(_player, "hs:" + id, "plant", "nightcap")
	_check(_home.crops.has(id) and _journal.held(_player, "seed_nightcap") == 0, "planted")
	var done: Dictionary = build.pickup_local(4, id, "down-1")
	_check(bool(done.ok) and not _home.crops.has(id) and _journal.held(_player, "seed_nightcap") == 1 and _journal.held(_player, "nightcap") == 0, "taking a planter down gives the seed back: %s" % done)
	planter = _planter()
	id = str(planter.entity_id)
	_home.pick(_player, "hs:" + id, "plant", "nightcap")
	_home.now_override += 9000
	done = build.dismantle_local(4, id, "down-2")
	_check(bool(done.ok) and _journal.held(_player, "nightcap") >= 3 and _journal.held(_player, "seed_nightcap") == 1, "and a ripe crop comes with it")
	# A relic on show comes back whole.
	var shown := _planter("relic_mine_shown")
	build.pickup_local(4, str(shown.entity_id), "down-3")
	_check(_player.inventory.count_def("relic_mine") == 1, "a trophy gives its relic back")
