extends SceneTree

## Build 0.0.7 stacking, station transfer, and persistence checks.

var _failures := 0
var Production: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Production = root.get_node("Production")
	_test_merge_and_rotation()
	_test_partial_overflow_and_full()
	await _test_station_transfers()
	await _test_simultaneous_and_invalid()
	_test_persist_round_trip()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("inventory_ui.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_merge_and_rotation() -> void:
	var bag := InventoryGrid.new()
	bag.setup(6, 4, "merge_bag")
	var first: ItemInstance = Items.catalog().make_instance("wood", 4, false)
	var second: ItemInstance = Items.catalog().make_instance("wood", 3, true)
	_check(bag.place(first, 0, 0), "place unrotated wood")
	_check(bag.add_or_stack(second) == null, "rotated wood stacks into the existing wood")
	_check(bag.count_def("wood") == 7, "merged wood quantity is 7")
	_check(bag.items.size() == 1, "rotation does not create a second wood stack")
	var axe: ItemInstance = Items.catalog().make_instance("primitive_axe", 1)
	var axe_b: ItemInstance = Items.catalog().make_instance("primitive_axe", 1)
	_check(bag.add_or_stack(axe) == null, "first axe placed")
	_check(bag.add_or_stack(axe_b) == null, "second axe placed separately")
	_check(bag.count_def("primitive_axe") == 2 and bag.items.size() == 3, "unique tools do not merge")


func _test_partial_overflow_and_full() -> void:
	var source := InventoryGrid.new()
	var dest := InventoryGrid.new()
	source.setup(3, 2, "source")
	dest.setup(2, 1, "dest")
	var dest_stack: ItemInstance = Items.catalog().make_instance("wood", 28)
	var moving: ItemInstance = Items.catalog().make_instance("wood", 6)
	_check(dest.place(dest_stack, 0, 0), "destination wood stack starts at 28")
	_check(source.place(moving, 0, 0), "source wood stack starts at 6")
	var partial: Dictionary = source.transfer_at(dest, moving.uid, 0, 0)
	_check(bool(partial.get("ok", false)) and int(partial.get("moved", 0)) == 2, "partial merge moves only the remaining stack room")
	_check(dest.count_def("wood") == 30, "destination wood reaches the stack limit")
	_check(source.count_def("wood") == 4, "overflow stays in the source stack")
	var filler: ItemInstance = Items.catalog().make_instance("charcoal", 1)
	_check(dest.place(filler, 1, 0), "destination grid is filled beside the full wood stack")
	var blocked: Dictionary = source.transfer_auto(dest, _uid(source, "wood"))
	_check(not bool(blocked.get("ok", false)), "full destination rejects the remaining stack")
	_check(source.count_def("wood") == 4 and dest.count_def("wood") == 30, "rejected transfer loses nothing")
	var tiny := InventoryGrid.new()
	tiny.setup(1, 1, "tiny")
	var blocker: ItemInstance = Items.catalog().make_instance("charcoal", 1)
	_check(tiny.place(blocker, 0, 0), "1x1 grid is filled")
	var bag := InventoryGrid.new()
	bag.setup(2, 2, "full_bag")
	var wide: ItemInstance = Items.catalog().make_instance("iron_plate", 1)
	_check(bag.transfer_auto(tiny, "missing").get("ok", false) == false, "missing item transfer is rejected")
	_check(bag.place(wide, 0, 0), "plate placed in bag")
	var full: Dictionary = bag.transfer_auto(tiny, wide.uid)
	_check(not bool(full.get("ok", false)) and bag.count_def("iron_plate") == 1, "full inventory keeps the plate")


func _test_station_transfers() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var furnace: Node = world.get_node("Production/Furnace")
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 6
	player.character_id = "stacker"
	player.position = furnace.global_position + Vector3(0, 0.15, 1.4)
	world.add_child(player)
	await process_frame
	var wood_a: ItemInstance = Items.catalog().make_instance("wood", 4, false)
	var wood_b: ItemInstance = Items.catalog().make_instance("wood", 5, true)
	player.inventory.add_or_stack(wood_a)
	player.inventory.add_or_stack(wood_b)
	_check(player.inventory.count_def("wood") == 9, "player wood merged before deposit")
	var wood_uid := _uid(player.inventory, "wood")
	var deposited: Dictionary = Production.deposit(furnace, 6, wood_uid)
	_check(bool(deposited.get("ok", false)), "station deposit succeeds")
	_check(furnace.input_inventory.count_def("wood") == 9, "station received the merged wood")
	_check(furnace.input_inventory.items.size() == 1, "station deposit uses one stack")
	var extra: ItemInstance = Items.catalog().make_instance("wood", 2)
	player.inventory.add_or_stack(extra)
	var extra_uid := _uid(player.inventory, "wood")
	_check(bool(Production.deposit(furnace, 6, extra_uid).get("ok", false)), "second wood deposit merges")
	_check(furnace.input_inventory.count_def("wood") == 11 and furnace.input_inventory.items.size() == 1, "station wood remains one stack")
	var station_uid := _uid(furnace.input_inventory, "wood")
	_check(bool(Production.take(furnace, 6, "input", station_uid).get("ok", false)), "station withdrawal succeeds")
	_check(player.inventory.count_def("wood") == 11 and _stack_count(player.inventory, "wood") == 1, "withdrawn wood merges into the bag")
	world.free()


func _test_simultaneous_and_invalid() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var furnace: Node = world.get_node("Production/Furnace")
	var player_a: Node = load("res://scenes/player/player.tscn").instantiate()
	var player_b: Node = load("res://scenes/player/player.tscn").instantiate()
	player_a.owner_peer_id = 7
	player_b.owner_peer_id = 8
	player_a.character_id = "a"
	player_b.character_id = "b"
	player_a.position = furnace.global_position + Vector3(0, 0.15, 1.4)
	player_b.position = furnace.global_position + Vector3(0.6, 0.15, 1.4)
	world.add_child(player_a)
	world.add_child(player_b)
	await process_frame
	var shared: ItemInstance = Items.catalog().make_instance("charcoal", 1)
	furnace.output_inventory.place(shared, 0, 0)
	var first: Dictionary = Production.take(furnace, 7, "output", shared.uid)
	var second: Dictionary = Production.take(furnace, 8, "output", shared.uid)
	_check(bool(first.get("ok", false)) and not bool(second.get("ok", false)), "only one simultaneous withdrawal succeeds")
	_check(player_a.inventory.count_def("charcoal") + player_b.inventory.count_def("charcoal") == 1, "simultaneous withdrawal does not duplicate charcoal")
	var missing: Dictionary = Production.deposit(furnace, 7, "no-such-item")
	_check(not bool(missing.get("ok", false)), "missing source item is rejected")
	player_b.position = Vector3(20, 0.15, 20)
	var far_item: ItemInstance = Items.catalog().make_instance("charcoal", 1)
	player_b.inventory.add_or_stack(far_item)
	var far: Dictionary = Production.deposit(furnace, 8, far_item.uid)
	_check(not bool(far.get("ok", false)) and player_b.inventory.count_def("charcoal") == 1, "out-of-range deposit is rejected")
	var bad_qty: Dictionary = player_a.inventory.transfer_auto(furnace.input_inventory, _uid(player_a.inventory, "charcoal"), 4)
	_check(not bool(bad_qty.get("ok", false)), "quantity above the stack is rejected")
	world.free()


func _test_persist_round_trip() -> void:
	var bag := InventoryGrid.new()
	bag.setup(4, 2, "persist_bag")
	var wood: ItemInstance = Items.catalog().make_instance("wood", 6, true)
	bag.place(wood, 1, 0)
	var more: ItemInstance = Items.catalog().make_instance("wood", 3, false)
	bag.add_or_stack(more)
	var station := InventoryGrid.new()
	station.setup(6, 4, "persist_station")
	var uid := _uid(bag, "wood")
	_check(bool(bag.transfer_auto(station, uid).get("ok", false)), "merged stack transfers before save")
	var saved_bag := bag.to_dict()
	var saved_station := station.to_dict()
	var restored_bag := InventoryGrid.new()
	var restored_station := InventoryGrid.new()
	restored_bag.from_dict(saved_bag)
	restored_station.from_dict(saved_station)
	_check(restored_bag.count_def("wood") == 0, "bag is empty after the merged transfer")
	_check(restored_station.count_def("wood") == 9, "merged quantity persists")
	_check(restored_station.items.size() == 1, "merged stack persists as one entry")
	var restored_uid := _uid(restored_station, "wood")
	var restored_item: ItemInstance = restored_station.get_item(restored_uid)
	_check(restored_item != null and restored_item.quantity == 9, "persisted stack keeps quantity")
	var entry: Dictionary = restored_station.get_entry(restored_uid)
	_check(int(entry.get("x", -1)) >= 0 and int(entry.get("y", -1)) >= 0, "persisted stack keeps its position")


func _stack_count(grid: InventoryGrid, def_id: String) -> int:
	var count := 0
	for uid in grid.items.keys():
		var item: ItemInstance = grid.get_item(str(uid))
		if item != null and item.def_id == def_id:
			count += 1
	return count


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
