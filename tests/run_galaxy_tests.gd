extends SceneTree

## Rules of ships, travel and space combat, without a network.

var failed := 0
var checks := 0
var fleet: Node
const Galaxy = preload("res://game/galaxy.gd")
const Market = preload("res://game/market.gd")


class World extends Node3D:
	var hold: Node3D

	func cargo_hold(_slot: int) -> Node3D:
		return hold

	func pad_exit(_site: String, _pad: int) -> Dictionary:
		return {"position": Vector3.ZERO, "yaw": 0.0}


var part := 0
var parts := 1

## Only what fails is printed: there are thousands of checks, and every line is written to the disk by itself.
func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL " + what)


func _run_ship(data: Dictionary, seconds: float) -> void:
	for _i in int(seconds * 30.0):
		fleet.step_ship(data, 1.0 / 30.0)


func _initialize() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	# -- rest is everything but the autopilot, -- 2/8 flies every eighth system from the second on: parts that can run side by side.
	var words := OS.get_cmdline_user_args()
	var rest := words.is_empty() or words[0] == "rest"
	if not rest:
		part = int(words[0].get_slice("/", 0)) - 1
		parts = int(words[0].get_slice("/", 1))
	if rest:
		_galaxy()
	var world := World.new()
	root.add_child(world)
	world.hold = load("res://scenes/interact/storage_container.tscn").instantiate()
	world.add_child(world.hold)
	fleet.start(world)
	fleet.set_physics_process(false)
	_travel()
	if rest:
		for work: Callable in [_combat.bind(world), _signals, _raiders, _clock, _saving, _building, _homes, _market]:
			if words.size() > 1 and not words.has(str(work.get_method())):
				continue
			var began := Time.get_ticks_msec()
			work.call()
			printerr("%s took %d ms" % [work.get_method(), Time.get_ticks_msec() - began]) # printed at once, also when it stops later
	if not words.has("rest"):
		_autopilot()
	fleet.stop()
	print("%d checks" % checks)
	print("OK" if failed == 0 else "FAIL %d checks" % failed)
	quit(1 if failed else 0)


func _galaxy() -> void:
	var seen := []
	for system: String in Galaxy.SYSTEMS:
		_check(Galaxy.SYSTEM_ORDER.has(system), system + " is in the system order")
		for id: String in Galaxy.SYSTEMS[system].bodies:
			var site := str(Galaxy.SYSTEMS[system].bodies[id].get("site", ""))
			if not site.is_empty():
				seen.append(site)
				_check(Galaxy.SITES.has(site) and str(Galaxy.SITES[site].system) == system, "%s leads to a real landing site" % id)
				_check(Galaxy.is_wild(site) or Galaxy.PLAY_BOUNDS.has_point(Galaxy.SITES[site].at) and Galaxy.site_at(Galaxy.SITES[site].at) == site, site + " is inside the world")
	_check(seen.size() == Galaxy.SITES.size(), "every landing site can be flown to")
	for slot in [0, 7, Galaxy.SHIP_SLOTS - 1]:
		_check(Galaxy.ship_slot_at(Galaxy.ship_origin(slot) + Vector3(3, 1, 9)) == slot, "deck of slot %d belongs to it" % slot)
	_check(Galaxy.jump_cost("halcyon", "kestrel") < Galaxy.MAX_FUEL, "a full tank reaches the next star")


func _travel() -> void:
	var data: Dictionary = fleet.create_ship("ann", "Test One")
	_check(fleet.is_at(data, Galaxy.HOME_SITE), "a new ship is at home")
	fleet._order(data, "launch", "")
	_run_ship(data, fleet.LAUNCH_SEC + 0.5)
	_check(data.mode == fleet.FLYING, "it launches into orbit")
	var other: Dictionary = fleet.create_ship("ben", "Test Two")
	_check(int(other.pad) != -1 and other.slot != data.slot, "a second ship has its own berth")
	var fuel := float(data.fuel)
	fleet._order(data, "jump", "kestrel")
	_run_ship(data, 7.0)
	_check(data.system == "kestrel" and is_equal_approx(float(data.fuel), fuel - Galaxy.jump_cost("halcyon", "kestrel")), "a jump moves the ship and burns fuel")
	data.fuel = 0.0
	fleet._order(data, "jump", "vesper")
	_check(data.mode == fleet.FLYING and data.system == "kestrel", "an empty tank does not jump")
	fleet._order(data, "land", "")
	_check(data.mode == fleet.FLYING, "it cannot land from far away")
	fleet._order(data, "course", "rustfall")
	for _i in 60:
		if fleet.landable(data) == "rustfall":
			break
		_run_ship(data, 1.0)
	_check(fleet.landable(data) == "rustfall", "the autopilot arrives")
	fleet._order(data, "land", "")
	_run_ship(data, fleet.LAND_SEC + 0.5)
	_check(fleet.is_at(data, "rustfall"), "it arrives")


func _combat(world: World) -> void:
	var data: Dictionary = fleet.ship_of("ann")
	var mined := []
	fleet.combat.rock_mined.connect(func(slot: int, _system: String, def_id: String, qty: int) -> void: mined.append([slot, def_id, qty]))
	fleet.combat._hurt_rock("kestrel", 0, 9999.0, data)
	_check(mined.size() == 1 and not fleet.combat.rock_there("kestrel", 0), "a rock breaks once and reports it")
	_check(world.hold.inventory.count_def(mined[0][1]) == mined[0][2] if world.hold.inventory.has_method("count_def") else true, "the ore lands in the hold")
	fleet._order(data, "launch", "")
	_run_ship(data, fleet.LAUNCH_SEC + 0.5)
	fleet.damage_ship(data, 30.0)
	_check(float(data.shield) < fleet.max_shield(data) and float(data.hp) == fleet.max_hp(data), "shields take the first hits")
	fleet.damage_ship(data, 9999.0)
	_check(fleet.is_at(data, str(data.site)) and float(data.hp) > 0.0, "a wrecked ship is towed to a safe place")


## Raiders must be able to hit a ship that sits still, but not finish it before its pilot can react.
func _raiders() -> void:
	var seconds := []
	for raid in 6:
		fleet.combat._rng.seed = 100 + raid
		fleet.combat.raiders.clear()
		var data: Dictionary = fleet.ship_of("ann")
		var kept := data.duplicate(true)
		data.merge({"mode": "flying", "system": "kestrel", "pos": Vector3(0, 0, 2000), "speed": 20.0, "hull_id": "wayfarer", "upgrades": {}, "crew": {}, "hp": 100.0, "shield": 60.0}, true)
		for side in [-1.0, 1.0]:
			fleet.combat.spawn_raider("kestrel", (data.pos as Vector3) + Vector3(side * 420.0, 120.0, -320.0))
		var time := 0.0
		while time < 180.0 and str(data.mode) == "flying" and float(data.hp) > 12.0:
			for id: int in fleet.combat.raiders.keys():
				fleet.combat._step_raider(id, fleet.combat.raiders[id], 1.0 / 60.0)
			data.shield = minf(60.0, float(data.shield) + 2.5 / 60.0)
			time += 1.0 / 60.0
		seconds.append(roundi(time))
		data.merge(kept, true)
	fleet.combat.raiders.clear()
	seconds.sort()
	_check(seconds[0] >= 20 and seconds[5] < 120, "two raiders wear a still ship down in %s seconds" % [seconds])


## A friend whose computer is ten minutes slow must see the same market and contracts as the server.
func _clock() -> void:
	var clock := preload("res://game/clock.gd")
	var here := Time.get_unix_time_from_system()
	fleet._receive_clock(here + 600.0)
	_check(absf(clock.now() - here - 600.0) < 1.0, "a client follows the server's time")
	_check(preload("res://game/market.gd").bucket_now() == int(clock.now()) / preload("res://game/market.gd").DRIFT_SECONDS, "market prices use the shared time")
	clock.reset()
	_check(absf(clock.now() - Time.get_unix_time_from_system()) < 1.0, "a host uses its own time")


func _signals() -> void:
	var data: Dictionary = fleet.ship_of("ann")
	if str(data.mode) != fleet.FLYING:
		fleet._order(data, "launch", "")
		_run_ship(data, fleet.LAUNCH_SEC + 0.5)
	var signals: Node = fleet.signals
	signals.step(0.1)
	_check(signals.open_to(data).size() == signals.PER_SYSTEM + 1, "every system has signals and one lost ship")
	data.cargo = {}
	data.pos = Vector3(0, 3000, 0)
	_check(not fleet._order(data, "salvage", "").is_empty(), "the drone needs something in reach")
	var id: String = signals.add(str(data.system), "wreck", data.pos + Vector3(0, 0, -200))
	data.speed = 200.0
	_check(not fleet._order(data, "salvage", "").is_empty(), "the drone needs a slow ship")
	data.speed = 0.0
	_check(fleet._order(data, "salvage", "").is_empty() and data.has("work"), "the drone goes out")
	for i in 80:
		signals.step(0.1)
	_check(not signals.found.has(id) and not data.has("work") and Market.freight_used(data.cargo) > 0, "a wreck gives freight and is gone")
	data.pos = signals.LOST[str(data.system)].at * Galaxy.WIDE + Vector3(0, 0, 150)
	fleet._order(data, "salvage", "")
	for i in 100:
		signals.step(0.1)
	_check(data.logs == [str(data.system)] and int(data.cargo.get("relics", 0)) == 1, "a lost ship gives its log")
	_check(not fleet._order(data, "salvage", "").is_empty(), "a log is recovered once")
	id = signals.add(str(data.system), "wreck", data.pos + Vector3(0, 900, 0))
	data.pos += Vector3(0, 900, 100)
	fleet._order(data, "salvage", "")
	data.pos += Vector3(0, 500, 0)
	signals.step(0.1)
	_check(not data.has("work") and signals.found.has(id), "leaving calls the drone back")
	data.cargo = {}


func _saving() -> void:
	var data: Dictionary = fleet.ship_of("ann")
	data.fuel = 42.0
	data.hull_id = "drover"
	var saved: Array = JSON.parse_string(JSON.stringify(fleet.snapshots()))
	fleet.ships.clear()
	fleet.restore(saved)
	var back: Dictionary = fleet.ship_of("ann")
	_check(fleet.ships.size() == 2 and is_equal_approx(float(back.fuel), 42.0) and back.hull_id == "drover" and back.slot == data.slot, "ships survive a save")
	_check(back.logs == data.logs and back.logs.size() == 1, "recovered logs are saved")
	fleet.restore([{"slot": "x"}, 5, {"slot": 3, "hull_id": "nope", "site": "gone"}])
	_check(fleet.ships.size() <= 1, "damaged saves do not break the server")
	fleet.restore(saved)


## The autopilot finds its way between any two places of a system, planets in the way or not.
func _autopilot() -> void:
	var data: Dictionary = fleet.ship_of("ann")
	var all: Array = Galaxy.SYSTEMS.keys()
	for i in range(part, all.size(), parts):
		var system: String = all[i]
		var ids: Array = Galaxy.SYSTEMS[system].bodies.keys()
		for from: String in ids:
			for to: String in ids:
				if from == to:
					continue
				data.system = system
				data.mode = fleet.FLYING
				var start: Vector3 = Galaxy.SYSTEMS[system].bodies[from].at
				# From the far side, so that the first planet is always in the way.
				data.pos = start + (start - Galaxy.orbit_point(system, to, 0)).normalized() * (float(Galaxy.SYSTEMS[system].bodies[from].radius) + 60.0)
				data.rot = Quaternion.IDENTITY
				data.speed = 0.0
				data.course = to
				var ticks := 0
				while not str(data.course).is_empty() and ticks < 60 * 330:
					fleet._fly(data, 1.0 / 60.0)
					ticks += 1
				_check(str(data.course).is_empty(), "autopilot flies from %s to %s in %d s" % [from, to, ticks / 60])
				# Afterwards it stays, looks at the place, and may hold or land there.
				for tick in 60 * 9:
					fleet._fly(data, 1.0 / 60.0)
				var place: Dictionary = Galaxy.SYSTEMS[system].bodies[to]
				var nose := ((data.rot as Quaternion) * Vector3.FORWARD).angle_to((place.at as Vector3) - (data.pos as Vector3))
				_check(float(data.speed) == 0.0 and nose < 0.02, "at %s it stands still and looks at it, off by %.3f" % [to, nose])
				_check(str(place.get("site", "")).is_empty() or fleet.landable(data) == to, "and %s can be entered from there, found '%s', %d m away, site %s" % [to, fleet.landable(data), (data.pos as Vector3).distance_to(place.at), place.get("site", "")])
	data.mode = fleet.DOCKED


func _homes() -> void:
	var homes: Node = fleet.homes
	homes.restore([
		{"index": 0, "owner": "ann", "owner_name": "Ann", "site": "cinder", "size": 0, "trim": 2, "open": true},
		{"index": 9.0, "owner": "bob", "owner_name": "Bob", "site": "cinder", "size": 9, "trim": 99},
		{"index": 9, "owner": "eve", "site": "cinder"}, {"index": 3, "site": "nowhere"}, {"index": -1, "site": "cinder"}, "junk",
	])
	_check(homes.homes.size() == 2 and str(homes.homes[9].owner) == "bob", "broken home records are dropped")
	_check(int(homes.homes[9].size) == homes.SIZES.size() - 1 and not homes.homes[9].open, "a home record is kept in range")
	for index in homes.LIMIT:
		homes.homes[index] = {"index": index, "owner": "x%d" % index, "site": Galaxy.placed.keys()[index % Galaxy.placed.size()], "size": 2, "open": false}
	for index: int in homes.homes:
		var at: Vector3 = homes.inside_point(index)
		if homes.index_at(at) != index or Galaxy.site_at(at) != str(homes.homes[index].site) or not Galaxy.PLAY_BOUNDS.has_point(at) or Galaxy.ship_slot_at(at) >= 0:
			_check(false, "home %d has a place of its own" % index)
	homes.restore([{"index": 0, "owner": "ann", "owner_name": "Ann", "site": "cinder", "size": 0, "trim": 2, "open": true}])
	var middle: Vector3 = homes.origin(0) + Vector3(0, 0.5, -7)
	var chair := {"role": "decor", "size": Vector3.ONE}
	_check(fleet.build_zone(middle, []).get("pads", []).size() > 0 and fleet.build_problem(chair, middle).is_empty(), "furniture is allowed at home")
	_check(not fleet.build_problem({"role": "wall", "size": Vector3.ONE}, middle).is_empty(), "walls are refused at home")
	_check(not fleet.build_problem(chair, homes.origin(0) + Vector3(0, 0.5, -1.5)).is_empty(), "the entrance stays clear")
	_check(not fleet.build_problem(chair, homes.origin(0) + Vector3(9, 0.5, -7)).is_empty(), "a studio ends at its walls")
	_check(not fleet.build_zone(homes.origin(5) + Vector3(0, 0.5, -7), []).get("problem", "").is_empty(), "nothing can be built where no home is")
	_check(fleet.guest_problem("ann", middle).is_empty() and not fleet.guest_problem("bob", middle).is_empty(), "only the owner furnishes a home")
	_check(fleet.place_owner(middle) == "ann" and fleet.place_owner(Vector3(0, 2, 0)).is_empty(), "a home knows whose it is")
	var saved: Array = JSON.parse_string(JSON.stringify(homes.snapshots()))
	homes.restore(saved)
	_check(str(homes.home_of("ann", "cinder").owner_name) == "Ann" and int(homes.homes[0].trim) == 2 and homes.homes[0].open, "a home is saved whole")
	_check(homes.home_of("ann", "industria").is_empty(), "a home belongs to one world")


func _market() -> void:
	var market = load("res://game/market.gd")
	for id: String in market.GOODS:
		var good: Dictionary = market.GOODS[id]
		for site: String in good.home + good.wants:
			_check(Galaxy.SITES.has(site), "%s trades with a real place" % id)
		_check(market.sell_price(market.price(good.wants[0], id, 7)) > market.price(good.home[0], id, 7), "%s pays when carried" % id)
		_check(market.sell_price(market.price(good.home[0], id, 7)) < market.price(good.home[0], id, 7), "%s cannot be flipped on the spot" % id)
	for id: String in market.SUPPLIES:
		_check(Items.catalog().get_def(id) != null and market.supply_sell_price(id) <= int(market.SUPPLIES[id]), "%s is a real supply" % id)
	for id: String in Galaxy.HULLS:
		_check(market.FREIGHT.has(id), "%s has freight room" % id)
	var data: Dictionary = fleet.ship_of("ann")
	var economy: Node = root.get_node("Economy")
	data.hull_id = "wayfarer"
	data.hulls = ["wayfarer"]
	economy.set_credits(7, 300)
	_check(fleet._yard_order(7, data, "upgrade", "engine").contains("level 1"), "an upgrade can be bought")
	_check(economy.credits_of(7) == 80, "it costs its price")
	_check(fleet._yard_order(7, data, "hull", "drover").contains("Not enough"), "a hull needs its price")
	economy.set_credits(7, 1000)
	fleet._yard_order(7, data, "hull", "drover")
	_check(data.hull_id == "drover" and economy.credits_of(7) == 100, "a hull can be bought")
	fleet._yard_order(7, data, "hull", "wayfarer")
	fleet._yard_order(7, data, "hull", "drover")
	_check(data.hull_id == "drover" and economy.credits_of(7) == 100, "a bought hull stays yours")
	fleet._yard_order(7, data, "paint", "1")
	_check(int(data.paint) == 1, "paint is applied")
	_check(fleet._yard_order(7, data, "paint", "77").contains("Unknown"), "a made-up finish is refused")
	# Crew: one for each job, as many as the hull has berths, and only where they live.
	var crew = fleet.Crew
	for id: String in crew.PEOPLE:
		_check(Galaxy.SITES.has(crew.PEOPLE[id].site) and crew.ROLES.has(crew.PEOPLE[id].role) and ResourceLoader.exists("res://assets/scifi_runtime/worlds/people/%s.gltf" % crew.PEOPLE[id].look), "%s can be hired" % id)
	for hull: String in Galaxy.HULLS:
		_check(crew.BERTHS.has(hull), "%s has berths" % hull)
	var buyer := Node3D.new()
	buyer.set_script(load("res://tests/run_construction_tests.gd").Actor)
	buyer.owner_peer_id = 7
	economy.set_credits(7, 2000)
	data.hull_id = "drover"
	var fast: float = fleet.top_speed(data)
	_check(fleet._market_order(buyer, data, "industria", "crew_hire", "juno", 1).contains("not here"), "crew is hired where they live")
	_check(fleet._market_order(buyer, data, "rustfall", "crew_hire", "juno", 1).contains("aboard") and economy.credits_of(7) == 1720, "a pilot can be hired")
	_check(fleet.top_speed(data) > fast and fleet.jump_cost(data, "kestrel") < Galaxy.jump_cost("halcyon", "kestrel"), "a pilot flies faster and saves fuel")
	fleet._market_order(buyer, data, "glowmire", "crew_hire", "vesna", 1)
	_check(crew.aboard(data) == (["juno"] as Array[String]), "two pilots do not share a seat")
	fleet._market_order(buyer, data, "glowmire", "crew_move", "vesna", 1)
	_check(crew.aboard(data) == (["vesna"] as Array[String]), "calling one pilot sends the other ashore")
	fleet._market_order(buyer, data, "tidewater", "crew_hire", "osric", 1)
	_check(crew.aboard(data).size() == 2 and fleet.freight_room(data) == 150, "a quartermaster finds room, %d" % fleet.freight_room(data))
	_check(fleet._market_order(buyer, data, "industria", "crew_hire", "wren", 1).contains("berth"), "a drover has two berths")
	data.cargo["water_ice"] = 140
	_check(fleet._market_order(buyer, data, "tidewater", "crew_move", "osric", 1).contains("fit") and crew.aboard(data).has("osric"), "the quartermaster stays while the freight needs it")
	data.cargo.erase("water_ice")
	data.hull_id = "wayfarer"
	_check(crew.aboard(data).size() == 1, "a small hull takes one of them")
	data.hull_id = "drover"
	for id: String in market.GOODS:
		for bucket in 5:
			var here: int = market.price("industria", id, bucket)
			_check(market.sell_price(here, 0.03) < here, "%s cannot be flipped with a quartermaster" % id)
	buyer.free()
	# Illegal freight: seized with a fine, unless the patrol looks the other way.
	data.cargo["ghost_cores"] = 4
	data.cargo["rations"] = 3
	fleet.patrol_scan(data, 0.9)
	_check(int(data.cargo.get("ghost_cores", 0)) == 4, "a lucky ship keeps its freight")
	data.upgrades["hidden"] = 3
	fleet.patrol_scan(data, 0.06)
	_check(int(data.cargo.get("ghost_cores", 0)) == 4, "a hidden hold helps")
	data.upgrades.erase("hidden")
	fleet.patrol_scan(data, 0.06)
	_check(not data.cargo.has("ghost_cores") and int(data.cargo.rations) == 3, "a patrol takes only what is illegal")
	_check(market.contraband({"ghost_cores": 4}).fine == 160, "the fine is a quarter of the worth")
	data.cargo.erase("rations")
	data.cargo["biogel"] = 5
	var saved: Array = JSON.parse_string(JSON.stringify(fleet.snapshots()))
	fleet.restore(saved)
	data = fleet.ship_of("ann")
	_check(data.hull_id == "drover" and int(data.cargo.get("biogel", 0)) == 5 and int(data.paint) == 1 and data.hulls.has("drover") and fleet.upgrade(data, "engine") == 1, "the ship is saved whole")
	_check(data.crew.size() == 4 and crew.aboard(data).size() == 2, "the crew is saved")


func _building() -> void:
	var data: Dictionary = fleet.ship_of("ann")
	var inside: Vector3 = fleet.origin(data) + Vector3(0, 0.5, 0)
	_check(not fleet.build_zone(inside, []).is_empty(), "the bay accepts furniture")
	_check(not fleet.build_problem({"role": "wall", "size": Vector3.ONE}, inside).is_empty(), "walls are refused aboard")
	_check(fleet.build_problem({"role": "decor", "size": Vector3.ONE}, inside).is_empty(), "furniture is allowed aboard")
	_check(not fleet.build_problem({"role": "decor", "size": Vector3.ONE}, fleet.origin(data) + Vector3(0, 0.5, -14)).is_empty(), "the cockpit stays clear")
	var furnishings = load("res://game/furnishings.gd")
	for def: Dictionary in furnishings.definitions():
		var model := str(def.model)
		_check(model.begins_with("make:") or not DirAccess.dir_exists_absolute("res://assets/scifi_runtime/kit") or ResourceLoader.exists(model), "%s has a model" % def.id)
		if bool(def.ground):
			_check(not fleet.build_problem(def, inside).is_empty(), "%s stays on the ground" % def.id)
	var desk: Dictionary = root.get_node("BuildingRegistry").get_def("desk_small")
	_check(furnishings.costs(desk, 0) == desk.costs, "tier 1 finishes are free")
	_check(furnishings.costs(desk, 8).size() == desk.costs.size() + 1, "tier 3 finishes cost a circuit board")
	_check(furnishings.costs(desk, 99).size() == furnishings.costs(desk, 8).size(), "an unknown finish is clamped")
