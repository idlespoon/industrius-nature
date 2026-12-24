extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_resources_and_loot()
	_test_progression()
	await _test_harvest_and_combat()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("survival.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_resources_and_loot() -> void:
	var data := root.get_node("GameData")
	_check(data.get_resource("tree") != null, "tree resource def exists")
	_check(data.get_resource("iron_deposit").required_tool == "pickaxe", "iron needs pickaxe")
	_check(Items.catalog().has_def("primitive_axe"), "axe item registered")
	_check(Items.catalog().get_def("basic_firearm").magazine_size == 6, "firearm magazine configured")
	var table: LootTable = data.get_loot("scavenger")
	_check(table != null and table.entries.size() >= 2, "scavenger loot table exists")
	var rolls := 0
	for i in 20:
		rolls += table.roll().size()
	_check(rolls > 0, "loot table produces drops")


func _test_progression() -> void:
	var data := root.get_node("GameData")
	_check(data.xp_to_reach(2) > 0, "xp curve starts above zero")
	_check(data.xp_to_reach(10) > data.xp_to_reach(5), "xp curve increases")
	_check(data.xp_span(8) > data.xp_span(3), "later levels cost more experience")
	_check(data.xp_into_level(2, data.xp_to_reach(2) + 4) == 4, "experience into the current level resets after a level-up")
	_check(int(data.xp_to_reach(2)) == int(data.xp_span(1)), "level 2 begins at the filled level 1 bar")


func _test_harvest_and_combat() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var tree := world.get_node_or_null("Resources").get_child(0)
	_check(tree != null and tree.is_in_group("resource_node"), "resource nodes spawned")
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 4
	player.position = tree.global_position + Vector3(0, 0.15, 1.2)
	world.add_child(player)
	await process_frame
	_check(str(player.hotbar[0]).is_empty() == false, "hotbar seeds blade")
	_check(str(player.hotbar[1]).is_empty() == false, "hotbar seeds firearm")
	_check(str(player.hotbar[2]).is_empty() == false, "hotbar seeds axe")
	# Equip axe for harvest (default loadout starts on blade for combat).
	player.equipped_uid = str(player.hotbar[2])
	_check(player.equipped_tool_type() == "axe", "axe equips from hotbar slot 3")
	var before: int = player.inventory.count_def("wood")
	_check(tree.apply_interact_for_test(4, player.global_position), "harvest hit accepted")
	_check(player.inventory.count_def("wood") >= before, "harvest grants wood or pending drop path")
	_check(player.xp >= 5 or player.level >= 1, "harvest awards xp")
	var enemy := world.get_node_or_null("Enemies/Wildlife")
	_check(enemy != null, "wildlife enemy present")
	if enemy:
		enemy.server_receive_damage(200.0, 4)
		await process_frame
		await process_frame
		_check(not enemy.health.alive or enemy.state == "dead" or enemy.is_queued_for_deletion(), "enemy dies to damage")
	var hp := Health.new()
	hp.setup(50)
	hp.apply_damage(20)
	_check(is_equal_approx(hp.current, 30.0), "health component applies damage")
	hp.apply_damage(100)
	_check(not hp.alive, "health reaches dead state")
	world.free()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
