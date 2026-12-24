extends "res://scenes/development/terrain_hill.gd"

## Abandoned research facility in its own valley. The building is saved in
## scenes/world/facility/research_facility.tscn, so it can be moved into another world later.

const LOOT: Array[Dictionary] = [
	{"def_id": "scrap_metal", "qty": 3, "at": Vector3(6.6, 0.2, -147.6)},
	{"def_id": "wrench", "qty": 1, "at": Vector3(-15.0, 0.2, -156.0)},
]

## Saved player positions outside this box fall back to the spawn point (read by net/spawner.gd).
@export var play_bounds := AABB(Vector3(-55, -4, -184), Vector3(110, 44, 112))


func _ready() -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		$ResearchLocker.seed_item("ration_pack", 1, 0, 0)
		$ResearchLocker.seed_item("scrap_metal", 4, 1, 0)
	super()


func _prepare_world() -> void:
	for spec in LOOT:
		$ItemSpawner.spawn_item(str(spec.def_id), int(spec.qty), spec.at)
	# After the first supplies, so that saved contents win.
	Persist.load_world_into_scene(self)
