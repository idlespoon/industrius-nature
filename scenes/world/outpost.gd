extends "res://scenes/development/terrain_hill.gd"

## Arrival outpost in the valley below the terrain hill. The layout is saved in outpost.tscn and can be
## rearranged in the editor; this script only starts the world and fills the first supplies.

const LOOT: Array[Dictionary] = [
	{"def_id": "wood_plank", "qty": 2, "at": Vector3(5.2, 0.0, 95.2)},
	{"def_id": "wrench", "qty": 1, "at": Vector3(-12.6, 0.0, 73.4)},
	{"def_id": "scrap_metal", "qty": 4, "at": Vector3(-22.6, 0.0, 69.0)},
]

## Saved player positions outside this box fall back to the spawn point (read by net/spawner.gd).
@export var play_bounds := AABB(Vector3(-55, -4, -55), Vector3(110, 44, 175))


func _ready() -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.is_server():
		$SupplyCrate.seed_item("ration_pack", 2, 0, 0)
		$SupplyCrate.seed_item("scrap_metal", 5, 1, 0)
		$ShippingContainer.seed_catalog()
	super()


func _loot() -> Array[Dictionary]:
	return LOOT


func _prepare_world() -> void:
	for spec in _loot():
		$ItemSpawner.spawn_item(str(spec.def_id), int(spec.qty), spec.at)
	# After the first supplies, so that saved contents win.
	Persist.load_world_into_scene(self)
