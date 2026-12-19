extends SceneTree

## Build 0.0.3 mandatory supply-transfer acceptance scenario.
## Exercises authoritative inventory APIs with two player bags, world loot,
## shared storage, competing withdrawals, and disconnect/reconnect policy.

var _failures := 0
var _notes: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _scenario()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	if not _notes.is_empty():
		line += " " + " ".join(_notes)
	var file := FileAccess.open(results.path_join("inventory_acceptance.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _scenario() -> void:
	var catalog := root.get_node("ItemCatalog")
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame

	var crate := world.get_node("SupplyCrate")
	_check(crate != null and crate.is_in_group("storage_container"), "shared supply crate present")
	var crate_scrap_start: int = crate.inventory.count_def("scrap_metal")
	var crate_ration_start: int = crate.inventory.count_def("ration_pack")

	var player_a: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player_a.owner_peer_id = 2
	player_a.position = Vector3(0.0, 0.15, 3.0)
	world.add_child(player_a)
	var player_b: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player_b.owner_peer_id = 3
	player_b.position = Vector3(4.0, 0.15, 3.0)
	world.add_child(player_b)
	await process_frame

	# Seed known world loot beside player A.
	var loot_data: Dictionary = catalog.make_instance("wood_plank", 2).to_dict()
	var world_item: Node3D = load("res://scenes/interact/world_item.tscn").instantiate()
	world_item.position = player_a.global_position + Vector3(0.0, 0.0, -1.0)
	world_item.configure(loot_data)
	world.add_child(world_item)
	await process_frame

	var total_before := _total_qty(player_a, player_b, crate, [world_item])
	_check(total_before > 0, "baseline item quantity captured")

	# 1) World item collection (A).
	_check(world_item.apply_interact_for_test(2, player_a.global_position), "player A picks up world plank")
	_check(not is_instance_valid(world_item) or world_item.is_queued_for_deletion(), "world item despawned after pickup")
	_check(player_a.inventory.count_def("wood_plank") == 2, "player A bag gained plank stack")

	# Competing pickup of the same claimed/despawned item must not duplicate.
	var ghost: Node3D = load("res://scenes/interact/world_item.tscn").instantiate()
	ghost.position = player_a.global_position + Vector3(0.4, 0.0, -1.0)
	ghost.configure(catalog.make_instance("scrap_metal", 3).to_dict())
	world.add_child(ghost)
	await process_frame
	_check(ghost.apply_interact_for_test(2, player_a.global_position), "first claim on contested scrap succeeds")
	_check(not ghost.apply_interact_for_test(3, player_b.global_position), "second claim on contested scrap is rejected")
	_check(player_a.inventory.count_def("scrap_metal") >= 3, "only the winning claim received scrap")

	# 2) Inventory organization + rotation.
	var wrench: ItemInstance = catalog.make_instance("wrench", 1)
	_check(player_a.inventory.add_or_stack(wrench) == null, "player A receives wrench")
	var wrench_uid := wrench.uid
	_check(_move_wrench_to_rotatable_cell(player_a.inventory, wrench_uid), "player A can place the wrench where it can rotate")
	_check(player_a.inventory.set_rotated(wrench_uid, true), "player A rotates wrench")
	_check(player_a.inventory.get_item(wrench_uid).rotated, "rotated flag persisted")

	# Split stack without loss.
	var scrap_uid := ""
	for uid in player_a.inventory.items.keys():
		var it: ItemInstance = player_a.inventory.items[uid].item
		if it.def_id == "scrap_metal" and it.quantity >= 3:
			scrap_uid = uid
			break
	_check(not scrap_uid.is_empty(), "found scrap stack to split")
	var before_scrap: int = player_a.inventory.count_def("scrap_metal")
	var scrap_piece: ItemInstance = catalog.make_instance("scrap_metal", 1)
	var split_at: Vector2i = player_a.inventory.find_fit(scrap_piece)
	var split_item: ItemInstance = player_a.inventory.split_stack(scrap_uid, 1, split_at.x, split_at.y)
	_check(split_item != null, "split creates a new stack")
	_check(player_a.inventory.count_def("scrap_metal") == before_scrap, "split preserves scrap quantity")

	# 3) Drop + second-player pickup.
	var drop_uid := split_item.uid
	var dropped: ItemInstance = player_a.inventory.remove(drop_uid)
	_check(dropped != null and dropped.quantity == 1, "drop removes exactly one scrap from A")
	var dropped_node: Node3D = load("res://scenes/interact/world_item.tscn").instantiate()
	dropped_node.position = player_b.global_position + Vector3(0.0, 0.0, -1.0)
	dropped_node.configure(dropped.to_dict())
	world.add_child(dropped_node)
	await process_frame
	_check(dropped_node.apply_interact_for_test(3, player_b.global_position), "player B picks up A's dropped scrap")
	_check(player_b.inventory.count_def("scrap_metal") >= 1, "player B bag gained dropped scrap")

	# 4) Shared-container deposit.
	player_a.position = crate.global_position + Vector3(0.0, 0.15, 1.2)
	player_b.position = crate.global_position + Vector3(1.0, 0.15, 1.2)
	var deposit_uid := ""
	for uid in player_a.inventory.items.keys():
		var it2: ItemInstance = player_a.inventory.items[uid].item
		if it2.def_id == "wood_plank":
			deposit_uid = uid
			break
	_check(not deposit_uid.is_empty(), "player A still holds wood plank")
	_check(
		player_a.server_transfer_to_container(crate, deposit_uid, 0, 2),
		"player A deposits plank into shared crate"
	)
	_check(player_a.inventory.count_def("wood_plank") == 0, "plank left player A bag")
	_check(crate.inventory.count_def("wood_plank") == 2, "crate received plank stack")

	# 5) Shared-container withdrawal.
	var withdraw_uid := ""
	for uid in crate.inventory.items.keys():
		var it3: ItemInstance = crate.inventory.items[uid].item
		if it3.def_id == "ration_pack":
			withdraw_uid = uid
			break
	_check(not withdraw_uid.is_empty(), "crate has ration pack to withdraw")
	var rations_before: int = crate.inventory.count_def("ration_pack") + player_b.inventory.count_def("ration_pack")
	_check(
		player_b.server_transfer_from_container(crate, withdraw_uid, 0, 0),
		"player B withdraws rations from crate"
	)
	var rations_after: int = crate.inventory.count_def("ration_pack") + player_b.inventory.count_def("ration_pack")
	_check(rations_after == rations_before, "ration quantity conserved across withdrawal")

	# 6) Simultaneous competing withdrawals of the same uid.
	var contested: ItemInstance = catalog.make_instance("scrap_metal", 4)
	crate.inventory.place(contested, 3, 2)
	var contested_uid := contested.uid
	var scrap_a_before: int = player_a.inventory.count_def("scrap_metal")
	var scrap_b_before: int = player_b.inventory.count_def("scrap_metal")
	var a_ok: bool = player_a.server_transfer_from_container(crate, contested_uid, 4, 0)
	var b_ok: bool = player_b.server_transfer_from_container(crate, contested_uid, 4, 0)
	_check(a_ok != b_ok, "exactly one competing withdrawal wins")
	_check(crate.inventory.get_item(contested_uid) == null, "contested stack left the crate once")
	var scrap_gain: int = (player_a.inventory.count_def("scrap_metal") - scrap_a_before) + (player_b.inventory.count_def("scrap_metal") - scrap_b_before)
	_check(scrap_gain == 4, "contested scrap quantity exists in exactly one bag")

	# 7) Invalid transfer must not destroy items.
	var full := InventoryGrid.new()
	full.setup(1, 1, "tiny")
	var blocker: ItemInstance = catalog.make_instance("ration_pack", 1)
	full.place(blocker, 0, 0)
	var stuck: ItemInstance = catalog.make_instance("wood_plank", 1)
	player_a.inventory.add_or_stack(stuck)
	var stuck_uid := ""
	for uid in player_a.inventory.items.keys():
		var it4: ItemInstance = player_a.inventory.items[uid].item
		if it4.def_id == "wood_plank":
			stuck_uid = uid
			break
	var qty_before_invalid: int = player_a.inventory.count_def("wood_plank")
	_check(not player_a.inventory.transfer_to(full, stuck_uid, 0, 0), "invalid transfer rejected")
	_check(player_a.inventory.count_def("wood_plank") == qty_before_invalid, "invalid transfer did not lose plank")

	# 8) Serialization round-trip.
	var snap: Dictionary = player_a.inventory.to_dict()
	var rebuilt := InventoryGrid.new()
	rebuilt.from_dict(snap)
	_check(rebuilt.items.size() == player_a.inventory.items.size(), "serialized bag restores entries")
	_check(rebuilt.count_def("scrap_metal") == player_a.inventory.count_def("scrap_metal"), "serialized quantities match")

	# 9) Disconnect / reconnect against documented policy.
	var crate_plank_live: int = crate.inventory.count_def("wood_plank")
	player_a.queue_free()
	await process_frame
	_check(not is_instance_valid(player_a) or player_a.is_queued_for_deletion(), "disconnect removes player A body/bag")
	_check(crate.inventory.count_def("wood_plank") == crate_plank_live, "shared crate survives disconnect")
	_check(is_instance_valid(player_b), "peer B remains after A disconnect")

	var player_a2: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player_a2.owner_peer_id = 2
	player_a2.position = Vector3(0.0, 0.15, 3.0)
	world.add_child(player_a2)
	await process_frame
	_check(player_a2.inventory.count_def("ration_pack") >= 1, "reconnect grants starter kit rations")
	_check(player_a2.inventory.count_def("wood_plank") == 0, "reconnect does not restore prior bag contents")
	_check(crate.inventory.count_def("wood_plank") == crate_plank_live, "crate contents unchanged after reconnect")

	_notes.append(
		"crate_seed_scrap=%d crate_seed_ration=%d" % [crate_scrap_start, crate_ration_start]
	)
	world.free()


func _total_qty(player_a: Node, player_b: Node, crate: Node, world_items: Array) -> int:
	var total := 0
	if player_a and player_a.inventory:
		for uid in player_a.inventory.items.keys():
			total += int(player_a.inventory.items[uid].item.quantity)
	if player_b and player_b.inventory:
		for uid in player_b.inventory.items.keys():
			total += int(player_b.inventory.items[uid].item.quantity)
	if crate and crate.inventory:
		for uid in crate.inventory.items.keys():
			total += int(crate.inventory.items[uid].item.quantity)
	for node in world_items:
		if node != null and is_instance_valid(node) and not node.is_queued_for_deletion():
			total += int(node.item_data.get("quantity", 0))
	return total


func _move_wrench_to_rotatable_cell(bag: InventoryGrid, uid: String) -> bool:
	var item: ItemInstance = bag.get_item(uid)
	if item == null:
		return false
	if item.rotated and not bag.set_rotated(uid, false):
		return false
	for y in bag.height:
		for x in bag.width:
			if not bag.can_place(item, x, y, uid):
				continue
			var previous := item.rotated
			item.rotated = true
			var fits_rotated := bag.can_place(item, x, y, uid)
			item.rotated = previous
			if fits_rotated and bag.move(uid, x, y):
				return true
	return false


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
