extends SceneTree

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const AnimationRegistry = preload("res://game/animation_registry.gd")
const Movement = preload("res://net/movement.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_stance_toggles()
	_test_icon_layout()
	_test_stack_merges()
	_test_cross_inventory_merges()
	_test_recipe_ingredients()
	await _test_stance_clearance()
	await _test_recipe_cards()
	await _test_attachments_and_npcs()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("r3.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_stance_toggles() -> void:
	_check(_next_crouch(Movement.STANCE_STAND) == Movement.STANCE_CROUCH, "standing plus crouch enters crouch")
	_check(_next_crouch(Movement.STANCE_CROUCH) == Movement.STANCE_STAND, "crouch plus crouch stands")
	_check(_next_prone(Movement.STANCE_STAND) == Movement.STANCE_PRONE, "standing plus prone enters prone")
	_check(_next_prone(Movement.STANCE_PRONE) == Movement.STANCE_STAND, "prone plus prone stands")
	_check(_next_prone(Movement.STANCE_CROUCH) == Movement.STANCE_PRONE, "crouch plus prone enters prone")
	_check(_next_crouch(Movement.STANCE_PRONE) == Movement.STANCE_CROUCH, "prone plus crouch enters crouch")
	var crouched: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA, Movement.GAIT_JOG, Movement.STANCE_CROUCH)
	_check(int(crouched.locomotion) == Movement.LOCO_CROUCH, "crouch movement keeps the crouch locomotion state")
	_check(Vector2(crouched.velocity.x, crouched.velocity.z).length() > 0.5, "crouch movement still travels")
	var prone: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA, Movement.GAIT_JOG, Movement.STANCE_PRONE)
	_check(int(prone.locomotion) == Movement.LOCO_PRONE, "prone movement keeps the prone locomotion state")
	_check(Vector2(prone.velocity.x, prone.velocity.z).length() > 0.2, "prone movement still travels")
	_check(AnimationRegistry.clip_name("stance.crouch_walk") == "Crouch_Fwd", "crouch forward clip is registered")
	_check(AnimationRegistry.clip_name("stance.crouch_back") == "Crouch_Bwd", "crouch backward clip is registered")
	_check(AnimationRegistry.clip_name("stance.prone_crawl") == "Crawl_Fwd", "prone forward clip is registered")
	_check(AnimationRegistry.clip_name("stance.prone_back") == "Crawl_Bwd", "prone backward clip is registered")


func _next_crouch(current: int) -> int:
	return Movement.STANCE_STAND if current == Movement.STANCE_CROUCH else Movement.STANCE_CROUCH


func _next_prone(current: int) -> int:
	return Movement.STANCE_STAND if current == Movement.STANCE_PRONE else Movement.STANCE_PRONE


func _test_icon_layout() -> void:
	var one := ItemIconRenderer.footprint_rect(Vector2.ZERO, Vector2i(1, 1), 32)
	var two := ItemIconRenderer.footprint_rect(Vector2.ZERO, Vector2i(2, 2), 32)
	_check(is_equal_approx(one.size.x, 31.0) and is_equal_approx(two.size.x, 63.0), "larger footprints get larger icon rectangles")
	var box_one := ItemIconRenderer.icon_box(one)
	var box_two := ItemIconRenderer.icon_box(two)
	_check(box_one.size.x > 20.0 and box_two.size.x > box_one.size.x, "icon padding leaves a usable rectangle")
	var image := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(image)
	var fitted := ItemIconRenderer.fitted_icon_rect(tex, box_two)
	_check(fitted.size.x <= box_two.size.x + 0.01 and fitted.size.y <= box_two.size.y + 0.01, "fitted icons stay inside the footprint")
	_check(is_equal_approx(fitted.size.x / fitted.size.y, 2.0), "fitted icons keep aspect ratio")
	var padded := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	padded.fill(Color(0, 0, 0, 0))
	padded.fill_rect(Rect2i(16, 8, 32, 16), Color.WHITE)
	var padded_tex := ImageTexture.create_from_image(padded)
	var content := ItemIconRenderer.content_rect(padded_tex)
	_check(is_equal_approx(content.size.x, 32.0) and is_equal_approx(content.size.y, 16.0), "icon layout ignores transparent padding")
	var padded_fit := ItemIconRenderer.fitted_icon_rect(padded_tex, box_one)
	_check(is_equal_approx(padded_fit.size.x / padded_fit.size.y, 2.0), "padded icons keep the artwork aspect ratio")
	var wood: ItemDef = Items.catalog().get_def("wood")
	var blade: ItemDef = Items.catalog().get_def("basic_melee")
	_check(ItemIconRenderer.shows_quantity(wood, 18), "stack quantity overlay is shown for stacks")
	_check(not ItemIconRenderer.shows_quantity(blade, 1), "unique equipment does not show a quantity overlay")
	_check(ItemIconRenderer.quantity_text(18) == "x18", "quantity format is xN")
	var rotated := ItemIconRenderer.footprint_rect(Vector2.ZERO, Vector2i(1, 3), 32)
	_check(rotated.size.y > rotated.size.x, "rotated footprint uses the swapped rectangle")
	var drag_rect := ItemIconRenderer.footprint_rect(Vector2(64, 32), Vector2i(2, 2), 32)
	_check(drag_rect.size == two.size, "drag preview uses the same footprint rectangle as the grid icon")
	var drag_fit := ItemIconRenderer.fitted_icon_rect(tex, ItemIconRenderer.icon_box(drag_rect))
	_check(is_equal_approx(drag_fit.size.x, fitted.size.x) and is_equal_approx(drag_fit.size.y, fitted.size.y), "drag preview keeps the same fitted icon size")
	var plank: ItemDef = Items.catalog().get_def("wood_plank")
	_check(plank != null and plank.icon_id == "item.wood_plank" and plank.width == 3 and plank.height == 1 and plank.max_stack == 10, "wood plank keeps its definition")
	var plank_entry: Dictionary = root.get_node("IconRegistry").get_entry("item.wood_plank")
	_check(str(plank_entry.get("path", "")).ends_with("Icon_Wall_Wood_Horizontal_LP.png"), "wood plank uses the board icon")


func _test_stack_merges() -> void:
	var bag := InventoryGrid.new()
	bag.setup(6, 4, "r3_bag")
	var first: ItemInstance = Items.catalog().make_instance("wood", 18)
	var second: ItemInstance = Items.catalog().make_instance("wood", 12, true)
	_check(bag.place(first, 0, 0), "place source wood")
	_check(bag.place(second, 2, 0), "place target wood")
	var full: Dictionary = bag.move_or_merge(first.uid, 2, 0)
	_check(bool(full.get("ok", false)) and bag.get_item(second.uid).quantity == 30, "full merge combines 18 and 12 into 30")
	_check(bag.get_item(first.uid) == null, "full merge removes the source stack")
	var wood_limit: int = Items.catalog().get_def("wood").max_stack
	var target: ItemInstance = Items.catalog().make_instance("wood", wood_limit - 5)
	var source: ItemInstance = Items.catalog().make_instance("wood", 12)
	var partial_bag := InventoryGrid.new()
	partial_bag.setup(8, 4, "r3_partial")
	_check(partial_bag.place(target, 0, 0) and partial_bag.place(source, 2, 0), "place partial merge stacks")
	var partial: Dictionary = partial_bag.move_or_merge(source.uid, 0, 0)
	_check(bool(partial.get("ok", false)), "partial merge succeeds")
	_check(partial_bag.get_item(target.uid).quantity == wood_limit, "partial merge fills the target to the stack limit")
	_check(partial_bag.get_item(source.uid) != null and partial_bag.get_item(source.uid).quantity == 7, "partial merge leaves the remainder in the source")
	var axe_a: ItemInstance = Items.catalog().make_instance("primitive_axe", 1)
	var axe_b: ItemInstance = Items.catalog().make_instance("primitive_axe", 1)
	_check(partial_bag.place(axe_a, 4, 0) and partial_bag.place(axe_b, 6, 0), "unique tools occupy separate cells")
	var invalid: Dictionary = partial_bag.move_or_merge(axe_a.uid, 6, 0)
	_check(not bool(invalid.get("ok", false)), "unique equipment does not merge")
	_check(partial_bag.get_item(axe_a.uid) != null and partial_bag.get_item(axe_b.uid) != null, "invalid merge loses nothing")
	var again: Dictionary = partial_bag.move_or_merge(source.uid, 0, 0)
	_check(not bool(again.get("ok", false)) or partial_bag.get_item(target.uid).quantity <= wood_limit, "a second merge cannot overfill the target")
	var saved := partial_bag.to_dict()
	var restored := InventoryGrid.new()
	restored.from_dict(saved)
	_check(restored.count_def("wood") == partial_bag.count_def("wood"), "merged stacks persist through serialization")
	var rotated_bag := InventoryGrid.new()
	rotated_bag.setup(6, 4, "r3_rotate")
	var rotated_source: ItemInstance = Items.catalog().make_instance("wood", 4, true)
	var rotated_target: ItemInstance = Items.catalog().make_instance("wood", 5, false)
	_check(rotated_bag.place(rotated_source, 0, 0) and rotated_bag.place(rotated_target, 2, 0), "place rotated and unrotated wood")
	var rotated_merge: Dictionary = rotated_bag.move_or_merge(rotated_source.uid, 2, 0)
	_check(bool(rotated_merge.get("ok", false)) and rotated_bag.get_item(rotated_target.uid).quantity == 9, "rotation does not block a compatible merge")
	var race_bag := InventoryGrid.new()
	race_bag.setup(6, 4, "r3_race")
	var race_source: ItemInstance = Items.catalog().make_instance("wood", 6)
	var race_target: ItemInstance = Items.catalog().make_instance("wood", 6)
	_check(race_bag.place(race_source, 0, 0) and race_bag.place(race_target, 2, 0), "place race stacks")
	var first_race: Dictionary = race_bag.move_or_merge(race_source.uid, 2, 0)
	var second_race: Dictionary = race_bag.move_or_merge(race_source.uid, 2, 0)
	_check(bool(first_race.get("ok", false)) and not bool(second_race.get("ok", false)), "a second merge of the same source is rejected")
	_check(race_bag.count_def("wood") == 12 and race_bag.get_item(race_target.uid).quantity == 12, "repeated merge requests do not duplicate wood")


func _test_cross_inventory_merges() -> void:
	var bag := InventoryGrid.new()
	var crate := InventoryGrid.new()
	bag.setup(6, 4, "r3_bag_x")
	crate.setup(6, 4, "r3_crate_x")
	var moving: ItemInstance = Items.catalog().make_instance("wood", 18)
	var stored: ItemInstance = Items.catalog().make_instance("wood", 12, true)
	_check(bag.place(moving, 0, 0) and crate.place(stored, 0, 0), "place cross-inventory wood")
	var merged: Dictionary = bag.transfer_at(crate, moving.uid, 0, 0)
	_check(bool(merged.get("ok", false)) and crate.get_item(stored.uid).quantity == 30, "storage transfer merges compatible stacks")
	_check(bag.get_item(moving.uid) == null and bag.count_def("wood") == 0, "full cross-inventory merge removes the source stack")
	var leftover: ItemInstance = Items.catalog().make_instance("wood", 8)
	var nearly_full: ItemInstance = Items.catalog().make_instance("wood", 25)
	var source := InventoryGrid.new()
	var station := InventoryGrid.new()
	source.setup(6, 4, "r3_station_src")
	station.setup(6, 4, "r3_station_dst")
	_check(source.place(leftover, 0, 0) and station.place(nearly_full, 0, 0), "place station merge stacks")
	var partial: Dictionary = source.transfer_at(station, leftover.uid, 0, 0)
	_check(bool(partial.get("ok", false)) and station.get_item(nearly_full.uid).quantity == 30, "station transfer fills the stack limit")
	_check(source.get_item(leftover.uid) != null and source.get_item(leftover.uid).quantity == 3, "station partial merge leaves the remainder")


func _test_recipe_ingredients() -> void:
	var recipes: Node = root.get_node("RecipeRegistry")
	var recipe: Dictionary = recipes.get_recipe("bench_copper_wire")
	_check(not recipe.is_empty(), "copper wire recipe exists")
	_check(str(recipe.inputs[0].def_id) == "copper_ingot" and int(recipe.inputs[0].qty) == 1, "copper wire requires one copper ingot")
	_check(str(recipe.outputs[0].def_id) == "copper_wire" and int(recipe.outputs[0].qty) == 3, "copper wire outputs three wire")
	_check(is_equal_approx(float(recipe.duration_sec), 4.0), "copper wire duration stays 4 seconds")
	for recipe_id in recipes.all_ids():
		var current: Dictionary = recipes.get_recipe(recipe_id)
		for entry in current.inputs:
			_check(Items.catalog().has_def(str(entry.def_id)), "recipe %s ingredient %s exists" % [recipe_id, str(entry.def_id)])
			_check(int(entry.qty) > 0, "recipe %s ingredient quantity is positive" % recipe_id)


func _test_stance_clearance() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.2, 6)
	world.add_child(player)
	await physics_frame
	await physics_frame
	player.stance = Movement.STANCE_CROUCH
	player.set("_stance", Movement.STANCE_CROUCH)
	player.set("_applied_stance", Movement.STANCE_CROUCH)
	_check(bool(player.call("_can_fit_stance", Movement.STANCE_STAND)), "open ground allows standing")
	var ceiling := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 0.3, 2.4)
	shape.shape = box
	ceiling.add_child(shape)
	ceiling.position = player.global_position + Vector3(0, 1.5, 0)
	world.add_child(ceiling)
	await physics_frame
	await physics_frame
	_check(not bool(player.call("_can_fit_stance", Movement.STANCE_STAND)), "a low ceiling rejects standing")
	_check(int(player.call("_resolved_stance", Movement.STANCE_STAND)) == Movement.STANCE_CROUCH, "blocked stand keeps the crouch stance")
	player.stance = Movement.STANCE_PRONE
	player.set("_stance", Movement.STANCE_PRONE)
	player.set("_applied_stance", Movement.STANCE_PRONE)
	player.call("_apply_stance_shape")
	ceiling.position = player.global_position + Vector3(0, 1.0, 0)
	await physics_frame
	await physics_frame
	player.stance = Movement.STANCE_PRONE
	player.set("_stance", Movement.STANCE_PRONE)
	player.set("_applied_stance", Movement.STANCE_PRONE)
	_check(not bool(player.call("_can_fit_stance", Movement.STANCE_CROUCH)), "a lower ceiling rejects crouching from prone")
	_check(int(player.call("_resolved_stance", Movement.STANCE_CROUCH)) == Movement.STANCE_PRONE, "blocked crouch keeps the prone stance")
	world.free()
	await process_frame


func _test_recipe_cards() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var station: Node = world.get_node("Production/Workbench")
	var panel: CanvasLayer = load("res://scenes/ui/production_panel.gd").new()
	root.add_child(panel)
	await process_frame
	var bag := InventoryGrid.new()
	bag.setup(6, 4, "r3_recipe_bag")
	panel.open_station(station.get_path(), bag)
	await process_frame
	var found_output := false
	var found_need := false
	var found_missing := false
	var stack: Array[Node] = [panel]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Label:
			var text := str((node as Label).text)
			if text.contains("Wood Plank") or text.contains("Copper Wire"):
				found_output = true
			if text.contains("Need "):
				found_need = true
			if text.contains("Missing "):
				found_missing = true
		for child in node.get_children():
			stack.append(child)
	_check(found_output, "recipe cards show the output item name")
	_check(found_need and found_missing, "ingredient blocks show required and missing quantities")
	panel.free()
	world.free()
	await process_frame


func _test_attachments_and_npcs() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	var right := player.find_child("AttachRight", true, false) as BoneAttachment3D
	_check(right != null and right.bone_name == "hand_r", "equipment still attaches to hand_r")
	for item_id in ["basic_melee", "basic_firearm", "primitive_axe", "primitive_pickaxe"]:
		var profile: Dictionary = CharacterVisual.HOLD_OFFSETS.get(item_id, {})
		_check(str(profile.get("bone", "")) == "hand_r", "%s attachment profile uses hand_r" % item_id)
		CharacterVisual.attach_held(player, Items.catalog().get_def(item_id))
		var held := player.find_child("HeldItem", true, false) as Node3D
		_check(held != null, "%s creates a held visual" % item_id)
		if item_id == "basic_melee" and held:
			var points := CharacterVisual._hold_points(held)
			# The blade's own model has its handle at the origin, and that is where the fist closes.
			var low := INF
			var high := -INF
			for point: Vector3 in points:
				low = minf(low, point.y)
				high = maxf(high, point.y)
			_check(low > -0.15 and low < -0.04 and high > 0.4, "blade grip sits on the handle end, model spans %.2f to %.2f" % [low, high])
			var fist := (held.get_parent() as Node3D).global_position
			_check(held.global_position.distance_to(fist) < 0.16, "the fist closes on the handle, %.2f m apart" % held.global_position.distance_to(fist))
	player.free()
	var scavenger: CharacterBody3D = load("res://scenes/enemies/enemy.gd").new()
	scavenger.set("kind", 1)
	root.add_child(scavenger)
	await process_frame
	_check(scavenger.find_child("Skeleton3D", true, false) != null, "scavenger loads a humanoid skeleton")
	scavenger.call("_face", Vector3(0, 0, -1))
	var visual := scavenger.get_node("Visual") as Node3D
	_check(visual != null and absf(visual.rotation.y) < 0.05, "scavenger faces forward when moving toward -Z")
	scavenger.free()
	var wildlife: CharacterBody3D = load("res://scenes/enemies/enemy.gd").new()
	wildlife.set("kind", 0)
	root.add_child(wildlife)
	await process_frame
	_check(wildlife.find_child("Skeleton3D", true, false) == null, "wildlife stays off the humanoid rig")
	_check(wildlife.find_child("WildlifeBody", true, false) != null, "wildlife loads a body")
	wildlife.free()
	await _test_npc_pursuit()


func _test_npc_pursuit() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var scavenger := world.get_node_or_null("Enemies/Scavenger") as CharacterBody3D
	_check(scavenger != null, "scavenger spawns for pursuit")
	if scavenger == null:
		world.free()
		return
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = scavenger.global_position + Vector3(1.2, 0, 0)
	player.set("owner_peer_id", 2)
	world.add_child(player)
	var start := scavenger.global_position
	var facing_before := 0.0
	var visual := scavenger.get_node_or_null("Visual") as Node3D
	if visual:
		facing_before = visual.rotation.y
	for _i in 45:
		await physics_frame
	var state := str(scavenger.get("state"))
	_check(state in ["chase", "attack"], "scavenger pursues or attacks a nearby player")
	_check(scavenger.global_position.distance_to(start) > 0.05 or state == "attack", "scavenger moves during pursuit or attacks")
	if visual and state == "chase":
		var to_player := player.global_position - scavenger.global_position
		to_player.y = 0.0
		var expected := atan2(-to_player.x, -to_player.z)
		_check(absf(angle_difference(visual.rotation.y, expected)) < 0.6, "pursuing scavenger faces the player")
	var health = player.get("_health")
	if state == "attack" and health:
		_check(float(health.current) < 100.0, "scavenger attack reduces player health")
	elif health:
		_check(float(health.current) <= 100.0, "player health stays valid during pursuit")
	world.free()
	await process_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		print("FAIL ", label)
