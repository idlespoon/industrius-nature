extends RefCounted

## What lies under the ground of a planet: ore, water and gas for wells, mines and factories. It follows from the id
## of the world, so it is the same for everybody, at any time, even while an uncharted world is closed.
## Part of version 1 of the uncharted worlds: see VERSIONS in game/frontier.gd before changing anything here.

const Galaxy = preload("res://game/galaxy.gd")
const Frontier = preload("res://game/frontier.gd")
const KINDS := ["ore", "water", "gas"]
const MAP_SHOWS_SPOTS := false ## The landing map marks every deposit. False once finding them is the work of the scanner.
## How much of each a kind of world has, from 0 to 1.
const WEALTH := {
	"verdant": [0.7, 1.0, 0.4], "scorched": [1.0, 0.0, 0.8], "glacial": [0.7, 1.0, 0.4], "toxic": [0.5, 0.5, 1.0], "dunes": [0.9, 0.2, 0.6],
	"shard": [1.0, 0.1, 0.3], "fungal": [0.5, 0.9, 0.6], "husk": [1.0, 0.15, 0.5],
	"valley": [0.8, 0.9, 0.4], "moon": [1.0, 0.15, 0.4], "desert": [0.9, 0.2, 0.7], "ice": [0.7, 1.0, 0.5], "alien": [0.6, 0.6, 0.9], "city": [0.5, 0.3, 0.4],
	"cloud": [0.5, 0.6, 1.0], "ocean": [0.4, 1.0, 0.7], "steppe": [0.8, 0.5, 0.6],
}
const ORE_OF := {
	"iron_deposit": "iron_ore", "copper_deposit": "copper_ore", "cobalt_deposit": "cobalt_ore", "lunite_deposit": "lunite_ore", "cryo_deposit": "cryo_crystal",
	"lumen_growth": "lumen_resin", "scrap_pile": "scrap_metal",
}
const MAIN := {"valley": "iron_ore", "moon": "iron_ore", "desert": "copper_ore", "ice": "cryo_crystal", "alien": "lumen_resin", "city": "scrap_metal", "cloud": "iron_ore", "ocean": "copper_ore", "steppe": "copper_ore"}

static var _spots := {} # site id -> what spots() found


static func _kind(site_id: String) -> String:
	var site: Dictionary = Galaxy.SITES.get(site_id, {})
	var kind := str(site.get("wild", site.get("biome", site.get("kind", ""))))
	return kind if WEALTH.has(kind) else str(site.get("kind", ""))


## The rich places of a world: {"kind", "at": Vector2 from its middle, "reach": metres, "power": 0 to 1}.
static func spots(site_id: String) -> Array:
	if _spots.has(site_id):
		return _spots[site_id]
	var out := []
	var wealth: Array = WEALTH.get(_kind(site_id), [])
	if not wealth.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = Frontier.number_of(site_id + ":riches")
		var wild := Galaxy.is_wild(site_id)
		var wide := bool(Galaxy.SITES[site_id].get("wide", false)) # kilometres of ground, so more places and farther apart
		var level: Array[Vector3] = []
		if wild:
			level = Frontier.plots(site_id)
		for i in (level.size() + 9 if wild else (26 if wide else 9)):
			var pick := rng.randf() * (float(wealth[0]) + float(wealth[1]) + float(wealth[2]))
			var kind := 0
			while kind < 2 and pick >= float(wealth[kind]):
				pick -= float(wealth[kind])
				kind += 1
			var at := Vector2.from_angle(rng.randf() * TAU)
			if i < level.size(): # every level piece of ground has something under it
				at = Vector2(level[i].x, level[i].y) + at * level[i].z * rng.randf_range(0.0, 0.35)
			else:
				at *= rng.randf_range(90.0, 540.0 if wild else (1500.0 if wide else 140.0))
			out.append({"kind": KINDS[kind], "at": at.snapped(Vector2.ONE * 0.1), "reach": snappedf(rng.randf_range(22.0, 44.0), 0.1), "power": snappedf(rng.randf_range(0.55, 1.0), 0.01)})
	_spots[site_id] = out
	return out


## How rich the ground is at a point: {"ore", "water", "gas"}, each from 0 to 1. position is relative to the middle
## of the world. Away from the rich places there is a little of whatever the world has at all.
static func richness(site_id: String, position: Vector3) -> Dictionary:
	var out := {"ore": 0.0, "water": 0.0, "gas": 0.0}
	var wealth: Array = WEALTH.get(_kind(site_id), [])
	for i in wealth.size():
		out[KINDS[i]] = 0.15 * float(wealth[i])
	for spot: Dictionary in spots(site_id):
		var near := 1.0 - smoothstep(0.35, 1.0, Vector2(position.x, position.z).distance_to(spot.at) / float(spot.reach))
		out[spot.kind] = maxf(out[spot.kind], near * float(spot.power))
	return out


## The ore that a mine brings up on this world.
static func ore_of(site_id: String) -> String:
	var kind := _kind(site_id)
	if MAIN.has(kind):
		return MAIN[kind]
	var best := ""
	var most := 0
	var ores: Dictionary = Frontier.KINDS.get(kind, {}).get("ore", {})
	for id: String in ores:
		if ORE_OF.has(id) and int(ores[id]) > most:
			most = int(ores[id])
			best = ORE_OF[id]
	return best
