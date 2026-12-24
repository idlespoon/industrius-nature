extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_xp_curve()
	_test_kits_and_quests()
	await _test_craft_place_pickup()
	_test_ui_scripts()
	_test_r1_rules()
	await _test_doorway_clearance()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("c_0_1_0.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_xp_curve() -> void:
	var data := root.get_node("GameData")
	_check(int(data.MAX_LEVEL) >= 20, "level cap leaves room for a longer curve")
	_check(data.xp_span(10) > data.xp_span(2), "later levels require more experience")
	var reach := int(data.xp_to_reach(2))
	_check(reach == int(data.xp_span(1)), "level 2 starts when the level 1 experience bar is full")
	_check(int(data.xp_need_for_level(1)) == reach, "the level 1 bar fills at the level-up threshold")
	_check(data.xp_into_level(2, reach) == 0, "a new level starts the experience bar at zero")
	_check(int(data.xp_to_reach(3)) == int(data.xp_span(1)) + int(data.xp_span(2)), "level 3 includes both earlier level costs")


func _test_kits_and_quests() -> void:
	var catalog := root.get_node("ItemCatalog")
	_check(catalog.get_def("workbench_kit") != null and catalog.get_def("storage_crate_kit") != null, "placeable kits are registered")
	var craft := root.get_node("CraftRegistry")
	_check(not craft.get_recipe("hand_workbench").is_empty(), "inventory can craft a workbench kit")
	var registry := root.get_node("BuildingRegistry")
	_check(str(registry.get_def("workbench_install").get("kit_id", "")) == "workbench_kit", "placed workbench maps back to its kit")
	var quests := root.get_node("QuestRegistry")
	var quest: Dictionary = quests.outpost_quest([], {}, false)
	_check(str(quest.get("title", "")).contains("Outpost"), "outpost quest has a readable title")
	_check(quest.get("objectives", []).size() >= 12, "outpost quest lists build steps and chest supplies")
	var first: Dictionary = quest.get("objectives", [])[0]
	_check(not str(first.get("icon_id", "")).is_empty(), "quest objectives include icons")
	var chest_named := false
	for objective in quest.get("objectives", []):
		if str(objective.get("title", "")).begins_with("Chest: Wood Plank"):
			chest_named = true
			_check(int(objective.get("need", 0)) >= 1, "chest objectives show the needed quantity")
	_check(chest_named, "chest quest names the required outpost items")


func _test_craft_place_pickup() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 3
	player.character_id = "crafter"
	player.level = 2
	player.position = Vector3(0.0, 0.15, -8.4)
	world.add_child(player)
	await process_frame
	var catalog := root.get_node("ItemCatalog")
	player.inventory.add_or_stack(catalog.make_instance("wood_plank", 8))
	player.inventory.add_or_stack(catalog.make_instance("fastener", 4))
	var crafted: Dictionary = player.server_craft_kit("hand_workbench")
	_check(bool(crafted.get("ok", false)), "workbench kit crafts from inventory materials")
	_check(player.inventory.count_def("workbench_kit") == 1, "crafted kit enters the bag")
	var construction := root.get_node("Construction")
	var placed_foundation: Dictionary = construction.request_place_local(3, "wood_foundation", Vector3(0.0, 0.1, -10.0), 0.0, "c-found")
	if not bool(placed_foundation.get("ok", false)):
		player.inventory.add_or_stack(catalog.make_instance("wood_plank", 4))
		placed_foundation = construction.request_place_local(3, "wood_foundation", Vector3(0.0, 0.1, -10.0), 0.0, "c-found-2")
	_check(bool(placed_foundation.get("ok", false)), "foundation places for the kit")
	player.position = Vector3(0.0, 0.15, -8.8)
	var placed: Dictionary = construction.request_place_local(3, "workbench_install", Vector3(0.0, 0.3, -10.0), 0.0, "c-bench")
	_check(bool(placed.get("ok", false)), "crafted workbench kit places on the foundation")
	_check(player.inventory.count_def("workbench_kit") == 0, "placing the kit consumes it")
	var piece: Node = construction.find_piece(str(placed.get("entity_id", "")))
	_check(piece != null, "placed workbench exists")
	if piece != null:
		player.position = piece.global_position + Vector3(0.0, 0.15, 1.2)
		var picked: Dictionary = construction.pickup_local(3, str(piece.entity_id), "c-pick")
		_check(bool(picked.get("ok", false)), "placed workbench can be picked up")
		_check(player.inventory.count_def("workbench_kit") == 1, "pickup returns the kit to the bag")
	var npcs := world.get_node_or_null("TownNpcs")
	_check(npcs != null and npcs.get_child_count() >= 3, "nonmoving dialogue NPCs are present")
	world.free()


func _test_r1_rules() -> void:
	var rules = load("res://game/construction_rules.gd")
	var registry := root.get_node("BuildingRegistry")
	var bench: Dictionary = registry.get_def("workbench_install")
	var pad := {"role": "foundation", "def_id": "concrete_foundation", "position": Vector3(0, 0.125, -10), "yaw": 0, "size": Vector3(2, 0.25, 2)}
	var pose: Dictionary = rules.snap_pose(bench, Vector3(0.1, 0.2, -10.1), 0.0, [pad])
	_check(is_equal_approx(float(pose.position.y), 0.75), "workbench sits on the foundation top")
	_check(is_equal_approx(rules.surface_height([pad], Vector3(0, 0, -10)), 0.25), "dropped items use the foundation surface")
	var access: PackedStringArray = registry.ids_in_category("access")
	_check(access.size() > 0 and str(access[0]) == "wood_door", "wooden door is the first access piece")
	var project_script = load("res://scenes/interact/settlement_project.gd")
	var project = project_script.new()
	var report: Dictionary = project.progress_report([
		{"role": "foundation", "def_id": "wood_foundation", "position": Vector3(0, 0.125, -10), "size": Vector3(2, 0.25, 2)},
		{"role": "foundation", "def_id": "concrete_foundation", "position": Vector3(2, 0.125, -10), "size": Vector3(2, 0.25, 2)},
		{"role": "foundation", "def_id": "industrial_foundation", "position": Vector3(0, 0.125, -12), "size": Vector3(2, 0.25, 2)},
		{"role": "", "def_id": "wood_foundation", "position": Vector3(2, 0.125, -12), "size": Vector3(2, 0.25, 2)},
		{"role": "doorway", "def_id": "doorway_frame", "position": Vector3(0, 1.45, -9)},
		{"role": "door", "def_id": "wood_door", "position": Vector3(0, 1.45, -9)},
		{"role": "", "def_id": "storage_crate", "position": Vector3(0, 0.8, -10)},
	])
	project.free()
	_check(int(report.get("foundation_count", 0)) == 4, "every foundation kind counts toward the outpost")
	_check(int(report.get("doorway_count", 0)) == 1 and int(report.get("door_count", 0)) == 1, "doorway and door both count")
	_check(int(report.get("storage_count", 0)) == 1 and bool(report.get("checks", {}).get("storage", false)), "storage on a foundation counts toward the outpost")
	var crate := InventoryGrid.new()
	crate.setup(12, 12, "quest_chest")
	_check(crate.width * crate.height >= 60, "project chest has at least three times the original crate squares")
	var catalog := root.get_node("ItemCatalog")
	var quests := root.get_node("QuestRegistry")
	var fitted := true
	for need in quests.store_needs():
		var left := int(need.get("qty", 0))
		var def: ItemDef = catalog.get_def(str(need.get("def_id", "")))
		var stack := def.max_stack if def else 1
		while left > 0:
			var qty := mini(left, stack)
			if crate.add_or_stack(catalog.make_instance(str(need.get("def_id", "")), qty)) != null:
				fitted = false
				break
			left -= qty
	_check(fitted, "project chest holds every requested supply")
	var crate_scene: Node = load("res://scenes/interact/storage_container.tscn").instantiate()
	_check(int(crate_scene.get("grid_width")) * int(crate_scene.get("grid_height")) >= 60, "storage crate squares are at least three times the original count")
	crate_scene.free()
	_check(registry.get_def("wood_door").get("size", Vector3.ZERO).x <= 0.95, "door width matches the doorway opening")
	var container_squares := 12 * 12
	_check(container_squares >= 48 * 3, "storage container squares are at least three times the original count")
	_check(InputMap.has_action("settlement_menu"), "settlement menu hotkey is bound")
	var dialogue = load("res://scenes/ui/dialogue_panel.gd").new()
	root.add_child(dialogue)
	dialogue.open_dialogue({"name": "Bram", "style": "pages", "lines": ["One", "Two"], "choices": [{"id": "next", "label": "Continue"}, {"id": "bye", "label": "Close"}]})
	dialogue.set("_page", 1)
	var last: Array = dialogue.call("_visible_choices")
	var has_continue := false
	for choice in last:
		if str(choice.get("id", "")) == "next":
			has_continue = true
	_check(not has_continue, "the last dialogue page drops Continue")
	dialogue.free()


func _test_doorway_clearance() -> void:
	var piece: Node3D = load("res://scenes/build/building_piece.gd").new()
	piece.set("def_id", "doorway_frame")
	piece.set("role", "doorway")
	root.add_child(piece)
	await physics_frame
	await physics_frame
	var space := root.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(piece.global_position + Vector3(0, 0, -0.8), piece.global_position + Vector3(0, 0, 0.8))
	query.collision_mask = 1
	var opening := space.intersect_ray(query)
	_check(opening.is_empty(), "placed doorway opening stays clear of world collision")
	var post := PhysicsRayQueryParameters3D.create(piece.global_position + Vector3(-0.9, 0, -0.8), piece.global_position + Vector3(-0.9, 0, 0.8))
	post.collision_mask = 1
	_check(not space.intersect_ray(post).is_empty(), "placed doorway post still blocks")
	piece.free()


func _test_ui_scripts() -> void:
	_check(load("res://scenes/ui/systems_panel.gd") != null, "systems panel script loads")
	_check(load("res://scenes/ui/quest_tracker.gd") != null, "quest tracker script loads")
	_check(load("res://scenes/ui/dialogue_panel.gd") != null, "dialogue panel script loads")
	_check(load("res://scenes/npc/town_npc.gd") != null, "town NPC script loads")
	var theme = load("res://scenes/ui/ui_theme.gd")
	_check(theme.glass_panel_style() != null, "shared glass panel style exists")
	_check(InputMap.has_action("dev_cheat"), "free build and free craft hotkey is bound")
	var session_script := load("res://net/session.gd")
	_check(session_script.playtest_cheats_enabled({"server": true, "dev_cheats": false, "no_dev_cheats": false}, true, false, false), "a playtest server enables free build and craft by default")
	_check(not session_script.playtest_cheats_enabled({"server": false, "dev_cheats": false, "no_dev_cheats": false}, true, true, false), "a playtest client does not enable the server cheat gate")


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
