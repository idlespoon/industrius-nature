extends RefCounted

## Vehicles that stand in worlds without pads of their own.

const VALLEY: Array[Dictionary] = [
	{"key": "valley_rover", "kind": "scout_rover", "at": Vector3(-10.0, 0.5, 104.0), "yaw": -0.75},
	{"key": "valley_bike", "kind": "hover_bike", "at": Vector3(-5.5, 0.5, 107.0), "yaw": -0.5},
	{"key": "valley_jet", "kind": "hover_jet", "at": Vector3(18.0, 0.5, 100.0), "yaw": 0.0},
]
const BY_SCENE := {
	"res://scenes/world/valley.tscn": VALLEY,
	"res://scenes/world/outpost.tscn": VALLEY,
	"res://scenes/world/galaxy.tscn": VALLEY,
}


static func for_scene(path: String) -> Array:
	return BY_SCENE.get(path, [])
