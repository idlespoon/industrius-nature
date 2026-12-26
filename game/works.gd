extends RefCounted

## Machines that work outdoors by the clock, also while their owner is away: generator, well, mine and factory.
## Only rules and numbers. Places are kept by net/structures.gd, art is in scenes/structures/works_exterior.gd.
## A unit is {"type", "rich", "ore", "work": state}. All units that share power are moved forward together.

const REACH := 60.0 # metres a generator carries power
const POWER := 10.0 # what one generator gives
const NEEDS := {"well": 2.0, "mine": 4.0, "factory": 4.0}
const MOST := {"generator": 2, "well": 3, "mine": 3, "factory": 2} # per owner
const FUEL := {"wood": 6.0, "charcoal": 15.0} # minutes a generator runs on one piece at full load
const FUEL_ROOM := 2880.0 # minutes
const PER_HOUR := {"well": 40.0, "mine": 40.0} # on the best ground
const RARE := {"cobalt_ore": 0.28, "lunite_ore": 0.3, "cryo_crystal": 0.16, "lumen_resin": 0.2} # rare ores come up more slowly, so no mine earns more than one for iron
const LEAST := {"well": 0.25, "mine": 0.15} # what the poorest ground gives
const ROOM := {"well": 200, "mine": 240}
const STOCK_ROOM := 400 # pieces of material a factory holds, and as many finished ones
const SLOWER := 4.0 # a factory takes this much longer for a piece than somebody at a workbench, but never rests
const COOLANT := 1 # water a factory uses for every piece
const BATCH_LIMIT := 200
const CATCH_UP := 72.0 * 3600.0 # a server that was off for longer than this loses the rest
const STRIDE := 300.0


static func blank(now: float) -> Dictionary:
	return {"at": now, "fuel": 0.0, "store": {}, "made": 0.0, "inputs": {}, "recipe": "", "left": 0, "state": ""}


## Stand-in until the worlds say themselves what lies under them. 0 to 1 for each, the same for everybody.
static func richness(site: String, x: float, z: float) -> Dictionary:
	var out := {}
	for kind: String in ["ore", "water", "vein"]:
		var noise := FastNoiseLite.new()
		noise.seed = hash(site + kind)
		noise.frequency = 0.011
		out[kind] = clampf(0.55 + noise.get_noise_2d(x, z) * 0.9, 0.15, 1.0)
	return out


## What a mine digs up at a point: one kind of ore, from its vein.
static func ore_of(rich: Dictionary) -> String:
	return "iron_ore" if float(rich.vein) > 0.62 else "copper_ore" if float(rich.vein) > 0.42 else "stone"


## Pieces an hour at full power.
static func per_hour(type: String, rich: float, ore: String) -> float:
	return float(PER_HOUR.get(type, 0.0)) * rich * (float(RARE.get(ore, 1.0)) if type == "mine" else 1.0)


static func amount(stock: Dictionary) -> int:
	var out := 0
	for id: String in stock:
		out += int(stock[id])
	return out


## How many more pieces a factory can make of what it holds, out of the ones ordered.
static func possible(work: Dictionary, recipe: Dictionary) -> int:
	var most := int(work.left)
	for need: Dictionary in _needs(recipe):
		most = mini(most, int(work.inputs.get(need.def_id, 0)) / int(need.qty))
	return most


static func _needs(recipe: Dictionary) -> Array:
	return recipe.get("inputs", []) + [{"def_id": "water", "qty": COOLANT}]


## Why a unit stands still, or "" while it can work.
static func idle(unit: Dictionary, recipes: Callable) -> String:
	var work: Dictionary = unit.work
	match str(unit.type):
		"generator":
			return "" if float(work.fuel) > 0.0 else "Out of fuel"
		"factory":
			if int(work.left) <= 0:
				return "No order"
			var recipe: Dictionary = recipes.call(str(work.recipe))
			if recipe.is_empty():
				return "No order"
			if amount(work.store) + int(recipe.outputs[0].qty) > STOCK_ROOM:
				return "Store is full"
			return "" if possible(work, recipe) > 0 else "Missing materials"
	return "Store is full" if amount(work.store) >= int(ROOM[str(unit.type)]) else ""


## Moves a group that shares power to a point in time. recipes: Callable(id) -> recipe.
static func advance(units: Array, now: float, recipes: Callable) -> void:
	if units.is_empty():
		return
	var time := now
	for unit: Dictionary in units:
		time = minf(time, float(unit.work.at))
	time = maxf(time, now - CATCH_UP)
	while time < now - 0.001:
		var span := minf(STRIDE, now - time)
		time += span
		_step(units, span, recipes)
	for unit: Dictionary in units:
		unit.work.at = now


static func _step(units: Array, span: float, recipes: Callable) -> void:
	var burning := units.filter(func(unit: Dictionary) -> bool: return str(unit.type) == "generator" and float(unit.work.fuel) > 0.0)
	var working := []
	var wanted := 0.0
	for unit: Dictionary in units:
		var why := idle(unit, recipes)
		unit.work.state = why
		if str(unit.type) != "generator" and why.is_empty():
			working.append(unit)
			wanted += float(NEEDS[str(unit.type)])
	if wanted <= 0.0:
		return
	# Fuel burns only as fast as power is used. A tank that runs dry within the span gives what it had.
	var given := 0.0
	var load := minf(1.0, wanted / maxf(POWER, POWER * burning.size()))
	for unit: Dictionary in burning:
		var minutes := minf(float(unit.work.fuel), span / 60.0 * load)
		unit.work.fuel = float(unit.work.fuel) - minutes
		given += minutes * 60.0 * POWER
	var share := clampf(given / (wanted * span), 0.0, 1.0)
	for unit: Dictionary in working:
		unit.work.state = "No power" if share <= 0.0 else "Low power" if share < 0.95 else ""
		if share > 0.0:
			_work(unit, span * share, recipes)


static func _work(unit: Dictionary, seconds: float, recipes: Callable) -> void:
	var work: Dictionary = unit.work
	if str(unit.type) == "factory":
		var recipe: Dictionary = recipes.call(str(work.recipe))
		var each := maxf(1.0, float(recipe.duration_sec) * SLOWER)
		var made: Dictionary = recipe.outputs[0]
		work.made = float(work.made) + seconds / each
		var room := (STOCK_ROOM - amount(work.store)) / int(made.qty)
		var pieces := mini(floori(float(work.made)), mini(room, possible(work, recipe)))
		if pieces > 0:
			for need: Dictionary in _needs(recipe):
				work.inputs[need.def_id] = int(work.inputs[need.def_id]) - int(need.qty) * pieces
				if int(work.inputs[need.def_id]) <= 0:
					work.inputs.erase(need.def_id)
			work.store[made.def_id] = int(work.store.get(made.def_id, 0)) + int(made.qty) * pieces
			work.left = int(work.left) - pieces
			work.made = float(work.made) - pieces
		if possible(work, recipe) <= 0:
			work.made = 0.0
		return
	var item := "water" if str(unit.type) == "well" else str(unit.ore)
	work.made = float(work.made) + seconds / 3600.0 * per_hour(str(unit.type), float(unit.rich), str(unit.ore))
	var got := mini(floori(float(work.made)), int(ROOM[str(unit.type)]) - amount(work.store))
	if got > 0:
		work.store[item] = int(work.store.get(item, 0)) + got
		work.made = float(work.made) - got
	if amount(work.store) >= int(ROOM[str(unit.type)]):
		work.made = 0.0


## Saved numbers come back as floats and may be damaged. known: Callable(item id) -> bool.
static func clean(saved: Variant, now: float, known: Callable) -> Dictionary:
	var out := blank(now)
	if not saved is Dictionary:
		return out
	for key: String in ["at", "fuel", "made"]:
		if typeof(saved.get(key)) in [TYPE_INT, TYPE_FLOAT]:
			out[key] = maxf(0.0, float(saved[key]))
	out.at = minf(out.at, now)
	out.fuel = minf(out.fuel, FUEL_ROOM)
	for key: String in ["store", "inputs"]:
		var stock: Variant = saved.get(key, {})
		for id: Variant in stock if stock is Dictionary else {}:
			if known.call(str(id)) and int(stock[id]) > 0:
				out[key][str(id)] = mini(int(stock[id]), STOCK_ROOM)
	out.recipe = str(saved.get("recipe", ""))
	out.left = clampi(int(saved.get("left", 0)), 0, BATCH_LIMIT)
	return out


## Groups units that share power: a generator reaches everything of the same owner on the same world within REACH.
## units need "owner", "site" and "at". A unit out of reach is a group of its own and has no power.
static func groups(units: Array) -> Array:
	var out := []
	var left := units.duplicate()
	while not left.is_empty():
		var group := [left.pop_back()]
		var i := 0
		while i < group.size():
			var one: Dictionary = group[i]
			for other: Dictionary in left.duplicate():
				if str(one.type) != "generator" and str(other.type) != "generator":
					continue
				if str(one.owner) == str(other.owner) and str(one.site) == str(other.site) and (one.at as Vector3).distance_to(other.at) <= REACH:
					group.append(other)
					left.erase(other)
			i += 1
		out.append(group)
	return out
