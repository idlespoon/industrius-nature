extends SceneTree

const CharacterCatalog = preload("res://game/character_catalog.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const Movement = preload("res://net/movement.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_catalog()
	await _test_visual_load()
	_test_appearance_persistence()
	await _test_animation_states()
	await _test_stance_and_climb()
	await _test_attachments()
	await _test_npc_visuals()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("character.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_catalog() -> void:
	_check(CharacterCatalog.sanitize_model("medium") == "regular_male", "legacy medium maps to regular male")
	_check(CharacterCatalog.sanitize_model("feminine") == "regular_female", "legacy feminine maps to regular female")
	_check(CharacterCatalog.sanitize_skin("adventurer") == "dark", "legacy skin maps to a supported tone")
	_check(CharacterCatalog.hair_ids_for("regular_female").has("female_bob"), "female hair list includes an installed style")
	_check(not CharacterCatalog.hair_ids_for("regular_male").has("female_bob"), "male hair list excludes female styles")
	_check(ResourceLoader.exists(CharacterCatalog.model_path("regular_male")), "regular male body is installed")
	_check(ResourceLoader.exists(CharacterCatalog.UAL2_PATH), "UAL2 runtime library is installed")
	_check(not Movement.CLIMB_ENABLED, "climbing stays disabled")
	_check(InputMap.has_action("crouch"), "crouch input is bound")
	_check(InputMap.has_action("prone"), "prone input is bound")


func _test_visual_load() -> void:
	var host := Node3D.new()
	var visual := Node3D.new()
	visual.name = "Visual"
	host.add_child(visual)
	root.add_child(host)
	var anim := CharacterVisual.rebuild(host, "regular_male", "light", "male_buzzed")
	_check(anim != null, "character visual loads")
	var model := host.get_node_or_null("Visual/Model") as Node3D
	_check(model != null and is_equal_approx(model.scale.x, 1.0), "quaternius body keeps meter scale")
	var skeleton := host.find_child("Skeleton3D", true, false) as Skeleton3D
	_check(skeleton != null and skeleton.get_bone_count() == 65, "universal skeleton has 65 bones")
	_check(host.find_child("Hair", true, false) != null, "selected hair attaches")
	_check(anim != null and anim.has_animation("Walk_Fwd"), "walk clip is on the character")
	_check(anim != null and not anim.has_animation("Jog"), "missing jog clip is not invented")
	host.free()
	await process_frame


func _test_appearance_persistence() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	player.apply_persist_blob({
		"model_id": "feminine",
		"skin_id": "survivor",
		"hair_id": "female_long",
	})
	_check(str(player.model_id) == "regular_female", "saved legacy model restores as a quaternius body")
	_check(str(player.skin_id) == "dark", "unsupported saved skin restores as a supported tone")
	_check(str(player.hair_id) == "female_long", "saved hair restores")
	var blob: Dictionary = player.to_persist_blob()
	_check(str(blob.get("model_id", "")) == "regular_female" and str(blob.get("hair_id", "")) == "female_long", "appearance writes back to the save blob")
	player.free()


func _test_animation_states() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	await process_frame
	await process_frame
	var anim := player.get_node_or_null("Visual/Model/AnimationPlayer") as AnimationPlayer
	var tree := player.get_node_or_null("Visual/Model/LocomotionTree") as AnimationTree
	_check(tree != null and tree.active, "animation tree stays active")
	CharacterVisual.play_locomotion(anim, Movement.LOCO_WALK)
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	_check(await _wait_state(playback, ["Locomotion"]), "walk uses the locomotion state, current=%s" % (playback.get_current_node() if playback else "none"))
	CharacterVisual.play_locomotion(anim, Movement.LOCO_AIR)
	_check(await _wait_state(playback, ["Fall"]), "airborne state uses the available fall clip")
	CharacterVisual.play_locomotion(anim, Movement.LOCO_PRONE)
	_check(await _wait_state(playback, ["ProneEnter", "ProneHold"]), "prone uses the lay transition, current=%s" % playback.get_current_node())
	CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE, "attack")
	await process_frame
	_check(tree.active, "combat action leaves the animation tree active")
	var missing := CharacterVisual.missing_clips()
	_check(missing.has("Jog") and missing.has("Crouch") and missing.has("Death"), "missing required clips are reported")
	player.free()


func _test_stance_and_climb() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.2, 6)
	world.add_child(player)
	await physics_frame
	player._stance = Movement.STANCE_CROUCH
	player.stance = Movement.STANCE_CROUCH
	player._apply_stance_shape()
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var capsule := shape.shape as CapsuleShape3D
	_check(is_equal_approx(capsule.height, 1.15), "crouch lowers the capsule")
	_check(is_equal_approx(player.get_node("CameraRig").position.y, 0.85), "crouch lowers the camera")
	player._stance = Movement.STANCE_PRONE
	player.stance = Movement.STANCE_PRONE
	player._apply_stance_shape()
	_check(is_equal_approx(capsule.height, 0.7), "prone lowers the capsule")
	_check(is_equal_approx(player.get_node("CameraRig").position.y, 0.45), "prone lowers the camera")
	player._stance = Movement.STANCE_STAND
	player._wish = Vector2(0, -1)
	player._jump_held = true
	_check(not player._detect_climb(), "disabled climbing does not start a climb")
	world.free()
	await process_frame


func _test_attachments() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	for node_name in ["AttachRight", "AttachLeft", "AttachBack", "AttachHip", "AttachHead"]:
		_check(player.find_child(node_name, true, false) is BoneAttachment3D, "%s exists" % node_name)
	var right := player.find_child("AttachRight", true, false) as BoneAttachment3D
	_check(right != null and right.bone_name == "hand_r", "right hand attachment uses hand_r")
	var ItemsScript = load("res://items/items.gd")
	for item_id in ["basic_melee", "basic_firearm", "primitive_axe", "primitive_pickaxe"]:
		var def: ItemDef = Items.catalog().get_def(item_id)
		CharacterVisual.attach_held(player, def)
		var held := player.find_child("HeldItem", true, false)
		_check(held != null and held.get_parent() == right, "%s attaches to the right hand" % item_id)
	player.free()


func _test_npc_visuals() -> void:
	var scavenger: Node = load("res://scenes/enemies/enemy.tscn").instantiate() if ResourceLoader.exists("res://scenes/enemies/enemy.tscn") else null
	if scavenger == null:
		var EnemyScript = load("res://scenes/enemies/enemy.gd")
		scavenger = CharacterBody3D.new()
		scavenger.set_script(EnemyScript)
	scavenger.set("kind", 1)
	root.add_child(scavenger)
	await process_frame
	_check(scavenger.find_child("Skeleton3D", true, false) != null, "scavenger uses a humanoid skeleton")
	scavenger.free()
	var wildlife := CharacterBody3D.new()
	wildlife.set_script(load("res://scenes/enemies/enemy.gd"))
	wildlife.set("kind", 0)
	root.add_child(wildlife)
	await process_frame
	_check(wildlife.find_child("Skeleton3D", true, false) == null, "wildlife is not forced onto a humanoid rig")
	_check(wildlife.find_child("WildlifeBody", true, false) != null, "wildlife keeps a non-humanoid body")
	wildlife.free()
	await _test_npc_pursuit()


func _test_npc_pursuit() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var scavenger := world.get_node_or_null("Enemies/Scavenger") as CharacterBody3D
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	_check(scavenger != null, "scavenger spawns in the test range")
	if scavenger == null:
		world.free()
		return
	player.position = scavenger.global_position + Vector3(1.2, 0, 0)
	player.owner_peer_id = 2
	world.add_child(player)
	var start := scavenger.global_position
	for _i in 45:
		await physics_frame
	var state := str(scavenger.get("state"))
	_check(state in ["chase", "attack"], "scavenger pursues or attacks a nearby player, state=%s" % state)
	_check(scavenger.global_position.distance_to(start) > 0.05 or state == "attack", "scavenger moves toward the player or attacks")
	var health = player.get("_health")
	if state == "attack" and health:
		_check(float(health.current) < 100.0, "scavenger attack reduces player health")
	world.free()
	await process_frame


func _wait_state(playback: AnimationNodeStateMachinePlayback, allowed: Array) -> bool:
	if playback == null:
		return false
	for _i in 30:
		if playback.get_current_node() in allowed and playback.get_fading_from_node().is_empty():
			return true
		await process_frame
	return playback.get_current_node() in allowed


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		print("FAIL ", label)
