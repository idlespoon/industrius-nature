extends RefCounted

## Machines that work outdoors by the clock, also while their owner is away: generator, well, mine and factory.
## Only rules and numbers. Places are kept by net/structures.gd, art is in scenes/structures/works_exterior.gd.
## A unit is {"type", "rich", "ore", "work": state}. All units that share power are moved forward together.

const Variety = preload("res://items/variety.gd")
const REACH := 60.0 # metres a generator carries power, and machines pass things on
const POWER := 12.0 # what one generator gives: enough for a pump jack, a gas extractor, a well and a refinery
const NEEDS := {"well": 2.0, "mine": 4.0, "factory": 4.0, "pumpjack": 3.0, "gas_tap": 2.0, "refinery": 4.0}
const MOST := {"generator": 4, "well": 3, "mine": 3, "factory": 2, "pumpjack": 3, "gas_tap": 2, "refinery": 2} # per owner
const FUEL := {"wood": 6.0, "charcoal": 15.0, "refined_fuel": 30.0} # minutes a generator runs on one piece at full load
const KEEP_FUEL := 240.0 # minutes a generator keeps in its tank when another machine makes fuel for it
const MAKERS := ["factory", "refinery"] # these take orders and need materials
const FUEL_ROOM := 2880.0 # minutes
const PER_HOUR := {"well": 40.0, "mine": 40.0, "pumpjack": 40.0, "gas_tap": 40.0} # on the best ground
const RARE := {"titanium_ore": 0.5, "cobalt_ore": 0.28, "lunite_ore": 0.3, "cryo_crystal": 0.16, "lumen_resin": 0.2} # rare ores come up more slowly, so no mine earns more than one for iron
const LEAST := {"well": 0.25, "mine": 0.15} # what the poorest ground gives
const ROOM := {"well": 200, "mine": 240, "pumpjack": 240, "gas_tap": 240}
const STOCK_ROOM := 400 # pieces of material a factory holds, and as many finished ones
const SAVED_MOST := 4000 # of one thing in a save: materials of a stopped order come on top of the finished goods
const SLOWER := 4.0 # a factory takes this much longer for a piece than somebody at a workbench, but never rests
const COOLANT := 1 # water a factory uses for every piece
const BATCH_LIMIT := 200
const CATCH_UP := 72.0 * 3600.0 # a server that was off for longer than this loses the rest
const STRIDE := 300.0
const MOST_EXTRA := 0.25 # more pieces from the purest materials


static func blank(now: float) -> Dictionary:
	return {"at": now, "fuel": 0.0, "store": {}, "made": 0.0, "inputs": {}, "recipe": "", "left": 0, "state": "", "extra": 0.0, "feed": true, "endless": false, "share": false}


## Pieces an hour at full power.
static func per_hour(type: String, rich: float, ore: String) -> float:
	if ore.is_empty() and type in ["mine", "pumpjack", "gas_tap"]:
		return 0.0
	return float(PER_HOUR.get(type, 0.0)) * rich * (float(RARE.get(Variety.base(ore), 1.0)) if type == "mine" else 1.0)


## Seconds a machine works on one piece. The times of a refinery are its own.
static func seconds_for(recipe: Dictionary) -> float:
	return maxf(1.0, float(recipe.duration_sec) * (1.0 if str(recipe.get("station_type", "")) == "refinery" else SLOWER))


static func amount(stock: Dictionary) -> int:
	var out := 0
	for id: String in stock:
		out += int(stock[id])
	return out


## How many more pieces a factory can make of what it holds, out of the ones ordered.
static func possible(work: Dictionary, recipe: Dictionary) -> int:
	var most := int(work.left)
	for need: Dictionary in _needs(recipe):
		most = mini(most, Variety.count(work.inputs, str(need.def_id)) / int(need.qty))
	return most


## What one piece takes. A factory is cooled with water, a refinery is not.
static func _needs(recipe: Dictionary) -> Array:
	return recipe.get("inputs", []) + ([] if str(recipe.get("station_type", "")) == "refinery" else [{"def_id": "water", "qty": COOLANT}])


## Why a unit stands still, or "" while it can work.
static func idle(unit: Dictionary, recipes: Callable) -> String:
	var work: Dictionary = unit.work
	match str(unit.type):
		"generator":
			return "" if float(work.fuel) > 0.0 else "Out of fuel"
		"factory", "refinery":
			if int(work.left) <= 0:
				return "No order"
			var recipe: Dictionary = recipes.call(str(work.recipe))
			if recipe.is_empty():
				return "No order"
			if amount(work.store) + int(recipe.outputs[0].qty) > STOCK_ROOM:
				return "Store is full"
			return "" if possible(work, recipe) > 0 else "Missing materials"
		"mine", "pumpjack", "gas_tap":
			if str(unit.ore).is_empty():
				return "Nothing to dig here" if str(unit.type) == "mine" else "Nothing to pump here"
	return "Store is full" if amount(work.store) >= int(ROOM[str(unit.type)]) else ""


## Machines that share power pass things on: orders take their materials out of the stores around them, and a
## generator takes refined fuel. Nobody has to carry anything.
static func _feed(units: Array, recipes: Callable) -> void:
	var stores := units.filter(func(unit: Dictionary) -> bool: return str(unit.type) != "generator" and not (unit.work.store as Dictionary).is_empty())
	if stores.is_empty():
		return
	for unit: Dictionary in units:
		var work: Dictionary = unit.work
		if not bool(work.get("feed", true)):
			continue
		if str(unit.type) == "generator":
			for other: Dictionary in stores:
				while float(work.fuel) < KEEP_FUEL and Variety.count(other.work.store, "refined_fuel") > 0:
					Variety.take(other.work.store, "refined_fuel", 1)
					work.fuel = float(work.fuel) + float(FUEL.refined_fuel)
			continue
		if not str(unit.type) in MAKERS or int(work.left) <= 0:
			continue
		var recipe: Dictionary = recipes.call(str(work.recipe))
		if recipe.is_empty():
			continue
		# Enough for this stride and the next, so that two factories share what there is.
		var ahead := mini(int(work.left), 2 + ceili(2.0 * STRIDE / seconds_for(recipe)))
		for need: Dictionary in _needs(recipe):
			var missing := int(need.qty) * ahead - Variety.count(work.inputs, str(need.def_id))
			for other: Dictionary in stores:
				if missing <= 0:
					break
				if is_same(other.work, work):
					continue
				var got := Variety.take(other.work.store, str(need.def_id), missing)
				missing -= amount(got)
				Variety.add(work.inputs, got)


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
	for unit: Dictionary in units:
		if bool(unit.work.get("endless", false)) and not str(unit.work.recipe).is_empty():
			unit.work.left = BATCH_LIMIT
	_feed(units, recipes)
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
	if str(unit.type) in MAKERS:
		var recipe: Dictionary = recipes.call(str(work.recipe))
		var each := seconds_for(recipe)
		var made: Dictionary = recipe.outputs[0]
		work.made = float(work.made) + seconds / each
		var room := (STOCK_ROOM - amount(work.store)) / int(made.qty)
		var pieces := mini(floori(float(work.made)), mini(room, possible(work, recipe)))
		for i in maxi(0, pieces):
			var used := {}
			for need: Dictionary in _needs(recipe):
				Variety.add(used, Variety.take(work.inputs, str(need.def_id), int(need.qty)))
			# Pure materials give more, saved up until it is a whole piece.
			work.extra = float(work.get("extra", 0.0)) + int(made.qty) * MOST_EXTRA * float(Variety.grade(used).purity)
			var more := floori(float(work.extra))
			work.extra = float(work.extra) - more
			Variety.add(work.store, {Variety.carry(str(made.def_id), used): int(made.qty) + more})
		if pieces > 0:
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
	for key: String in ["at", "fuel", "made", "extra"]:
		if typeof(saved.get(key)) in [TYPE_INT, TYPE_FLOAT]:
			out[key] = maxf(0.0, float(saved[key]))
	out.at = minf(out.at, now)
	out.fuel = minf(out.fuel, FUEL_ROOM)
	for key: String in ["store", "inputs"]:
		var stock: Variant = saved.get(key, {})
		for saved_id: Variant in stock if stock is Dictionary else {}:
			var id := Variety.safe(str(saved_id))
			if known.call(id) and int(stock[saved_id]) > 0:
				out[key][id] = mini(int(out[key].get(id, 0)) + int(stock[saved_id]), SAVED_MOST)
	out.feed = bool(saved.get("feed", true))
	out.endless = bool(saved.get("endless", false))
	out.share = bool(saved.get("share", false))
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
