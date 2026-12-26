extends RefCounted

## Vehicles that stand in worlds without pads of their own.

const VALLEY: Array[Dictionary] = [
	{"key": "valley_rover", "kind": "scout_rover", "at": Vector3(-10.0, 0.5, 104.0), "yaw": -0.75},
	{"key": "valley_bike", "kind": "hover_bike", "at": Vector3(-5.5, 0.5, 107.0), "yaw": -0.5},
	{"key": "valley_jet", "kind": "hover_jet", "at": Vector3(18.0, 0.5, 100.0), "yaw": 0.0},
]
const TIDEWATER := "res://scenes/world/tidewater/tidewater.tscn"
const GALAXY := "res://scenes/world/galaxy.tscn"
const Galaxy = preload("res://game/galaxy.gd")
## What waits south of the landing pads of every planet, relative to the middle of the site.
const PLANET: Array[Dictionary] = [
	{"key": "rover", "kind": "scout_rover", "at": Vector3(-14.0, 0.6, 53.0), "yaw": 0.0},
	{"key": "bike", "kind": "hover_bike", "at": Vector3(0.0, 0.6, 53.0), "yaw": 0.0},
	{"key": "jet", "kind": "hover_jet", "at": Vector3(14.0, 0.6, 53.0), "yaw": 0.0},
]
const BY_SCENE := {
	"res://scenes/world/valley.tscn": VALLEY,
	"res://scenes/world/outpost.tscn": VALLEY,
}


static func for_scene(path: String) -> Array:
	if path != GALAXY:
		return BY_SCENE.get(path, [])
	var out: Array = VALLEY.duplicate()
	for id: String in Galaxy.SITES:
		if str(Galaxy.SITES[id].kind) == "planet":
			for spot in PLANET:
				var here := spot.duplicate()
				here.key = "%s_%s" % [id, spot.key]
				here.at = (Galaxy.SITES[id].at as Vector3) + (spot.at as Vector3)
				out.append(here)
	return out


## Terminals that sell and call vehicles: key, the kinds of vehicle on offer, where the terminal stands and
## which way it faces, and the bay where vehicles appear. For boats the bay is where the side of the hull lies.
static func terminals_for(path: String) -> Array:
	var land := ["ground", "sky"]
	var valley := {"key": "valley", "domains": land, "at": Vector3(25, 0, 101), "turn": PI * 0.5, "bay": Vector3(32, 0.4, 101), "yaw": 0.0}
	var sea := [
		{"key": "tide_land", "domains": ["ground"], "at": Vector3(25, 4, -10), "turn": 0.0, "bay": Vector3(32, 4.2, -12), "yaw": -PI * 0.5},
		{"key": "tide_sky", "domains": ["sky"], "at": Vector3(-26, 4, 16), "turn": 0.0, "bay": Vector3(-32, 4.2, 25), "yaw": 0.0},
		{"key": "tide_sea", "domains": ["water"], "at": Vector3(3.4, 1, 109), "turn": -PI * 0.5, "bay": Vector3(5.9, 0, 106), "yaw": PI},
	]
	if BY_SCENE.has(path):
		return [valley]
	if path == TIDEWATER:
		return sea
	if path != GALAXY:
		return []
	var out: Array = [valley]
	for id: String in Galaxy.SITES:
		var here: Vector3 = Galaxy.SITES[id].at
		match str(Galaxy.SITES[id].kind):
			"planet":
				out.append({"key": id, "domains": land, "at": here + Vector3(24, 0, 50), "turn": 0.0, "bay": here + Vector3(32, 0.4, 50), "yaw": 0.0})
				if Galaxy.SITES[id].get("wide", false):
					out.append_array(load("res://game/wide_worlds.gd").terminals(id))
			"ocean":
				for spec: Dictionary in sea:
					var moved := spec.duplicate()
					moved.at = here + spec.at
					moved.bay = here + spec.bay
					out.append(moved)
	return out
