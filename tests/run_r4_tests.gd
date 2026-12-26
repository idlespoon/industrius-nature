extends SceneTree

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const Movement = preload("res://net/movement.gd")
const SessionScript = preload("res://net/session.gd")
const CollisionShapes = preload("res://game/collision_shapes.gd")
const InGameMenuScript = preload("res://scenes/player/in_game_menu.gd")
const ConstructionRules = preload("res://game/construction_rules.gd")
const AnimationRegistry = preload("res://game/animation_registry.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_movement_accel()
	_test_stack_split_and_merge()
	_test_cheat_authorization()
	_test_chat_identity()
	_test_attachment_profiles()
	await _test_stance_exit()
	await _test_ramps_and_doorways()
	await _test_menu_bounds()
	await _test_harvest_and_interrupt()
	await _test_equipment_follow()
	_test_persistence_and_sync_fields()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("r4.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_movement_accel() -> void:
	var first: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA)
	var first_speed := Vector2(first.velocity.x, first.velocity.z).length()
	_check(first_speed > 0.2 and first_speed < Movement.JOG_SPEED - 0.4, "walking starts below full jog speed")
	var velocity: Vector3 = first.velocity
	for _i in 12:
		var stepped: Dictionary = Movement.step(velocity, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA)
		velocity = stepped.velocity
	_check(is_equal_approx(Vector2(velocity.x, velocity.z).length(), Movement.JOG_SPEED), "continued input reaches jog speed")
	var slowed: Dictionary = Movement.step(velocity, Vector2.ZERO, 0.0, false, false, true, Movement.MAX_DELTA)
	var slowed_speed := Vector2(slowed.velocity.x, slowed.velocity.z).length()
	_check(slowed_speed > 0.4 and slowed_speed < Movement.JOG_SPEED, "releasing input decelerates instead of stopping instantly")
	var stopped: Vector3 = slowed.velocity
	for _j in 12:
		var coast: Dictionary = Movement.step(stopped, Vector2.ZERO, 0.0, false, false, true, Movement.MAX_DELTA)
		stopped = coast.velocity
	_check(Vector2(stopped.x, stopped.z).length() < 0.05, "deceleration reaches a stop")
	var air: Dictionary = Movement.step(Vector3(0, 1, 0), Vector2(0, -1), 0.0, false, false, false, Movement.MAX_DELTA)
	_check(Vector2(air.velocity.x, air.velocity.z).length() < first_speed, "air control accelerates more slowly than ground movement")
	_check(Movement.WALK_SPEED == 2.0 and Movement.JOG_SPEED == 5.0 and Movement.SPRINT_SPEED == 8.2, "walk jog and sprint speeds stay unchanged")
	_check(Movement.CROUCH_SPEED == 2.5 and Movement.PRONE_SPEED == 1.3, "crouch and prone speeds stay unchanged")
	var turned: Dictionary = Movement.step(Vector3(0, 0, -Movement.JOG_SPEED), Vector2(0, 1), 0.0, false, false, true, Movement.MAX_DELTA)
	_check(turned.velocity.z > -Movement.JOG_SPEED, "reverse input turns through the shared acceleration step")


func _test_stack_split_and_merge() -> void:
	var bag := InventoryGrid.new()
	bag.setup(8, 6, "r4_split")
	var wood: ItemInstance = Items.catalog().make_instance("wood", 20)
	_check(bag.place(wood, 0, 0), "place a stack of 20 wood")
	var half: ItemInstance = bag.split_stack(wood.uid, 10, 2, 0)
	_check(half != null and half.quantity == 10 and bag.get_item(wood.uid).quantity == 10, "split 20 wood into 10 and 10")
	var one: ItemInstance = bag.split_stack(wood.uid, 1, 4, 0)
	_check(one != null and one.quantity == 1 and bag.get_item(wood.uid).quantity == 9, "split one item from the remaining stack")
	var merged: Dictionary = bag.move_or_merge(one.uid, 2, 0, 1)
	_check(bool(merged.get("ok", false)) and bag.get_item(half.uid).quantity == 11, "single-item placement merges into a compatible stack")
	var axe: ItemInstance = Items.catalog().make_instance("primitive_axe", 1)
	var axe_b: ItemInstance = Items.catalog().make_instance("primitive_axe", 1)
	_check(bag.place(axe, 0, 2) and bag.place(axe_b, 2, 2), "place unique tools")
	var bad: Dictionary = bag.move_or_merge(axe.uid, 2, 2, 1)
	_check(not bool(bad.get("ok", false)), "unique equipment is not merged")
	var storage := InventoryGrid.new()
	storage.setup(8, 6, "r4_storage")
	var stored: ItemInstance = Items.catalog().make_instance("wood", 20)
	_check(storage.place(stored, 0, 0), "place storage wood")
	var moved: Dictionary = storage.transfer_at(bag, stored.uid, 6, 0, 1)
	_check(int(moved.get("moved", 0)) == 1 and storage.get_item(stored.uid).quantity == 19, "one item transfers from storage")
	var before := bag.get_item(wood.uid).quantity
	var again: Dictionary = bag.move_or_merge(wood.uid, 6, 0, 1)
	_check(bool(again.get("ok", false)), "player stack accepts a distributed item")
	_check(bag.count_def("wood") >= before, "distributed wood stays in the player inventory")
	var total := bag.count_def("wood")
	_check(total + storage.count_def("wood") == 40, "split and merge preserve the wood total")
	var saved := bag.to_dict()
	var restored := InventoryGrid.new()
	restored.setup(8, 6, "r4_split")
	restored.from_dict(saved)
	_check(restored.count_def("wood") == total, "persistence restores split stack quantities")


func _test_cheat_authorization() -> void:
	_check(not SessionScript.cheats_allowed_for(false, true, false), "development cheats stay disabled by default")
	_check(SessionScript.cheats_allowed_for(true, true, false), "an explicit local development flag can authorize cheats")
	_check(not SessionScript.cheats_allowed_for(true, false, false), "cheats stay off without development authentication")
	_check(SessionScript.playtest_cheats_enabled({"server": false, "dev_cheats": false, "no_dev_cheats": false}, true, true, true), "a dedicated playtest server enables the free build hotkey by default")
	_check(not SessionScript.playtest_cheats_enabled({"server": true, "dev_cheats": false, "no_dev_cheats": true}, true, true, true), "no-dev-cheats keeps the playtest hotkey off")
	_check(SessionScript.cheats_allowed_for(true, false, true), "an explicit playtest flag authorizes cheats on exported builds")
	var session := root.get_node_or_null("Session")
	_check(session != null and not bool(session.get("dev_cheats")), "this process did not enable development cheats")
	var parsed: Dictionary = SessionScript.parse_args(PackedStringArray(["--server"]))
	_check(not bool(parsed.get("dev_cheats", true)), "a public server command line does not enable cheats")
	var flagged: Dictionary = SessionScript.parse_args(PackedStringArray(["--server", "--dev-cheats", "--allow-dev-auth"]))
	_check(bool(flagged.get("dev_cheats", false)), "the development flag is parsed only when requested")


func _test_chat_identity() -> void:
	var overlay_script := load("res://scenes/player/chat_overlay.gd") as GDScript
	var overlay: CanvasLayer = overlay_script.new()
	root.add_child(overlay)
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	player.set("owner_peer_id", 7)
	player.set("display_name", "Morgan")
	root.add_child(player)
	_check(str(overlay.call("_display_name", 7)) == "Morgan", "chat uses the character name")
	_check(str(overlay.call("_display_name", 99)) == "Player", "chat does not fall back to a peer id")
	player.set("display_name", "")
	_check(str(overlay.call("_display_name", 7)) == "Player", "an empty character name stays player-facing")
	overlay.free()
	player.free()


func _test_attachment_profiles() -> void:
	for item_id in ["basic_firearm", "basic_melee", "primitive_axe", "primitive_pickaxe"]:
		var profile: Dictionary = CharacterVisual.attachment_profile(item_id)
		_check(str(profile.get("bone", "")) == "hand_r", "%s attaches to the right hand" % item_id)
		_check(profile.has("position") and profile.has("rotation_degrees") and profile.has("scale"), "%s profile stores offset rotation and scale" % item_id)
	var firearm: Dictionary = CharacterVisual.attachment_profile("basic_firearm")
	_check(str(firearm.get("secondary_hand", "")) == "hand_l", "firearm profile names the secondary hand")


func _test_stance_exit() -> void:
	var world := _flat_world()
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.1, 0)
	world.add_child(player)
	for _i in 6:
		await physics_frame
	player.set("_stance", Movement.STANCE_CROUCH)
	player.stance = Movement.STANCE_CROUCH
	player.set("_applied_stance", Movement.STANCE_CROUCH)
	player.call("_apply_stance_shape")
	player.call("_request_stance", Movement.STANCE_STAND)
	_check(int(player.get("_stance")) == Movement.STANCE_STAND, "crouch exits to standing on open ground")
	player.set("_stance", Movement.STANCE_PRONE)
	player.stance = Movement.STANCE_PRONE
	player.set("_applied_stance", Movement.STANCE_PRONE)
	player.call("_apply_stance_shape")
	player.call("_request_stance", Movement.STANCE_CROUCH)
	_check(int(player.get("_stance")) == Movement.STANCE_CROUCH, "prone can rise to crouch")
	player.call("_request_stance", Movement.STANCE_STAND)
	_check(int(player.get("_stance")) == Movement.STANCE_STAND, "crouch after prone can stand")
	player.set("_stance", Movement.STANCE_CROUCH)
	player.stance = Movement.STANCE_CROUCH
	player.set("_applied_stance", Movement.STANCE_CROUCH)
	player.call("_apply_stance_shape")
	var ceiling := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 0.25, 2.2)
	shape.shape = box
	ceiling.add_child(shape)
	ceiling.position = player.global_position + Vector3(0, 1.45, 0)
	world.add_child(ceiling)
	await physics_frame
	await physics_frame
	player.call("_request_stance", Movement.STANCE_STAND)
	_check(int(player.get("_stance")) == Movement.STANCE_CROUCH, "blocked crouch exit stays crouched")
	_check(not bool(player.call("_can_fit_stance", Movement.STANCE_STAND)), "standing clearance rejects the low ceiling")
	world.free()
	await process_frame


func _test_ramps_and_doorways() -> void:
	var ramp_world: Node3D = load("res://scenes/world/ramp_test.tscn").instantiate()
	root.add_child(ramp_world)
	await physics_frame
	await physics_frame
	var space := root.get_world_3d().direct_space_state
	var low := _ray_down(space, Vector3(-4, 3, -1.2))
	var high := _ray_down(space, Vector3(-4, 3, 1.2))
	_check(not low.is_empty() and not high.is_empty(), "ramp collision is present")
	_check(float(high.position.y) > float(low.position.y) + 0.4, "ramp collision rises with the visible slope")
	var steep := _ray_down(space, Vector3(8, 8, 1.4))
	_check(not steep.is_empty() and float(steep.position.y) > 1.5, "the 55 degree ramp still has a solid surface")
	ramp_world.free()
	await process_frame
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	await physics_frame
	space = root.get_world_3d().direct_space_state
	var door := world.find_child("CabinDoorL", true, false) as Node3D
	_check(door != null, "cabin doorway exists")
	if door:
		var opening := _ray(space, door.global_position + Vector3(0, 1.0, -0.8), door.global_position + Vector3(0, 1.0, 0.8))
		_check(opening.is_empty(), "cabin doorway opening is clear")
		var post := _ray(space, door.global_position + Vector3(-1.15, 1.0, -0.8), door.global_position + Vector3(-1.15, 1.0, 0.8))
		_check(not post.is_empty(), "cabin doorway post still blocks")
	var slope := world.find_child("Slope1", true, false) as Node3D
	_check(slope != null, "world slope exists")
	if slope:
		var shapes := slope.find_children("*", "CollisionShape3D", true, false)
		var wedge := false
		for node in shapes:
			if (node as CollisionShape3D).shape is ConvexPolygonShape3D:
				wedge = true
		_check(wedge, "world slope uses wedge collision")
	world.free()
	await process_frame
	var piece: Node3D = load("res://scenes/build/building_piece.gd").new()
	piece.set("def_id", "wood_door")
	piece.set("role", "door")
	root.add_child(piece)
	await process_frame
	piece.set("door_open", false)
	piece.call("_ensure_visual")
	var body := piece.get_node_or_null("Body") as StaticBody3D
	if body == null:
		body = piece.find_child("Body", true, false) as StaticBody3D
	piece.set("role", "door")
	piece.set("door_open", true)
	piece.call("_refresh_door")
	body = piece.get_node_or_null("Body") as StaticBody3D
	_check(body != null and body.collision_layer == 0, "open door clears its collision")
	piece.set("door_open", false)
	piece.call("_refresh_door")
	_check(body != null and body.collision_layer == 1, "closed door restores collision")
	piece.free()


func _test_menu_bounds() -> void:
	var menu: CanvasLayer = InGameMenuScript.new()
	root.add_child(menu)
	await process_frame
	menu.call("show_menu", "regular_male", "dark", "none")
	for size in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(size)
		await process_frame
		await process_frame
		menu.call("_fit_panel")
		await process_frame
		var rect: Rect2 = menu.call("panel_rect")
		var view := root.get_visible_rect()
		_check(rect.size.x > 100.0 and rect.size.y > 80.0, "menu panel has a usable size at %dx%d" % [size.x, size.y])
		_check(rect.position.x >= view.position.x - 1.0 and rect.position.y >= view.position.y - 1.0, "menu starts inside the viewport at %dx%d" % [size.x, size.y])
		_check(rect.end.x <= view.end.x + 1.0 and rect.end.y <= view.end.y + 1.0, "menu stays inside the viewport at %dx%d" % [size.x, size.y])
		_check(rect.size.y <= view.size.y - 8.0, "menu height leaves a viewport margin at %dx%d" % [size.x, size.y])
	menu.call("close")
	menu.free()


func _test_harvest_and_interrupt() -> void:
	var world := _flat_world()
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.1, 0)
	player.set("owner_peer_id", 2)
	world.add_child(player)
	var rock: Node3D = load("res://scenes/world/resource_node.gd").new()
	rock.set("resource_id", "rock")
	rock.position = Vector3(0, 0, 1.2)
	world.add_child(rock)
	await physics_frame
	await physics_frame
	_check(str(rock.call("harvest_block_reason", 2)) == "Requires Pickaxe", "rock harvest rejects a missing pickaxe")
	var before := float(rock.get("durability"))
	player.call("_begin_harvest", rock)
	_check(str(player.get("_action_clip")).is_empty(), "invalid harvest does not start a gather clip")
	_check(is_equal_approx(float(rock.get("durability")), before), "invalid harvest does not consume resource durability")
	rock.set("depleted", true)
	_check(str(rock.call("harvest_block_reason", 2)) == "Resource Depleted", "depleted resources are rejected")
	rock.set("depleted", false)
	rock.position = Vector3(0, 0, 12)
	_check(str(rock.call("harvest_block_reason", 2)) == "Out of Range", "distant resources are out of range")
	player.set("_action_clip", "chop")
	player.set("_action_left", 1.0)
	player.set("harvest_left", 1.0)
	player.set("harvest_total", 2.4)
	player.set("_pending_harvest", rock)
	player.set("_wish", Vector2(0, -1))
	player.call("_interrupt_ordinary_action")
	_check(str(player.get("_action_clip")) == "chop", "harvest stays locked while the timer is running")
	_check(player.get("_pending_harvest") == rock, "locked harvesting keeps the pending reward")
	player.set("harvest_left", 0.0)
	player.set("harvest_total", 0.0)
	player.set("_action_clip", "interact")
	player.set("_action_left", 0.4)
	player.set("_pending_harvest", null)
	player.set("_wish", Vector2(0, -1))
	player.call("_interrupt_ordinary_action")
	_check(str(player.get("_action_clip")).is_empty(), "movement still interrupts a container interaction")
	player.set("_action_clip", "attack")
	player.set("_action_left", 0.4)
	player.call("_interrupt_ordinary_action")
	_check(str(player.get("_action_clip")) == "attack", "combat clips stay outside ordinary movement interruption")
	var bag_count := int(player.inventory.count_def("wood")) if player.get("inventory") != null else 0
	if player.get("inventory") != null:
		player.inventory.add_or_stack(Items.catalog().make_instance("wood", 4))
		var wood_uid := ""
		for uid in player.inventory.items.keys():
			var item: ItemInstance = player.inventory.items[uid].item
			if item.def_id == "wood":
				wood_uid = str(uid)
				break
		player.set("_open_container_path", NodePath())
		player.call("_local_quick_transfer", wood_uid)
		_check(player.inventory.count_def("wood") == bag_count + 4, "shift transfer without an open container keeps the stack")
		player.call("_on_drop_requested", wood_uid, 1)
		_check(player.inventory.count_def("wood") == bag_count + 3, "drop one removes a single item from the stack")
	await _test_wildlife_facing()
	world.free()
	await process_frame


func _test_wildlife_facing() -> void:
	var host := Node3D.new()
	var visual := Node3D.new()
	visual.name = "Visual"
	host.add_child(visual)
	root.add_child(host)
	CharacterVisual.rebuild_wildlife(host)
	await process_frame
	var body := host.find_child("WildlifeBody", true, false) as Node3D
	_check(body != null, "wildlife model loads")
	if body:
		var head := body.find_child("head", true, false) as Node3D
		var tail := body.find_child("tail", true, false) as Node3D
		if head == null or tail == null:
			var meshes := body.find_children("*", "MeshInstance3D", true, false)
			_check(not meshes.is_empty(), "wildlife body has a mesh")
		else:
			_check(head.global_position.z < tail.global_position.z, "dog head points along Godot forward")
		_check(is_equal_approx(body.rotation.y, -PI * 0.5), "dog mesh is rotated from -X onto -Z")
	host.free()
	var bag := InventoryGrid.new()
	bag.setup(4, 4, "rotate_bag")
	var pick: ItemInstance = Items.catalog().make_instance("primitive_pickaxe", 1)
	_check(bag.place(pick, 2, 0), "pickaxe placed against the right edge")
	_check(bag.try_rotate(pick.uid), "blocked in-place rotation relocates the pickaxe")
	_check(bag.get_item(pick.uid).rotated, "relocated pickaxe keeps the rotated flag")
	var corner := ConstructionRules.snap_pose(
		root.get_node("BuildingRegistry").get_def("workbench_install"),
		Vector3(0.95, 0.25, 0.95),
		0.0,
		[{"role": "foundation", "position": Vector3(0, 0.125, 0), "yaw": 0, "size": Vector3(2, 0.25, 2)}]
	)
	_check(is_equal_approx(corner.position.x, 0.0) and is_equal_approx(corner.position.z, 0.0), "workbench snaps to a foundation from the pad corner")
	_check(not AnimationRegistry.should_loop("interaction.mine") and not AnimationRegistry.should_loop("interaction.chop"), "gather action clips do not loop forever")


func _test_equipment_follow() -> void:
	var world := _flat_world()
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.1, 0)
	world.add_child(player)
	for _i in 10:
		await physics_frame
		await process_frame
	CharacterVisual.attach_held(player, Items.catalog().get_def("primitive_axe"))
	CharacterVisual.align_held(player)
	var held := player.find_child("HeldItem", true, false) as Node3D
	var attach := player.find_child("AttachRight", true, false) as BoneAttachment3D
	_check(held != null and attach != null and held.get_parent() == attach, "held axe stays parented to the hand attachment")
	_check(attach != null and attach.bone_name == "hand_r", "hand attachment uses hand_r")
	var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var bone := skeleton.find_bone("hand_r")
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var points: PackedVector3Array = CharacterVisual._hold_points(held)
	var info: Dictionary = CharacterVisual._grip_info(points, false, false, true)
	var grip: Vector3 = held.global_transform * (info.grip as Vector3)
	_check(grip.distance_to(hand.origin) < 0.12, "axe grip stays near the right hand")
	var tip: Vector3 = held.global_transform * (info.tip as Vector3)
	# Square to the hand, not to the forearm: a relaxed wrist is bent.
	var square := rad_to_deg((tip - grip).angle_to(hand.basis.y))
	_check(absf(square - 90.0) < 20.0, "axe stands square in the right hand (%.0f degrees)" % square)
	var sole_min := CharacterVisual.mesh_min_y(player)
	_check(sole_min >= player.global_position.y - 0.01 and sole_min <= player.global_position.y + 0.04, "standing soles meet the walk surface")
	world.free()
	await process_frame


func _test_persistence_and_sync_fields() -> void:
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var state := player_scene.get_state()
	var found_name := false
	var found_stance := false
	for i in state.get_node_property_count(0):
		var path := str(state.get_node_property_name(0, i))
		if path == "display_name":
			found_name = true
		if path == "stance":
			found_stance = true
	# Scene state property names are node properties, not replication paths.
	var packed_text := FileAccess.get_file_as_string("res://scenes/player/player.tscn")
	_check(packed_text.contains(".:display_name"), "display name is replicated")
	_check(packed_text.contains(".:stance"), "stance is replicated")
	_check(found_name or packed_text.contains("display_name"), "player scene stores display name")
	_check(found_stance or packed_text.contains("stance"), "player scene stores stance")
	_check(CollisionShapes.wedge_points(Vector3(2, 1, 2), 0.0).size() == 6, "wedge collision keeps six authored points")
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	_check(bool(player.call("_accept_tx", "same-request")), "first inventory request is accepted")
	_check(not bool(player.call("_accept_tx", "same-request")), "duplicate inventory request is rejected")
	player.free()


func _flat_world() -> Node3D:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(16, 0.2, 16)
	shape.shape = box
	shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	return world


func _ray_down(space: PhysicsDirectSpaceState3D, from: Vector3) -> Dictionary:
	return _ray(space, from, from + Vector3(0, -6, 0))


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	return space.intersect_ray(query)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
	else:
		_failures += 1
		print("FAIL ", message)
