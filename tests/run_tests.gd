extends SceneTree

const Movement = preload("res://net/movement.gd")
const SessionScript = preload("res://net/session.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_movement()
	_test_launch()
	_test_player_scene()
	await _test_collision()
	await _test_interaction()
	_test_inventory()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("unit.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_movement() -> void:
	var step := Movement.ACCEL * Movement.MAX_DELTA
	var forward: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA)
	_check(is_equal_approx(forward.velocity.z, -step), "forward acceleration uses one step")
	_check(is_equal_approx(forward.velocity.y, -1.0), "grounded motion sticks to the floor")
	_check(int(forward.locomotion) == 1, "jogging sets locomotion")
	var sprinting: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, true, true, Movement.MAX_DELTA)
	_check(int(sprinting.locomotion) == 3, "sprinting sets the run state")

	var turned: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), PI, false, false, true, Movement.MAX_DELTA)
	_check(turned.velocity.z > 0.0, "yaw reverses forward movement")

	var huge: Dictionary = Movement.step(Vector3(40, 0, 0), Vector2.ZERO, 0.0, false, false, true, 0.05)
	_check(Vector2(huge.velocity.x, huge.velocity.z).length() <= Movement.JOG_SPEED + 0.001, "jog speed is capped")
	var walking: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA, Movement.GAIT_WALK)
	_check(int(walking.locomotion) == Movement.LOCO_WALK, "walking gait sets the walk state")
	var crouched: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA, Movement.GAIT_JOG, Movement.STANCE_CROUCH)
	_check(int(crouched.locomotion) == Movement.LOCO_CROUCH, "crouch sets the crouch state")
	var prone: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA, Movement.GAIT_JOG, Movement.STANCE_PRONE)
	_check(int(prone.locomotion) == Movement.LOCO_PRONE, "prone sets the prone state")
	var held: Dictionary = Movement.step(Vector3(0, Movement.JUMP_SPEED, 0), Vector2.ZERO, 0.0, false, false, false, 0.05, Movement.GAIT_JOG, Movement.STANCE_STAND, true)
	_check(held.velocity.y > Movement.JUMP_SPEED - Movement.GRAVITY * 0.05, "held jump adds height")
	var held_vy := Movement.JUMP_SPEED
	for _i in 40:
		var held_step: Dictionary = Movement.step(Vector3(0, held_vy, 0), Vector2.ZERO, 0.0, false, false, false, 0.05, Movement.GAIT_JOG, Movement.STANCE_STAND, true)
		held_vy = held_step.velocity.y
	_check(held_vy < 0.0, "held jump stops rising")
	var climbed: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, true, false, false, 0.05, Movement.GAIT_JOG, Movement.STANCE_STAND, true, true)
	_check(int(climbed.locomotion) == Movement.LOCO_CLIMB, "climb sets the climb state")
	var sprint: Dictionary = Movement.step(Vector3(40, 0, 0), Vector2.ZERO, 0.0, false, true, true, 0.05)
	_check(is_equal_approx(Vector2(sprint.velocity.x, sprint.velocity.z).length(), Movement.SPRINT_SPEED), "sprint speed is capped")

	var jumped: Dictionary = Movement.step(Vector3.ZERO, Vector2.ZERO, 0.0, true, false, true, 0.05)
	_check(is_equal_approx(jumped.velocity.y, Movement.JUMP_SPEED), "grounded jump applies once")
	var airborne: Dictionary = Movement.step(Vector3(0, 2, 0), Vector2.ZERO, 0.0, true, false, false, 0.05)
	_check(is_equal_approx(airborne.velocity.y, 2.0 - Movement.GRAVITY * 0.05), "airborne jump does not add speed")
	_check(int(airborne.locomotion) == 2, "airborne locomotion")

	var slow: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, 10.0)
	var capped: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA)
	_check(slow.velocity.is_equal_approx(capped.velocity), "large delta is clamped")

	var wild: Dictionary = Movement.step(Vector3.ZERO, Vector2(10, 0), 0.0, false, false, true, Movement.MAX_DELTA)
	var unit: Dictionary = Movement.step(Vector3.ZERO, Vector2(1, 0), 0.0, false, false, true, Movement.MAX_DELTA)
	_check(wild.velocity.is_equal_approx(unit.velocity), "wish longer than 1 is normalized")
	_check(Movement.clamp_wish(NAN, 1.0) == Vector2.ZERO, "non-finite wish is dropped")

	var nan_yaw: Dictionary = Movement.step(Vector3.ZERO, Vector2.ZERO, NAN, false, false, true, 0.05)
	_check(is_equal_approx(float(nan_yaw.yaw), 0.0), "non-finite yaw becomes 0")

	_check(Movement.allows_sender(4, 4), "owner input is accepted")
	_check(not Movement.allows_sender(4, 9), "foreign input is rejected")
	_check(not Movement.allows_sender(1, 1), "server peer is not a player sender")


func _test_launch() -> void:
	var menu := SessionScript.parse_args(PackedStringArray())
	_check(SessionScript.launch_mode(menu, false) == "menu", "window with no args opens the menu")
	_check(SessionScript.launch_mode(menu, true) == "server", "headless with no args is the server")
	var server := SessionScript.parse_args(PackedStringArray(["--server", "--port", "7788"]))
	_check(bool(server.server) and int(server.port) == 7788, "server port is parsed")
	_check(SessionScript.launch_mode(server, false) == "server", "explicit server flag")
	var client := SessionScript.parse_args(PackedStringArray(["--client", "--address", "localhost", "--port", "99999"]))
	_check(str(client.address) == "localhost", "address is parsed")
	_check(int(client.port) == 65535, "port is clamped")
	_check(SessionScript.launch_mode(client, true) == "client", "client flag wins over headless")
	var drive := SessionScript.parse_args(PackedStringArray(["--drive", "--server"]))
	_check(SessionScript.launch_mode(drive, false) == "client", "drive probe is a client")
	var watch := SessionScript.parse_args(PackedStringArray(["--watch"]))
	_check(bool(watch.watch) and SessionScript.launch_mode(watch, false) == "client", "watch probe is a client")


func _test_player_scene() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	_check(player.get_node_or_null("CameraRig/SpringArm3D") is SpringArm3D, "player has a spring arm")
	_check(player.get_node_or_null("CameraRig/SpringArm3D/Camera3D") is Camera3D, "spring arm holds a camera")
	_check(player.get_node_or_null("MultiplayerSynchronizer") != null, "player has a synchronizer")
	var model := player.get_node_or_null("Visual/Model") as Node3D
	_check(model != null and is_equal_approx(model.rotation.y, PI), "character model is turned 180 degrees")
	var animation: Node = player.get_node_or_null("Visual/Model/AnimationPlayer")
	_check(animation is AnimationPlayer, "body creates an animation player")
	if animation is AnimationPlayer:
		var clips := animation as AnimationPlayer
		_check(
			clips.has_animation("Idle") and clips.has_animation("Walk") and clips.has_animation("Jog_Fwd") and clips.has_animation("Sprint"),
			"available UAL1 idle, walk, jog, and sprint clips exist"
		)
		var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
		var foot := skeleton.find_bone("foot_l")
		clips.play("Walk")
		clips.seek(0.0, true)
		var pose_start := skeleton.get_bone_pose_rotation(foot)
		clips.seek(0.3, true)
		var pose_mid := skeleton.get_bone_pose_rotation(foot)
		_check(pose_start.angle_to(pose_mid) > 0.01, "walk clip moves the skeleton")
		var tree := player.get_node_or_null("Visual/Model/LocomotionTree") as AnimationTree
		if tree:
			tree.active = true
	player.free()


func _test_collision() -> void:
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	_check(player.collision_layer == 2, "player is on the players layer")
	_check((player.collision_mask & 1) != 0, "player collides with the world layer")
	_check((player.collision_mask & 2) != 0, "player collides with other players")
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	var ground := world.get_node("Ground") as StaticBody3D
	_check(ground.collision_layer == 1 and ground.collision_mask == 0, "ground is world geometry")
	var wall := world.get_node_or_null("Solids/LaneWall") as StaticBody3D
	_check(wall != null and wall.collision_layer == 1 and wall.collision_mask == 0, "lane wall is world geometry")
	var crates := 0
	for child in world.get_node("Solids").get_children():
		if str(child.name).begins_with("Crate") and child is StaticBody3D and (child as StaticBody3D).collision_layer == 1:
			crates += 1
	_check(crates == 3, "solid crates are on the world layer")
	player.position = Vector3(0, 0.15, 3)
	player._wish = Vector2(0, -1)
	world.add_child(player)
	for _frame in 8:
		await physics_frame
	for _frame in 150:
		await physics_frame
	_check(
		player.global_position.z > 0.95 and player.global_position.z < 1.5,
		"player stops on the solid wall at z=%.2f" % player.global_position.z
	)
	var standing: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	standing.position = Vector3(4, 0.15, 2.4)
	world.add_child(standing)
	var walker: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	walker.position = Vector3(4, 0.15, 4.4)
	walker._wish = Vector2(0, -1)
	world.add_child(walker)
	for _frame in 8:
		await physics_frame
	for _frame in 120:
		await physics_frame
	_check(
		walker.global_position.z > standing.global_position.z + 0.5,
		"players do not pass through each other, walker z=%.2f standing z=%.2f" % [walker.global_position.z, standing.global_position.z]
	)
	world.free()


func _test_interaction() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var switch: Node3D = world.get_node_or_null("TestSwitch") as Node3D
	_check(switch != null and switch.is_in_group("interactable"), "test switch is an interactable")
	_check(str(switch.get("prompt_text")) != "", "interactable exposes a prompt")
	_check(switch.can_reach(switch.global_position + Vector3(0.0, 0.0, 1.0)), "nearby player is in range")
	_check(not switch.can_reach(switch.global_position + Vector3(0.0, 0.0, 8.0)), "distant player is out of range")
	_check(not switch.apply_interact_for_test(1, switch.global_position), "server peer cannot interact")
	_check(not switch.apply_interact_for_test(4, switch.global_position + Vector3(0.0, 0.0, 8.0)), "out of range interact is rejected")
	_check(switch.apply_interact_for_test(4, switch.global_position + Vector3(0.0, 0.0, 1.0)), "in-range interact toggles on")
	_check(bool(switch.get("active")), "switch becomes active after interact")
	_check(switch.apply_interact_for_test(4, switch.global_position + Vector3(0.0, 0.0, 1.0)), "second interact toggles off")
	_check(not bool(switch.get("active")), "switch becomes inactive after second interact")
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 4
	player.position = switch.position + Vector3(0.0, 0.15, 1.6)
	world.add_child(player)
	player.get_node("CameraRig").rotation.y = 0.0
	player.get_node("CameraRig").pitch = -0.15
	player.get_node("CameraRig/SpringArm3D").rotation.x = -0.15
	for _frame in 4:
		await physics_frame
	var focused: Node3D = player._ray_interactable()
	_check(focused == switch, "camera ray focuses the test switch")
	player._focus = focused
	player._try_interact()
	_check(bool(switch.get("active")), "local interact path toggles the switch")
	world.free()


func _catalog() -> Node:
	return root.get_node("ItemCatalog")


func _test_inventory() -> void:
	var catalog := _catalog()
	_check(catalog.has_def("scrap_metal"), "catalog has scrap metal")
	_check(catalog.has_def("wrench"), "catalog has wrench")
	var scrap_def: ItemDef = catalog.get_def("scrap_metal")
	_check(scrap_def.max_stack == 20 and scrap_def.category == "material", "scrap metal definition fields")
	var round_trip: ItemDef = ItemDef.from_dict(scrap_def.to_dict())
	_check(round_trip.id == scrap_def.id and round_trip.weight == scrap_def.weight, "item defs serialize")

	var bag := InventoryGrid.new()
	bag.setup(6, 4, "test_bag")
	var scrap: ItemInstance = catalog.make_instance("scrap_metal", 5)
	_check(bag.place(scrap, 0, 0), "place scrap in bag")
	var wrench: ItemInstance = catalog.make_instance("wrench", 1)
	_check(bag.place(wrench, 2, 0), "place tall wrench")
	_check(bag.get_item(wrench.uid).footprint(catalog) == Vector2i(1, 3), "wrench footprint is 1x3")
	_check(not bag.place(catalog.make_instance("wood_plank", 1), 0, 0), "overlap place is rejected")
	_check(bag.set_rotated(wrench.uid, true), "rotate wrench in place")
	var rotated_size: Vector2i = bag.get_item(wrench.uid).footprint(catalog)
	_check(rotated_size == Vector2i(3, 1), "rotated wrench footprint is 3x1")

	var more: ItemInstance = catalog.make_instance("scrap_metal", 18)
	var leftover: ItemInstance = bag.add_or_stack(more)
	_check(leftover == null, "stacking fills existing scrap stack")
	_check(bag.get_item(scrap.uid).quantity == 20, "scrap stacked to max")

	var crate := InventoryGrid.new()
	crate.setup(3, 3, "test_crate")
	_check(bag.transfer_to(crate, wrench.uid, 0, 0), "transfer wrench into crate")
	_check(bag.get_item(wrench.uid) == null and crate.get_item(wrench.uid) != null, "item left bag and entered crate")

	var split_bag := InventoryGrid.new()
	split_bag.setup(4, 3, "split_bag")
	var split_source: ItemInstance = catalog.make_instance("ration_pack", 4)
	_check(split_bag.place(split_source, 0, 0), "place ration stack for split")
	var before_split: int = split_bag.count_def("ration_pack")
	var split_piece: ItemInstance = split_bag.split_stack(split_source.uid, 1, 1, 0)
	_check(split_piece != null and split_piece.quantity == 1, "split returns a one-count stack")
	_check(split_bag.count_def("ration_pack") == before_split, "split preserves total quantity")
	_check(split_bag.get_item(split_source.uid).quantity == 3, "source stack reduced after split")

	var tiny := InventoryGrid.new()
	tiny.setup(1, 1, "tiny")
	tiny.place(catalog.make_instance("scrap_metal", 1), 0, 0)
	var blocked_bag := InventoryGrid.new()
	blocked_bag.setup(3, 2, "blocked_bag")
	var blocked: ItemInstance = catalog.make_instance("wood_plank", 1)
	blocked_bag.place(blocked, 0, 0)
	var blocked_qty: int = blocked_bag.count_def("wood_plank")
	_check(not blocked_bag.transfer_to(tiny, blocked.uid, 0, 0), "capacity rejection blocks transfer")
	_check(blocked_bag.count_def("wood_plank") == blocked_qty, "failed transfer does not destroy the item")

	var packed: Dictionary = bag.to_dict()
	var restored := InventoryGrid.new()
	restored.from_dict(packed)
	_check(restored.items.size() == bag.items.size(), "inventory snapshot restores item count")
	_check(is_equal_approx(restored.total_weight(), bag.total_weight()), "inventory weight survives snapshot")
	_check(restored.count_def("ration_pack") == bag.count_def("ration_pack"), "snapshot keeps stack counts")

	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	var storage := world.get_node_or_null("SupplyCrate")
	_check(storage != null and storage.is_in_group("storage_container"), "supply crate exists")
	_check(storage.inventory.items.size() >= 1, "supply crate is seeded")
	var shipping := world.get_node_or_null("ShippingContainer")
	_check(shipping != null and shipping.is_in_group("storage_container"), "shipping container exists")
	_check(shipping.inventory.width == 15 and shipping.inventory.height == 100, "shipping container grid is a 15x100 vertical column")
	var vault := world.get_node_or_null("BankVault")
	_check(vault != null and vault.is_in_group("bank_vault"), "bank vault exists")
	var missing := 0
	for def in catalog.all_defs():
		# Deeds for structures are only sold at the land office.
		if shipping.inventory.count_def(def.id) < 1 and not str(def.id).begins_with("deed_"):
			missing += 1
			print("not in the container: ", def.id)
		_check(not str(def.id).begins_with("deed_") or shipping.inventory.count_def(def.id) == 0, "%s is not free" % def.id)
		_check(def.width <= 5 and def.height <= 5, "%s fits the 5x5 size limit" % def.id)
	_check(missing == 0, "shipping container holds every item except deeds")
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = 4
	world.add_child(player)
	_check(player.inventory.inventory_id.begins_with("player_"), "player bag id is persistence-ready")
	_check(player.server_try_pickup_item(catalog.make_instance("ration_pack", 1).to_dict()), "player can pick up into bag")

	var economy := root.get_node("Economy")
	economy.ensure_wallet(4)
	_check(economy.credits_of(4) == 100, "new wallets start with 100 credits")
	economy.add_credits(4, 25)
	_check(economy.credits_of(4) == 125, "credits can be awarded")
	var trade = economy.begin_trade(4, 5)
	_check(trade != null, "trade session can start")
	economy.ensure_wallet(5)
	trade.set_credits(4, 10)
	trade.set_ready(4, true)
	trade.set_credits(5, 0)
	_check(trade.ready_a and not trade.ready_b, "unchanged credits keep the other player ready")
	trade.set_ready(5, true)
	_check(trade.both_ready(), "second ready stays ready after unchanged credits")
	var bag_a := InventoryGrid.new()
	bag_a.setup(4, 4, "a")
	var bag_b := InventoryGrid.new()
	bag_b.setup(4, 4, "b")
	_check(economy.settle_trade(trade, bag_a, bag_b) == "ok", "empty credit-only trade settles")
	_check(economy.credits_of(4) == 115 and economy.credits_of(5) == 110, "credits move during trade")
	world.free()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
