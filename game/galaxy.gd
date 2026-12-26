extends RefCounted

## Every star system, body and landing site. Data only, shared by the server and clients.
##
## The world is one scene. Landing sites sit far apart on the ground plane, ship interiors sit in
## slots high above it, and space itself is only simulated: ships there have a pose in "space units"
## and each client draws the planets around its own ship.

const HOME_SYSTEM := "halcyon"
const HOME_SITE := "industria"

const SHIP_ALTITUDE := 2000.0
const SHIP_SPACING := 200.0
const SHIP_SLOTS := 96
## Everything a player may stand on lies inside this box. Uncharted worlds have their places in a row at z 6000.
const PLAY_BOUNDS := AABB(Vector3(-400, -60, -600), Vector3(19800, 2400, 16800))

const JUMP_FUEL_PER_LY := 4.0
const MAX_FUEL := 100.0

## Colours are the ones the sky, light and ground use at each landing site.
static var SITES := {
	"industria": {
		"name": "Industria Valley", "system": "halcyon", "body": "industria", "kind": "valley",
		"at": Vector3(0, 0, 0), "danger": "Low",
		"note": "Home. The arrival outpost, a workshop town and the old research station.",
	},
	"cinder": {
		"name": "Cinder Crater", "system": "halcyon", "body": "cinder", "kind": "planet", "biome": "moon",
		"at": Vector3(1500, 0, 0), "seed": 71, "danger": "Low",
		"note": "A grey moon with iron in every rock and no weather at all.",
	},
	"rustfall": {
		"name": "Rustfall Basin", "system": "kestrel", "body": "rustfall", "kind": "planet", "biome": "desert",
		"at": Vector3(3000, 0, 0), "seed": 204, "danger": "Medium",
		"note": "Red dust, copper veins and the wrecks of the first survey fleet.",
	},
	"frosthollow": {
		"name": "Frosthollow", "system": "vesper", "body": "frosthollow", "kind": "planet", "biome": "ice",
		"at": Vector3(4500, 0, 0), "seed": 318, "danger": "Medium",
		"note": "A frozen shelf under a green sky. Crystals grow where the ice splits.",
	},
	"tidewater": {
		"name": "Tidewater", "system": "tidewater", "body": "pelagos", "kind": "ocean", "biome": "ocean", "pads": 2,
		"at": Vector3(6000, 0, 0), "seed": 4711, "danger": "Low",
		"note": "Islands, a harbor and a deep blue sea. Bring a boat, or something that dives.",
	},
	"glowmire": {
		"name": "Glowmire", "system": "ashmere", "body": "glowmire", "kind": "planet", "biome": "alien",
		"at": Vector3(7500, 0, 0), "seed": 433, "danger": "High",
		"note": "Violet jungle that lights itself at dusk. Little of it has been catalogued.",
	},
	"nocturne": {
		"name": "Nocturne City", "system": "veil", "body": "nocturne", "kind": "planet", "biome": "city",
		"at": Vector3(9900, 0, 0), "seed": 909, "danger": "Medium",
		"note": "A city on the side of its world that never sees the sun. It rains. Everything is for sale, memories too.",
	},
	"zephyr": {
		"name": "Zephyr Isles", "system": "lumen", "body": "zephyr", "kind": "planet", "biome": "cloud", "glide": true,
		"at": Vector3(11400, 0, 0), "seed": 626, "danger": "Medium",
		"note": "Islands over a sea of clouds. The wind carries you up, and the air is thick enough to glide on. Hold jump.",
	},
	"saffra": {
		"name": "Saffra", "system": "halcyon", "body": "saffra", "kind": "planet", "biome": "steppe", "wide": true, "reach": 2060.0,
		"at": Vector3(6000, 0, 14000), "seed": 5150, "danger": "Low",
		"note": "Four kilometres of gold grass and salt pans, and a track to every end of it. Bring something with wheels.",
	},
	"meridian": {
		"name": "Meridian Station", "system": "kestrel", "body": "meridian", "kind": "station",
		"at": Vector3(8400, 0, 0), "danger": "None",
		"note": "Free port. Fuel, repairs, ship upgrades and a cargo market.",
	},
}

## star: map position in light years. Body positions are in space units around the star.
static var SYSTEMS := {
	"halcyon": {
		"name": "Halcyon", "star": Vector2(0, 0), "star_color": Color(1.0, 0.9, 0.72), "nebula": Color(0.10, 0.16, 0.32),
		"danger": "Patrolled", "pirates": 0,
		"bodies": {
			"industria": {"name": "Industria", "kind": "planet", "at": Vector3(0, -150, -2600), "radius": 720.0, "colors": [Color(0.16, 0.35, 0.55), Color(0.26, 0.42, 0.2), Color(0.85, 0.9, 0.95)], "clouds": 0.55, "air": Color(0.45, 0.7, 1.0), "site": "industria"},
			"saffra": {"name": "Saffra", "kind": "planet", "at": Vector3(-2700, -420, -5200), "radius": 700.0, "colors": [Color(0.66, 0.48, 0.2), Color(0.82, 0.76, 0.62), Color(0.4, 0.28, 0.16)], "clouds": 0.2, "air": Color(0.6, 0.85, 0.8), "site": "saffra"},
			"cinder": {"name": "Cinder", "kind": "moon", "at": Vector3(2500, 420, -4100), "radius": 260.0, "colors": [Color(0.3, 0.3, 0.32), Color(0.5, 0.49, 0.47), Color(0.2, 0.2, 0.22)], "clouds": 0.0, "air": Color(0.4, 0.4, 0.45), "site": "cinder"},
			"halcyon_belt": {"name": "Halcyon Drift", "kind": "belt", "at": Vector3(-2600, 200, -3000), "radius": 520.0, "ore": "iron_ore", "rocks": 26},
		},
	},
	"kestrel": {
		"name": "Kestrel Reach", "star": Vector2(4.2, -2.6), "star_color": Color(1.0, 0.66, 0.4), "nebula": Color(0.32, 0.13, 0.09),
		"danger": "Contested", "pirates": 2,
		"bodies": {
			"rustfall": {"name": "Rustfall", "kind": "planet", "at": Vector3(-900, -250, -3300), "radius": 620.0, "colors": [Color(0.55, 0.24, 0.12), Color(0.75, 0.43, 0.22), Color(0.36, 0.15, 0.1)], "clouds": 0.15, "air": Color(1.0, 0.6, 0.35), "site": "rustfall"},
			"meridian": {"name": "Meridian Station", "kind": "station", "at": Vector3(1300, 100, -1900), "radius": 120.0, "site": "meridian"},
			"kestrel_belt": {"name": "Copper Shoals", "kind": "belt", "at": Vector3(2900, -200, -3800), "radius": 620.0, "ore": "copper_ore", "rocks": 30},
		},
	},
	"vesper": {
		"name": "Vesper", "star": Vector2(-3.6, -4.4), "star_color": Color(0.7, 0.85, 1.0), "nebula": Color(0.06, 0.26, 0.28),
		"danger": "Contested", "pirates": 2,
		"bodies": {
			"frosthollow": {"name": "Frosthollow", "kind": "planet", "at": Vector3(800, -100, -3000), "radius": 560.0, "colors": [Color(0.62, 0.78, 0.88), Color(0.86, 0.93, 0.97), Color(0.35, 0.55, 0.72)], "clouds": 0.35, "air": Color(0.6, 0.95, 0.95), "site": "frosthollow"},
			"boreas": {"name": "Boreas", "kind": "gas", "at": Vector3(-4600, 700, -7600), "radius": 1500.0, "colors": [Color(0.32, 0.5, 0.66), Color(0.55, 0.72, 0.8), Color(0.22, 0.34, 0.52)], "clouds": 0.0, "air": Color(0.5, 0.8, 1.0), "rings": true, "site": ""},
			"vesper_belt": {"name": "Shard Field", "kind": "belt", "at": Vector3(-1500, 100, -2600), "radius": 480.0, "ore": "stone", "rocks": 24},
		},
	},
	"ashmere": {
		"name": "Ashmere", "star": Vector2(1.4, -7.8), "star_color": Color(0.86, 0.62, 1.0), "nebula": Color(0.25, 0.08, 0.34),
		"danger": "Lawless", "pirates": 4,
		"bodies": {
			"glowmire": {"name": "Glowmire", "kind": "planet", "at": Vector3(0, -300, -3400), "radius": 680.0, "colors": [Color(0.2, 0.1, 0.36), Color(0.16, 0.45, 0.42), Color(0.6, 0.25, 0.6)], "clouds": 0.4, "air": Color(0.8, 0.45, 1.0), "site": "glowmire"},
			"pyre": {"name": "Pyre", "kind": "planet", "at": Vector3(3900, 500, -5200), "radius": 480.0, "colors": [Color(0.12, 0.08, 0.08), Color(0.9, 0.3, 0.06), Color(0.2, 0.12, 0.1)], "clouds": 0.0, "air": Color(1.0, 0.4, 0.15), "site": ""},
			"ashmere_belt": {"name": "Smuggler's Reef", "kind": "belt", "at": Vector3(-2700, -100, -3100), "radius": 640.0, "ore": "scrap_metal", "rocks": 30},
		},
	},
	"lumen": {
		"name": "Lumen", "star": Vector2(3.4, 5.0), "star_color": Color(1.0, 0.86, 0.66), "nebula": Color(0.3, 0.2, 0.12),
		"danger": "Contested", "pirates": 2,
		"bodies": {
			"zephyr": {"name": "Zephyr", "kind": "planet", "at": Vector3(-500, -180, -3200), "radius": 720.0, "colors": [Color(0.85, 0.7, 0.6), Color(0.96, 0.88, 0.8), Color(0.55, 0.62, 0.78)], "clouds": 0.85, "air": Color(1.0, 0.85, 0.65), "site": "zephyr"},
			"candle": {"name": "Candle", "kind": "moon", "at": Vector3(2600, 700, -4600), "radius": 240.0, "colors": [Color(0.5, 0.42, 0.36), Color(0.72, 0.62, 0.5), Color(0.3, 0.25, 0.24)], "clouds": 0.0, "air": Color(0.6, 0.5, 0.4), "site": ""},
			"lumen_belt": {"name": "Broken Crown", "kind": "belt", "at": Vector3(-3000, 260, -3600), "radius": 560.0, "ore": "iron_ore", "rocks": 28},
		},
	},
	"tidewater": {
		"name": "Pelagos", "star": Vector2(5.6, -6.4), "star_color": Color(1.0, 0.96, 0.9), "nebula": Color(0.05, 0.2, 0.3),
		"danger": "Patrolled", "pirates": 1,
		"bodies": {
			"pelagos": {"name": "Pelagos", "kind": "planet", "at": Vector3(-300, -150, -3000), "radius": 700.0, "colors": [Color(0.05, 0.28, 0.5), Color(0.1, 0.45, 0.6), Color(0.8, 0.76, 0.55)], "clouds": 0.6, "air": Color(0.4, 0.85, 1.0), "site": "tidewater"},
			"pelagos_belt": {"name": "Salt Line", "kind": "belt", "at": Vector3(2700, 250, -3400), "radius": 480.0, "ore": "iron_ore", "rocks": 22},
		},
	},
	"veil": {
		"name": "Veil", "star": Vector2(-7.4, 1.6), "star_color": Color(1.0, 0.45, 0.42), "nebula": Color(0.2, 0.05, 0.22),
		"danger": "Contested", "pirates": 3,
		"bodies": {
			"nocturne": {"name": "Nocturne", "kind": "planet", "at": Vector3(400, -200, -3100), "radius": 640.0, "colors": [Color(0.05, 0.06, 0.12), Color(0.13, 0.12, 0.22), Color(0.95, 0.5, 0.75)], "clouds": 0.45, "air": Color(0.55, 0.4, 1.0), "site": "nocturne"},
			"umbra": {"name": "Umbra", "kind": "gas", "at": Vector3(4300, 900, -8000), "radius": 1400.0, "colors": [Color(0.22, 0.08, 0.2), Color(0.45, 0.16, 0.3), Color(0.12, 0.05, 0.16)], "clouds": 0.0, "air": Color(1.0, 0.45, 0.7), "rings": true, "site": ""},
			"veil_belt": {"name": "Lantern Drift", "kind": "belt", "at": Vector3(-2600, 150, -3300), "radius": 540.0, "ore": "copper_ore", "rocks": 26},
		},
	},
}

static var SYSTEM_ORDER: Array = ["halcyon", "kestrel", "vesper", "tidewater", "ashmere", "veil", "lumen"]

const Frontier = preload("res://game/frontier.gd")

const PADS_PER_SITE := 4

## How large space is. The places of the bodies in SYSTEMS and in frontier.gd are written small and stretched once,
## at the start. Everything reads a planet's size from body(...).radius afterwards.
const WIDE := 20.0
const GROWN := 4.0


## The uncharted worlds join the ones that were made by hand.
static func _static_init() -> void:
	for id: String in SITES:
		placed[id] = SITES[id].at
	Frontier.chart(SITES, SYSTEMS, SYSTEM_ORDER)
	for system: String in SYSTEMS:
		for spec: Dictionary in SYSTEMS[system].bodies.values():
			spec.at = (spec.at as Vector3) * WIDE
			if not str(spec.kind) in ["belt", "station"]:
				spec.radius = float(spec.radius) * GROWN


## Every site that is somewhere now: site id -> its middle.
static var placed := {}


## Gives an uncharted world its place, or takes it away with Vector3.INF.
static func put(site: String, at: Vector3) -> void:
	if at == Vector3.INF:
		placed.erase(site)
		SITES[site].at = Frontier.NOWHERE
	else:
		placed[site] = at
		SITES[site].at = at


## An uncharted world. It lies nowhere until a ship lands on it; see net/wilds.gd.
static func is_wild(site: String) -> bool:
	return str(SITES.get(site, {}).get("kind", "")) == "wild"


static func pads(site: String) -> int:
	if is_wild(site): # as in game/landing_sites.gd
		return PADS_PER_SITE + 2 * Frontier.PLOTS
	return int(SITES.get(site, {}).get("pads", PADS_PER_SITE))


## Bays grow aft, so everything built in a small ship keeps its place in a bigger one.
const HULLS := {
	"wayfarer": {"name": "Wayfarer", "model": "Pancake", "bay_rows": 4, "bay_cols": 3, "hull": 100.0, "shield": 60.0, "speed": 1.0, "damage": 1.0, "price": 0, "note": "A light freighter. Room for a small base."},
	"drover": {"name": "Drover", "model": "Dispatcher", "bay_rows": 7, "bay_cols": 3, "hull": 180.0, "shield": 90.0, "speed": 0.9, "damage": 1.1, "price": 900, "note": "A hauler with a long build bay."},
	"corsair": {"name": "Corsair", "model": "Insurgent", "bay_rows": 5, "bay_cols": 3, "hull": 220.0, "shield": 160.0, "speed": 1.25, "damage": 1.7, "price": 2200, "note": "A fast gunship with a full bay."},
	"leviathan": {"name": "Leviathan", "model": "Imperial", "bay_rows": 8, "bay_cols": 5, "hull": 420.0, "shield": 260.0, "speed": 0.8, "damage": 2.0, "price": 5200, "note": "A capital hull. The bay is a small town."},
}
const HULL_ORDER := ["wayfarer", "drover", "corsair", "leviathan"]


static func body(system_id: String, body_id: String) -> Dictionary:
	return (SYSTEMS.get(system_id, {}) as Dictionary).get("bodies", {}).get(body_id, {})


static func site_body(site_id: String) -> Dictionary:
	var site: Dictionary = SITES.get(site_id, {})
	return body(str(site.get("system", "")), str(site.get("body", "")))


static func distance_ly(from_system: String, to_system: String) -> float:
	if not SYSTEMS.has(from_system) or not SYSTEMS.has(to_system):
		return INF
	return (SYSTEMS[from_system].star as Vector2).distance_to(SYSTEMS[to_system].star)


static func jump_cost(from_system: String, to_system: String) -> float:
	return ceilf(distance_ly(from_system, to_system) * JUMP_FUEL_PER_LY)


## Where a ship appears after a jump: short of the bodies, looking at them along -Z.
static func arrival_point(_system_id: String, slot: int) -> Vector3:
	return Vector3((slot % 6 - 2.5) * 60.0, 60.0 + (slot / 6) * 40.0, 300.0)


## Just above a body, on the side ships arrive from.
static func orbit_point(system_id: String, body_id: String, slot: int = 0) -> Vector3:
	var spec := body(system_id, body_id)
	if spec.is_empty():
		return arrival_point(system_id, slot)
	var away := Vector3((slot % 5 - 2) * 0.12, 0.25, 1.0).normalized()
	return (spec.at as Vector3) + away * (float(spec.radius) + maxf(260.0, float(spec.radius) * 0.3))


## The body whose surface is nearest, and how far it is: [id, metres].
static func nearest_body(system_id: String, pos: Vector3) -> Array:
	var best := ["", INF]
	var bodies: Dictionary = SYSTEMS[system_id].bodies
	for id: String in bodies:
		var gap := pos.distance_to(bodies[id].at) - float(bodies[id].radius)
		if gap < float(best[1]):
			best = [id, gap]
	return best


static func ship_origin(slot: int) -> Vector3:
	return Vector3(slot * SHIP_SPACING, SHIP_ALTITUDE, 0)


## The slot whose interior holds this point, or -1.
static func ship_slot_at(point: Vector3) -> int:
	if point.y < SHIP_ALTITUDE - 60.0:
		return -1
	var slot := roundi(point.x / SHIP_SPACING)
	return slot if slot >= 0 and slot < SHIP_SLOTS else -1


static func site_at(point: Vector3) -> String:
	if point.y > SHIP_ALTITUDE - 60.0:
		return ""
	var best := ""
	var best_d := 1.0
	for id: String in placed:
		var at: Vector3 = placed[id]
		var d := Vector2(point.x - at.x, point.z - at.z).length() / float(SITES[id].get("reach", 620.0))
		if d < best_d:
			best_d = d
			best = id
	return best
