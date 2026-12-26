extends RefCounted

## Where a ship can come down on an uncharted world: the survey beacon in the middle, and one yard beside every level
## piece of ground, so that players and their towns spread out. Everything follows from the id of the world, so it is
## known before anybody lands and is the same for everybody.
## Part of version 1 of the uncharted worlds: see VERSIONS in game/frontier.gd before changing where a yard lies.

const Galaxy = preload("res://game/galaxy.gd")
const Riches = preload("res://game/riches.gd")
const BEACON_PADS := 4 ## Pads by the beacon come first, then EACH for every yard.
const EACH := 2
const GAP := 30.0 ## Between the two pads of a yard.
const NEAR := 130.0 ## Buildings this close to a landing site count as standing there.
const SIDES := ["North", "Northeast", "East", "Southeast", "South", "Southwest", "West", "Northwest"]

static var _known := {}


## All landing sites of a world, the beacon first. Each is a Dictionary:
##   name    what it is called
##   at      the middle of its landing ground, from the middle of the world, y is the height of the ground
##   way     a fixed direction from the middle of the planet's globe, length 1, for a mark on it
##   town    Vector3(x, z, radius) of the level ground beside it, radius 0 at the beacon
##   ground  a few words about the land around it
##   ore, water, gas   from 0 to 1
static func of(site_id: String) -> Array:
	if not Galaxy.is_wild(site_id):
		return []
	if not _known.has(site_id):
		_known[site_id] = _survey(site_id)
	return _known[site_id]


static func pads(_site_id: String) -> int:
	return BEACON_PADS + EACH * Galaxy.Frontier.PLOTS


## The landing site that a pad belongs to.
static func of_pad(pad: int) -> int:
	return 0 if pad < BEACON_PADS else 1 + (pad - BEACON_PADS) / EACH


static func pads_of(index: int) -> Array:
	return range(BEACON_PADS) if index <= 0 else range(BEACON_PADS + (index - 1) * EACH, BEACON_PADS + index * EACH)


## Where a pad lies on the ground, from the middle of the world.
static func pad_spot(site_id: String, pad: int) -> Vector3:
	if pad < BEACON_PADS:
		return load("res://scenes/space/planet_site.gd").pad_spot(pad)
	var all := of(site_id)
	var home: Dictionary = all[clampi(of_pad(pad), 0, all.size() - 1)]
	return (home.at as Vector3) + Vector3(((pad - BEACON_PADS) % EACH - (EACH - 1) * 0.5) * GAP, 0, 0)


## The landing site closest to a point, measured from the middle of the world.
static func nearest(site_id: String, at: Vector3) -> int:
	var all := of(site_id)
	var best := 0
	for i in all.size():
		if Vector2(all[i].at.x - at.x, all[i].at.z - at.z).length() < Vector2(all[best].at.x - at.x, all[best].at.z - at.z).length():
			best = i
	return best


## Structures of players around a landing site.
static func buildings(site_id: String, index: int, structures: Dictionary) -> int:
	var at: Vector3 = of(site_id)[index].at
	var count := 0
	for one: Dictionary in structures.values():
		if str(one.get("site", "")) == site_id and Vector2(float(one.x) - at.x, float(one.z) - at.z).length() < NEAR:
			count += 1
	return count


static func _survey(site_id: String) -> Array:
	var land: Node3D = load("res://scenes/space/planet_site.gd").new() # only for the shape of the ground
	land.setup(site_id)
	var out := []
	var plots: Array[Vector3] = Galaxy.Frontier.plots(site_id)
	var yards: Array[Vector3] = Galaxy.Frontier.yards(site_id)
	var turn := float(int(Galaxy.SITES[site_id].seed) % 628) * 0.01
	for i in yards.size() + 1:
		var at := Vector3(0, 0, 26.0) if i == 0 else Vector3(yards[i - 1].x, 0, yards[i - 1].y)
		if i > 0:
			at.y = land.ground_at(at.x, at.z)
		var town := Vector3(0, 0, 0) if i == 0 else plots[i - 1]
		var rich := Riches.richness(site_id, at if i == 0 else Vector3(town.x, 0, town.y))
		# On the half of the globe that ships arrive on, spread like the seeds of a sunflower.
		var out_by := 0.0 if i == 0 else 0.3 + 0.5 * sqrt(float(i) / yards.size())
		var side := Vector2.from_angle(turn + i * 2.39996) * out_by
		var words := _ground(land, at)
		out.append({"name": "Survey beacon" if i == 0 else "%s %s" % [_side(at), words[0]], "at": at, "way": Vector3(side.x, side.y, sqrt(1.0 - side.length_squared())),
			"town": town, "ground": words[1], "ore": rich.ore, "water": rich.water, "gas": rich.gas})
	land.free()
	return out


static func _side(at: Vector3) -> String:
	return SIDES[posmod(roundi(atan2(at.x, -at.z) / TAU * 8.0), 8)]


## A word for the name of the place, and a line about the land within a short walk.
static func _ground(land: Node3D, at: Vector3) -> Array:
	var low := INF
	var high := -INF
	var wet := 0
	var sea := float(land.biome.get("sea", -INF))
	for k in 24:
		var way := Vector2.from_angle(TAU * k / 12.0) * (60.0 if k < 12 else 95.0)
		var y: float = land.ground_at(at.x + way.x, at.z + way.y)
		low = minf(low, y)
		high = maxf(high, y)
		if y < sea:
			wet += 1
	var shape := "gentle land" if high - low < 9.0 else ("rolling hills" if high - low < 20.0 else "steep hills")
	if wet >= 3:
		return ["Shore", "%s by %s" % [shape.capitalize().replace(" L", " l").replace(" H", " h"), {"scorched": "lava", "toxic": "acid pools"}.get(str(land.spec.wild), "open water")]]
	var word := "Flats" if high - low < 9.0 else ("Rise" if at.y > (low + high) * 0.5 + 2.0 else ("Hollow" if at.y < (low + high) * 0.5 - 2.0 else "Hills"))
	return [word, shape.capitalize().replace(" L", " l").replace(" H", " h")]


## A map of the world as seen from above, north at the top. Slow: call it from a thread, with land set up before.
static func chart(land: Node3D, points: int) -> Image:
	var image := Image.create(points, points, false, Image.FORMAT_RGBA8)
	var wide: float = land.rim()
	var each := wide * 2.0 / points
	var biome: Dictionary = land.biome
	var sea := float(biome.get("sea", -INF))
	var flat: Color = biome.flat
	var steep: Color = biome.steep
	var water: Color = biome.get("sea_color", flat)
	var row := PackedFloat32Array()
	row.resize(points)
	for z in points:
		var before := 0.0
		for x in points:
			var at := Vector2((x + 0.5) * each - wide, (z + 0.5) * each - wide)
			var out := at.length() / wide
			if out > 1.0:
				before = 0.0
				continue
			var y: float = land.ground_at(at.x, at.y)
			var slope := clampf(((y - before) + (y - row[x])) / each, -1.0, 1.0) if z > 0 and x > 0 else 0.0 # light from the northwest
			before = y
			row[x] = y
			var tone := flat.lerp(steep, clampf(absf(slope) * 1.3, 0.0, 0.8))
			tone = tone.lerp(Color(tone.get_luminance(), tone.get_luminance(), tone.get_luminance()), 0.25)
			tone.v = clampf(tone.v, 0.22, 0.62) * (1.0 - slope * 0.75) + clampf(y * 0.006, -0.06, 0.16)
			if y < sea:
				tone = water.lerp(Color(0.02, 0.06, 0.1), clampf((sea - y) * 0.05, 0.1, 0.6))
			tone.a = 1.0 - smoothstep(0.97, 1.0, out)
			image.set_pixel(x, z, tone)
	return image
