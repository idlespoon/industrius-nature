extends Node

const Arsenal = preload("res://game/combat/arsenal.gd")

## Hand and station kits for placeable objects. Server consumes inputs and grants the kit.


var _recipes := {}


func _ready() -> void:
	_register_defaults()


func get_recipe(recipe_id: String) -> Dictionary:
	return (_recipes.get(recipe_id, {}) as Dictionary).duplicate(true)


func recipes_for(station_type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for recipe_id in _recipes.keys():
		var recipe: Dictionary = _recipes[recipe_id]
		if str(recipe.get("station_type", "")) == station_type:
			out.append(recipe.duplicate(true))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("id", "")) < str(b.get("id", "")))
	return out


func kit_for_building(def_id: String) -> String:
	var def: Dictionary = BuildingRegistry.get_def(def_id) if BuildingRegistry else {}
	return str(def.get("kit_id", ""))


func _register_defaults() -> void:
	_recipes.clear()
	for data in [
		{"id": "hand_storage_crate", "station_type": "inventory", "duration_sec": 0.0, "inputs": [{"def_id": "wood_plank", "qty": 4}, {"def_id": "fastener", "qty": 2}], "outputs": [{"def_id": "storage_crate_kit", "qty": 1}]},
		{"id": "hand_workbench", "station_type": "inventory", "duration_sec": 0.0, "inputs": [{"def_id": "wood_plank", "qty": 4}, {"def_id": "fastener", "qty": 2}], "outputs": [{"def_id": "workbench_kit", "qty": 1}]},
		{"id": "bench_furnace_kit", "station_type": "workbench", "duration_sec": 0.0, "inputs": [{"def_id": "stone_brick", "qty": 6}, {"def_id": "iron_plate", "qty": 1}], "outputs": [{"def_id": "furnace_kit", "qty": 1}]},
		{"id": "bench_storage_container", "station_type": "workbench", "duration_sec": 0.0, "inputs": [{"def_id": "iron_plate", "qty": 3}, {"def_id": "steel_component", "qty": 1}], "outputs": [{"def_id": "storage_container_kit", "qty": 1}]},
		{"id": "fab_fabricator_kit", "station_type": "fabricator", "duration_sec": 0.0, "inputs": [{"def_id": "machine_frame", "qty": 1}, {"def_id": "iron_plate", "qty": 2}], "outputs": [{"def_id": "fabricator_kit", "qty": 1}]},
	]:
		_recipes[str(data.id)] = data
	for data in Arsenal.craft_recipes():
		_recipes[str(data.id)] = data
