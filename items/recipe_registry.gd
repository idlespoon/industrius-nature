extends Node

## Data-driven manufacturing recipes. Gameplay reads definitions; it does not branch on recipe ids.

var _recipes := {}


func _ready() -> void:
	_register_defaults()


func get_recipe(recipe_id: String) -> Dictionary:
	return (_recipes.get(recipe_id, {}) as Dictionary).duplicate(true)


func has_recipe(recipe_id: String) -> bool:
	return _recipes.has(recipe_id)


func all_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for recipe_id in _recipes.keys():
		out.append(str(recipe_id))
	out.sort()
	return out


func recipes_for_station(station_type: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for recipe_id in all_ids():
		var recipe: Dictionary = _recipes[recipe_id]
		if str(recipe.get("station_type", "")) == station_type:
			out.append(recipe.duplicate(true))
	return out


func _register_defaults() -> void:
	_recipes.clear()
	for data in [
		{"id": "furnace_charcoal", "station_type": "furnace", "tier": 1, "duration_sec": 4.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "wood", "qty": 2}], "outputs": [{"def_id": "charcoal", "qty": 1}]},
		{"id": "furnace_iron_ingot", "station_type": "furnace", "tier": 1, "duration_sec": 6.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "iron_ore", "qty": 2}, {"def_id": "charcoal", "qty": 1}], "outputs": [{"def_id": "iron_ingot", "qty": 1}]},
		{"id": "furnace_copper_ingot", "station_type": "furnace", "tier": 1, "duration_sec": 6.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "copper_ore", "qty": 2}, {"def_id": "charcoal", "qty": 1}], "outputs": [{"def_id": "copper_ingot", "qty": 1}]},
		{"id": "furnace_stone_brick", "station_type": "furnace", "tier": 1, "duration_sec": 5.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "stone", "qty": 3}], "outputs": [{"def_id": "stone_brick", "qty": 2}]},
		{"id": "furnace_scrap_iron", "station_type": "furnace", "tier": 1, "duration_sec": 7.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "scrap_metal", "qty": 3}, {"def_id": "charcoal", "qty": 1}], "outputs": [{"def_id": "iron_ingot", "qty": 1}]},
		{"id": "bench_wood_plank", "station_type": "workbench", "tier": 1, "duration_sec": 3.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "wood", "qty": 2}], "outputs": [{"def_id": "wood_plank", "qty": 2}]},
		{"id": "bench_tool_handle", "station_type": "workbench", "tier": 1, "duration_sec": 3.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "wood_plank", "qty": 2}], "outputs": [{"def_id": "tool_handle", "qty": 1}]},
		{"id": "bench_iron_plate", "station_type": "workbench", "tier": 1, "duration_sec": 4.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "iron_ingot", "qty": 2}], "outputs": [{"def_id": "iron_plate", "qty": 1}]},
		{"id": "bench_copper_wire", "station_type": "workbench", "tier": 1, "duration_sec": 4.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "copper_ingot", "qty": 1}], "outputs": [{"def_id": "copper_wire", "qty": 3}]},
		{"id": "bench_iron_gear", "station_type": "workbench", "tier": 2, "duration_sec": 5.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "iron_plate", "qty": 2}], "outputs": [{"def_id": "iron_gear", "qty": 1}]},
		{"id": "bench_fastener", "station_type": "workbench", "tier": 1, "duration_sec": 4.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "scrap_metal", "qty": 1}, {"def_id": "iron_plate", "qty": 1}], "outputs": [{"def_id": "fastener", "qty": 4}]},
		{"id": "bench_circuit", "station_type": "workbench", "tier": 2, "duration_sec": 6.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "copper_wire", "qty": 2}, {"def_id": "scrap_metal", "qty": 1}], "outputs": [{"def_id": "circuit_board", "qty": 1}]},
		{"id": "bench_repair_kit", "station_type": "workbench", "tier": 1, "duration_sec": 4.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "scrap_metal", "qty": 2}, {"def_id": "fastener", "qty": 1}], "outputs": [{"def_id": "repair_kit", "qty": 1}]},
		{"id": "bench_reinforced_plank", "station_type": "workbench", "tier": 1, "duration_sec": 4.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "wood_plank", "qty": 2}, {"def_id": "fastener", "qty": 1}], "outputs": [{"def_id": "reinforced_plank", "qty": 1}]},
		{"id": "fab_machine_frame", "station_type": "fabricator", "tier": 2, "duration_sec": 8.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "iron_plate", "qty": 3}, {"def_id": "iron_gear", "qty": 2}, {"def_id": "fastener", "qty": 2}], "outputs": [{"def_id": "machine_frame", "qty": 1}]},
		{"id": "fab_copper_coil", "station_type": "fabricator", "tier": 2, "duration_sec": 7.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "copper_wire", "qty": 4}, {"def_id": "iron_plate", "qty": 1}], "outputs": [{"def_id": "copper_coil", "qty": 1}]},
		{"id": "fab_generator_housing", "station_type": "fabricator", "tier": 2, "duration_sec": 8.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "machine_frame", "qty": 1}, {"def_id": "stone_brick", "qty": 4}], "outputs": [{"def_id": "generator_housing", "qty": 1}]},
		{"id": "fab_industrial_generator", "station_type": "fabricator", "tier": 3, "duration_sec": 10.0, "min_level": 2, "energy_cost": 0, "inputs": [{"def_id": "generator_housing", "qty": 1}, {"def_id": "copper_coil", "qty": 1}, {"def_id": "circuit_board", "qty": 1}, {"def_id": "iron_gear", "qty": 2}], "outputs": [{"def_id": "industrial_generator", "qty": 1}]},
		{"id": "furnace_concrete", "station_type": "furnace", "tier": 1, "duration_sec": 6.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "stone", "qty": 2}, {"def_id": "stone_brick", "qty": 1}], "outputs": [{"def_id": "concrete", "qty": 2}]},
		{"id": "bench_steel_component", "station_type": "workbench", "tier": 2, "duration_sec": 5.0, "min_level": 1, "energy_cost": 0, "inputs": [{"def_id": "iron_plate", "qty": 1}, {"def_id": "fastener", "qty": 2}], "outputs": [{"def_id": "steel_component", "qty": 1}]},
	]:
		_register(data)


func _register(data: Dictionary) -> void:
	var recipe_id := str(data.get("id", "")).strip_edges()
	if recipe_id.is_empty() or _recipes.has(recipe_id):
		push_error("RecipeRegistry: bad recipe id")
		return
	var inputs: Array = data.get("inputs", [])
	var outputs: Array = data.get("outputs", [])
	if inputs.is_empty() or outputs.is_empty():
		push_error("RecipeRegistry: %s needs inputs and outputs" % recipe_id)
		return
	_recipes[recipe_id] = {
		"id": recipe_id,
		"station_type": str(data.get("station_type", "")),
		"tier": maxi(1, int(data.get("tier", 1))),
		"duration_sec": maxf(0.1, float(data.get("duration_sec", 1.0))),
		"min_level": maxi(1, int(data.get("min_level", 1))),
		"energy_cost": maxi(0, int(data.get("energy_cost", 0))),
		"inputs": inputs.duplicate(true),
		"outputs": outputs.duplicate(true),
	}
