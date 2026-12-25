extends RefCounted

## Vehicles that stand in worlds without pads of their own.

const VALLEY: Array[Dictionary] = [
	{"key": "valley_rover", "kind": "scout_rover", "at": Vector3(-10.0, 0.5, 104.0), "yaw": -0.75},
	{"key": "valley_bike", "kind": "hover_bike", "at": Vector3(-5.5, 0.5, 107.0), "yaw": -0.5},
	{"key": "valley_jet", "kind": "hover_jet", "at": Vector3(18.0, 0.5, 100.0), "yaw": 0.0},
]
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
