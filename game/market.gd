extends RefCounted

## What stations and trade terminals buy and sell. Prices differ from world to world and drift slowly.

const Galaxy = preload("res://game/galaxy.gd")
const DRIFT_SECONDS := 1200
const SELL_CUT := 0.94

## Trade goods live in the ship's freight bay, not in a backpack. home sells cheap, wants pays well.
const GOODS := {
	"water_ice": {"name": "Water Ice", "price": 8, "home": ["frosthollow", "tidewater", "zephyr"], "wants": ["cinder", "rustfall"]},
	"rations": {"name": "Hydroponic Rations", "price": 12, "home": ["industria", "tidewater"], "wants": ["cinder", "frosthollow", "nocturne"]},
	"refined_metal": {"name": "Refined Metal", "price": 18, "home": ["cinder", "rustfall"], "wants": ["meridian", "tidewater", "zephyr"]},
	"coolant": {"name": "Reactor Coolant", "price": 24, "home": ["frosthollow"], "wants": ["meridian", "rustfall"]},
	"biogel": {"name": "Living Biogel", "price": 36, "home": ["glowmire", "zephyr"], "wants": ["meridian", "industria"]},
	"medicine": {"name": "Medicine", "price": 42, "home": ["meridian", "nocturne"], "wants": ["glowmire", "rustfall", "cinder", "zephyr"]},
	"machine_parts": {"name": "Machine Parts", "price": 55, "home": ["industria", "meridian"], "wants": ["tidewater", "frosthollow", "glowmire", "nocturne"]},
	"relics": {"name": "Precursor Fragments", "price": 95, "home": ["rustfall", "glowmire"], "wants": ["meridian"]},
	"ghost_cores": {"name": "Ghost Cores", "price": 160, "home": ["glowmire", "nocturne"], "wants": ["industria", "tidewater"], "illegal": true},
}

## Patrols look into some of the ships that jump into patrolled space. Each level of hidden hold makes them look less closely.
const SCAN_CHANCE := 0.2
const SCAN_HIDDEN := 0.05
const FINE_SHARE := 0.25

## Materials for building and crafting, bought into and sold from the backpack.
const SUPPLIES := {
	"scrap_metal": 3, "copper_wire": 4, "fastener": 3, "iron_ingot": 7, "copper_ingot": 11, "iron_plate": 11,
	"circuit_board": 16, "steel_component": 22, "machine_frame": 95, "repair_kit": 15,
	"iron_ore": 2, "copper_ore": 2, "wood_plank": 3, "stone_brick": 3,
}

## Ammunition by the box: rounds in a box and its price. Markets never buy it back, because it is cheap to make.
const AMMO := {"energy_cell": [60, 12], "scatter_shell": [12, 14], "rail_slug": [6, 16], "nova_core": [2, 22]}

const UPGRADES := {
	"engine": {"name": "Ion Drive", "note": "+15% top speed per level", "price": 220},
	"shield": {"name": "Shield Emitter", "note": "+30% shield per level", "price": 260},
	"plating": {"name": "Hull Plating", "note": "+25% hull per level", "price": 200},
	"lasers": {"name": "Pulse Lasers", "note": "+25% damage per level", "price": 280},
	"hidden": {"name": "Hidden Hold", "note": "Patrols find illegal freight less often: 20% of the time at first, 5% less per level", "price": 240},
	"decks": {"name": "Extra Decks", "note": "Level 1 adds a lower deck to furnish, level 2 doubles it, level 3 adds a glass deck on top. The lift is by the airlock", "price": 300},
	"cargo": {"name": "Freight Racks", "note": "+50% freight room per level", "price": 180},
}
const UPGRADE_LEVELS := 3
const FREIGHT := {"wayfarer": 40, "drover": 120, "corsair": 60, "leviathan": 240}
const PAINT_PRICE := {1: 40, 2: 150, 3: 400}


static func upgrade_price(id: String, level: int) -> int:
	return int(UPGRADES[id].price) * level * level


static func freight_room(hull_id: String, level: int) -> int:
	return int(FREIGHT.get(hull_id, 40) * (1.0 + 0.5 * level))


## What a patrol takes from a hold, as {goods: how many}, and the fine for it.
static func contraband(cargo: Dictionary) -> Dictionary:
	var found := {}
	var fine := 0
	for id: String in cargo:
		if bool(GOODS[id].get("illegal", false)):
			found[id] = int(cargo[id])
			fine += roundi(int(cargo[id]) * int(GOODS[id].price) * FINE_SHARE)
	return {"goods": found, "fine": fine}


static func scan_chance(hidden_level: int) -> float:
	return maxf(0.0, SCAN_CHANCE - SCAN_HIDDEN * hidden_level)


static func freight_used(cargo: Dictionary) -> int:
	var total := 0
	for id: String in cargo:
		total += int(cargo[id])
	return total


static func price(site: String, id: String, bucket: int) -> int:
	var good: Dictionary = GOODS[id]
	var factor := 1.0
	if site in good.home:
		factor = 0.68
	elif site in good.wants:
		factor = 1.5
	var swing := float(absi(hash("%s %s %d" % [site, id, bucket])) % 1000) / 1000.0
	return maxi(2, roundi(float(good.price) * factor * lerpf(0.88, 1.12, swing)))


static func sell_price(buy: int, bonus := 0.0) -> int:
	return maxi(1, floori(buy * minf(0.99, SELL_CUT + bonus)))


static func supply_sell_price(id: String) -> int:
	return maxi(1, floori(int(SUPPLIES[id]) * 0.6))


static func bucket_now() -> int:
	return int(preload("res://game/clock.gd").now()) / DRIFT_SECONDS
