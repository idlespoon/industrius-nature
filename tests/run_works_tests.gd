extends "res://tests/run_structure_tests.gd"

## Machines that work by themselves: power, water, what they make while nobody is there, orders, saving, and that
## no chain of buying, making and selling earns credits. Also on an uncharted world, in a build that has them.

const Works = preload("res://game/works.gd")
var Machines: GDScript # net/works.gd needs the autoloads, so it is loaded later
const Market = preload("res://game/market.gd")
const HOUR := 3600.0


func _parts() -> void:
	Machines = load("res://net/works.gd")
	_rules()
	_money()
	var site := "cinder"
	var wilds: Node = fleet.get("wilds")
	await _play(site)
	if wilds != null:
		for id: String in Galaxy.SITES:
			if land._wild(id):
				site = id
				break
		wilds.open(site)
		for i in 1500:
			var node: Node = world.sites.get(site)
			if node != null and node.built:
				break
			await physics_frame
		await _play(site)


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
	ok(absf(float(generator.work.fuel) - 576.0) < 0.5, "a small load burns less fuel, %.1f left" % generator.work.fuel)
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
	ok(float(one.work.fuel) < 0.001 and slow.work.state == "No power" and absi(Works.amount(slow.work.store) - 100) <= 2, "100 minutes of fuel at 40%% load last 250 minutes: %s, %s" % [slow.work.store, slow.work.state])
	mine = _unit("mine", Vector3.ZERO)
	generator = _unit("generator", Vector3.ZERO)
	generator.work.fuel = Works.FUEL_ROOM
	Works.advance([mine, generator], 48.0 * HOUR, none)
	var left := float(generator.work.fuel)
	ok(Works.amount(mine.work.store) == Works.ROOM.mine and Works.idle(mine, none) == "Store is full", "a full store stops it, %s" % mine.work.store)
	Works.advance([mine, generator], 60.0 * HOUR, none)
	ok(is_equal_approx(left, float(generator.work.fuel)), "and nothing burns for it any more")
	# Too many machines for one generator.
	var crowd := [_unit("mine", Vector3.ZERO), _unit("mine", Vector3.ZERO), _unit("mine", Vector3.ZERO), _unit("factory", Vector3.ZERO), _unit("generator", Vector3.ZERO)]
	crowd[4].work.fuel = 2000.0
	Works.advance(crowd, HOUR, none)
	ok(crowd[0].work.state == "Low power" and absi(Works.amount(crowd[0].work.store) - 33) <= 1, "three mines share one generator: %d each, %s" % [Works.amount(crowd[0].work.store), crowd[0].work.state])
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
	ok(back.at == 1000.0 and back.fuel == Works.FUEL_ROOM and back.store == {"iron_ore": Works.STOCK_ROOM} and back.left == 0, "a damaged record is put right: %s" % back)


## Buying everything, making it and selling it must lose credits, whatever a factory is told to make.
func _money() -> void:
	ok(Machines.pays("water") == 0, "nobody buys water")
	var all: Array = Machines.all_recipes()
	ok(all.size() >= 15, "a factory knows %d recipes" % all.size())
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
	for type: String in Catalog.WORKS:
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
	ok(int(work.call("factory").inputs.iron_ingot) == 12 and int(work.call("factory").inputs.water) == 10 and ann.inventory.count_def("water") == 20, "%s: it takes what the order needs, %s" % [site, work.call("factory").inputs])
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
