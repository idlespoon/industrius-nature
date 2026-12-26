extends SceneTree

## What lies under the ground, the named varieties, and machines that feed each other. Rules only, no world.

const Variety = preload("res://items/variety.gd")
const Strata = preload("res://game/strata.gd")
const Riches = preload("res://game/riches.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Works = preload("res://game/works.gd")
const HOUR := 3600.0

var failed := 0
var checks := 0
var Machines: GDScript
var Prospecting: GDScript


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func _initialize() -> void:
	await process_frame
	Machines = load("res://net/works.gd")
	Prospecting = load("res://net/prospecting.gd")
	_names()
	_bag()
	_ground()
	_chain()
	_money()
	print("%s run_strata_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(1 if failed else 0)


func _names() -> void:
	var catalog := Items.catalog()
	var seen := {}
	for id: String in Variety.NAMES:
		for name: String in Variety.NAMES[id]:
			ok(not seen.has(name), "%s is used once" % name)
			seen[name] = true
	for id: String in Variety.all_ids():
		var def: ItemDef = catalog.get_def(id)
		ok(def != null and catalog.has_def(Variety.base(id)), "%s is an item" % id)
		if def != null:
			var plain: ItemDef = catalog.get_def(Variety.base(id))
			ok(def.max_stack == plain.max_stack and def.width == plain.width and not def.icon_id.is_empty() and def.display_name.ends_with(plain.display_name), "%s looks like its plain material: %s" % [id, def.display_name])
	ok(ItemInstance.from_dict({"uid": "a", "def_id": "iron_ore~nobody", "quantity": 7}).def_id == "iron_ore", "an unknown variety opens as the plain material")
	ok(ItemInstance.from_dict({"uid": "a", "def_id": "iron_ore~talvek"}).def_id == "iron_ore~talvek", "a known one stays")
	ok(Variety.safe("steel_ingot~brannic") == "steel_ingot", "copper names do not fit steel")
	var journal: Node = root.get_node("Journal")
	journal.begin()
	journal.load_blob("ann", {"case": {"iron_ore~nobody": 4, "iron_ore": 3, "iron_ore~orrin": 2}})
	ok(journal.state_of("ann")["case"] == {"iron_ore": 7, "iron_ore~orrin": 2}, "the case as well: %s" % journal.state_of("ann")["case"])
	print("TRAITS ", Variety.NAMES.keys().map(func(id: String) -> String: return id + " " + ", ".join((Variety.NAMES[id] as Array).map(func(n: String) -> String: return "%s %s" % [n, Variety.word(id + "~" + n)]))))


func _bag() -> void:
	var bag := InventoryGrid.new()
	bag.setup(10, 12, "t")
	for row: Array in [["iron_ore~moorlan", 5], ["iron_ore", 4], ["iron_ore~talvek", 6], ["iron_ingot", 3]]:
		bag.add_or_stack(Items.catalog().make_instance(row[0], row[1]))
	ok(bag.count_def("iron_ore") == 15 and bag.count_def("iron_ore~talvek") == 6 and bag.count_def("iron_ingot") == 3, "the plain id counts every variety")
	ok(not bag.consume_def("iron_ore", 16) and bag.count_def("iron_ore") == 15, "all or nothing")
	ok(bag.take_def("iron_ore", 6) == {"iron_ore": 4, "iron_ore~talvek": 2}, "plain and poor pieces go first")
	ok(bag.take_def("iron_ore", 5, true) == {"iron_ore~moorlan": 5}, "or the best")
	ok(bag.consume_def("iron_ore~talvek", 4) and bag.count_def("iron_ore") == 0 and bag.count_def("iron_ingot") == 3, "a variety by name")
	ok(Variety.carry("iron_ingot", {"iron_ore~kethic": 2, "charcoal": 9}) == "iron_ingot~kethic", "an ingot keeps the name")
	ok(Variety.carry("machine_frame", {"iron_plate~kethic": 3}) == "machine_frame", "a machine has none")
	ok(Variety.carry("iron_ingot", {"iron_ore~kethic": 1, "iron_ore": 3}) == "iron_ingot", "a pinch does not name the batch")


func _ground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var worlds := 0
	var used := {}
	for site: String in Galaxy.SITES:
		var list := Strata.materials(site)
		if str(Galaxy.SITES[site].kind) == "station":
			ok(list.is_empty(), "a station has no ground")
			continue
		worlds += 1
		ok(list.size() >= 4, "%s has %s" % [site, list])
		for i in 3:
			var at := Vector3(rng.randf_range(-400, 400), rng.randf_range(-9, 90), rng.randf_range(-400, 400))
			var rich := Riches.richness(site, at)
			for pair: Array in [[Riches.ore_of(site), "ore"], [Strata.WATER, "water"], [Strata.GAS, "gas"]]:
				ok(not pair[0] in list or is_equal_approx(Strata.density(site, pair[0], at), float(rich[pair[1]])), "%s: the scanner and the landing map agree about %s" % [site, pair[0]])
		for id: String in list:
			for spot: Dictionary in Strata.deposits(site, id):
				used[spot.variety] = true
				ok(Items.catalog().has_def(str(spot.variety)), "%s is an item" % spot.variety)
	var again: Array = Strata.deposits("cinder", "lunite_ore").duplicate(true)
	Strata._places.clear()
	ok(again == Strata.deposits("cinder", "lunite_ore"), "deposits are always the same")
	# Machines stand on these. A change here moves deposits under players' feet.
	print("GROUND %d worlds, %d varieties in use, print %d" % [worlds, used.size(), str(["industria", "cinder", "frosthollow", "tidewater"].map(func(site: String) -> Array: return Strata.materials(site).map(func(id: String) -> Array: return Strata.deposits(site, id)))).hash()])
	ok(used.size() >= 48, "nearly every variety is somewhere: %d" % used.size())
	var oil: Dictionary = Strata.deposits("industria", Strata.OIL)[0]
	var here := Strata.look("industria", Strata.OIL, Vector3(oil.at.x, 7, oil.at.y))
	ok(is_equal_approx(float(here.rich), float(oil.power)), "the middle of a deposit is as rich as it gets")


func _unit(type: String, ore := "", rich := 1.0) -> Dictionary:
	return {"type": type, "owner": "ann", "site": "cinder", "at": Vector3.ZERO, "rich": rich, "ore": ore, "work": Works.blank(0.0)}


## Oil from a pump jack becomes fuel, which keeps the generator running, and parts, without anybody there.
func _chain() -> void:
	var make := func() -> Array:
		var out := [_unit("generator"), _unit("pumpjack", "crude_oil~ambrel"), _unit("refinery"), _unit("well"), _unit("generator")]
		out[0].work.fuel = 300.0
		out[2].work.recipe = "refine_fuel"
		out[2].work.left = Works.BATCH_LIMIT
		out[2].work.endless = true
		return out
	var once: Array = make.call()
	Works.advance(once, 30.0 * HOUR, Machines.recipe)
	ok(Variety.count(once[2].work.store, "refined_fuel") > 100, "a refinery fed by a pump jack: %s" % once[2].work)
	ok(float(once[0].work.fuel) + float(once[4].work.fuel) > 100.0, "its fuel keeps the generators running: %.0f and %.0f minutes" % [once[0].work.fuel, once[4].work.fuel])
	var slow: Array = make.call()
	for i in 360:
		Works.advance(slow, (i + 1) * 300.0, Machines.recipe)
	ok(absi(Variety.count(once[2].work.store, "refined_fuel") - Variety.count(slow[2].work.store, "refined_fuel")) <= 2, "away or there, the same: %d and %d" % [Variety.count(once[2].work.store, "refined_fuel"), Variety.count(slow[2].work.store, "refined_fuel")])
	# Ore to ingots to plates through two makers, keeping its name.
	var line := [_unit("generator"), _unit("mine", "iron_ore~moorlan"), _unit("refinery"), _unit("factory"), _unit("well")]
	line[0].work.fuel = Works.FUEL_ROOM
	line[2].work.merge({"recipe": "refine_iron", "left": 40, "inputs": {"refined_fuel": 40}}, true)
	line[3].work.merge({"recipe": "bench_iron_plate", "left": 20}, true)
	Works.advance(line, 12.0 * HOUR, Machines.recipe)
	ok(int(line[3].work.store.get("iron_plate~moorlan", 0)) >= 15, "ore, ingots, plates: %s" % line[3].work)
	var purity := Variety.help("iron_ore~moorlan", "purity")
	ok(purity > 0.0 and int(line[3].work.left) < 20, "Moorlan iron is pure: %.2f" % purity)
	# Nothing appears or disappears without pure materials.
	var plain := [_unit("generator"), _unit("refinery")]
	plain[0].work.fuel = Works.FUEL_ROOM
	plain[1].work.merge({"recipe": "refine_fuel", "left": 100, "inputs": {"crude_oil": 31}}, true)
	Works.advance(plain, 9.0 * HOUR, Machines.recipe)
	ok(plain[1].work.store == {"refined_fuel": 15} and plain[1].work.inputs == {"crude_oil": 1}, "two to one: %s" % plain[1].work)
	# Switched off, it takes nothing.
	var alone := [_unit("generator"), _unit("pumpjack", "crude_oil"), _unit("refinery")]
	alone[0].work.fuel = 900.0
	alone[2].work.merge({"recipe": "refine_fuel", "left": 100, "feed": false}, true)
	Works.advance(alone, 3.0 * HOUR, Machines.recipe)
	ok(alone[2].work.store.is_empty() and Works.amount(alone[1].work.store) >= 119, "switched off, it only gets what is brought: %s %s" % [alone[1].work.store, alone[2].work])
	# Without oil under it a pump jack stands still.
	var dry := [_unit("generator"), _unit("pumpjack", "", 0.0)]
	dry[0].work.fuel = 900.0
	Works.advance(dry, HOUR, Machines.recipe)
	ok(dry[1].work.store.is_empty() and dry[1].work.state == "Nothing to pump here", "a dry well: %s" % dry[1].work.state)
	var known := func(id: String) -> bool: return Items.catalog().has_def(id)
	var back := Works.clean(JSON.parse_string(JSON.stringify(once[2].work)), 1e9, known)
	ok(back.store == once[2].work.store and back.endless and back.recipe == "refine_fuel", "it comes back from a save: %s" % back)
	ok(Works.clean({"store": {"crude_oil~nobody": 5, "crude_oil": 2}}, 1.0, known).store == {"crude_oil": 7}, "and an unknown variety becomes the plain one")


func _money() -> void:
	var refinery: Array = Machines.all_recipes("refinery")
	ok(refinery.size() == 8, "a refinery knows %d recipes" % refinery.size())
	ok(not Machines.all_recipes("factory").any(func(one: Dictionary) -> bool: return str(one.station_type) == "refinery" or str(one.outputs[0].def_id).begins_with("deed_")), "a factory knows none of them, and makes no deeds")
	for one: Dictionary in refinery:
		var hour: float = Machines.pays(str(one.outputs[0].def_id)) * int(one.outputs[0].qty) * HOUR / Works.seconds_for(one) * int(Works.MOST.refinery) * (1.0 + Works.MOST_EXTRA)
		print("MONEY %s: two refineries make %d credits an hour at best, 50 take %.1f hours" % [one.id, roundi(hour), Works.seconds_for(one) * 50 / HOUR])
		ok(hour <= 310.0, "%s is a help, not a living" % one.id)
	for id: String in Variety.NAMES.keys() + ["water"]:
		var price: int = Machines.pays(id)
		for rank: int in [1, 10]:
			var most := minf(1.6 + 0.2 * rank, 8.0 / maxf(1.0, price))
			ok(most * price / Prospecting.SAMPLE_SEC <= 1.5, "samples of %s earn %.2f a second" % [id, most * price / Prospecting.SAMPLE_SEC])
