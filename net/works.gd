extends RefCounted

## The machines players put on open ground, on the server: moves them on with the clock, takes orders from their
## owner and tells everybody what they are doing. The rules are in game/works.gd, their places in net/structures.gd.

const Works = preload("res://game/works.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Market = preload("res://game/market.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Clock = preload("res://game/clock.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Strata = preload("res://game/strata.gd")
const Variety = preload("res://items/variety.gd")
const BASE := 200 # numbers below this are for buildings with rooms
const LIMIT := 240

var land: Node # net/structures.gd
static var _known := {} # recipe id -> recipe a factory may run
var seen := {} # index -> [state, pieces in store], what players were told last


static func is_work(type: String) -> bool:
	return str((Catalog.TYPES.get(type, {}) as Dictionary).get("kind", "")) == "work"


## Why this character may not place another machine of this type, or "".
func owner_problem(character_id: String, type: String) -> String:
	var have := 0
	for index: int in land.structures:
		have += int(str(land.structures[index].owner) == character_id and str(land.structures[index].type) == type)
	return "You own %d of these already. Pack one up first." % have if have >= int(Works.MOST[type]) else ""


## What a spot has to offer, for the preview and for a new machine.
func ground(type: String, point: Vector3) -> Dictionary:
	var site: String = Galaxy.site_at(point)
	if site.is_empty():
		return {}
	var away: Vector3 = point - Galaxy.SITES[site].at
	match type:
		"mine":
			var here := Strata.ore_at(site, away)
			return {"rich": clampf(float(here.rich), Works.LEAST.mine, 1.0), "ore": str(here.variety)}
		"well":
			return {"rich": clampf(Strata.density(site, Strata.WATER, away), Works.LEAST.well, 1.0), "ore": ""}
		"pumpjack", "gas_tap":
			var here := Strata.look(site, Strata.OIL if type == "pumpjack" else Strata.GAS, away)
			return {"rich": float(here.rich), "ore": str(here.variety) if float(here.rich) > 0.0 else ""}
	return {"rich": 1.0, "ore": ""}


## One line for the preview.
func says(type: String, point: Vector3) -> String:
	var here := ground(type, point)
	if here.is_empty() or not Works.PER_HOUR.has(type):
		return ""
	if type != "well" and str(here.ore).is_empty():
		return "There is nothing for it under this world"
	var hour := roundi(Works.per_hour(type, float(here.rich), str(here.ore)))
	return "%d %s an hour here%s" % [hour, _title("water" if type == "well" else str(here.ore)), _richer(type, point, float(here.rich), str(here.ore))]


## Points the way to the nearest place that is clearly better, so nobody has to try every hill.
func _richer(type: String, point: Vector3, rich: float, ore: String) -> String:
	var site: String = Galaxy.site_at(point)
	var material := Strata.WATER if type == "well" else Variety.base(ore)
	var away: Vector3 = point - Galaxy.SITES[site].at
	var best := INF
	var way := Vector2.ZERO
	for spot: Dictionary in Strata.deposits(site, material):
		var to: Vector2 = spot.at - Vector2(away.x, away.z)
		if float(spot.power) > rich + 0.15 and to.length() < best:
			best = to.length()
			way = to
	if best == INF:
		return ""
	return ". Richer ground: %d m %s" % [roundi(best / 5.0) * 5, Strata.direction(way)]


func _title(item: String) -> String:
	var def: ItemDef = Items.catalog().get_def(item)
	return def.display_name if def != null else item


## The recipe a factory may run, or {}. Nothing that could be bought, made and sold again with a gain.
static func recipe(id: String) -> Dictionary:
	if not _known.has(id):
		var found := _allowed(id)
		if found.is_empty():
			return {}
		_known[id] = found
	return _known[id]


static func _allowed(id: String) -> Dictionary:
	var found: Dictionary = RecipeRegistry.get_recipe(id)
	if found.is_empty() or (found.outputs as Array).size() != 1 or str(found.outputs[0].def_id).begins_with(Catalog.DEED):
		return {}
	var made: Dictionary = found.outputs[0]
	var cost := 0.0
	for need: Dictionary in found.inputs:
		cost += float(need.qty) * _worth(str(need.def_id))
	if pays(str(made.def_id)) * int(made.qty) > cost:
		return {}
	return found


## The most anybody pays for a piece: markets or traders.
static func pays(item: String) -> int:
	return maxi(Market.supply_sell_price(item) if Market.SUPPLIES.has(item) else 0, int(Crafting.VALUES.get(item, 0)))


## The least somebody pays for a piece: at a market, with a trader who likes them, or for its ingredients.
static func _worth(item: String, deep := 0) -> float:
	var best := float(Market.SUPPLIES.get(item, INF))
	for faction: String in Crafting.SHOPS:
		for row: Array in Crafting.SHOPS[faction]:
			if str(row[0]) == item:
				best = minf(best, float(row[1]) * 0.8)
	for id: String in RecipeRegistry.all_ids():
		var other: Dictionary = RecipeRegistry.get_recipe(id)
		if deep > 4 or str(other.outputs[0].def_id) != item:
			continue
		var cost := 0.0
		for need: Dictionary in other.inputs:
			cost += float(need.qty) * _worth(str(need.def_id), deep + 1)
		best = minf(best, cost / float(other.outputs[0].qty))
	return best # endless when it has to be gathered by hand


## What a factory can make, or a refinery.
static func all_recipes(type := "factory") -> Array:
	return Array(RecipeRegistry.all_ids()).map(recipe).filter(func(one: Dictionary) -> bool: return not one.is_empty() and fits(one, type))


static func fits(one: Dictionary, type: String) -> bool:
	return (str(one.station_type) == "refinery") == (type == "refinery")


## A new machine learns what is under it.
func begin(data: Dictionary, point: Vector3) -> void:
	turn(Clock.now()) # what stood here before worked without it
	data.work = Works.blank(Clock.now())
	var here := ground(str(data.type), point)
	data.rich = float(here.get("rich", 0.5))
	data.ore = str(here.get("ore", ""))


## Moves every machine on to this moment.
func turn(now: float) -> void:
	var units := []
	for index: int in land.structures:
		var data: Dictionary = land.structures[index]
		if is_work(str(data.type)) and data.has("work") and not (data.work as Dictionary).is_empty():
			units.append({"index": index, "type": data.type, "owner": data.owner, "site": data.site, "at": Vector3(data.x, data.y, data.z), "rich": data.rich, "ore": data.ore, "work": data.work})
	if units.is_empty():
		return
	for group: Array in Works.groups(units):
		Works.advance(group, now, recipe)
	for unit: Dictionary in units:
		if str(unit.type) == "generator":
			unit.work.state = "" if float(unit.work.fuel) > 0.0 else "Out of fuel"
		elif str(unit.work.state).is_empty():
			unit.work.state = Works.idle(unit, recipe)
	Persist.mark_world_dirty()


## What everybody can read on a machine: index -> [why it stands still or "", pieces in store].
func signs() -> Dictionary:
	var out := {}
	for index: int in land.structures:
		var data: Dictionary = land.structures[index]
		if is_work(str(data.type)) and data.has("work") and not (data.work as Dictionary).is_empty():
			out[index] = [str(data.work.state), Works.amount(data.work.store) if str(data.type) != "generator" else floori(float(data.work.fuel) / 10.0) * 10]
	return out


## For the panel of its owner.
func show(player: Node3D, data: Dictionary) -> Dictionary:
	var work: Dictionary = data.work
	var out := {"state": work.state, "fuel": work.fuel, "store": work.store, "inputs": work.inputs, "recipe": work.recipe, "left": work.left, "rich": data.rich, "ore": data.ore, "bag": {}}
	out.feed = work.feed
	out.endless = work.endless
	out.share = work.share
	var ids := {}
	for id: String in Works.FUEL:
		ids[id] = true
	for need: Dictionary in _needs(work):
		ids[str(need.def_id)] = true
	for id: String in ids:
		out.bag[id] = player.inventory.count_def(id)
	# How much power there is where it stands.
	var given := 0.0
	var wanted := 0.0
	for group: Array in Works.groups(_near(data)):
		if group.any(func(unit: Dictionary) -> bool: return int(unit.index) == int(data.index)):
			for unit: Dictionary in group:
				if str(unit.type) == "generator":
					given += Works.POWER if float(unit.work.fuel) > 0.0 else 0.0
				else:
					wanted += float(Works.NEEDS[str(unit.type)])
	out.power = [given, wanted]
	out.made = work.made
	out.bring = _brought(data) if bool(work.feed) else {}
	if str(data.type) in Works.MAKERS:
		out.locked = {}
		for one: Dictionary in all_recipes(str(data.type)):
			var why := _locked(player, one)
			if not why.is_empty():
				out.locked[str(one.id)] = why
	return out


## What the machines around one bring up in an hour at full power: plain id -> pieces.
func _brought(data: Dictionary) -> Dictionary:
	var out := {}
	for group: Array in Works.groups(_near(data)):
		if not group.any(func(unit: Dictionary) -> bool: return int(unit.index) == int(data.index)):
			continue
		for unit: Dictionary in group:
			if Works.PER_HOUR.has(str(unit.type)):
				var other: Dictionary = land.structures[int(unit.index)]
				var item := Strata.WATER if str(unit.type) == "well" else Variety.base(str(other.ore))
				if not item.is_empty():
					out[item] = float(out.get(item, 0.0)) + Works.per_hour(str(unit.type), float(other.rich), str(other.ore))
	return out


func _near(data: Dictionary) -> Array:
	var out := []
	for index: int in land.structures:
		var other: Dictionary = land.structures[index]
		if is_work(str(other.type)) and str(other.owner) == str(data.owner) and str(other.site) == str(data.site):
			out.append({"index": index, "type": other.type, "owner": other.owner, "site": other.site, "at": Vector3(other.x, other.y, other.z), "work": other.work})
	return out


func _needs(work: Dictionary) -> Array:
	var wanted := recipe(str(work.recipe)) if not str(work.recipe).is_empty() else {}
	return Works._needs(wanted) if not wanted.is_empty() else []


const SHARED := ["take", "supply", "fuel"] # what others may do at a shared machine


## Whether somebody may use a machine of another player: its owner shares it, and they are in the same company
## (recruits may not) or both belong to the settlement it stands in.
func helps(cid: String, data: Dictionary) -> bool:
	var owner := str(data.owner)
	if not is_work(str(data.type)) or cid.is_empty() or cid == owner or not bool((data.get("work", {}) as Dictionary).get("share", false)):
		return false
	var company: Node = land._company()
	if company != null:
		var crew: String = company.crew_of(owner)
		if not crew.is_empty() and company.is_in_crew(cid, crew) and int(company.rank_in(cid, crew)) <= int(company.MEMBER):
			return true
	var town: int = land.towns.at(land.at(data))
	return town >= 0 and land.towns.belongs(town, cid) and land.towns.belongs(town, owner)


## Orders from the owner's panel. Returns what to tell them.
func order(player: Node3D, data: Dictionary, kind: String, id: String, value: int) -> String:
	turn(Clock.now())
	var work: Dictionary = data.work
	match kind:
		"fuel":
			if str(data.type) != "generator" or not Works.FUEL.has(id):
				return "That does not burn."
			var room := floori((Works.FUEL_ROOM - float(work.fuel)) / float(Works.FUEL[id]))
			var many := mini(player.inventory.count_def(id), room)
			if value > 0:
				many = mini(many, value)
			if many <= 0:
				return "The tank is full." if room <= 0 else "You have no %s with you." % _title(id).to_lower()
			player.inventory.consume_def(id, many)
			work.fuel = minf(Works.FUEL_ROOM, float(work.fuel) + many * float(Works.FUEL[id]))
			return "%d %s in the tank." % [many, _title(id).to_lower()]
		"take":
			var got := 0
			for item: String in (work.store as Dictionary).keys():
				if not id.is_empty() and item != id:
					continue
				var moved := _to_bag(player, item, int(work.store[item]))
				got += moved
				work.store[item] = int(work.store[item]) - moved
				if int(work.store[item]) <= 0:
					work.store.erase(item)
			if got == 0:
				return "There is nothing to take." if Works.amount(work.store) == 0 else "Your bag is full."
			if str(player.character_id) != str(data.owner):
				land._tell_owner(data, "%s took %d pieces from your %s." % [str(player.display_name).get_slice("#", 0), got, str(Catalog.spec(str(data.type)).name).to_lower()])
			return "%d pieces are in your bag." % got
		"share":
			work.share = value == 1
			return "Your company and the members of this settlement may use it." if work.share else "Only you can use it."
		"feed":
			work.feed = value == 1
			return "It takes what it needs from your machines around it." if work.feed else "It only gets what you bring."
		"make":
			if not str(data.type) in Works.MAKERS:
				return "It makes one thing only."
			var wanted := recipe(id)
			if wanted.is_empty() or not fits(wanted, str(data.type)):
				return "It cannot make that."
			var why := _locked(player, wanted)
			if not why.is_empty():
				return why
			# 0 means until somebody stops it.
			if value < 0 or value > Works.BATCH_LIMIT:
				return "Between 1 and %d at a time." % Works.BATCH_LIMIT
			if str(work.recipe) != id:
				work.made = 0.0
			work.recipe = id
			work.left = value if value > 0 else Works.BATCH_LIMIT
			work.endless = value == 0
			# What the new order has no use for goes to the finished goods, to be taken out.
			var useful := _needs(work).map(func(need: Dictionary) -> String: return str(need.def_id))
			for item: String in (work.inputs as Dictionary).keys():
				if not useful.has(Variety.base(item)):
					work.store[item] = int(work.store.get(item, 0)) + int(work.inputs[item])
					work.inputs.erase(item)
			return "Order taken: %s, %s." % [_title(str(wanted.outputs[0].def_id)).to_lower(), "until you stop it" if value == 0 else "%d times" % value]
		"supply":
			if Works.amount(work.store) > Works.STOCK_ROOM:
				return "Take out what lies ready first."
			var put := 0
			for need: Dictionary in _needs(work):
				var item := str(need.def_id)
				var many := mini(mini(int(need.qty) * int(work.left), Works.STOCK_ROOM) - Variety.count(work.inputs, item), player.inventory.count_def(item))
				if many > 0:
					Variety.add(work.inputs, player.inventory.take_def(item, many))
					put += many
			return "%d pieces went into the machine." % put if put > 0 else "You carry nothing it still needs."
		"stop":
			work.left = 0
			work.endless = false
			work.made = 0.0
			for item: String in (work.inputs as Dictionary).keys():
				work.store[item] = int(work.store.get(item, 0)) + int(work.inputs[item])
			work.inputs.clear()
			return "Order stopped. The materials are with the finished goods."
	return ""


## Why this player cannot order something yet: the same ranks and blueprints as at a workbench.
func _locked(player: Node3D, wanted: Dictionary) -> String:
	if int(player.level) < int(wanted.min_level):
		return "You need level %d for that." % int(wanted.min_level)
	var journal := land.get_node_or_null("/root/Journal")
	return str(journal.block_for(str(player.character_id), str(wanted.id))) if journal != null and journal.active else ""


func _to_bag(player: Node3D, item: String, many: int) -> int:
	var def: ItemDef = Items.catalog().get_def(item)
	if def == null:
		return 0
	var left := many
	while left > 0:
		var piece := mini(left, def.max_stack)
		var rest: ItemInstance = player.inventory.add_or_stack(Items.catalog().make_instance(item, piece))
		left -= piece - (rest.quantity if rest != null else 0)
		if rest != null:
			break
	return many - left


## What still has to leave a machine before it can be packed up, or "".
func pack_problem(data: Dictionary) -> String:
	turn(Clock.now())
	if Works.amount(data.work.store) > 0 or Works.amount(data.work.inputs) > 0:
		return "Take everything out of it first."
	return ""
