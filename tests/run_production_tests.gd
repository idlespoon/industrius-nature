extends SceneTree

## Build 0.0.6 production, queue, and persistence checks.

var _failures := 0
var RecipeRegistry: Node
var Production: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	RecipeRegistry = root.get_node("RecipeRegistry")
	Production = root.get_node("Production")
	await _test_recipes_and_chain()
	await _test_guards_and_restart()
	await _test_partial_transfer()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("production.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_recipes_and_chain() -> void:
	var ids: PackedStringArray = RecipeRegistry.all_ids()
	var later: Array = load("res://game/quests/crafting.gd").RECIPES.map(func(row: Dictionary) -> String: return row.id)
	ids = PackedStringArray(Array(ids).filter(func(id: String) -> bool: return not later.has(id)))
	_check(ids.size() >= 15 and ids.size() <= 20, "recipe count is %d" % ids.size())
	var stations := {}
	for recipe_id in ids:
		var recipe: Dictionary = RecipeRegistry.get_recipe(recipe_id)
		_check(not recipe.is_empty() and str(recipe.id) == recipe_id, "recipe %s has a stable id" % recipe_id)
		_check(recipe.inputs.size() > 0 and recipe.outputs.size() > 0, "recipe %s has inputs and outputs" % recipe_id)
		_check(float(recipe.duration_sec) > 0.0, "recipe %s has a duration" % recipe_id)
		stations[str(recipe.station_type)] = true
		for entry in recipe.inputs:
			_check(Items.catalog().has_def(str(entry.def_id)), "recipe %s input %s exists" % [recipe_id, str(entry.def_id)])
		for entry in recipe.outputs:
			_check(Items.catalog().has_def(str(entry.def_id)), "recipe %s output %s exists" % [recipe_id, str(entry.def_id)])
	_check(stations.has("furnace") and stations.has("workbench") and stations.has("fabricator"), "recipes cover all three stations")

	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var furnace: Node = world.get_node("Production/Furnace")
	var workbench: Node = world.get_node("Production/Workbench")
	var fabricator: Node = world.get_node("Production/Fabricator")
	var project: Node = world.get_node("Production/GeneratorProject")
	_check(furnace != null and workbench != null and fabricator != null, "three stations exist")
	_check(str(furnace.entity_id) == "furnace" and str(fabricator.station_type) == "fabricator", "stations have stable ids and types")

	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 4
	player.character_id = "maker"
	player.level = 2
	player.position = furnace.global_position + Vector3(0, 0.15, 1.4)
	world.add_child(player)
	await process_frame

	_seed(furnace.input_inventory, "wood", 56)
	_seed(furnace.input_inventory, "iron_ore", 52)
	_seed(furnace.input_inventory, "copper_ore", 4)
	_seed(furnace.input_inventory, "stone", 6)
	Production.set_test_now(10.0)
	for i in 28:
		_check(_run_recipe(furnace, player, "furnace_charcoal", "charcoal-%d" % i), "charcoal job %d" % i)
	_check(furnace.output_inventory.count_def("charcoal") == 28, "furnace produced 28 charcoal")
	_move_all(furnace.output_inventory, furnace.input_inventory)
	for i in 26:
		_check(_run_recipe(furnace, player, "furnace_iron_ingot", "iron-%d" % i), "iron ingot %d" % i)
	for i in 2:
		_check(_run_recipe(furnace, player, "furnace_copper_ingot", "copper-%d" % i), "copper ingot %d" % i)
	_check(_run_recipe(furnace, player, "furnace_stone_brick", "brick-1"), "stone brick 1")
	_check(_run_recipe(furnace, player, "furnace_stone_brick", "brick-2"), "stone brick 2")
	_check(furnace.output_inventory.count_def("iron_ingot") == 26, "26 iron ingots")
	_check(furnace.output_inventory.count_def("copper_ingot") == 2, "2 copper ingots")
	_check(furnace.output_inventory.count_def("stone_brick") == 4, "4 stone bricks")

	player.position = workbench.global_position + Vector3(0, 0.15, 1.4)
	_move_def(furnace.output_inventory, workbench.input_inventory, "iron_ingot")
	_move_def(furnace.output_inventory, workbench.input_inventory, "copper_ingot")
	_seed(workbench.input_inventory, "scrap_metal", 2)
	for i in 13:
		_check(_run_recipe(workbench, player, "bench_iron_plate", "plate-%d" % i), "iron plate %d" % i)
	_check(_run_recipe(workbench, player, "bench_copper_wire", "wire-1"), "copper wire 1")
	_check(_run_recipe(workbench, player, "bench_copper_wire", "wire-2"), "copper wire 2")
	_move_def(workbench.output_inventory, workbench.input_inventory, "iron_plate")
	_move_def(workbench.output_inventory, workbench.input_inventory, "copper_wire")
	for i in 4:
		_check(_run_recipe(workbench, player, "bench_iron_gear", "gear-%d" % i), "gear %d" % i)
	_check(_run_recipe(workbench, player, "bench_fastener", "fast-1"), "fasteners")
	_move_def(workbench.output_inventory, workbench.input_inventory, "iron_plate")
	_check(_run_recipe(workbench, player, "bench_circuit", "circuit-1"), "circuit")

	player.position = fabricator.global_position + Vector3(0, 0.15, 1.4)
	for bin in [workbench.input_inventory, workbench.output_inventory]:
		_move_def(bin, fabricator.input_inventory, "iron_plate")
		_move_def(bin, fabricator.input_inventory, "iron_gear")
		_move_def(bin, fabricator.input_inventory, "fastener")
		_move_def(bin, fabricator.input_inventory, "copper_wire")
		_move_def(bin, fabricator.input_inventory, "circuit_board")
	_move_def(furnace.output_inventory, fabricator.input_inventory, "stone_brick")
	_check(_run_recipe(fabricator, player, "fab_machine_frame", "frame-1"), "machine frame")
	_move_all(fabricator.output_inventory, fabricator.input_inventory)
	_check(_run_recipe(fabricator, player, "fab_copper_coil", "coil-1"), "copper coil")
	_move_all(fabricator.output_inventory, fabricator.input_inventory)
	_check(_run_recipe(fabricator, player, "fab_generator_housing", "housing-1"), "generator housing")
	_move_all(fabricator.output_inventory, fabricator.input_inventory)
	_check(_run_recipe(fabricator, player, "fab_industrial_generator", "gen-1"), "industrial generator")
	_check(fabricator.output_inventory.count_def("industrial_generator") == 1, "generator is in station output")

	var gen_uid := _uid(fabricator.output_inventory, "industrial_generator")
	_check(bool(Production.take(fabricator, 4, "output", gen_uid).get("ok", false)), "player takes generator")
	_check(not bool(Production.take(fabricator, 4, "output", gen_uid).get("ok", false)), "generator cannot be taken twice")
	player.position = project.global_position + Vector3(0, 0.15, 1.5)
	var bag_uid := _uid(player.inventory, "industrial_generator")
	var delivered: Dictionary = project.contribute(4, bag_uid)
	_check(bool(project.completed) and str(delivered.get("reason", "")) == "complete", "generator project completes")
	var again: Dictionary = project.contribute(4, bag_uid)
	_check(str(again.get("reason", "")) == "already_complete", "generator project cannot complete twice")
	world.free()


func _test_guards_and_restart() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var furnace: Node = world.get_node("Production/Furnace")
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 5
	player.character_id = "guard"
	player.level = 1
	player.position = furnace.global_position + Vector3(0, 0.15, 1.4)
	world.add_child(player)
	await process_frame
	_seed(furnace.input_inventory, "wood", 2)
	Production.set_test_now(50.0)
	var wrong: Dictionary = Production.submit_job(furnace, 5, "bench_wood_plank", "wrong")
	_check(not bool(wrong.ok) and str(wrong.reason) == "wrong_station", "wrong station is rejected")
	var missing: Dictionary = Production.submit_job(furnace, 5, "furnace_iron_ingot", "missing")
	_check(not bool(missing.ok) and furnace.input_inventory.count_def("wood") == 2, "missing ingredients do not consume wood")
	var started: Dictionary = Production.submit_job(furnace, 5, "furnace_charcoal", "once")
	var dup: Dictionary = Production.submit_job(furnace, 5, "furnace_charcoal", "once")
	_check(bool(started.ok) and str(dup.reason) == "duplicate", "duplicate request does not start a second job")
	_check(furnace.input_inventory.count_def("wood") == 0, "ingredients consumed once")
	_check(furnace.queue.size() == 1, "one job remains queued")

	# A 1x1 output that already holds an item cannot accept charcoal.
	furnace.output_inventory.setup(1, 1, "blocked_out")
	_seed(furnace.output_inventory, "fastener", 1)
	Production.set_test_now(60.0)
	Production.tick(60.0)
	_check(furnace.output_inventory.count_def("charcoal") == 0, "full output does not create charcoal")
	_check(furnace.queue.size() == 1 and str(furnace.queue[0].status) == "blocked", "blocked job stays queued")
	furnace.output_inventory.setup(8, 6, furnace.output_inventory.inventory_id)
	Production.tick(60.0)
	_check(furnace.output_inventory.count_def("charcoal") == 1, "blocked job completes once space exists")
	_check(furnace.queue.is_empty(), "completed job leaves the queue")

	_seed(furnace.input_inventory, "wood", 2)
	Production.set_test_now(70.0)
	Production.submit_job(furnace, 5, "furnace_charcoal", "restart")
	var saved: Dictionary = furnace.snapshot_state()
	furnace.queue.clear()
	furnace.output_inventory.setup(8, 6, "cleared")
	furnace.apply_state(saved)
	Production.set_test_now(80.0)
	Production.restore_station(furnace, saved)
	_check(furnace.output_inventory.count_def("charcoal") == 2, "restart finishes the saved job once")
	Production.restore_station(furnace, furnace.snapshot_state())
	_check(furnace.output_inventory.count_def("charcoal") == 2, "second restore does not duplicate output")

	furnace.queue.clear()
	furnace.queue.append({"job_id": "", "recipe_id": "nope", "status": "running", "duration_sec": -1})
	Production.restore_station(furnace, furnace.snapshot_state())
	_check(furnace.queue.is_empty(), "corrupt jobs are dropped")
	world.free()
	Production.clear_test_now()


func _test_partial_transfer() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var furnace: Node = world.get_node("Production/Furnace")
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 6
	player.character_id = "stacker"
	player.level = 1
	player.position = furnace.global_position + Vector3(0, 0.15, 1.4)
	world.add_child(player)
	await process_frame
	_seed(player.inventory, "wood", 5)
	var uid := _uid(player.inventory, "wood")
	_check(bool(Production.deposit(furnace, 6, uid, -1, -1, 1).get("ok", false)), "ctrl transfer deposits one wood")
	_check(player.inventory.count_def("wood") == 4, "one-item deposit leaves the rest of the stack")
	_check(furnace.input_inventory.count_def("wood") == 1, "station input receives one wood")
	uid = _uid(player.inventory, "wood")
	_check(bool(Production.deposit(furnace, 6, uid, -1, -1, -1).get("ok", false)), "shift transfer deposits the remaining stack")
	_check(player.inventory.count_def("wood") == 0, "stack deposit empties the bag stack")
	_check(furnace.input_inventory.count_def("wood") == 5, "station input holds the full wood stack")
	uid = _uid(furnace.input_inventory, "wood")
	_check(bool(Production.take(furnace, 6, "input", uid, -1, -1, 1).get("ok", false)), "ctrl transfer takes one wood")
	_check(furnace.input_inventory.count_def("wood") == 4, "one-item take leaves the rest of the station stack")
	_check(player.inventory.count_def("wood") == 1, "bag receives one wood")
	uid = _uid(furnace.input_inventory, "wood")
	_check(bool(Production.take(furnace, 6, "input", uid, -1, -1, -1).get("ok", false)), "shift transfer takes the remaining stack")
	_check(furnace.input_inventory.count_def("wood") == 0, "stack take empties station input")
	_check(player.inventory.count_def("wood") == 5, "bag receives the remaining wood")
	world.free()


func _run_recipe(station: Node, player: Node, recipe_id: String, request_id: String) -> bool:
	var recipe: Dictionary = RecipeRegistry.get_recipe(recipe_id)
	var started: Dictionary = Production.submit_job(station, int(player.owner_peer_id), recipe_id, request_id)
	if not bool(started.get("ok", false)):
		print("recipe failed ", recipe_id, " ", started)
		return false
	var done_at: float = float(Production.now()) + float(recipe.duration_sec) + 0.1
	Production.set_test_now(done_at)
	Production.tick(done_at)
	return station.output_inventory.count_def(str(recipe.outputs[0].def_id)) > 0


func _seed(grid: InventoryGrid, def_id: String, qty: int) -> void:
	var left := qty
	var def: ItemDef = Items.catalog().get_def(def_id)
	while left > 0:
		var chunk := mini(left, def.max_stack)
		var item: ItemInstance = Items.catalog().make_instance(def_id, chunk)
		if grid.add_or_stack(item) != null:
			_check(false, "seed failed for %s" % def_id)
			return
		left -= chunk


func _move_all(source: InventoryGrid, dest: InventoryGrid) -> void:
	for uid in source.items.keys():
		var item: ItemInstance = source.get_item(str(uid))
		var spot := dest.find_fit(item)
		if spot.x >= 0:
			source.transfer_to(dest, str(uid), spot.x, spot.y)


func _move_def(source: InventoryGrid, dest: InventoryGrid, def_id: String) -> void:
	for uid in source.items.keys():
		var item: ItemInstance = source.get_item(str(uid))
		if item == null or item.def_id != def_id:
			continue
		var spot := dest.find_fit(item)
		if spot.x >= 0:
			source.transfer_to(dest, str(uid), spot.x, spot.y)


func _uid(grid: InventoryGrid, def_id: String) -> String:
	for uid in grid.items.keys():
		var item: ItemInstance = grid.get_item(str(uid))
		if item != null and item.def_id == def_id:
			return str(uid)
	return ""


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
