extends "res://tests/run_structure_tests.gd"

## Machines that work by themselves: power, water, what they make while nobody is there, orders, saving, and that
## no chain of buying, making and selling earns credits. Also on an uncharted world, in a build that has them.

const Works = preload("res://game/works.gd")
var Machines: GDScript # net/works.gd needs the autoloads, so it is loaded later
const Market = preload("res://game/market.gd")
const Strata = preload("res://game/strata.gd")
const Variety = preload("res://items/variety.gd")
const HOUR := 3600.0
const FIRST := ["generator", "well", "mine", "factory"] # one generator carries these


func _parts() -> void:
	Machines = load("res://net/works.gd")
	_rules()
	_feeding()
	_money()
	var site := "cinder"
	var wilds: Node = fleet.get("wilds")
	await _play(site)
	await _chain(Galaxy.HOME_SITE)
	if wilds != null:
		for id: String in Galaxy.SITES:
			if land._wild(id) and Strata.OIL in Strata.materials(id):
				site = id
				break
		wilds.open(site)
		for i in 1500:
			var node: Node = world.sites.get(site)
			if node != null and node.built:
				break
			await physics_frame
		await _play(site)
		await _chain(site)


func _unit(type: String, at: Vector3, rich := 1.0, ore := "iron_ore", owner := "ann") -> Dictionary:
	return {"type": type, "owner": owner, "site": "cinder", "at": at, "rich": rich, "ore": ore, "work": Works.blank(0.0)}


func _rules() -> void:
	var none := func(id: String) -> Dictionary: return Machines.recipe(id)
	# Without power nothing happens.
	var mine := _unit("mine", Vector3.ZERO)
	Works.advance([mine], HOUR, none)
	ok(mine.work.store.is_empty() and mine.work.state == "No power", "a mine without a generator stands still")
	# An hour with power.
	var generator := _unit("generator", Vector3(10, 0, 0))
	generator.work.fuel = 600.0
	mine = _unit("mine", Vector3.ZERO)
	Works.advance([mine, generator], HOUR, none)
	ok(absi(int(mine.work.store.get("iron_ore", 0)) - 40) <= 1, "an hour on the best ground: %s" % mine.work.store)
	ok(absf(float(generator.work.fuel) - (600.0 - 60.0 * Works.NEEDS.mine / Works.POWER)) < 0.5, "a small load burns less fuel, %.1f left" % generator.work.fuel)
	# The same in one go and in many small steps.
	var slow := _unit("mine", Vector3.ZERO, 0.6)
	var small := _unit("mine", Vector3.ZERO, 0.6)
	var one := _unit("generator", Vector3.ZERO)
	var two := _unit("generator", Vector3.ZERO)
	one.work.fuel = 100.0
	two.work.fuel = 100.0
	Works.advance([slow, one], 7.0 * HOUR, none)
	for i in 1680:
		Works.advance([small, two], (i + 1) * 15.0, none)
	ok(absi(Works.amount(slow.work.store) - Works.amount(small.work.store)) <= 1, "away or beside it, it makes the same: %d and %d" % [Works.amount(slow.work.store), Works.amount(small.work.store)])
	# It stops when the fuel is gone and when the store is full.
	ok(float(one.work.fuel) < 0.001 and slow.work.state == "No power" and absi(Works.amount(slow.work.store) - 120) <= 2, "100 minutes of fuel at a third of the load last 300 minutes: %s, %s" % [slow.work.store, slow.work.state])
	mine = _unit("mine", Vector3.ZERO)
	generator = _unit("generator", Vector3.ZERO)
	generator.work.fuel = Works.FUEL_ROOM
	Works.advance([mine, generator], 48.0 * HOUR, none)
	var left := float(generator.work.fuel)
	ok(Works.amount(mine.work.store) == Works.ROOM.mine and Works.idle(mine, none) == "Store is full", "a full store stops it, %s" % mine.work.store)
	Works.advance([mine, generator], 60.0 * HOUR, none)
	ok(is_equal_approx(left, float(generator.work.fuel)), "and nothing burns for it any more")
	# Too many machines for one generator.
	var crowd := [_unit("mine", Vector3.ZERO), _unit("mine", Vector3.ZERO), _unit("mine", Vector3.ZERO), _unit("mine", Vector3.ZERO), _unit("generator", Vector3.ZERO)]
	crowd[4].work.fuel = 2000.0
	Works.advance(crowd, HOUR, none)
	ok(crowd[0].work.state == "Low power" and absi(Works.amount(crowd[0].work.store) - 30) <= 1, "four mines share one generator: %d each, %s" % [Works.amount(crowd[0].work.store), crowd[0].work.state])
	# One generator carries the first set around an oil field.
	var need := 0.0
	for type: String in ["pumpjack", "gas_tap", "well", "refinery"]:
		need += float(Works.NEEDS[type])
	ok(need <= Works.POWER, "one generator carries a pump jack, a gas extractor, a well and a refinery")
	# Materials of a stopped order lie on top of the goods and are still there after a restart.
	var full: Dictionary = Works.clean({"at": 0.0, "store": {"iron_ore": 800.0}}, 1.0, func(_id: String) -> bool: return true)
	ok(int(full.store.iron_ore) == 800, "a store of 800 survives a restart, %s" % full.store)
	# A skill grows on new ground only.
	var teacher: Node = load("res://net/prospecting.gd").new()
	ok(teacher._teaches("ann", "scan iron_ore", Vector3.ZERO) and teacher._teaches("ann", "scan crude_oil", Vector3.ZERO), "two materials teach something each")
	ok(not teacher._teaches("ann", "scan iron_ore", Vector3(5, 0, 5)) and not teacher._teaches("ann", "scan crude_oil", Vector3.ZERO), "but not twice on the same ground")
	ok(teacher._teaches("ann", "scan iron_ore", Vector3(30, 0, 0)) and teacher._teaches("bob", "scan iron_ore", Vector3.ZERO), "new ground and other people do")
	teacher.free()
	# A factory works through its order and no further.
	var plant := _unit("factory", Vector3.ZERO)
	generator = _unit("generator", Vector3.ZERO)
	generator.work.fuel = 2000.0
	plant.work.recipe = "bench_iron_plate"
	plant.work.left = 20
	plant.work.inputs = {"iron_ingot": 30, "water": 40}
	Works.advance([plant, generator], 2.0 * HOUR, none)
	ok(int(plant.work.store.get("iron_plate", 0)) == 15 and int(plant.work.inputs.get("iron_ingot", 0)) == 0 and int(plant.work.inputs.water) == 25 and int(plant.work.left) == 5 and plant.work.state == "Missing materials", "a factory uses what it has: %s" % plant.work)
	# Who shares power.
	var far := _unit("mine", Vector3(200, 0, 0))
	var other := _unit("mine", Vector3(5, 0, 0), 1.0, "iron_ore", "bob")
	var close := _unit("mine", Vector3(59, 0, 0))
	var groups := Works.groups([_unit("generator", Vector3.ZERO), far, other, close])
	ok(groups.size() == 3 and groups.any(func(group: Array) -> bool: return group.size() == 2 and group.has(close)), "power reaches 60 metres and only machines of the same owner")
	# Damaged saves.
	var known := func(id: String) -> bool: return id == "iron_ore"
	var back := Works.clean({"at": 9e12, "fuel": 1e9, "store": {"iron_ore": 1e6, "junk": 4}, "inputs": "x", "left": -4}, 1000.0, known)
	ok(back.at == 1000.0 and back.fuel == Works.FUEL_ROOM and back.store == {"iron_ore": Works.SAVED_MOST} and back.left == 0, "a damaged record is put right: %s" % back)


## Machines pass things on by themselves, and pure materials give more.
func _feeding() -> void:
	var recipes := func(id: String) -> Dictionary: return Machines.recipe(id)
	var pump := _unit("pumpjack", Vector3.ZERO, 1.0, "crude_oil~sweetwell")
	var power := _unit("generator", Vector3.ZERO)
	var plant := _unit("refinery", Vector3.ZERO)
	power.work.fuel = 120.0
	plant.work.recipe = "refine_fuel"
	plant.work.endless = true
	Works.advance([pump, plant, power], HOUR, recipes)
	ok(int(plant.work.store.get("refined_fuel", 0)) + int(power.work.fuel) / 30 > 0 and Variety.count(pump.work.store, "crude_oil") < 40, "oil runs into the refinery by itself: %s, pump keeps %s" % [plant.work, pump.work.store])
	Works.advance([pump, plant, power], 24.0 * HOUR, recipes)
	ok(power.work.fuel > 180.0 and int(plant.work.store.get("refined_fuel", 0)) > 100, "a day later the oil keeps its own generator running: %.0f minutes, %s" % [power.work.fuel, plant.work.store])
	ok(plant.work.endless and int(plant.work.left) > 0, "and the order goes on")
	# The same in one go and in small steps, also with feeding.
	var sets := []
	for i in 2:
		var three := [_unit("pumpjack", Vector3.ZERO, 0.8, "crude_oil~tarrow"), _unit("refinery", Vector3.ZERO), _unit("generator", Vector3.ZERO)]
		three[2].work.fuel = 400.0
		three[1].work.recipe = "refine_fuel"
		three[1].work.endless = true
		sets.append(three)
	Works.advance(sets[0], 6.0 * HOUR, recipes)
	for i in 1440:
		Works.advance(sets[1], (i + 1) * 15.0, recipes)
	ok(absi(Works.amount(sets[0][1].work.store) - Works.amount(sets[1][1].work.store)) <= 8, "away or beside it, a chain makes the same: %s and %s" % [sets[0][1].work.store, sets[1][1].work.store])
	# Closed off, it takes nothing.
	pump = _unit("pumpjack", Vector3.ZERO, 1.0, "crude_oil~sweetwell")
	plant = _unit("refinery", Vector3.ZERO)
	power = _unit("generator", Vector3.ZERO)
	power.work.fuel = 600.0
	plant.work.recipe = "refine_fuel"
	plant.work.left = 20
	plant.work.feed = false
	Works.advance([pump, plant, power], 2.0 * HOUR, recipes)
	ok(plant.work.store.is_empty() and int(plant.work.left) == 20 and plant.work.state == "Missing materials", "without feeding it waits for its owner")
	# Ore to ingots keeps the name, and nothing appears from nowhere.
	var mine := _unit("mine", Vector3.ZERO, 1.0, "iron_ore~kethic")
	plant = _unit("refinery", Vector3.ZERO)
	power = _unit("generator", Vector3.ZERO)
	power.work.fuel = 2000.0
	plant.work.recipe = "refine_iron"
	plant.work.left = 10
	plant.work.inputs = {"refined_fuel": 10}
	Works.advance([mine, plant, power], 3.0 * HOUR, recipes)
	var ingots := int(plant.work.store.get("iron_ingot~kethic", 0))
	ok(ingots >= 20 and ingots <= 25 and int(plant.work.left) == 0 and plant.work.store.size() == 1, "forty pieces of one ore make its ingots: %s" % plant.work.store)
	ok(Works.amount(mine.work.store) + 40 + Variety.count(plant.work.inputs, "iron_ore") in [119, 120], "no ore is lost on the way: %s, %s" % [mine.work.store, plant.work.inputs])


## Oil out of the ground into a refinery on real ground, through a save.
func _chain(site: String) -> void:
	land.structures.clear()
	land.refresh()
	var ann := Actor.new(5, "ann")
	ann.level = 5
	world.add_child(ann)
	var at := {}
	for type: String in ["pumpjack", "generator", "gas_tap", "refinery"]:
		var material: String = Strata.GAS if type == "gas_tap" else Strata.OIL
		if type == "gas_tap" and not material in Strata.materials(site):
			continue
		var found := {}
		for spot: Dictionary in Strata.deposits(site, material):
			if type in ["pumpjack", "gas_tap"] or found.is_empty():
				var near: Vector3 = Galaxy.SITES[site].at + Vector3(spot.at.x, 0, spot.at.y)
				if type in ["generator", "refinery"]:
					near = land.at(land.structures[at.pumpjack])
				near.y = world.pad_position(site, 1).y
				var here: Dictionary = land.find_spot(type, near)
				if not here.is_empty() and (found.is_empty() or here.position.distance_to(near) < 25.0 and float(land.works.ground(type, here.position).rich) > float(land.works.ground(type, found.position).rich)):
					found = here
		ok(not found.is_empty(), "%s has room for a %s" % [site, type])
		if found.is_empty():
			ann.free()
			return
		at[type] = land.raise("ann", "Ann", type, found, 0)
		await physics_frame
		await physics_frame
	print("SAYS %s oil: %s" % [site, land.works.says("pumpjack", land.at(land.structures[at.pumpjack]))])
	var work := func(type: String) -> Dictionary: return land.structures[at[type]].work
	var stand := func(type: String) -> void: ann.global_position = land.door_point(land.structures[at[type]])
	var back := func(hours: float) -> void:
		for index: int in land.structures:
			land.structures[index].work.at = float(land.structures[index].work.at) - hours * HOUR
		land.works.turn(land.Clock.now())
	var oil := str(land.structures[at.pumpjack].ore)
	ok(oil.begins_with("crude_oil~") and float(land.structures[at.pumpjack].rich) > 0.3, "%s: the pump jack stands on %s, %.2f" % [site, oil, land.structures[at.pumpjack].rich])
	ok(land.at(land.structures[at.pumpjack]).distance_to(land.at(land.structures[at.generator])) < Works.REACH and land.at(land.structures[at.refinery]).distance_to(land.at(land.structures[at.generator])) < Works.REACH, "the generator reaches both")
	stand.call("generator")
	ann.inventory.add_or_stack(Items.catalog().make_instance("wood", 30))
	land.order(5, at.generator, "fuel", "wood")
	stand.call("refinery")
	ok(land.order(5, at.refinery, "make", "bench_iron_plate", 5).contains("cannot"), "a refinery makes no plates")
	ok(land.order(5, at.refinery, "make", "refine_fuel", 0).contains("until you stop"), "it makes fuel until somebody stops it")
	back.call(2.0)
	ok(Variety.count(work.call("refinery").inputs, "crude_oil") + int(work.call("refinery").made) > 0 or float(work.call("generator").fuel) > 60.0, "%s: oil went into the refinery by itself: %s" % [site, work.call("refinery")])
	var blob: Variant = JSON.parse_string(JSON.stringify(land.snapshots()))
	land.restore(blob)
	ok(work.call("refinery").endless and str(work.call("refinery").recipe) == "refine_fuel" and str(land.structures[at.pumpjack].ore) == oil, "the order and the oil come back from a save")
	back.call(20.0)
	ok(float(work.call("generator").fuel) > 60.0, "%s: a day later it still runs on its own fuel, %.0f minutes, %s" % [site, work.call("generator").fuel, work.call("refinery")])
	ok(int(work.call("refinery").store.get("refined_fuel", 0)) > 20, "%s: and there is fuel to take, %s" % [site, work.call("refinery").store])
	stand.call("refinery")
	land.order(5, at.refinery, "take")
	ok(ann.inventory.count_def("refined_fuel") > 20, "%d fuel in the bag" % ann.inventory.count_def("refined_fuel"))
	land.structures.clear()
	land.refresh()
	ann.free()


## Buying everything, making it and selling it must lose credits, whatever a factory is told to make.
func _money() -> void:
	ok(Machines.pays("water") == 0, "nobody buys water")
	var all: Array = Machines.all_recipes()
	ok(all.size() >= 15, "a factory knows %d recipes" % all.size())
	var slow: Array = Machines.all_recipes("refinery")
	ok(slow.size() == 8 and all.all(func(one: Dictionary) -> bool: return not slow.has(one)), "a refinery knows %d of its own" % slow.size())
	all += slow
	for one: Dictionary in all:
		var made: Dictionary = one.outputs[0]
		var cost := 0.0
		for need: Dictionary in one.inputs:
			cost += float(need.qty) * Machines._worth(str(need.def_id))
		var gain: int = Machines.pays(str(made.def_id)) * int(made.qty)
		if gain == 0:
			continue
		ok(gain <= cost, "%s: costs %s, sells for %d" % [one.id, cost, gain])
	ok(Machines.recipe("bench_repair_kit").is_empty(), "repair kits are left to the workbench, they sell for more than they cost")
	var hour := 0
	for ore: String in ["iron_ore", "copper_ore", "scrap_metal", "stone"] + Works.RARE.keys():
		hour = maxi(hour, roundi(Works.per_hour("mine", 1.0, ore) * Machines.pays(ore) * int(Works.MOST.mine)))
	print("MONEY all mines of a player on the best ground sell for %d credits an hour, full after %d hours" % [hour, roundi(Works.ROOM.mine / Works.PER_HOUR.mine)])
	ok(hour <= 250, "mines are a help, not a living: %d credits an hour" % hour)


## All four on real ground, through the orders a player gives.
func _play(site: String) -> void:
	land.structures.clear()
	land.refresh()
	var ann := Actor.new(5, "ann")
	ann.level = 5
	world.add_child(ann)
	var bob := Actor.new(6, "bob")
	world.add_child(bob)
	var pad: Vector3 = world.pad_position(site, 1)
	var at := {}
	for type: String in FIRST:
		var found: Dictionary = land.find_spot(type, pad)
		ok(not found.is_empty(), "%s has room for a %s" % [site, type])
		if found.is_empty():
			return
		var index: int = land.raise("ann", "Ann", type, found, 0)
		at[type] = index
		pad = found.position
		await physics_frame
		await physics_frame
		ok(index >= Machines.BASE and land.outside_of(index) != null and land.inside_of(index) == null, "%s: a %s stands there, without rooms" % [site, type])
		ok(land.owner_problem("ann", type).is_empty(), "%s: another %s is allowed" % [site, type])
	print("SAYS %s well: %s. mine: %s" % [site, land.works.says("well", land.at(land.structures[at.well])), land.works.says("mine", land.at(land.structures[at.mine]))])
	ok(land.owner_problem("ann").is_empty(), "machines do not count as buildings")
	var stand := func(type: String) -> void: ann.global_position = land.door_point(land.structures[at[type]])
	var work := func(type: String) -> Dictionary: return land.structures[at[type]].work
	var back := func(hours: float) -> void:
		for index: int in land.structures: # as if the time had passed
			land.structures[index].work.at = float(land.structures[index].work.at) - hours * HOUR
		land.works.turn(land.Clock.now())
	# Fuel.
	stand.call("generator")
	ok(land.order(5, at.generator, "fuel", "wood").begins_with("You have no"), "no fuel without wood")
	ann.inventory.add_or_stack(Items.catalog().make_instance("wood", 30))
	ann.inventory.add_or_stack(Items.catalog().make_instance("wood", 30))
	bob.global_position = ann.global_position
	ok(land.order(6, at.generator, "fuel", "wood") == "not yours", "only the owner runs it")
	land.order(5, at.generator, "fuel", "wood")
	ok(float(work.call("generator").fuel) > 359.0 and ann.inventory.count_def("wood") == 0, "%s: 60 wood in the tank, %.0f minutes" % [site, work.call("generator").fuel])
	ann.global_position += Vector3(80, 0, 0)
	ok(land.order(5, at.generator, "fuel", "wood") == "not here", "only from beside it")
	# Two hours away.
	back.call(2.0)
	var rich: float = land.structures[at.mine].rich
	var ore: String = land.structures[at.mine].ore
	ok(absi(int(work.call("mine").store.get(ore, 0)) - roundi(2.0 * Works.per_hour("mine", rich, ore))) <= 2, "%s: the mine dug %s in two hours, ground %.2f, %s" % [site, work.call("mine").store, rich, work.call("mine").state])
	ok(int(work.call("well").store.get("water", 0)) > 5, "%s: the well has %s" % [site, work.call("well").store])
	# Shared with a company, for taking, bringing and fuel only.
	stand.call("well")
	bob.global_position = ann.global_position
	var company: Node = land._company()
	if company != null:
		company.crews["t"] = {"name": "T", "members": {"ann": {"name": "Ann", "rank": 0}, "bob": {"name": "Bob", "rank": 2}}, "goods": {}, "gear": [], "credits": 0, "log": [], "renown": 0, "week": -1, "ventures": {}}
		ok(land.order(6, at.well, "take", "") == "not yours", "a company alone does not share a machine")
		land.order(5, at.well, "share", "", 1)
		ok(land.order(6, at.well, "share", "", 0) == "not yours" and land.order(6, at.well, "pack", "") == "not yours" and not land.works.helps("bob", land.structures[at.mine]), "others cannot change it, and the mine stays private")
		company.crews.t.members.bob.rank = 3
		ok(land.order(6, at.well, "take", "") == "not yours", "recruits take nothing")
		company.crews.t.members.bob.rank = 2
		var there := int(work.call("well").store.get("water", 0))
		land.order(6, at.well, "take", "")
		ok(there > 0 and bob.inventory.count_def("water") - there in [0, 1] and Works.amount(work.call("well").store) <= 1, # the well may add one meanwhile
			 "%s: a member takes all %d water, once: %d in the bag, %s left" % [site, there, bob.inventory.count_def("water"), work.call("well").store])
		ok(bool(Works.clean(JSON.parse_string(JSON.stringify(work.call("well"))), 1e12, func(_id: String) -> bool: return true).share), "sharing survives a save")
		land.order(5, at.well, "share", "", 0)
		ok(land.order(6, at.well, "take", "") == "not yours", "and it can be taken back")
		company.crews.erase("t")
		back.call(2.0)
	else:
		ok(false, "there is a company node to test with")
	# Taking it.
	stand.call("well")
	var water := int(work.call("well").store.water)
	var said: String = land.order(5, at.well, "take")
	ok(ann.inventory.count_def("water") >= water and int(work.call("well").store.get("water", 0)) <= 1, # it pumps on meanwhile
		 "%s: %d water in the bag, %s, left %s, %.1f m away, steps %.1f, ground %.1f" % [site, water, said, work.call("well").store, ann.global_position.distance_to(land.at(land.structures[at.well])), land.structures[at.well].steps, land.structures[at.well].ground])
	stand.call("mine")
	land.order(5, at.mine, "take")
	ok(ann.inventory.count_def(ore) + Works.amount(work.call("mine").store) >= roundi(2.0 * Works.per_hour("mine", rich, ore)) - 2, "nothing is lost on the way to the bag")
	var bag: int = ann.inventory.count_def(ore)
	ok(bag > 0, "%s: %d %s in the bag" % [site, bag, ore])
	# An order for the factory.
	stand.call("factory")
	ok(land.order(5, at.factory, "make", "bench_repair_kit", 10).contains("cannot"), "not everything can be made")
	ok(land.order(5, at.factory, "make", "bench_iron_plate", 9999).contains("Between"), "no endless orders")
	land.order(5, at.factory, "make", "bench_iron_plate", 10)
	ann.inventory.setup(8, 10, "bag_ann")
	ann.inventory.add_or_stack(Items.catalog().make_instance("iron_ingot", 12))
	ann.inventory.add_or_stack(Items.catalog().make_instance("water", 30))
	land.order(5, at.factory, "supply")
	ok(int(work.call("factory").inputs.iron_ingot) == 12 and int(work.call("factory").inputs.water) == 10 and ann.inventory.count_def("water") == 20, "%s: it takes what the order needs, %s, %d water left in the bag" % [site, work.call("factory").inputs, ann.inventory.count_def("water")])
	# Saved and loaded while it works, on a world that may be closed.
	var wilds: Node = fleet.get("wilds")
	if land._wild(site):
		ann.global_position = Vector3(0, 5, 0)
		wilds._close(wilds.open_worlds.find_key(site))
		land._watch()
		await physics_frame
		ok(land.outside_of(at.mine) == null and land.structures.has(at.mine), "%s closed: the machines are out of the way" % site)
	var blob: Variant = JSON.parse_string(JSON.stringify(land.snapshots()))
	land.restore(blob)
	ok(land.structures.size() == 4 and int(work.call("factory").inputs.iron_ingot) == 12 and land.structures[at.mine].ore == ore and is_equal_approx(land.structures[at.mine].rich, rich), "%s: all four come back from a save" % site)
	back.call(1.0)
	ok(int(work.call("factory").store.get("iron_plate", 0)) == 6 and work.call("factory").state == "Missing materials", "%s: 6 plates out of 12 ingots, %s" % [site, work.call("factory")])
	ok(Works.amount(work.call("mine").store) > 0, "%s: the mine went on, %s" % [site, work.call("mine").store])
	if land._wild(site):
		ok(wilds.open(site), "%s opens again" % site)
		for i in 1500:
			if land._world_ready(site):
				break
			await physics_frame
		land._watch()
		await physics_frame
		ok(land.outside_of(at.mine) != null and land.outside_of(at.factory) != null, "%s: the machines stand again" % site)
	# Packing up.
	stand.call("factory")
	ok(land.order(5, at.factory, "pack").begins_with("Take everything"), "a machine with something in it stays")
	land.order(5, at.factory, "stop")
	land.order(5, at.factory, "take")
	ok(ann.inventory.count_def("iron_plate") == 6, "%s: 6 plates in the bag" % site)
	land.order(5, at.factory, "pack")
	ok(not land.structures.has(at.factory) and ann.inventory.count_def("deed_factory") == 1, "%s: packed up, the deed is back" % site)
	# The limit.
	for i in 5:
		if land.owner_problem("ann", "well").is_empty():
			land.structures[300 + i] = land._blank(300 + i, "well")
			land.structures[300 + i].owner = "ann"
	ok(land.owned_by("ann").filter(func(index: int) -> bool: return land.structures[index].type == "well").size() == Works.MOST.well, "three wells for each player")
	land.structures.clear()
	land.refresh()
	ann.free()
	bob.free()
