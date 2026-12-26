extends Node

## Data-driven constructible definitions. Instances live in the world, not here.

const Furnishings = preload("res://game/furnishings.gd")
const Structures = preload("res://game/structure_catalog.gd")
const GRID := 2.0
const PLACE_RANGE := 6.0
const STRUCTURE_LIMIT := 2000
const OWNER_LIMIT := 400
const REFUND_RATIO := 0.5

var _defs := {}


func _ready() -> void:
	_register_defaults()


func get_def(def_id: String) -> Dictionary:
	return (_defs.get(def_id, {}) as Dictionary).duplicate(true)


func has_def(def_id: String) -> bool:
	return _defs.has(def_id)


func all_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for def_id in _defs.keys():
		out.append(str(def_id))
	out.sort()
	return out


func ids_in_category(category: String) -> PackedStringArray:
	var out := PackedStringArray()
	for def_id in all_ids():
		if str(get_def(def_id).get("category", "")) == category:
			out.append(def_id)
	if category == "access":
		var ordered := PackedStringArray()
		for def_id in ["wood_door", "reinforced_door", "stairs"]:
			if out.has(def_id):
				ordered.append(def_id)
		for def_id in out:
			if not ordered.has(def_id):
				ordered.append(def_id)
		return ordered
	if category == "structures":
		return PackedStringArray(Structures.ORDER.map(func(type: String) -> String: return Structures.PREFIX + type))
	if category in Furnishings.CATEGORIES:
		var listed := PackedStringArray()
		for row: Array in Furnishings.pieces():
			if row[2] == category:
				listed.append(row[0])
		return listed
	return out


func default_permission(def_id: String) -> String:
	var role := str(get_def(def_id).get("role", ""))
	if role in ["door", "storage", "station"] or is_equipment(def_id):
		return "PUBLIC"
	return "PRIVATE"


func categories() -> PackedStringArray:
	return PackedStringArray(["foundation", "wall", "floor", "access", "utility", "industrial"] + Furnishings.CATEGORIES + ["structures"])


## Free-standing pieces that store things or make things.
func is_equipment(def_id: String) -> bool:
	var def: Dictionary = _defs.get(def_id, {})
	return str(def.get("role", "")) == "decor" and (not (def.get("holds", []) as Array).is_empty() or not str(def.get("station_type", "")).is_empty())


func validate_def(data: Dictionary) -> String:
	if str(data.get("id", "")).strip_edges().is_empty():
		return "missing id"
	if str(data.get("display_name", "")).strip_edges().is_empty():
		return "missing display name"
	if str(data.get("category", "")).strip_edges().is_empty():
		return "missing category"
	var size: Vector3 = data.get("size", Vector3.ZERO)
	if size.x <= 0.0 or size.y <= 0.0 or size.z <= 0.0:
		return "invalid size"
	if int(data.get("max_health", 0)) <= 0:
		return "invalid health"
	var costs: Array = data.get("costs", [])
	if costs.is_empty():
		return "missing materials"
	return ""


func _register_defaults() -> void:
	_defs.clear()
	for data in [
		_piece("wood_foundation", "Wooden Foundation", "A timber pad for the first course of a shelter.", "foundation", "item.wood_plank", Vector3(2, 0.25, 2), [{"def_id": "wood_plank", "qty": 4}], 120, 1, Color(0.55, 0.38, 0.2)),
		_piece("concrete_foundation", "Concrete Foundation", "A poured pad for heavier walls.", "foundation", "item.concrete", Vector3(2, 0.25, 2), [{"def_id": "concrete", "qty": 3}], 180, 2, Color(0.62, 0.62, 0.6)),
		_piece("industrial_foundation", "Industrial Foundation", "A steel-edged pad for workshop floors.", "foundation", "item.steel_component", Vector3(2, 0.25, 2), [{"def_id": "concrete", "qty": 2}, {"def_id": "steel_component", "qty": 1}], 240, 3, Color(0.4, 0.44, 0.48)),
		_piece("wood_wall", "Wooden Wall", "A plank wall that sits on a foundation edge.", "wall", "item.wood_plank", Vector3(2, 2.4, 0.16), [{"def_id": "wood_plank", "qty": 3}], 90, 1, Color(0.58, 0.4, 0.22)),
		_piece("reinforced_wall", "Reinforced Wall", "A braced wall for the outpost shell.", "wall", "item.reinforced_plank", Vector3(2, 2.4, 0.16), [{"def_id": "reinforced_plank", "qty": 2}, {"def_id": "fastener", "qty": 2}], 150, 2, Color(0.42, 0.32, 0.22)),
		_piece("window_wall", "Window Wall", "A wall with an open window.", "wall", "item.wood_plank", Vector3(2, 2.4, 0.16), [{"def_id": "wood_plank", "qty": 2}, {"def_id": "fastener", "qty": 1}], 80, 1, Color(0.62, 0.5, 0.32)),
		_piece("doorway_frame", "Doorway Frame", "A wall opening that accepts a door.", "wall", "item.wood_plank", Vector3(2, 2.4, 0.16), [{"def_id": "wood_plank", "qty": 3}, {"def_id": "fastener", "qty": 1}], 90, 1, Color(0.5, 0.34, 0.18)),
		_piece("wood_floor", "Wooden Floor", "A raised timber floor.", "floor", "item.wood_plank", Vector3(2, 0.12, 2), [{"def_id": "wood_plank", "qty": 3}], 80, 1, Color(0.6, 0.42, 0.24)),
		_piece("industrial_floor", "Industrial Floor", "A plated floor for machines.", "floor", "item.iron_plate", Vector3(2, 0.12, 2), [{"def_id": "iron_plate", "qty": 2}, {"def_id": "steel_component", "qty": 1}], 140, 2, Color(0.45, 0.48, 0.52)),
		_piece("flat_roof", "Flat Roof", "A flat cover snapped to walls.", "floor", "item.wood_plank", Vector3(2, 0.12, 2), [{"def_id": "wood_plank", "qty": 3}], 80, 1, Color(0.38, 0.28, 0.18)),
		_piece("sloped_roof", "Sloped Roof", "A pitched cover snapped to walls.", "floor", "item.wood_plank", Vector3(2, 0.7, 2), [{"def_id": "wood_plank", "qty": 4}], 80, 1, Color(0.46, 0.22, 0.16)),
		_piece("wood_door", "Wooden Door", "A door that fits a doorway frame.", "access", "item.wood_plank", Vector3(0.9, 2.1, 0.1), [{"def_id": "wood_plank", "qty": 2}, {"def_id": "fastener", "qty": 1}], 70, 1, Color(0.48, 0.3, 0.16)),
		_piece("reinforced_door", "Reinforced Door", "A plated door for a doorway frame.", "access", "item.iron_plate", Vector3(0.9, 2.1, 0.1), [{"def_id": "iron_plate", "qty": 1}, {"def_id": "fastener", "qty": 2}], 130, 2, Color(0.4, 0.42, 0.46)),
		_piece("stairs", "Stairs", "Steps that meet a foundation.", "access", "item.wood_plank", Vector3(2, 1.2, 2), [{"def_id": "wood_plank", "qty": 3}], 80, 1, Color(0.52, 0.36, 0.2)),
		_piece("storage_crate", "Storage Crate", "A shared crate installed on a floor.", "utility", "item.wood", Vector3(1.1, 1.1, 1.1), [{"def_id": "wood_plank", "qty": 4}, {"def_id": "fastener", "qty": 2}], 80, 1, Color(0.42, 0.3, 0.18)),
		_piece("storage_container", "Industrial Storage Container", "A larger container for settlement stores.", "utility", "item.iron_plate", Vector3(2.4, 1.6, 1.4), [{"def_id": "iron_plate", "qty": 3}, {"def_id": "steel_component", "qty": 1}], 160, 2, Color(0.28, 0.42, 0.38)),
		_piece("furnace_install", "Furnace Installation", "A furnace that keeps its production queue.", "industrial", "item.stone_brick", Vector3(1.4, 1.5, 1.4), [{"def_id": "stone_brick", "qty": 6}, {"def_id": "iron_plate", "qty": 1}], 140, 1, Color(0.35, 0.28, 0.24)),
		_piece("workbench_install", "Workbench Installation", "A workbench for settlement crafting.", "industrial", "item.wood_plank", Vector3(1.6, 1.0, 1.0), [{"def_id": "wood_plank", "qty": 4}, {"def_id": "fastener", "qty": 2}], 100, 1, Color(0.5, 0.36, 0.2)),
		_piece("fabricator_install", "Mechanical Fabricator Installation", "A fabricator for later components.", "industrial", "item.machine_frame", Vector3(1.8, 1.4, 1.4), [{"def_id": "machine_frame", "qty": 1}, {"def_id": "iron_plate", "qty": 2}], 160, 2, Color(0.32, 0.38, 0.42)),
	]:
		_register(data)
	for data in Furnishings.definitions() + Structures.definitions():
		_register(data)
	# Roofs share the floor category in the menu, but rules treat roof ids separately.
	_defs["flat_roof"]["role"] = "roof"
	_defs["sloped_roof"]["role"] = "roof"
	_defs["doorway_frame"]["role"] = "doorway"
	_defs["wood_door"]["role"] = "door"
	_defs["reinforced_door"]["role"] = "door"
	_defs["stairs"]["role"] = "stairs"
	_defs["storage_crate"]["role"] = "storage"
	_defs["storage_crate"]["station_type"] = ""
	_defs["storage_container"]["role"] = "storage"
	_defs["furnace_install"]["role"] = "station"
	_defs["furnace_install"]["station_type"] = "furnace"
	_defs["workbench_install"]["role"] = "station"
	_defs["workbench_install"]["station_type"] = "workbench"
	_defs["fabricator_install"]["role"] = "station"
	_defs["fabricator_install"]["station_type"] = "fabricator"
	for def_id in ["wood_foundation", "concrete_foundation", "industrial_foundation"]:
		_defs[def_id]["role"] = "foundation"
	for def_id in ["wood_wall", "reinforced_wall", "window_wall"]:
		_defs[def_id]["role"] = "wall"
	for def_id in ["wood_floor", "industrial_floor"]:
		_defs[def_id]["role"] = "floor"
	_defs["storage_crate"]["kit_id"] = "storage_crate_kit"
	_defs["storage_container"]["kit_id"] = "storage_container_kit"
	_defs["workbench_install"]["kit_id"] = "workbench_kit"
	_defs["furnace_install"]["kit_id"] = "furnace_kit"
	_defs["fabricator_install"]["kit_id"] = "fabricator_kit"


func _piece(def_id: String, title: String, description: String, category: String, icon_id: String, size: Vector3, costs: Array, health: int, tier: int, color: Color) -> Dictionary:
	return {
		"id": def_id,
		"display_name": title,
		"description": description,
		"category": category,
		"icon_id": icon_id,
		"scene": "res://scenes/build/building_piece.tscn",
		"mesh": "box",
		"costs": costs,
		"size": size,
		"snap_points": ["center"],
		"rotations": [0, 90, 180, 270],
		"max_health": health,
		"tier": tier,
		"support": category,
		"color": color,
		"role": category,
		"refund_ratio": REFUND_RATIO,
	}


func _register(data: Dictionary) -> void:
	var problem := validate_def(data)
	if not problem.is_empty():
		push_error("BuildingRegistry: %s" % problem)
		return
	_defs[str(data.id)] = data
