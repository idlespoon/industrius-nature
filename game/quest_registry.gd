extends Node

## Readable settlement quests. Progress is derived from world state.


func store_needs() -> Array[Dictionary]:
	return [
		{"def_id": "wood_plank", "title": "Wood Plank", "icon_id": "item.wood_plank", "qty": 12},
		{"def_id": "fastener", "title": "Fastener", "icon_id": "item.fastener", "qty": 6},
		{"def_id": "stone_brick", "title": "Stone Brick", "icon_id": "item.stone_brick", "qty": 6},
		{"def_id": "iron_plate", "title": "Iron Plate", "icon_id": "item.iron_plate", "qty": 2},
		{"def_id": "machine_frame", "title": "Machine Frame", "icon_id": "item.machine_frame", "qty": 1},
	]


func outpost_quest(pieces: Array, crate_counts: Dictionary, completed: bool) -> Dictionary:
	var project_script := load("res://scenes/interact/settlement_project.gd")
	var report: Dictionary = {}
	if project_script:
		var probe = project_script.new()
		report = probe.progress_report(pieces)
		probe.free()
	var checks: Dictionary = report.get("checks", {})
	var objectives: Array = [
		_objective("foundations", "Foundations", "item.wood_plank", int(report.get("foundation_count", report.get("connected_foundations", 0))), 4, bool(checks.get("foundations", false))),
		_objective("walls", "Walls", "item.wood_plank", _count_role(pieces, "wall") + _count_role(pieces, "doorway"), 4, bool(checks.get("walls", false))),
		_objective("doorway", "Doorway and door", "item.wood_plank", int(report.get("doorway_count", 0)) + int(report.get("door_count", 0)), 2, bool(checks.get("doorway", false))),
		_objective("roof", "Roof", "item.wood_plank", _count_role(pieces, "roof"), 1, bool(checks.get("roof", false))),
		_objective("storage", "Storage on a foundation", "item.wood", int(report.get("storage_count", 0)), 1, bool(checks.get("storage", false))),
		_objective("furnace", "Furnace on a foundation", "item.stone_brick", _count_def(pieces, "furnace_install"), 1, bool(checks.get("furnace", false))),
		_objective("workbench", "Workbench on a foundation", "item.wood_plank", _count_def(pieces, "workbench_install"), 1, bool(checks.get("workbench", false))),
		_objective("fabricator", "Fabricator on a foundation", "item.machine_frame", _count_def(pieces, "fabricator_install"), 1, bool(checks.get("fabricator", false))),
	]
	var stores_done := true
	for need in store_needs():
		var def_id := str(need.get("def_id", ""))
		var have := int(crate_counts.get(def_id, 0))
		var qty := int(need.get("qty", 1))
		var done := have >= qty
		stores_done = stores_done and done
		objectives.append(_objective("stores_%s" % def_id, "Chest: %s" % str(need.get("title", def_id)), str(need.get("icon_id", "")), have, qty, done))
	var done := 0
	for objective in objectives:
		if bool(objective.get("done", false)):
			done += 1
	return {
		"id": "industrial_outpost",
		"title": "Establish the Industrial Outpost",
		"summary": "Build the outpost on the marked pad. Craft placeable kits, set them on foundations, and fill the project chest with the listed supplies.",
		"objectives": objectives,
		"done": done,
		"total": objectives.size(),
		"complete": completed or (bool(report.get("complete", false)) and stores_done),
	}


func _objective(id: String, title: String, icon_id: String, have: int, need: int, done: bool) -> Dictionary:
	return {
		"id": id,
		"title": title,
		"icon_id": icon_id,
		"have": have,
		"need": need,
		"done": done,
	}


func _count_role(pieces: Array, role: String) -> int:
	var count := 0
	for piece in pieces:
		if str(piece.get("role", "")) == role:
			count += 1
	return count


func _count_def(pieces: Array, def_id: String) -> int:
	var count := 0
	for piece in pieces:
		if str(piece.get("def_id", "")) == def_id:
			count += 1
	return count
