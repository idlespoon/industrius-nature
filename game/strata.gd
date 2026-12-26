extends RefCounted

## What a scanner can find on a world, and where: the ore, water and gas of game/riches.gd, more materials on top of
## those, and the variety each deposit holds. All of it follows from the id of the world, so the server and every client
## agree and nothing is saved. Players have machines on these places: never move a deposit or change what is in it.

const Variety = preload("res://items/variety.gd")
const Riches = preload("res://game/riches.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Frontier = preload("res://game/frontier.gd")

const OIL := "crude_oil"
const GAS := "raw_gas"
const WATER := "water"
## What a kind of world has besides its main ore, water and gas.
const MORE := {
	"verdant": ["crude_oil", "silica", "copper_ore"], "scorched": ["titanium_ore", "crude_oil", "cobalt_ore"], "glacial": ["crude_oil", "titanium_ore", "iron_ore"],
	"toxic": ["crude_oil", "silica", "iron_ore"], "dunes": ["silica", "crude_oil", "cobalt_ore"], "shard": ["titanium_ore", "silica", "cryo_crystal"],
	"fungal": ["crude_oil", "silica", "copper_ore"], "husk": ["titanium_ore", "silica", "lunite_ore"],
	"valley": ["copper_ore", "crude_oil", "silica"], "moon": ["lunite_ore", "titanium_ore", "silica"], "desert": ["silica", "crude_oil", "cobalt_ore"],
	"ice": ["iron_ore", "crude_oil", "cobalt_ore"], "alien": ["crude_oil", "copper_ore", "silica"], "city": ["titanium_ore", "copper_ore", "crude_oil"],
	"cloud": ["lunite_ore", "silica", "titanium_ore"], "ocean": ["silica", "crude_oil", "iron_ore"], "steppe": ["iron_ore", "silica", "crude_oil"],
}
## In the narrow home valley few places are free, so its deposits lie on those. Found with tests/strata_places.gd.
const PLACES := {
	"industria": {
		"iron_ore": [Vector2(-32, -32), Vector2(48, 72)], "crude_oil": [Vector2(32, -32), Vector2(-48, 112), Vector2(48, -176)],
		"copper_ore": [Vector2(-48, 16), Vector2(8, -88)], "silica": [Vector2(-48, -104), Vector2(-48, -176)],
	},
}
const TRACES := 0.1 # away from the deposits of the materials above
## These go only into a refinery, and what comes out has no variety of its own.
const REFINED_ONLY := ["crude_oil", "raw_gas", "silica"]
const COLORS := {
	"iron_ore": Color(0.86, 0.55, 0.42), "copper_ore": Color(1.0, 0.6, 0.28), "cobalt_ore": Color(0.38, 0.55, 1.0), "lunite_ore": Color(0.82, 0.86, 1.0),
	"titanium_ore": Color(0.72, 0.8, 0.78), "cryo_crystal": Color(0.45, 0.95, 1.0), "silica": Color(1.0, 0.9, 0.62), "crude_oil": Color(0.78, 0.5, 0.95),
	"raw_gas": Color(0.6, 1.0, 0.62), "water": Color(0.35, 0.72, 1.0), "lumen_resin": Color(0.9, 0.5, 1.0), "scrap_metal": Color(0.75, 0.75, 0.72),
}

static var _places := {} # site id + material -> deposits


## Everything a scanner can look for here, ores first.
static func materials(site_id: String) -> Array[String]:
	var out: Array[String] = []
	var kind := Riches._kind(site_id)
	if not Riches.WEALTH.has(kind):
		return out
	var main := Riches.ore_of(site_id)
	if not main.is_empty():
		out.append(main)
	for id: String in MORE.get(kind, []):
		if not out.has(id):
			out.append(id)
	if float(Riches.WEALTH[kind][1]) > 0.0:
		out.append(WATER)
	if float(Riches.WEALTH[kind][2]) > 0.0:
		out.append(GAS)
	return out


## The entry of Riches that a material follows here, or "".
static func _rich_kind(site_id: String, material: String) -> String:
	if material == WATER:
		return "water"
	if material == GAS:
		return "gas"
	return "ore" if material == Riches.ore_of(site_id) else ""


static func _wealth(site_id: String, material: String) -> float:
	var kind := _rich_kind(site_id, material)
	if kind.is_empty():
		return 0.0
	return float(Riches.WEALTH[Riches._kind(site_id)][Riches.KINDS.find(kind)])


## The deposits of a material: {"at": Vector2 from the middle of the world, "reach", "power", "variety": item id}.
static func deposits(site_id: String, material: String) -> Array:
	var key := site_id + ":" + material
	if _places.has(key):
		return _places[key]
	var out := []
	if material in materials(site_id):
		var kind := _rich_kind(site_id, material)
		var places: Array = (PLACES.get(site_id, {}) as Dictionary).get(material, [])
		for i in places.size():
			out.append({"at": places[i], "reach": [40.0, 34.0, 30.0][i], "power": [0.7, 0.9, 1.0][i]})
		if not kind.is_empty():
			for spot: Dictionary in Riches.spots(site_id):
				if str(spot.kind) == kind:
					out.append({"at": spot.at, "reach": spot.reach, "power": spot.power})
		elif places.is_empty():
			var rng := RandomNumberGenerator.new()
			rng.seed = Frontier.number_of(site_id + ":strata:" + material)
			var wild := Galaxy.is_wild(site_id)
			var wide := bool(Galaxy.SITES[site_id].get("wide", false)) # kilometres of ground, as in Riches
			for i in (4 if wild else (9 if wide else 3)):
				# On a wide world the first lies near the pads, so that nobody has to cross it to begin.
				var far := 460.0 if wild else (1500.0 if wide and i > 0 else 140.0)
				var at := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80.0, far)
				if wild and i == 0: # one of them under level ground, where a machine surely fits
					var plots := Frontier.plots(site_id)
					var plot: Vector3 = plots[rng.randi() % plots.size()]
					at = Vector2(plot.x, plot.y) + Vector2.from_angle(rng.randf() * TAU) * plot.z * 0.4
				out.append({"at": at.snapped(Vector2.ONE * 0.1), "reach": snappedf(rng.randf_range(24.0, 44.0), 0.1), "power": snappedf(rng.randf_range(0.5, 1.0), 0.01)})
		var two := varieties(site_id, material)
		for i in out.size():
			out[i].variety = two[1 if Frontier.number_of("%s:%s:which:%d" % [site_id, material, i]) % 3 == 0 else 0]
	_places[key] = out
	return out


## The two varieties of a material on a world: the usual one and the one in every third deposit or so.
static func varieties(site_id: String, material: String) -> Array[String]:
	if not Variety.NAMES.has(material):
		return [material, material]
	var names: Array = Variety.NAMES[material]
	var system: Dictionary = Galaxy.SYSTEMS.get(str(Galaxy.SITES[site_id].system), {})
	# The best varieties lie far out.
	var far := clampf((system.get("star", Vector2.ZERO) as Vector2).length() / 9.0, 0.0, 2.6)
	var roll := Frontier.number_of(site_id + ":variety:" + material)
	var usual := clampi(roundi(far * 0.8 + (roll % 100) / 50.0), 0, 4)
	var other := clampi(usual + 1 + (roll / 100) % 2, 0, 5)
	return [material + Variety.MARK + names[usual], material + Variety.MARK + names[other]]


## How much of a material there is at a point, 0 to 1. position is from the middle of the world; height does not count.
static func density(site_id: String, material: String, position: Vector3) -> float:
	return look(site_id, material, position).rich


## {"rich": 0 to 1, "variety": item id}: how much there is at a point and which variety.
static func look(site_id: String, material: String, position: Vector3) -> Dictionary:
	if not material in materials(site_id):
		return {"rich": 0.0, "variety": material}
	var kind := _rich_kind(site_id, material)
	var rich := TRACES if kind.is_empty() else 0.15 * _wealth(site_id, material)
	var variety: String = varieties(site_id, material)[0]
	var flat := Vector2(position.x, position.z)
	for spot: Dictionary in deposits(site_id, material):
		var here := (1.0 - smoothstep(0.35, 1.0, flat.distance_to(spot.at) / float(spot.reach))) * float(spot.power)
		if here > rich:
			rich = here
			variety = spot.variety
	return {"rich": rich, "variety": variety}


## What a mine would dig at a point: the ore there is most of. The main ore wins when it is close.
static func ore_at(site_id: String, position: Vector3) -> Dictionary:
	var out := {"rich": 0.0, "variety": ""}
	for id: String in materials(site_id):
		if id in [OIL, GAS, WATER]:
			continue
		var here := look(site_id, id, position)
		if out.variety.is_empty() or float(here.rich) > float(out.rich) + 0.02:
			out = here
	return out


## The nearest deposit of a material: {"way": Vector2 to its middle, "spot"}, or {}.
static func nearest(site_id: String, material: String, position: Vector3) -> Dictionary:
	var out := {}
	for spot: Dictionary in deposits(site_id, material):
		var way: Vector2 = spot.at - Vector2(position.x, position.z)
		if out.is_empty() or way.length() < (out.way as Vector2).length():
			out = {"way": way, "spot": spot}
	return out


static func direction(way: Vector2) -> String:
	return ["east", "southeast", "south", "southwest", "west", "northwest", "north", "northeast"][posmod(roundi(way.angle() / (PI / 4.0)), 8)]


static func machine_for(material: String) -> String:
	return {OIL: "pumpjack", GAS: "gas_tap", WATER: "well"}.get(material, "mine")
