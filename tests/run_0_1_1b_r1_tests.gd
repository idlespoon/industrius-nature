extends SceneTree

## 0.1.1b.R1 movement, grounding, and inventory stabilization checks.

var CharacterVisual: Variant
var ItemIconRenderer: Variant
var InventoryPanelScript: Variant

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# Read here, not with preload: autoloads do not exist yet when this script is compiled.
	CharacterVisual = load("res://scenes/player/character_visual.gd")
	ItemIconRenderer = load("res://scenes/ui/item_icon_renderer.gd")
	InventoryPanelScript = load("res://scenes/ui/inventory_panel.gd")
	_test_version()
	_test_correction_thresholds()
	await _test_grounding()
	await _test_course()
	_test_inventory_scaling()
	_test_icon_aspect()
	await _test_inventory_transactions()
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	print(line)
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var file := FileAccess.open(results.path_join("run_0_1_1b_r1.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	quit(0 if _failures == 0 else 1)


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS ", label)
	else:
		_failures += 1
		print("FAIL ", label)


func _test_version() -> void:
	_check(BuildInfo.VERSION == "0.2.0a", "build version is 0.2.0a")
	_check(BuildInfo.PROTOCOL == 41, "protocol is 41")
	_check(FileAccess.file_exists("res://scenes/development/movement_stability.tscn"), "movement course exists")
	_check(FileAccess.file_exists("res://scenes/world/industrial_frontier.tscn"), "frontier world preserved")
	_check(FileAccess.file_exists("res://scenes/world/test_range.tscn"), "test_range preserved")


func _test_correction_thresholds() -> void:
	var player_script := load("res://scenes/player/player.gd") as Script
	_check(player_script != null, "player script loads")
	var src := FileAccess.get_file_as_string("res://scenes/player/player.gd")
	_check(src.contains("IDLE_CORRECT_M"), "idle correction threshold exists")
	_check(src.contains("MOVE_CORRECT_M"), "move correction threshold exists")
	_check(src.contains("_keep_local_pose"), "local pose keep remains")
	_check(src.contains("_smooth_remote"), "remote interpolation exists")
	_check(src.contains("MOVE_CORRECT_M := 0.90"), "moving corrections allow delayed snapshots")
	_check(src.contains("IDLE_CORRECT_M := 0.06"), "idle corrections stay tight")


func _test_grounding() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(16, 1, 16)
	shape.shape = box
	floor_body.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.05, 0)
	world.add_child(player)
	for _i in 14:
		await physics_frame
		await process_frame
	_check(player.is_on_floor(), "player stands on flat ground")
	var sole: float = CharacterVisual.mesh_min_y(player)
	_check(sole >= player.global_position.y - 0.012, "soles do not sink through flat ground")
	_check(sole <= player.global_position.y + 0.04, "soles do not hover above flat ground")
	# Foundation-height pad
	var pad := StaticBody3D.new()
	pad.collision_layer = 1
	var pad_shape := CollisionShape3D.new()
	var pad_box := BoxShape3D.new()
	pad_box.size = Vector3(4, 0.25, 4)
	pad_shape.shape = pad_box
	pad.position = Vector3(4, 0.125, 0)
	pad.add_child(pad_shape)
	world.add_child(pad)
	player.global_position = Vector3(4, 0.30, 0)
	for _j in 16:
		await physics_frame
		await process_frame
	_check(player.is_on_floor(), "player stands on a foundation-height pad")
	var pad_sole: float = CharacterVisual.mesh_min_y(player)
	_check(pad_sole >= player.global_position.y - 0.012, "soles do not sink into the pad")
	world.free()
	await process_frame


func _test_course() -> void:
	var packed := load("res://scenes/development/movement_stability.tscn") as PackedScene
	_check(packed != null, "movement course loads")
	if packed == null:
		return
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	for _i in 8:
		await process_frame
	_check(world.get_node_or_null("Course/Ramp") != null, "course ramp exists")
	_check(world.get_node_or_null("Course/Stairs") != null, "course stairs exist")
	_check(world.get_node_or_null("Course/Platform") != null, "course platform exists")
	_check(world.get_node_or_null("Course/Doorway") != null, "course doorway exists")
	var space := world.get_world_3d().direct_space_state
	var ground_q := PhysicsRayQueryParameters3D.create(Vector3(0, 3, 6), Vector3(0, -1, 6))
	ground_q.collision_mask = 1
	_check(not space.intersect_ray(ground_q).is_empty(), "course ground collision")
	var door_q := PhysicsRayQueryParameters3D.create(Vector3(0, 1.0, 5.2), Vector3(0, 1.0, 2.8))
	door_q.collision_mask = 1
	var door_hit := space.intersect_ray(door_q)
	_check(door_hit.is_empty() or float(door_hit.position.z) < 3.2, "course doorway stays traversable")
	world.free()


func _test_inventory_scaling() -> void:
	var panel = InventoryPanelScript.new()
	_check(int(panel.COLUMN_CELL) <= 30 and int(panel.COLUMN_CELL) >= 28, "shipping column cells shrink about 15-20 percent")
	_check(int(panel.READABLE_CELL) <= 30, "large storage readable cells shrink")
	_check(int(panel.COLUMN_CELL) < 36, "column cells are smaller than the previous 36 px lock")
	panel.free()
	var shipping := load("res://scenes/interact/shipping_container.tscn").instantiate() as Node
	_check(int(shipping.get("grid_width")) == 15 and int(shipping.get("grid_height")) == 100, "shipping capacity is 15x100, room for one of everything")
	shipping.free()


func _test_icon_aspect() -> void:
	var box := Rect2(Vector2.ZERO, Vector2(40, 20))
	var fitted: Rect2 = ItemIconRenderer.fitted_icon_rect(_solid_tex(32, 16), box)
	_check(fitted.size.x > 0.0 and fitted.size.y > 0.0, "fitted icon has size")
	var aspect := fitted.size.x / fitted.size.y
	_check(absf(aspect - 2.0) < 0.05, "fitted icons keep original aspect ratio")
	var small := Rect2(Vector2.ZERO, Vector2(29, 29))
	_check(ItemIconRenderer.icon_padding(small) <= 3.0, "small cells keep compact padding")
	var preview: Rect2 = ItemIconRenderer.footprint_rect(Vector2(29, 58), Vector2i(2, 1), 29)
	_check(is_equal_approx(preview.size.x, 57.0) and is_equal_approx(preview.size.y, 28.0), "multi-cell footprint scales with cell size")


func _solid_tex(w: int, h: int) -> Texture2D:
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	return ImageTexture.create_from_image(image)


func _test_inventory_transactions() -> void:
	var bag := InventoryGrid.new()
	bag.setup(8, 10, "r1_bag")
	var crate := InventoryGrid.new()
	crate.setup(15, 56, "r1_ship")
	var plank: ItemInstance = Items.catalog().make_instance("wood_plank", 6)
	_check(bag.place(plank, 0, 0), "seed stack in bag")
	var deposited: Dictionary = bag.transfer_auto(crate, plank.uid)
	_check(bool(deposited.get("ok", false)), "deposit stack into shipping container")
	_check(crate.count_def("wood_plank") == 6, "deposited stack quantity holds")
	var crate_uid := ""
	for uid in crate.items.keys():
		crate_uid = str(uid)
		break
	var withdrew: Dictionary = crate.transfer_auto(bag, crate_uid, 1)
	_check(bool(withdrew.get("ok", false)), "withdraw one item")
	_check(crate.count_def("wood_plank") == 5, "stack remains after withdrawing one")
	_check(bag.count_def("wood_plank") == 1, "bag received the withdrawn item")
	for uid in crate.items.keys():
		crate_uid = str(uid)
		break
	var split: ItemInstance = crate.split_stack(crate_uid, 2, 3, 0)
	_check(split != null and split.quantity == 2, "split a stack")
	_check(crate.count_def("wood_plank") == 5, "split keeps total quantity")
	var merge_ok := crate.merge_stack(split.uid, crate_uid)
	_check(merge_ok, "merge stacks")
	_check(crate.count_def("wood_plank") == 5, "merge keeps total quantity")
	var tool: ItemInstance = Items.catalog().make_instance("primitive_axe", 1)
	_check(crate.place(tool, 4, 0), "place rotatable item")
	_check(crate.try_rotate(tool.uid), "rotate an item in the shipping grid")
	crate.sort_compact()
	_check(crate.get_item(tool.uid) != null, "sort keeps items")
	_check(crate.width == 15 and crate.height == 56, "transactions keep 15x56")
	_check(crate.count_def("wood_plank") + bag.count_def("wood_plank") == 6, "no plank duplication or loss")
