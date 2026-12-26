extends Node

## Persistence-ready item definitions keyed by stable string ids.

var _defs := {}
var _uid_counter := 0


func _ready() -> void:
	_register_defaults()


func get_def(def_id: String) -> ItemDef:
	return _defs.get(def_id) as ItemDef


func all_defs() -> Array:
	return _defs.values()


func has_def(def_id: String) -> bool:
	return _defs.has(def_id)


func next_uid(prefix: String = "item") -> String:
	_uid_counter += 1
	return "%s_%d_%d" % [prefix, Time.get_ticks_usec(), _uid_counter]


func make_instance(def_id: String, quantity: int = 1, rotated: bool = false) -> ItemInstance:
	return ItemInstance.make(next_uid(), def_id, quantity, rotated)


func defs_to_dict() -> Dictionary:
	var out := {}
	for def_id in _defs.keys():
		out[def_id] = (_defs[def_id] as ItemDef).to_dict()
	return out


func load_defs_from_dict(data: Dictionary) -> void:
	_defs.clear()
	for def_id in data.keys():
		var def := ItemDef.from_dict(data[def_id])
		if def.id.is_empty():
			def.id = str(def_id)
		_defs[def.id] = def


func register_def(def: ItemDef) -> void:
	_defs[def.id] = def


func _register(def: ItemDef) -> void:
	register_def(def)


func _register_defaults() -> void:
	for deed in preload("res://game/structure_catalog.gd").deed_items():
		_register(ItemDef.from_dict(deed))
	_register(ItemDef.from_dict({
		"id": "scrap_metal",
		"display_name": "Scrap Metal",
		"category": "material",
		"width": 2,
		"height": 2,
		"weight": 0.4,
		"max_stack": 20,
		"color": [0.62, 0.64, 0.68, 1.0],
		"icon_id": "item.scrap_metal",
	}))
	_register(ItemDef.from_dict({
		"id": "wood_plank",
		"display_name": "Wood Plank",
		"category": "material",
		"width": 3,
		"height": 1,
		"weight": 0.8,
		"max_stack": 10,
		"color": [0.55, 0.36, 0.18, 1.0],
		"icon_id": "item.wood_plank",
	}))
	_register(ItemDef.from_dict({
		"id": "ration_pack",
		"display_name": "Ration Pack",
		"category": "consumable",
		"width": 1,
		"height": 2,
		"weight": 0.25,
		"max_stack": 5,
		"color": [0.35, 0.55, 0.3, 1.0],
		"icon_id": "item.ration_pack",
	}))
	_register(ItemDef.from_dict({
		"id": "storage_crate_kit",
		"display_name": "Storage Crate Kit",
		"category": "placeable",
		"width": 2,
		"height": 2,
		"weight": 2.0,
		"max_stack": 1,
		"color": [0.42, 0.3, 0.18, 1.0],
		"icon_id": "items.crate_supply",
	}))
	_register(ItemDef.from_dict({
		"id": "storage_container_kit",
		"display_name": "Storage Container Kit",
		"category": "placeable",
		"width": 3,
		"height": 2,
		"weight": 4.0,
		"max_stack": 1,
		"color": [0.28, 0.42, 0.38, 1.0],
		"icon_id": "item.iron_plate",
	}))
	_register(ItemDef.from_dict({
		"id": "workbench_kit",
		"display_name": "Workbench Kit",
		"category": "placeable",
		"width": 3,
		"height": 2,
		"weight": 3.0,
		"max_stack": 1,
		"color": [0.5, 0.36, 0.2, 1.0],
		"icon_id": "skills.bench_crafting",
	}))
	_register(ItemDef.from_dict({
		"id": "furnace_kit",
		"display_name": "Furnace Kit",
		"category": "placeable",
		"width": 3,
		"height": 3,
		"weight": 5.0,
		"max_stack": 1,
		"color": [0.35, 0.28, 0.24, 1.0],
		"icon_id": "item.stone_brick",
	}))
	_register(ItemDef.from_dict({
		"id": "fabricator_kit",
		"display_name": "Fabricator Kit",
		"category": "placeable",
		"width": 3,
		"height": 3,
		"weight": 6.0,
		"max_stack": 1,
		"color": [0.32, 0.38, 0.42, 1.0],
		"icon_id": "item.machine_frame",
	}))
	_register(ItemDef.from_dict({
		"id": "wrench",
		"display_name": "Wrench",
		"category": "tool",
		"width": 1,
		"height": 3,
		"weight": 1.2,
		"max_stack": 1,
		"color": [0.85, 0.7, 0.2, 1.0],
		"icon_id": "item.wrench",
	}))
