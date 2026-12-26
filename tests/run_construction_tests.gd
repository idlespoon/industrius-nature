extends SceneTree

## Build 0.0.9 construction, settlement, and persistence checks.

const ConstructionRules = preload("res://game/construction_rules.gd")

var _failures := 0


class Actor extends Node3D:
	var owner_peer_id := 2
	var character_id := "alpha"
	var inventory := InventoryGrid.new()
	var xp := 0
	var level := 1
	var last_message := ""

	func _push_inventory() -> void:
		pass

	func _mark_persist_dirty() -> void:
		pass

	func server_add_xp(amount: int) -> void:
		xp += amount

	func show_build_message(message: String) -> void:
		last_message = message


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	_test_definitions()
	await _test_placement_and_transactions()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("construction.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_definitions() -> void:
	var registry: Node = root.get_node("BuildingRegistry")
	_check(registry != null, "BuildingRegistry autoload")
	var ids: PackedStringArray = registry.all_ids()
	_check(ids.size() == 19 + load("res://game/furnishings.gd").pieces().size() + load("res://game/structure_catalog.gd").ORDER.size(), "catalog has 19 buildings, all furniture and all structures")
	for def_id in ids:
		var def: Dictionary = registry.get_def(def_id)
		_check(registry.validate_def(def).is_empty(), "definition %s validates" % def_id)
		var makes: Array = def.get("makes", [])
		if not makes.is_empty():
			for made: String in (load("res://game/furnishings.gd").DRILL_ORE.values() if str(makes[0]) == "ore" else [str(makes[0])]):
				_check(Items.catalog().has_def(made) and int(makes[3]) <= Items.catalog().get_def(made).max_stack, "%s holds at most one stack of %s" % [def_id, made])
		_check(str(def.get("id", "")) == def_id, "definition %s keeps a stable id" % def_id)
		for cost in def.get("costs", []):
			_check(Items.catalog().has_def(str(cost.get("def_id", ""))), "%s cost %s exists" % [def_id, str(cost.get("def_id", ""))])
	var recipes: Node = root.get_node("RecipeRegistry")
	_check(recipes.has_recipe("furnace_concrete"), "concrete recipe stays on the furnace")
	_check(recipes.has_recipe("bench_steel_component"), "steel component recipe stays on the workbench")
	_check(not registry.validate_def({}).is_empty(), "empty definition is rejected")


func _test_placement_and_transactions() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var actor := Actor.new()
	actor.name = "Actor"
	actor.add_to_group("player")
	world.add_child(actor)
	actor.global_position = Vector3(0.0, 0.15, -8.4)
	actor.inventory.setup(8, 10, "player_alpha")
	_grant(actor, "wood_plank", 10)
	_grant(actor, "wood_plank", 10)
	_grant(actor, "wood_plank", 10)
	_grant(actor, "fastener", 8)

	var registry: Node = root.get_node("BuildingRegistry")
	var construction: Node = root.get_node("Construction")
	var def: Dictionary = registry.get_def("wood_foundation")
	var pieces: Array = []
	var pose: Dictionary = ConstructionRules.snap_pose(def, Vector3(0.2, 0.0, -10.1), 0.0, pieces)
	_check(is_equal_approx(pose.position.y, 0.125), "foundation snaps to ground height")
	_check(ConstructionRules.validate(def, pose.position, 0.0, pieces, actor.global_position).is_empty(), "first foundation is valid")
	var floating := ConstructionRules.validate(def, Vector3(0.0, 2.0, -10.0), 0.0, pieces, actor.global_position)
	_check(not floating.is_empty(), "floating foundation is rejected")

	var before := actor.inventory.count_def("wood_plank")
	var preview_problem := ConstructionRules.validate(def, pose.position, 0.0, pieces, actor.global_position)
	_check(preview_problem.is_empty() and actor.inventory.count_def("wood_plank") == before, "preview does not consume materials")

	var placed: Dictionary = construction.request_place_local(2, "wood_foundation", Vector3(0.0, 0.1, -10.0), 0.0, "t-found-1")
	_check(bool(placed.get("ok", false)), "server places a valid foundation: %s" % str(placed.get("reason", "")))
	_check(actor.inventory.count_def("wood_plank") == before - 4, "foundation consumes planks once")
	var duplicate: Dictionary = construction.request_place_local(2, "wood_foundation", Vector3(0.0, 0.1, -10.0), 0.0, "t-found-1")
	_check(str(duplicate.get("reason", "")) == "duplicate", "duplicate placement request is rejected")
	_check(actor.inventory.count_def("wood_plank") == before - 4, "duplicate request does not consume again")

	var far: Dictionary = construction.request_place_local(2, "wood_foundation", Vector3(12.0, 0.1, 8.0), 0.0, "t-far")
	_check(not bool(far.get("ok", false)), "out of range placement is rejected")

	actor.global_position = Vector3(2.0, 0.15, -8.4)
	var second: Dictionary = construction.request_place_local(2, "wood_foundation", Vector3(2.1, 0.1, -10.0), 0.0, "t-found-2")
	_check(bool(second.get("ok", false)), "second foundation snaps beside the first: %s" % str(second.get("reason", "")))
	var records: Array = construction.piece_records()
	_check(records.size() == 2, "two foundations exist")
	var gap := absf(records[0].position.x - records[1].position.x)
	_check(is_equal_approx(gap, 2.0) or is_equal_approx(absf(records[0].position.z - records[1].position.z), 2.0), "foundations align to the 2 m grid")

	var unsupported: Array = [{"role": "foundation", "position": Vector3(0, 0.125, -10), "yaw": 0, "size": Vector3(2, 0.25, 2)}]
	var wall_def: Dictionary = registry.get_def("wood_wall")
	var wall_pose: Dictionary = ConstructionRules.snap_pose(wall_def, Vector3(0.0, 0.2, -8.8), 0.0, unsupported)
	_check(ConstructionRules.validate(wall_def, wall_pose.position, float(wall_pose.yaw), unsupported, Vector3(0, 0.15, -8.4)).is_empty(), "wall snaps onto a foundation")
	var wall_float := ConstructionRules.validate(wall_def, Vector3(6, 1.45, 6), 0.0, unsupported, Vector3(6, 0.15, 6))
	_check(not wall_float.is_empty(), "unsupported wall is rejected")

	actor.global_position = Vector3(0.0, 0.15, -8.2)
	var wall: Dictionary = construction.request_place_local(2, "wood_wall", Vector3(0.0, 0.2, -8.8), 0.0, "t-wall-1")
	_check(bool(wall.get("ok", false)), "server places a supported wall: %s" % str(wall.get("reason", "")))
	var overlap: Dictionary = construction.request_place_local(2, "wood_wall", Vector3(0.0, 0.2, -8.8), 0.0, "t-wall-dup")
	_check(not bool(overlap.get("ok", false)), "overlapping wall is rejected")

	var piece: Node = construction.find_piece(str(wall.get("entity_id", "")))
	_check(piece != null and str(piece.owner_character_id) == "alpha", "structure stores persistent owner")
	_check(str(piece.permission_mode) == "PRIVATE", "walls start private")

	# Furniture stands anywhere, keeps its finish, and gives everything back.
	_grant(actor, "scrap_metal", 10)
	_grant(actor, "circuit_board", 2)
	var scrap := actor.inventory.count_def("scrap_metal")
	var desk: Dictionary = construction.request_place_local(2, "desk_small", Vector3(3.3, 0.25, -7.1), 45.0, "t-desk", 6)
	_check(bool(desk.get("ok", false)), "furniture can be placed: %s" % str(desk.get("reason", "")))
	var desk_node: Node = construction.find_piece(str(desk.get("entity_id", "")))
	_check(desk_node != null and int(desk_node.finish) == 6 and int(desk_node.snapshot().finish) == 6, "furniture keeps its finish")
	_check(actor.inventory.count_def("circuit_board") == 1, "a tier 3 finish costs a circuit board")
	if desk_node != null:
		construction.pickup_local(2, str(desk_node.entity_id), "t-desk-up")
	_check(actor.inventory.count_def("scrap_metal") == scrap and actor.inventory.count_def("circuit_board") == 2, "picking furniture up returns everything")

	# A planter fills up over time, and only its owner may empty it.
	_grant(actor, "copper_wire", 1)
	var planter: Node = construction.find_piece(str(construction.request_place_local(2, "planter", Vector3(3.3, 0.25, -7.1), 0.0, "t-plant").get("entity_id", "")))
	_check(planter != null, "a planter can be placed")
	if planter != null:
		_check(construction.collect(actor, planter).begins_with("Nothing is ready"), "a new planter is empty")
		planter.built_unix -= 1250
		_check(construction.collect(actor, planter).begins_with("Collected 2") and actor.inventory.count_def("ration_pack") == 2, "two harvests are ready after 20 minutes")
		_check(construction.collect(actor, planter).begins_with("Nothing is ready"), "a harvest is taken once")
		planter.apply_spawn(planter.snapshot())
		_check(construction.collect(actor, planter).begins_with("Nothing is ready"), "the planter remembers it after a save")
		planter.built_unix -= 999999
		planter.worked_unix -= 999999
		var full: String = construction.collect(actor, planter)
		_check(full.begins_with("Collected 4"), "a planter stops when it is full: %s, bag holds %d, free cells %d" % [full, actor.inventory.count_def("ration_pack"), actor.inventory.find_fit(Items.catalog().make_instance("ration_pack", 1)).x])
		planter.owner_character_id = "bravo"
		_check(construction.collect(actor, planter).begins_with("This belongs"), "a stranger cannot empty it")
		planter.owner_character_id = "alpha"
		construction.pickup_local(2, str(planter.entity_id), "t-plant-up")

	var stranger := Actor.new()
	stranger.owner_peer_id = 3
	stranger.character_id = "bravo"
	stranger.add_to_group("player")
	world.add_child(stranger)
	stranger.global_position = actor.global_position
	stranger.inventory.setup(8, 10, "player_bravo")
	var denied: Dictionary = construction.dismantle_local(3, str(piece.entity_id), "t-steal")
	_check(str(denied.get("reason", "")) == "permission", "private structure rejects another character")
	var shared: Dictionary = construction.cycle_permission_local(2, str(piece.entity_id))
	_check(str(piece.permission_mode) == "SHARED" and bool(shared.get("ok", false)), "owner can share a structure")
	_grant(stranger, "wood_plank", 2)
	piece.health = 10.0
	var repaired: Dictionary = construction.repair_local(3, str(piece.entity_id), "t-repair")
	_check(bool(repaired.get("ok", false)) and float(piece.health) > 10.0, "shared repair restores health")

	var planks_before := actor.inventory.count_def("wood_plank")
	var dismantled: Dictionary = construction.dismantle_local(2, str(piece.entity_id), "t-dismantle")
	_check(bool(dismantled.get("ok", false)), "authorized dismantle succeeds")
	var again: Dictionary = construction.dismantle_local(2, str(piece.entity_id), "t-dismantle")
	_check(str(again.get("reason", "")) == "duplicate", "dismantle refund happens once")
	_check(actor.inventory.count_def("wood_plank") == planks_before + 1, "dismantle refunds half the planks")

	# Door, facility, settlement, persistence, late snapshot, reward guard.
	_grant(actor, "wood_plank", 10)
	_grant(actor, "wood_plank", 10)
	_grant(actor, "wood_plank", 10)
	_grant(actor, "fastener", 12)
	_grant(actor, "stone_brick", 8)
	_grant(actor, "iron_plate", 4)
	_grant(actor, "machine_frame", 1)
	var plan := [
		["wood_foundation", Vector3(0.0, 0.1, -12.1), "t-f3"],
		["wood_foundation", Vector3(2.1, 0.1, -12.1), "t-f4"],
		["doorway_frame", Vector3(0.0, 0.2, -8.8), "t-doorway"],
		["wood_wall", Vector3(2.0, 0.2, -8.8), "t-wall-2"],
		["wood_wall", Vector3(-1.2, 0.2, -10.0), "t-wall-3"],
		["wood_wall", Vector3(3.2, 0.2, -10.0), "t-wall-4"],
		["wood_door", Vector3(0.0, 1.2, -9.0), "t-door"],
		["flat_roof", Vector3(0.0, 2.4, -9.0), "t-roof"],
		["storage_crate", Vector3(0.0, 0.3, -10.0), "t-crate"],
		["furnace_install", Vector3(2.0, 0.3, -10.0), "t-furnace"],
		["workbench_install", Vector3(0.0, 0.3, -12.0), "t-bench"],
		["fabricator_install", Vector3(2.0, 0.3, -12.0), "t-fab"],
	]
	for entry in plan:
		var aim: Vector3 = entry[1]
		actor.global_position = Vector3(aim.x, 0.15, aim.z + 1.2)
		var result: Dictionary = construction.request_place_local(2, str(entry[0]), aim, 0.0, str(entry[2]))
		_check(bool(result.get("ok", false)), "outpost piece %s placed: %s" % [str(entry[0]), str(result.get("reason", ""))])

	var door: Node = _role("door")
	_check(door != null, "door exists")
	if door != null:
		actor.global_position = door.global_position + Vector3(0.0, -1.0, 1.0)
		var opened: Dictionary = construction.toggle_door_local(2, str(door.entity_id))
		_check(bool(opened.get("ok", false)) and bool(door.door_open), "door opens on the server")
		var snap: Dictionary = door.snapshot()
		door.door_open = false
		door.apply_spawn(snap)
		_check(bool(door.door_open), "door state restores from a sync snapshot")
		construction.toggle_lock_local(2, str(door.entity_id))
		_check(bool(door.door_locked) and not bool(door.door_open), "locking closes and locks the door")
		var stranger_open: Dictionary = construction.toggle_door_local(3, str(door.entity_id))
		_check(str(stranger_open.get("reason", "")) == "locked" or str(stranger_open.get("reason", "")) == "permission", "locked door rejects another character")

	var crate_piece: Node = _def_piece("storage_crate")
	if crate_piece != null and crate_piece.facility() != null:
		var facility: Node = crate_piece.facility()
		facility.seed_item("wood", 1, 0, 0)
		actor.global_position = crate_piece.global_position + Vector3(0, 0, 1.0)
		var blocked: Dictionary = construction.dismantle_local(2, str(crate_piece.entity_id), "t-crate-full")
		_check(not bool(blocked.get("ok", false)), "dismantle refuses a container that still holds items")
		_check(facility.inventory.count_def("wood") == 1, "stored items survive a refused dismantle")

	var station_piece: Node = _def_piece("furnace_install")
	_check(station_piece != null and station_piece.facility() != null, "installed furnace exists")
	if station_piece != null and station_piece.facility() != null:
		var furnace: Node = station_piece.facility()
		_check(str(furnace.station_type) == "furnace", "installed furnace keeps its station type")
		furnace.input_inventory.add_or_stack(Items.catalog().make_instance("wood", 2))
		actor.global_position = station_piece.global_position + Vector3(0.0, 0.0, 1.2)
		var production: Node = root.get_node("Production")
		var started: Dictionary = production.submit_job(furnace, 2, "furnace_charcoal", "build-charcoal")
		_check(bool(started.get("ok", false)), "installed furnace accepts a recipe: %s" % str(started.get("reason", "")))

	var project: Node = world.get_node_or_null("Settlement/OutpostProject")
	_check(project != null and not bool(project.completed), "outpost stays open until the project chest holds the supplies")
	var stores: Node = world.get_node_or_null("Settlement/ProjectCrate")
	_check(stores != null, "project chest exists")
	if stores != null:
		var quests: Node = root.get_node("QuestRegistry")
		for need in quests.store_needs():
			stores.inventory.add_or_stack(Items.catalog().make_instance(str(need.get("def_id", "")), int(need.get("qty", 1))))
		_check(project != null and not bool(project.completed), "filling the project chest does not complete the outpost until the server rechecks")
		construction.recheck_outpost(actor)
		construction.note_storage_deposit(stores, actor)
	_check(project != null and bool(project.completed), "industrial outpost completes once the pieces and chest supplies are present")
	if project != null:
		_check(actor.xp == 0, "outpost experience waits until the reward is accepted")
		project.claim_reward(actor)
		_check(actor.xp == 40, "accepting the outpost reward grants the experience")
		var xp_after := actor.xp
		project.try_complete(construction.piece_records())
		project.claim_reward(actor)
		_check(actor.xp == xp_after, "settlement reward is not granted twice")
		_check(project.contributors.has("alpha"), "contributor is recorded")
		var late := Actor.new()
		late.character_id = "late"
		late.owner_peer_id = 4
		late.add_to_group("player")
		world.add_child(late)
		project.note_contributor("late")
		_check(late.xp == 0, "a later contributor is offered the reward before it is accepted")
		project.claim_reward(late)
		_check(late.xp == 40, "a contributor still receives the outpost reward after the quest is already complete")
		late.queue_free()

	var saved: Array = construction.snapshots()
	var settlement: Dictionary = construction.capture_settlement()
	_check(saved.size() >= 12, "snapshots include the outpost")
	construction.restore([], {})
	_check(construction.piece_records().is_empty(), "restore can clear structures")
	construction.restore(saved, settlement)
	_check(construction.piece_records().size() == saved.size(), "restore recreates each structure once")
	var restored_project: Node = world.get_node_or_null("Settlement/OutpostProject")
	_check(restored_project != null and bool(restored_project.completed), "settlement completion survives restore")

	var legacy := {"storages": {}, "resources": {}, "stations": {}, "projects": {}, "world_items": []}
	_check(not legacy.has("buildings"), "legacy save omits buildings")
	construction.restore(legacy.get("buildings", []), legacy.get("settlement", {}))
	_check(construction.piece_records().is_empty(), "legacy save restores with no structures")

	world.queue_free()
	await process_frame


func _grant(actor: Node, def_id: String, qty: int) -> void:
	actor.inventory.add_or_stack(Items.catalog().make_instance(def_id, qty))


func _role(role: String) -> Node:
	for node in get_nodes_in_group("building"):
		if str(node.get("role")) == role:
			return node
	return null


func _def_piece(def_id: String) -> Node:
	for node in get_nodes_in_group("building"):
		if str(node.get("def_id")) == def_id:
			return node
	return null


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
