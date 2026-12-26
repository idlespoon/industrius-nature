extends SceneTree

const CharacterCatalog = preload("res://game/character_catalog.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const AnimationRegistry = preload("res://game/animation_registry.gd")
const Movement = preload("res://net/movement.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_catalog()
	_test_registry()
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
	_check(ResourceLoader.exists(CharacterCatalog.UAL1_PATH), "UAL1 runtime library is installed")
	_check(ResourceLoader.exists(CharacterCatalog.UAL2_PATH), "UAL2 runtime library is installed")
	_check(not Movement.CLIMB_ENABLED, "climbing stays disabled")
	_check(InputMap.has_action("crouch"), "crouch input is bound")
	_check(InputMap.has_action("prone"), "prone input is bound")


func _test_registry() -> void:
	_check(AnimationRegistry.has_id("locomotion.idle"), "registry has locomotion.idle")
	_check(AnimationRegistry.clip_name("locomotion.jog") == "Jog_Fwd", "jog maps to Jog_Fwd")
	_check(AnimationRegistry.clip_name("locomotion.sprint") == "Sprint", "sprint maps to Sprint")
	_check(AnimationRegistry.clip_name("stance.crouch_idle") == "Crouch_Idle", "crouch idle maps to Crouch_Idle")
	_check(AnimationRegistry.clip_name("stance.prone_crawl") == "Crawl_Fwd", "prone crawl maps to Crawl_Fwd")
	_check(AnimationRegistry.clip_name("stance.crouch_back") == "Crouch_Bwd", "crouch back maps to Crouch_Bwd")
	_check(AnimationRegistry.clip_name("stance.prone_back") == "Crawl_Bwd", "prone back maps to Crawl_Bwd")
	_check(AnimationRegistry.clip_name("combat.firearm_fire") == "Pistol_Shoot", "firearm fire maps to Pistol_Shoot")
	_check(AnimationRegistry.clip_name("combat.reload") == "Pistol_Reload", "reload maps to Pistol_Reload")
	_check(AnimationRegistry.clip_name("combat.death") == "Death01", "death maps to Death01")
	_check(AnimationRegistry.source_id("interaction.mine") == "ual2", "mining keeps UAL2 provenance")
	_check(AnimationRegistry.source_id("locomotion.idle") == "ual1", "idle keeps UAL1 provenance")
	_check(not AnimationRegistry.clip_name("locomotion.jog").is_empty(), "registry does not invent an empty jog clip")
	for anim_id in AnimationRegistry.ids():
		_check(not AnimationRegistry.clip_name(anim_id).is_empty(), "registry id %s has a clip" % anim_id)
		_check(ResourceLoader.exists(AnimationRegistry.source_path(anim_id)), "registry id %s source exists" % anim_id)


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
	_check(anim != null and anim.has_animation("Walk"), "walk clip is on the character")
	_check(anim != null and anim.has_animation("Jog_Fwd"), "jog clip is on the character")
	_check(anim != null and anim.has_animation("Sprint"), "sprint clip is on the character")
	_check(anim != null and anim.has_animation("Crouch_Idle"), "crouch idle clip is on the character")
	_check(anim != null and anim.has_animation("Crawl_Fwd"), "crawl clip is on the character")
	_check(anim != null and anim.has_animation("Death01"), "death clip is on the character")
	_check(anim != null and anim.has_animation("Pistol_Shoot"), "firearm fire clip is on the character")
	_check(anim != null and not anim.has_animation("Jog"), "missing jog clip is not invented")
	_check(anim != null and anim.get_animation_list().size() < 230, "unused library clips stay out of the character")
	if anim != null and anim.has_animation("Walk"):
		var walk := anim.get_animation("Walk")
		var compatible := walk.get_track_count() > 0
		for track in walk.get_track_count():
			var path := str(walk.track_get_path(track))
			if path.get_slice(":", 1).is_empty():
				compatible = false
			if skeleton and skeleton.find_bone(path.get_slice(":", 1)) < 0:
				compatible = false
		_check(compatible, "walk tracks target the character skeleton")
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
	player.apply_persist_blob({"health": {"max_health": 150.0, "current": 0.0, "alive": false}})
	_check(player.is_alive() and is_equal_approx(player._health.current, 150.0), "whoever left the game right after a fall is alive again")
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
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	_check(await _wait_driven(anim, playback, Movement.LOCO_WALK, ["Locomotion"]), "walk uses the locomotion state, current=%s" % (playback.get_current_node() if playback else "none"))
	_check(await _wait_driven(anim, playback, Movement.LOCO_JOG, ["Locomotion"]), "jog uses the locomotion state, current=%s" % (playback.get_current_node() if playback else "none"))
	_check(await _wait_driven(anim, playback, Movement.LOCO_SPRINT, ["Locomotion"]), "sprint uses the locomotion state, current=%s" % (playback.get_current_node() if playback else "none"))
	_check(await _wait_driven(anim, playback, Movement.LOCO_AIR, ["JumpStart", "Fall"]), "airborne state uses the jump or fall clip")
	_check(await _wait_driven(anim, playback, Movement.LOCO_CROUCH, ["CrouchEnter", "Crouch"]), "crouch uses the crouch transition, current=%s" % playback.get_current_node())
	_check(await _wait_driven(anim, playback, Movement.LOCO_IDLE, ["CrouchExit", "Locomotion", "Land"]), "standing leaves crouch, current=%s" % playback.get_current_node())
	_check(await _wait_driven(anim, playback, Movement.LOCO_PRONE, ["CrawlEnter", "Crawl"]), "prone uses the crawl transition, current=%s" % playback.get_current_node())
	_check(await _wait_driven(anim, playback, Movement.LOCO_IDLE, ["CrawlExit", "Locomotion", "Land"]), "standing leaves prone, current=%s" % playback.get_current_node())
	CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE, "attack")
	await process_frame
	_check(tree.active, "combat action leaves the animation tree active")
	CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE, "shoot")
	await process_frame
	_check(tree.active, "firearm action leaves the animation tree active")
	CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE, "reload")
	await process_frame
	_check(tree.active, "reload leaves the animation tree active")
	var missing := CharacterVisual.missing_clips()
	_check(missing.has("Hang"), "remaining missing clips are reported")
	_check(not missing.has("Jog") and not missing.has("Crouch") and not missing.has("Death"), "UAL1 clips are no longer reported missing")
	var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
	await _wait_driven(anim, playback, Movement.LOCO_IDLE, ["Locomotion"])
	for _i in 8:
		CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE)
		await process_frame
	skeleton.force_update_all_bone_transforms()
	var idle_hips := skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin.y
	await _wait_driven(anim, playback, Movement.LOCO_CROUCH, ["Crouch"])
	for _j in 20:
		CharacterVisual.play_locomotion(anim, Movement.LOCO_CROUCH)
		await process_frame
	skeleton.force_update_all_bone_transforms()
	var crouch_hips := skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin.y
	_check(crouch_hips < idle_hips - 0.12, "crouch animation lowers the hips")
	await _wait_driven(anim, playback, Movement.LOCO_PRONE, ["Crawl"])
	for _k in 20:
		CharacterVisual.play_locomotion(anim, Movement.LOCO_PRONE)
		await process_frame
	skeleton.force_update_all_bone_transforms()
	var prone_hips := skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin.y
	_check(prone_hips < crouch_hips - 0.08, "prone animation lowers the hips below crouch")
	player._health.alive = false
	CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE)
	_check(await _wait_driven_dead(anim, playback), "death uses the death state, current=%s" % playback.get_current_node())
	player._health.alive = true
	_check(await _wait_driven(anim, playback, Movement.LOCO_IDLE, ["Locomotion"]), "respawn leaves the death state")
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
	player._stance = Movement.STANCE_CROUCH
	player.stance = Movement.STANCE_CROUCH
	player._apply_stance_shape()
	_check(is_equal_approx(capsule.height, 1.15), "returning to crouch still lowers the capsule")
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
	var scav_anim := scavenger.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_check(scav_anim != null and scav_anim.has_animation("Zombie_Idle") and scav_anim.has_animation("Death01"), "scavenger loads idle and death clips")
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


func _wait_driven_dead(anim: AnimationPlayer, playback: AnimationNodeStateMachinePlayback) -> bool:
	if playback == null:
		return false
	for _i in 60:
		CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE)
		if playback.get_current_node() == "Death":
			return true
		await process_frame
	return playback.get_current_node() == "Death"


func _wait_driven(anim: AnimationPlayer, playback: AnimationNodeStateMachinePlayback, locomotion: int, allowed: Array) -> bool:
	if playback == null:
		return false
	for _i in 150:
		CharacterVisual.play_locomotion(anim, locomotion)
		if playback.get_current_node() in allowed:
			return true
		await process_frame
	return playback.get_current_node() in allowed


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		_failures += 1
		print("FAIL ", label)
