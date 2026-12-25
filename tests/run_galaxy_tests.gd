extends SceneTree

## Rules of ships, travel and space combat, without a network.

var failed := 0
var fleet: Node
const Galaxy = preload("res://game/galaxy.gd")


class World extends Node3D:
	var hold: Node3D

	func cargo_hold(_slot: int) -> Node3D:
		return hold

	func pad_exit(_site: String, _pad: int) -> Dictionary:
		return {"position": Vector3.ZERO, "yaw": 0.0}


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failed += 1


func _run_ship(data: Dictionary, seconds: float) -> void:
	for _i in int(seconds * 30.0):
		fleet.step_ship(data, 1.0 / 30.0)


func _initialize() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	_galaxy()
	var world := World.new()
	root.add_child(world)
	world.hold = load("res://scenes/interact/storage_container.tscn").instantiate()
	world.add_child(world.hold)
	fleet.start(world)
	fleet.set_physics_process(false)
	_travel()
	_combat(world)
	_saving()
	_building()
	fleet.stop()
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
				_check(Galaxy.PLAY_BOUNDS.has_point(Galaxy.SITES[site].at) and Galaxy.site_at(Galaxy.SITES[site].at) == site, site + " is inside the world")
	_check(seen.size() == Galaxy.SITES.size(), "every landing site can be flown to")
	for slot in [0, 7, Galaxy.SHIP_SLOTS - 1]:
		_check(Galaxy.ship_slot_at(Galaxy.ship_origin(slot) + Vector3(3, 1, 9)) == slot, "deck of slot %d belongs to it" % slot)
	_check(Galaxy.jump_cost("halcyon", "kestrel") < Galaxy.MAX_FUEL, "a full tank reaches the next star")


func _travel() -> void:
	var data: Dictionary = fleet.create_ship("ann", "Test One")
	_check(data.mode == fleet.DOCKED and data.site == Galaxy.HOME_SITE, "a new ship is docked at home")
	fleet._order(data, "launch", "")
	_run_ship(data, 4.0)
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
	_run_ship(data, 5.0)
	_check(data.mode == fleet.DOCKED and data.site == "rustfall", "it lands")


func _combat(world: World) -> void:
	var data: Dictionary = fleet.ship_of("ann")
	var mined := []
	fleet.combat.rock_mined.connect(func(slot: int, _system: String, def_id: String, qty: int) -> void: mined.append([slot, def_id, qty]))
	fleet.combat._hurt_rock("kestrel", 0, 9999.0, data)
	_check(mined.size() == 1 and not fleet.combat.rock_there("kestrel", 0), "a rock breaks once and reports it")
	_check(world.hold.inventory.count_def(mined[0][1]) == mined[0][2] if world.hold.inventory.has_method("count_def") else true, "the ore lands in the hold")
	fleet._order(data, "launch", "")
	_run_ship(data, 4.0)
	fleet.damage_ship(data, 30.0)
	_check(float(data.shield) < fleet.max_shield(data) and float(data.hp) == fleet.max_hp(data), "shields take the first hits")
	fleet.damage_ship(data, 9999.0)
	_check(data.mode == fleet.DOCKED and float(data.hp) > 0.0, "a wrecked ship is towed to a dock")


func _saving() -> void:
	var data: Dictionary = fleet.ship_of("ann")
	data.fuel = 42.0
	data.hull_id = "drover"
	var saved: Array = JSON.parse_string(JSON.stringify(fleet.snapshots()))
	fleet.ships.clear()
	fleet.restore(saved)
	var back: Dictionary = fleet.ship_of("ann")
	_check(fleet.ships.size() == 2 and is_equal_approx(float(back.fuel), 42.0) and back.hull_id == "drover" and back.slot == data.slot, "ships survive a save")
	fleet.restore([{"slot": "x"}, 5, {"slot": 3, "hull_id": "nope", "site": "gone"}])
	_check(fleet.ships.size() <= 1, "damaged saves do not break the server")
	fleet.restore(saved)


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
