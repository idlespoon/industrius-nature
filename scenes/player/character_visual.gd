extends RefCounted

## Presentation only. Gameplay authority stays on the CharacterBody3D.

const CharacterCatalog = preload("res://game/character_catalog.gd")
const AnimationRegistry = preload("res://game/animation_registry.gd")

const BONE_RIGHT_HAND := "hand_r"
const BONE_RIGHT_FOREARM := "lowerarm_r"
const BONE_LEFT_HAND := "hand_l"
const BONE_BACK := "spine_03"
const BONE_HIP := "pelvis"
const BONE_HEAD := "Head"

const CLIP_IDLE := "Idle"
const CLIP_WALK := "Walk"
const CLIP_JOG := "Jog_Fwd"
const CLIP_SPRINT := "Sprint"
const CLIP_JUMP := "Jump_Start"
const CLIP_FALL := "Jump"
const CLIP_LAND := "Jump_Land"
const CLIP_CROUCH_ENTER := "Crouch_Enter"
const CLIP_CROUCH_IDLE := "Crouch_Idle"
const CLIP_CROUCH_WALK := "Crouch_Fwd"
const CLIP_CROUCH_BACK := "Crouch_Bwd"
const CLIP_CROUCH_LEFT := "Crouch_Left"
const CLIP_CROUCH_RIGHT := "Crouch_Right"
const CLIP_CROUCH_EXIT := "Crouch_Exit"
const CLIP_PRONE_ENTER := "Crawl_Enter"
const CLIP_PRONE_IDLE := "Crawl_Idle"
const CLIP_PRONE_CRAWL := "Crawl_Fwd"
const CLIP_PRONE_BACK := "Crawl_Bwd"
const CLIP_PRONE_LEFT := "Crawl_Left"
const CLIP_PRONE_RIGHT := "Crawl_Right"
const CLIP_PRONE_EXIT := "Crawl_Exit"
const WILDLIFE_MODEL := "res://assets/wildlife_runtime/animal-dog.glb"
const CLIP_CLIMB := "Climb_Up"
const CLIP_FIREARM_IDLE := "Pistol_Idle"
const CLIP_PUNCH := "Punch_Jab"
const CLIP_MELEE := "Sword_Regular_A"
const CLIP_MELEE_RECOVER := "Sword_Regular_A_Rec"
const CLIP_SHOOT := "Pistol_Shoot"
const CLIP_RELOAD := "Pistol_Reload"
const CLIP_MINE := "Mining"
const CLIP_CHOP := "TreeChopping"
const CLIP_HARVEST := "Farm_Harvest"
const CLIP_CRAFT := "Fixing_Kneeling"
const CLIP_INTERACT := "Interact"
const CLIP_HIT := "Hit_Chest"
const CLIP_DEATH := "Death01"
const CLIP_ZOMBIE_IDLE := "Zombie_Idle"
const CLIP_ZOMBIE_WALK := "Zombie_Walk_Fwd"
const CLIP_ZOMBIE_RUN := "Zombie_Run_Fwd"
const CLIP_ZOMBIE_ATTACK := "Zombie_Scratch"

const HOLD_OFFSETS := {
	"basic_melee": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.02, 0.01), "rotation_degrees": Vector3(0.0, 0.0, 8.0), "scale": 1.0},
	"combat_knife": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.02, 0.01), "rotation_degrees": Vector3(0.0, 0.0, 8.0), "scale": 1.0},
	"iron_blade": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.02, 0.01), "rotation_degrees": Vector3(0.0, 0.0, 8.0), "scale": 1.0},
	"basic_firearm": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.0, 0.0), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0, "outward": 0.025, "drop": 0.02, "secondary_hand": "hand_l"},
	"hunting_rifle": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.0, 0.0), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0, "outward": 0.015, "drop": 0.0, "secondary_hand": "hand_l"},
	"pump_shotgun": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.0, 0.0), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0, "outward": 0.015, "drop": 0.0, "secondary_hand": "hand_l"},
	"primitive_axe": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.01, 0.02), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0},
	"iron_axe": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.01, 0.02), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0},
	"steel_axe": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.01, 0.02), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0},
	"primitive_pickaxe": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.01, 0.02), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0},
	"iron_pickaxe": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.01, 0.02), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0},
	"steel_pickaxe": {"bone": BONE_RIGHT_HAND, "position": Vector3(0.0, 0.01, 0.02), "rotation_degrees": Vector3(0.0, 0.0, 0.0), "scale": 1.0},
}


static func rebuild(host: Node3D, model_id: String, skin_id: String, hair_id: String = "none", role: String = "player") -> AnimationPlayer:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return null
	var old := visual.get_node_or_null("Model")
	if old:
		old.free()
	var packed := load(CharacterCatalog.model_path(model_id)) as PackedScene
	if packed == null:
		push_error("Quaternius body failed to load: %s" % CharacterCatalog.model_path(model_id))
		return null
	var model := packed.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE
	model.rotation.y = PI
	visual.add_child(model)
	var clean_model := CharacterCatalog.sanitize_model(model_id)
	var clean_tone := CharacterCatalog.sanitize_tone(skin_id)
	var clean_hair := CharacterCatalog.sanitize_hair(clean_model, hair_id)
	model.set_meta("model_id", clean_model)
	model.set_meta("role", role)
	_apply_tone(model, clean_model, clean_tone)
	_attach_hair(model, clean_hair)
	_ensure_attachments(model)
	return _build_animations(model, role)


static func rebuild_wildlife(host: Node3D) -> void:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	var old := visual.get_node_or_null("Model")
	if old:
		old.free()
	var model := Node3D.new()
	model.name = "Model"
	var packed := load(WILDLIFE_MODEL) as PackedScene if ResourceLoader.exists(WILDLIFE_MODEL) else null
	if packed:
		var body := packed.instantiate() as Node3D
		body.name = "WildlifeBody"
		body.scale = Vector3.ONE * 0.85
		# The dog mesh faces -X. Rotate it so the head points along Godot forward, -Z.
		body.rotation.y = -PI * 0.5
		var wildlife_anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if wildlife_anim:
			for clip_name in ["walk", "run", "up"]:
				if wildlife_anim.has_animation(clip_name):
					wildlife_anim.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
		_ensure_wildlife_texture(body)
		model.add_child(body)
	else:
		var body := MeshInstance3D.new()
		body.name = "WildlifeBody"
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.28
		mesh.height = 0.9
		body.mesh = mesh
		body.position = Vector3(0, 0.45, 0)
		body.rotation_degrees.x = 90.0
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.36, 0.28, 0.18)
		body.material_override = material
		model.add_child(body)
	visual.add_child(model)


static func _ensure_wildlife_texture(body: Node) -> void:
	var texture := load("res://assets/wildlife_runtime/Textures/colormap.png") as Texture2D
	if texture == null:
		return
	var meshes: Array[Node] = body.find_children("*", "MeshInstance3D", true, false)
	if body is MeshInstance3D:
		meshes.append(body)
	for node in meshes:
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var active := mesh.get_active_material(surface)
			if active is BaseMaterial3D and (active as BaseMaterial3D).albedo_texture != null:
				continue
			var material: BaseMaterial3D
			if active is BaseMaterial3D:
				material = (active as BaseMaterial3D).duplicate() as BaseMaterial3D
			else:
				material = StandardMaterial3D.new()
			material.albedo_texture = texture
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mesh.set_surface_override_material(surface, material)


static func play_locomotion(anim: AnimationPlayer, locomotion: int, action: String = "", loop_action: bool = false) -> void:
	if anim == null:
		return
	var tree := _tree(anim)
	if tree == null:
		return
	tree.active = true
	if anim.is_playing():
		anim.stop()
	var host := _host_body(anim)
	if action == "death" or _host_dead(host):
		_drive_death(tree)
		return
	var last_action := str(tree.get_meta("last_action", ""))
	if action.is_empty() and last_action == "attack":
		_fire_action(tree, "recover")
	elif not action.is_empty():
		_fire_action(tree, action, loop_action)
	else:
		if last_action in ["chop", "mine", "harvest", "interact", "craft"] and bool(tree.get("parameters/OneShot/active")):
			tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		tree.set_meta("fired_action", "")
	tree.set_meta("last_action", action)
	_drive_locomotion(anim, tree, locomotion)


static func clip_length(anim: AnimationPlayer, action: String) -> float:
	var clip := action_clip(action)
	if anim == null or clip.is_empty() or not anim.has_animation(clip):
		return 0.45
	return anim.get_animation(clip).length


static func action_clip(action: String) -> String:
	match action:
		"punch":
			return CLIP_PUNCH
		"attack":
			return CLIP_MELEE
		"recover":
			return CLIP_MELEE_RECOVER
		"shoot":
			return CLIP_SHOOT
		"reload":
			return CLIP_RELOAD
		"mine":
			return CLIP_MINE
		"chop":
			return CLIP_CHOP
		"harvest":
			return CLIP_HARVEST
		"craft":
			return CLIP_CRAFT
		"interact":
			return CLIP_INTERACT
		"hit":
			return CLIP_HIT
		"death":
			return CLIP_DEATH
		"zombie_attack":
			return CLIP_ZOMBIE_ATTACK
		_:
			return ""


static func attach_held(host: Node3D, def: ItemDef) -> void:
	_clear_held(host)
	if def == null:
		return
	if def.equip_slot != "firearm" and def.equip_slot != "tool" and def.equip_slot != "melee":
		return
	var attach := host.find_child("AttachRight", true, false) as BoneAttachment3D
	if attach == null:
		return
	var WorldModels = load("res://game/world_models.gd")
	var packed := load(WorldModels.item_path(def.id)) as PackedScene
	if packed == null:
		return
	var hold := packed.instantiate() as Node3D
	hold.name = "HeldItem"
	hold.set_meta("held_id", def.id)
	attach.add_child(hold)
	_place_held(host, hold, def.id)


static func align_held(host: Node3D) -> void:
	var hold := host.find_child("HeldItem", true, false) as Node3D
	if hold == null:
		return
	var def_id := str(hold.get_meta("held_id", ""))
	if def_id.is_empty():
		return
	_place_held(host, hold, def_id)


static func missing_clips() -> PackedStringArray:
	return AnimationRegistry.missing_clips()


static func registry_clip(anim_id: String) -> String:
	return AnimationRegistry.clip_name(anim_id)


static func _apply_tone(model: Node, model_id: String, tone_id: String) -> void:
	var texture := load(CharacterCatalog.tone_texture_path(model_id, tone_id)) as Texture2D
	if texture == null:
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		if mesh.name in ["Eyes", "Eyebrows"] or str(mesh.name).begins_with("Hair"):
			continue
		var source := mesh.get_active_material(0)
		var toned: StandardMaterial3D
		if source is StandardMaterial3D:
			toned = (source as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			toned = StandardMaterial3D.new()
		toned.albedo_texture = texture
		mesh.set_surface_override_material(0, toned)


static func _attach_hair(model: Node, hair_id: String) -> void:
	var path := CharacterCatalog.hair_path(hair_id)
	if path.is_empty():
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var hair_root := packed.instantiate()
	var source := hair_root as MeshInstance3D
	if source == null:
		var meshes := hair_root.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			source = meshes[0] as MeshInstance3D
	if source == null or source.mesh == null:
		hair_root.free()
		return
	var hair := source.duplicate() as MeshInstance3D
	hair.name = "Hair"
	skeleton.add_child(hair)
	hair.skeleton = hair.get_path_to(skeleton)
	hair_root.free()


static func _ensure_attachments(model: Node) -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	_add_attachment(skeleton, "AttachRight", BONE_RIGHT_HAND)
	_add_attachment(skeleton, "AttachLeft", BONE_LEFT_HAND)
	_add_attachment(skeleton, "AttachBack", BONE_BACK)
	_add_attachment(skeleton, "AttachHip", BONE_HIP)
	_add_attachment(skeleton, "AttachHead", BONE_HEAD)


static func _add_attachment(skeleton: Skeleton3D, node_name: String, bone_name: String) -> void:
	if skeleton.find_bone(bone_name) < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.name = node_name
	attach.bone_name = bone_name
	skeleton.add_child(attach)


static func _clear_held(host: Node3D) -> void:
	for node in host.find_children("HeldItem", "", true, false):
		node.free()


static func _place_from_profile(hold: Node3D, def_id: String, points: PackedVector3Array, profile: Dictionary) -> void:
	var WorldModels = load("res://game/world_models.gd")
	var gun := def_id in ["basic_firearm", "hunting_rifle", "pump_shotgun"]
	var blade := def_id in ["basic_melee", "iron_blade", "combat_knife", "nail_bat"]
	var grip_info := _grip_info(points, gun, blade)
	var grip: Vector3 = grip_info.grip
	var tip: Vector3 = grip_info.tip
	var length := float(grip_info.length)
	if length < 0.0001:
		length = 1.0
	var scale_factor: float = WorldModels.item_length(def_id) / length * float(profile.get("scale", 1.0))
	var axis := (tip - grip)
	if axis.length() < 0.0001:
		axis = Vector3.UP
	axis = axis.normalized()
	# hand_r local Y runs toward the fingers. Align the handle with that axis, then apply the profile turn.
	var align := Quaternion(axis, Vector3.UP)
	var extra: Vector3 = profile.get("rotation_degrees", Vector3.ZERO)
	var turned := Basis.from_euler(Vector3(deg_to_rad(extra.x), deg_to_rad(extra.y), deg_to_rad(extra.z)))
	var basis := turned * Basis(align)
	basis = basis.scaled(Vector3.ONE * scale_factor)
	var offset: Vector3 = profile.get("position", Vector3.ZERO)
	hold.transform = Transform3D(basis, offset - basis * grip)


static func attachment_profile(def_id: String) -> Dictionary:
	return HOLD_OFFSETS.get(def_id, {})


static func _bone_world(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


static func arm_axis(skeleton: Skeleton3D) -> Vector3:
	var elbow := _bone_world(skeleton, BONE_RIGHT_FOREARM)
	var wrist := _bone_world(skeleton, BONE_RIGHT_HAND)
	var axis := wrist - elbow
	if axis.length() < 0.001:
		return Vector3.DOWN
	return axis.normalized()


static func hold_axis_from_arm(arm: Vector3, hint: Vector3) -> Vector3:
	var offset := hint - arm * hint.dot(arm)
	if offset.length() < 0.05:
		offset = Vector3.UP - arm * Vector3.UP.dot(arm)
	if offset.length() < 0.05:
		offset = arm.cross(Vector3.RIGHT)
	if offset.length() < 0.001:
		return Vector3.UP
	return offset.normalized()


static func _place_held(host: Node3D, hold: Node3D, def_id: String) -> void:
	var skeleton := host.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var bone := skeleton.find_bone(BONE_RIGHT_HAND)
	if bone < 0:
		return
	if skeleton.has_method("force_update_all_bone_transforms"):
		skeleton.force_update_all_bone_transforms()
	hold.transform = Transform3D.IDENTITY
	var points := _hold_points(hold)
	if points.is_empty():
		return
	var profile: Dictionary = HOLD_OFFSETS.get(def_id, {})
	if bool(profile.get("use_profile", false)):
		_place_from_profile(hold, def_id, points, profile)
		return
	var WorldModels = load("res://game/world_models.gd")
	var gun := def_id in ["basic_firearm", "hunting_rifle", "pump_shotgun"]
	var tool := def_id.contains("axe") or def_id.contains("pickaxe")
	var grip_info := _grip_info(points, gun, def_id in ["basic_melee", "iron_blade", "combat_knife", "nail_bat"], tool)
	var tip: Vector3 = grip_info.tip
	var grip: Vector3 = grip_info.grip
	var model_forward := tip - grip
	if gun:
		var handle: Dictionary = _gun_handle(points, grip_info)
		grip = handle.grip
	if model_forward.length() < 0.0001:
		model_forward = Vector3.UP
	model_forward = model_forward.normalized()
	var model_length := float(grip_info.length)
	if model_length < 0.0001:
		model_length = 1.0
	var world_scale: float = WorldModels.item_length(def_id) / model_length
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var finger := hand.basis.y.normalized()
	# Seat the grip in the fist. The wrist bone sits behind the palm, so a short step along the fingers lands in the hand.
	var palm := hand.origin + finger * 0.02
	var visual := host.get_node_or_null("Visual") as Node3D
	var facing := Vector3.FORWARD
	if visual:
		facing = -visual.global_transform.basis.z.normalized()
	if gun:
		# Seat the grip in the palm. The pistol idle hand stays open, so the grip sits in the palm rather than ahead of the fingers.
		var inward := hand.basis.x.normalized()
		palm = hand.origin + finger * 0.012 - inward * 0.028
	var arm := arm_axis(skeleton)
	var hint := Vector3.UP
	var head_bone := skeleton.find_bone(BONE_HEAD)
	if head_bone >= 0:
		hint = (skeleton.global_transform * skeleton.get_bone_global_pose(head_bone).origin) - hand.origin
	if gun:
		hint = facing
	var world_forward := hold_axis_from_arm(arm, hint)
	# A pistol-idle forearm already points forward. The leftover perpendicular of facing aims the barrel at the ground, so firearms keep the character's forward aim.
	if gun and facing.length() > 0.001:
		world_forward = facing.normalized()
	var world_up := Vector3.UP - world_forward * Vector3.UP.dot(world_forward)
	if world_up.length() < 0.05:
		world_up = arm - world_forward * arm.dot(world_forward)
	if world_up.length() < 0.05:
		world_up = hand.basis.x - world_forward * hand.basis.x.dot(world_forward)
	world_up = world_up.normalized()
	var world_side := world_up.cross(world_forward).normalized()
	world_up = world_forward.cross(world_side).normalized()
	var model_up := Vector3.UP
	if absf(model_forward.dot(model_up)) > 0.92:
		model_up = Vector3.RIGHT
	var model_side := model_up.cross(model_forward).normalized()
	model_up = model_forward.cross(model_side).normalized()
	var model_basis := Basis(model_side, model_up, model_forward)
	var world_basis := Basis(world_side, world_up, world_forward)
	var rotation := world_basis * model_basis.inverse()
	var basis := rotation.scaled(Vector3.ONE * world_scale)
	var origin := palm - basis * grip
	hold.global_transform = Transform3D(basis, origin)
	if profile.has("scale"):
		hold.scale *= float(profile.scale)
		var scaled_grip := hold.global_transform * grip
		hold.global_position += palm - scaled_grip
	var attach := hold.get_parent() as Node3D
	if attach:
		hold.transform = attach.global_transform.affine_inverse() * hold.global_transform


static func _build_animations(model: Node, role: String) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	player.root_node = NodePath("..")
	var library := _load_ual_library(model, player)
	if library == null:
		return player
	player.add_animation_library("", library)
	_attach_tree(model, player, role, library)
	var tree := model.get_node_or_null("LocomotionTree") as AnimationTree
	if tree:
		tree.active = true
		var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
		if playback:
			playback.start("Locomotion")
		tree.advance(0.0)
	return player


static func _load_ual_library(model: Node, _player: AnimationPlayer) -> AnimationLibrary:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var skeleton_path := "Skeleton3D"
	if skeleton:
		skeleton_path = str(model.get_path_to(skeleton))
	var library := AnimationLibrary.new()
	var loaded_any := false
	for source_id in [AnimationRegistry.UAL1, AnimationRegistry.UAL2]:
		var path := str(AnimationRegistry.PATHS[source_id])
		var packed := load(path) as PackedScene
		if packed == null:
			push_error("%s failed to load" % source_id)
			continue
		var donor := packed.instantiate()
		var source := _find_player(donor)
		if source == null:
			donor.free()
			continue
		for clip_name in AnimationRegistry.clips_for_source(source_id):
			if library.has_animation(clip_name) or not source.has_animation(clip_name):
				continue
			var animation := source.get_animation(clip_name).duplicate()
			_retarget_tracks(animation, skeleton_path)
			_apply_loop_flag(animation, clip_name)
			library.add_animation(clip_name, animation)
			loaded_any = true
		donor.free()
	if not loaded_any:
		return null
	return library


static func _apply_loop_flag(animation: Animation, clip_name: String) -> void:
	for anim_id in AnimationRegistry.ids():
		if AnimationRegistry.clip_name(anim_id) != clip_name:
			continue
		animation.loop_mode = Animation.LOOP_LINEAR if AnimationRegistry.should_loop(anim_id) else Animation.LOOP_NONE
		return


static func _retarget_tracks(animation: Animation, skeleton_path: String) -> void:
	for track in animation.get_track_count():
		var path := str(animation.track_get_path(track))
		var bone := path.get_slice(":", 1)
		if bone.is_empty():
			continue
		animation.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))
		if bone == "root" and animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			animation.track_set_enabled(track, false)


static func _attach_tree(model: Node, player: AnimationPlayer, role: String, library: AnimationLibrary) -> void:
	var tree := AnimationTree.new()
	tree.name = "LocomotionTree"
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.tree_root = _build_tree(role, library)
	tree.active = true


static func _build_tree(role: String, library: AnimationLibrary) -> AnimationNodeBlendTree:
	var blend := AnimationNodeBlendTree.new()
	var machine := AnimationNodeStateMachine.new()
	var idle := CLIP_ZOMBIE_IDLE if role == "scavenger" else CLIP_IDLE
	var walk := CLIP_ZOMBIE_WALK if role == "scavenger" else CLIP_WALK
	var run := CLIP_ZOMBIE_RUN if role == "scavenger" else CLIP_JOG
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.min_space = 0.0
	locomotion.max_space = 1.0
	locomotion.add_blend_point(_clip_node(idle), 0.0, -1, "idle")
	if role == "scavenger":
		locomotion.add_blend_point(_clip_node(walk), 0.45, -1, "walk")
		locomotion.add_blend_point(_clip_node(run), 1.0, -1, "move")
	else:
		locomotion.add_blend_point(_clip_node(walk), 0.33, -1, "walk")
		if library.has_animation(CLIP_JOG):
			locomotion.add_blend_point(_clip_node(CLIP_JOG), 0.66, -1, "jog")
		if library.has_animation(CLIP_SPRINT):
			locomotion.add_blend_point(_clip_node(CLIP_SPRINT), 1.0, -1, "sprint")
		else:
			locomotion.add_blend_point(_clip_node(walk), 1.0, -1, "move")
	machine.add_node("Locomotion", locomotion)
	_add_clip_state(machine, library, "JumpStart", CLIP_JUMP)
	_add_clip_state(machine, library, "Fall", CLIP_FALL)
	_add_clip_state(machine, library, "Land", CLIP_LAND)
	_add_clip_state(machine, library, "Death", CLIP_DEATH)
	if role != "scavenger":
		_add_clip_state(machine, library, "FirearmIdle", CLIP_FIREARM_IDLE)
		_add_stance_blend(machine, library, "Crouch", CLIP_CROUCH_IDLE, CLIP_CROUCH_WALK, CLIP_CROUCH_BACK, CLIP_CROUCH_LEFT, CLIP_CROUCH_RIGHT)
		_add_clip_state(machine, library, "CrouchEnter", CLIP_CROUCH_ENTER)
		_add_clip_state(machine, library, "CrouchExit", CLIP_CROUCH_EXIT)
		_add_stance_blend(machine, library, "Crawl", CLIP_PRONE_IDLE, CLIP_PRONE_CRAWL, CLIP_PRONE_BACK, CLIP_PRONE_LEFT, CLIP_PRONE_RIGHT)
		_add_clip_state(machine, library, "CrawlEnter", CLIP_PRONE_ENTER)
		_add_clip_state(machine, library, "CrawlExit", CLIP_PRONE_EXIT)
		_add_clip_state(machine, library, "Climb", CLIP_CLIMB)
	_connect_states(machine)
	if machine.has_node("JumpStart") and machine.has_node("Fall"):
		machine.add_transition("JumpStart", "Fall", _transition(true))
	if machine.has_node("Land"):
		machine.add_transition("Land", "Locomotion", _transition(true))
	if machine.has_node("CrouchEnter") and machine.has_node("Crouch"):
		machine.add_transition("CrouchEnter", "Crouch", _transition(true))
	if machine.has_node("CrouchExit"):
		machine.add_transition("CrouchExit", "Locomotion", _transition(true))
	if machine.has_node("CrawlEnter") and machine.has_node("Crawl"):
		machine.add_transition("CrawlEnter", "Crawl", _transition(true))
	if machine.has_node("CrawlExit"):
		machine.add_transition("CrawlExit", "Locomotion", _transition(true))
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.08
	shot.fadeout_time = 0.12
	blend.add_node("Locomotion", machine)
	blend.add_node("Action", _clip_node(CLIP_PUNCH if role != "scavenger" else CLIP_ZOMBIE_ATTACK))
	blend.add_node("OneShot", shot)
	blend.connect_node("OneShot", 0, "Locomotion")
	blend.connect_node("OneShot", 1, "Action")
	blend.connect_node("output", 0, "OneShot")
	return blend


static func _add_clip_state(machine: AnimationNodeStateMachine, library: AnimationLibrary, state: String, clip_name: String) -> void:
	if library.has_animation(clip_name):
		machine.add_node(state, _clip_node(clip_name))


static func _add_stance_blend(machine: AnimationNodeStateMachine, library: AnimationLibrary, state: String, idle_clip: String, forward_clip: String, back_clip: String, left_clip: String, right_clip: String) -> void:
	if not library.has_animation(idle_clip):
		return
	var blend := AnimationNodeBlendSpace2D.new()
	blend.min_space = Vector2(-1.0, -1.0)
	blend.max_space = Vector2(1.0, 1.0)
	blend.add_blend_point(_clip_node(idle_clip), Vector2.ZERO, -1, "idle")
	blend.add_blend_point(_clip_node(forward_clip if library.has_animation(forward_clip) else idle_clip), Vector2(0.0, 1.0), -1, "forward")
	blend.add_blend_point(_clip_node(back_clip if library.has_animation(back_clip) else forward_clip), Vector2(0.0, -1.0), -1, "back")
	blend.add_blend_point(_clip_node(left_clip if library.has_animation(left_clip) else forward_clip), Vector2(-1.0, 0.0), -1, "left")
	blend.add_blend_point(_clip_node(right_clip if library.has_animation(right_clip) else forward_clip), Vector2(1.0, 0.0), -1, "right")
	machine.add_node(state, blend)


static func _connect_states(machine: AnimationNodeStateMachine) -> void:
	var states: PackedStringArray = []
	for state in ["Locomotion", "FirearmIdle", "JumpStart", "Fall", "Land", "CrouchEnter", "Crouch", "CrouchExit", "CrawlEnter", "Crawl", "CrawlExit", "Climb", "Death"]:
		if machine.has_node(state):
			states.append(state)
	var auto_pairs := {
		"JumpStart>Fall": true,
		"Land>Locomotion": true,
		"CrouchEnter>Crouch": true,
		"CrouchExit>Locomotion": true,
		"CrawlEnter>Crawl": true,
		"CrawlExit>Locomotion": true,
	}
	for from_state in states:
		for to_state in states:
			if from_state == to_state:
				continue
			if auto_pairs.has("%s>%s" % [from_state, to_state]):
				continue
			machine.add_transition(from_state, to_state, _transition())


static func _clip_node(clip_name: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip_name
	return node


static func _transition(at_end: bool = false) -> AnimationNodeStateMachineTransition:
	var transition := AnimationNodeStateMachineTransition.new()
	transition.xfade_time = 0.12
	transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
	if at_end:
		transition.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	return transition


static func _tree(anim: AnimationPlayer) -> AnimationTree:
	var model := anim.get_parent()
	if model == null:
		return null
	return model.get_node_or_null("LocomotionTree") as AnimationTree


static func _drive_death(tree: AnimationTree) -> void:
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		return
	if playback.get_current_node() != "Death" and _has_state(tree, "Death"):
		playback.travel("Death")


static func _drive_locomotion(anim: AnimationPlayer, tree: AnimationTree, locomotion: int) -> void:
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		return
	var role := "player"
	if anim.get_parent() and anim.get_parent().has_meta("role"):
		role = str(anim.get_parent().get_meta("role"))
	var current := str(playback.get_current_node())
	var previous := int(tree.get_meta("prev_loco", locomotion))
	tree.set_meta("prev_loco", locomotion)
	var state := "Locomotion"
	if role == "scavenger":
		state = "Fall" if locomotion == 2 and _has_state(tree, "Fall") else "Locomotion"
	else:
		state = _player_state(anim, tree, playback, locomotion, previous, current)
	if current != state and _has_state(tree, state):
		if not _holding_transition(current, state):
			playback.travel(state)
	_set_blends(anim, tree, locomotion, role)


static func _player_state(anim: AnimationPlayer, tree: AnimationTree, _playback: AnimationNodeStateMachinePlayback, locomotion: int, previous: int, current: String) -> String:
	if locomotion == 2:
		if current == "JumpStart":
			return "JumpStart"
		if current != "Fall" and _has_state(tree, "JumpStart"):
			return "JumpStart"
		return "Fall" if _has_state(tree, "Fall") else "Locomotion"
	if previous == 2 and locomotion != 2 and _has_state(tree, "Land") and current != "Land":
		return "Land"
	if current == "Land" and locomotion in [0, 1, 3, 4]:
		return "Land"
	if locomotion == 7 and _has_state(tree, "Climb"):
		return "Climb"
	if locomotion == 5:
		if current in ["CrouchEnter", "Crouch"]:
			return current
		if current in ["Crawl", "CrawlEnter", "CrawlExit"] and _has_state(tree, "Crouch"):
			return "Crouch"
		return "CrouchEnter" if _has_state(tree, "CrouchEnter") else "Crouch"
	if current in ["Crouch", "CrouchEnter"] and locomotion == 6 and _has_state(tree, "Crawl"):
		return "Crawl"
	if current in ["Crouch", "CrouchEnter"] and _has_state(tree, "CrouchExit"):
		return "CrouchExit"
	if current == "CrouchExit" and locomotion in [0, 1, 3, 4]:
		return "CrouchExit"
	if locomotion == 6:
		if current in ["CrawlEnter", "Crawl"]:
			return current
		if current in ["Crouch", "CrouchEnter", "CrouchExit"] and _has_state(tree, "Crawl"):
			return "Crawl"
		return "CrawlEnter" if _has_state(tree, "CrawlEnter") else "Crawl"
	if current in ["Crawl", "CrawlEnter"] and locomotion == 5 and _has_state(tree, "Crouch"):
		return "Crouch"
	if current in ["Crawl", "CrawlEnter"] and _has_state(tree, "CrawlExit"):
		return "CrawlExit"
	if current == "CrawlExit" and locomotion in [0, 1, 3, 4]:
		return "CrawlExit"
	if locomotion == 0 and _holding_firearm(anim) and _has_state(tree, "FirearmIdle"):
		return "FirearmIdle"
	return "Locomotion"


static func _holding_transition(current: String, wanted: String) -> bool:
	if current == wanted:
		return true
	if current == "JumpStart" and wanted == "Fall":
		return false
	if current in ["Land", "CrouchEnter", "CrouchExit", "CrawlEnter", "CrawlExit"] and wanted == current:
		return true
	return false


static func _set_blends(anim: AnimationPlayer, tree: AnimationTree, locomotion: int, role: String) -> void:
	if role == "scavenger":
		var blend := 0.0
		match locomotion:
			4:
				blend = 0.45
			1, 3:
				blend = 1.0
			_:
				blend = 0.0
		tree.set("parameters/Locomotion/Locomotion/blend_position", blend)
		return
	var stand := _stand_blend_from_speed(anim, locomotion)
	tree.set("parameters/Locomotion/Locomotion/blend_position", stand)
	_scale_locomotion(anim, locomotion, stand)
	var stance_blend := _host_stance_blend(anim, tree)
	if _has_state(tree, "Crouch"):
		tree.set("parameters/Locomotion/Crouch/blend_position", stance_blend)
	if _has_state(tree, "Crawl"):
		tree.set("parameters/Locomotion/Crawl/blend_position", stance_blend)


static func _has_state(tree: AnimationTree, state: String) -> bool:
	var machine := tree.tree_root as AnimationNodeBlendTree
	if machine == null:
		return false
	var locomotion := machine.get_node("Locomotion") as AnimationNodeStateMachine
	return locomotion != null and locomotion.has_node(state)


static func _fire_action(tree: AnimationTree, action: String, loop_action: bool = false) -> void:
	var clip := action_clip(action)
	if clip.is_empty():
		return
	var blend := tree.tree_root as AnimationNodeBlendTree
	if blend == null:
		return
	var action_node := blend.get_node("Action") as AnimationNodeAnimation
	if action_node == null:
		return
	if action_node.animation != clip:
		action_node.animation = clip
	var active := bool(tree.get("parameters/OneShot/active"))
	var fired := str(tree.get_meta("fired_action", ""))
	if active and fired == action:
		return
	if not loop_action and fired == action:
		return
	tree.set_meta("fired_action", action)
	tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


static func _host_moving(anim: AnimationPlayer) -> bool:
	return _host_stance_blend(anim, _tree(anim)).length() > 0.2


static func _planar_speed(anim: AnimationPlayer) -> float:
	var body := _host_body(anim)
	if body == null:
		return 0.0
	var planar := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if planar.length() >= 0.15:
		return planar.length()
	var tree := _tree(anim)
	if tree == null:
		return planar.length()
	var previous: Vector3 = tree.get_meta("last_pos", body.global_position)
	var delta := body.global_position - previous
	delta.y = 0.0
	return delta.length() / maxf(body.get_physics_process_delta_time(), 0.001)


static func _stand_blend_from_speed(anim: AnimationPlayer, locomotion: int) -> float:
	if locomotion == 0 or locomotion == 2:
		return 0.0
	var speed := _planar_speed(anim)
	if speed < 0.2:
		match locomotion:
			4:
				return 0.33
			1:
				return 0.66
			3:
				return 1.0
			_:
				return 0.0
	if speed <= 3.6:
		return clampf(speed / 3.6, 0.0, 1.0) * 0.33
	if speed <= 5.8:
		return 0.33 + (speed - 3.6) / 2.2 * 0.33
	return clampf(0.66 + (speed - 5.8) / 3.8 * 0.34, 0.66, 1.0)


static func _scale_locomotion(anim: AnimationPlayer, locomotion: int, blend: float) -> void:
	if anim == null:
		return
	if locomotion in [0, 2] or blend <= 0.01:
		anim.speed_scale = 1.0
		return
	var speed := _planar_speed(anim)
	var reference := 5.8
	if locomotion == 4:
		reference = 3.6
	elif locomotion == 3:
		reference = 9.6
	elif locomotion == 5:
		reference = 2.5
	elif locomotion == 6:
		reference = 1.3
	anim.speed_scale = clampf(speed / reference, 0.45, 1.2) if speed > 0.15 else 1.0


static func _host_stance_blend(anim: AnimationPlayer, tree: AnimationTree) -> Vector2:
	var body := _host_body(anim)
	if body == null:
		return Vector2.ZERO
	var planar := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if planar.length() < 0.15 and tree != null:
		var previous: Vector3 = tree.get_meta("last_pos", body.global_position)
		planar = body.global_position - previous
		planar.y = 0.0
		if tree != null:
			tree.set_meta("last_pos", body.global_position)
	elif tree != null:
		tree.set_meta("last_pos", body.global_position)
	if planar.length() < 0.02:
		return Vector2.ZERO
	var visual := body.get_node_or_null("Visual") as Node3D
	var basis := visual.global_transform.basis if visual else body.global_transform.basis
	var local := basis.inverse() * planar.normalized()
	return Vector2(clampf(local.x, -1.0, 1.0), clampf(-local.z, -1.0, 1.0))


static func _host_body(anim: AnimationPlayer) -> CharacterBody3D:
	var node: Node = anim
	while node:
		if node is CharacterBody3D:
			return node as CharacterBody3D
		node = node.get_parent()
	return null


static func _host_dead(host: CharacterBody3D) -> bool:
	if host == null:
		return false
	if host.has_method("is_alive"):
		return not host.is_alive()
	var health = host.get("health")
	if health != null and health.get("alive") != null:
		return not bool(health.alive)
	return false


static func _holding_firearm(anim: AnimationPlayer) -> bool:
	var host := _host_body(anim)
	if host == null:
		return false
	var held := str(host.get("held_def"))
	return held in ["basic_firearm", "hunting_rifle", "pump_shotgun"]


static func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found:
			return found
	return null


static func _hold_points(hold: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var meshes: Array[Node] = hold.find_children("*", "MeshInstance3D", true, false)
	if hold is MeshInstance3D:
		meshes.append(hold)
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var node: Node = mesh
		while node != null and node != hold:
			if node is Node3D:
				xf = (node as Node3D).transform * xf
			node = node.get_parent()
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vertex in verts:
				points.append(xf * vertex)
	return points


static func _gun_ends(points: PackedVector3Array, lo: Vector3, hi: Vector3, axis: int, length: float) -> Dictionary:
	var low_max := -INF
	var high_max := -INF
	var low_min := INF
	var high_min := INF
	for point in points:
		if point[axis] <= lo[axis] + length * 0.28:
			low_max = maxf(low_max, point.y)
			low_min = minf(low_min, point.y)
		elif point[axis] >= hi[axis] - length * 0.28:
			high_max = maxf(high_max, point.y)
			high_min = minf(high_min, point.y)
	# The rear sight is the taller end. The muzzle is the other end.
	var muzzle_at_high := high_max <= low_max
	if absf(high_max - low_max) < 0.004:
		muzzle_at_high = (high_max - high_min) <= (low_max - low_min)
	var rear_lo := lo[axis] if muzzle_at_high else hi[axis] - length * 0.42
	var rear_hi := lo[axis] + length * 0.42 if muzzle_at_high else hi[axis]
	var handle := Vector3.ZERO
	var count := 0
	var handle_top := lo.y + (hi.y - lo.y) * 0.58
	for point in points:
		if point[axis] < rear_lo or point[axis] > rear_hi:
			continue
		if point.y > handle_top:
			continue
		handle += point
		count += 1
	if count == 0:
		handle = (lo + hi) * 0.5
		handle[axis] = (rear_lo + rear_hi) * 0.5
	else:
		handle /= float(count)
	var tip := handle
	tip[axis] = hi[axis] if muzzle_at_high else lo[axis]
	tip.y = lo.y + (hi.y - lo.y) * 0.62
	return {"grip": handle, "tip": tip, "length": length}


static func _gun_handle(points: PackedVector3Array, grip_info: Dictionary) -> Dictionary:
	return grip_info


static func _grip_info(points: PackedVector3Array, gun: bool, prefer_thick_grip: bool = false, prefer_thin_grip: bool = false) -> Dictionary:
	var lo := points[0]
	var hi := points[0]
	for point in points:
		lo = lo.min(point)
		hi = hi.max(point)
	var size := hi - lo
	var axis := 0
	if size.y >= size.x and size.y >= size.z:
		axis = 1
	elif size.z >= size.x and size.z >= size.y:
		axis = 2
	var length := size[axis]
	if gun:
		return _gun_ends(points, lo, hi, axis, length)
	var grip_edge := lo[axis]
	var tip_edge := hi[axis]
	if prefer_thick_grip and _end_thickness(points, axis, hi[axis], length, 0.08) > _end_thickness(points, axis, lo[axis], length, 0.08):
		grip_edge = hi[axis]
		tip_edge = lo[axis]
	elif prefer_thin_grip and _end_thickness(points, axis, hi[axis], length, 0.12) < _end_thickness(points, axis, lo[axis], length, 0.12):
		grip_edge = hi[axis]
		tip_edge = lo[axis]
	var grip := Vector3.ZERO
	var count := 0
	for point in points:
		if absf(point[axis] - grip_edge) <= length * 0.2:
			grip += point
			count += 1
	if count == 0:
		grip = (lo + hi) * 0.5
	else:
		grip /= float(count)
	var tip := grip
	tip[axis] = tip_edge
	return {"grip": grip, "tip": tip, "length": length}


static func _end_thickness(points: PackedVector3Array, axis: int, edge: float, length: float, window: float = 0.2) -> float:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var found := false
	for point in points:
		if absf(point[axis] - edge) > length * window:
			continue
		lo = lo.min(point)
		hi = hi.max(point)
		found = true
	if not found:
		return 0.0
	var size := hi - lo
	size[axis] = 0.0
	return size.length()


## Place Visual so the lowest mesh point sits on the host origin plane.
## Does not change CharacterBody collision. Returns the applied local Visual.y.
static func align_soles(host: Node3D, clearance: float = 0.002) -> float:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return 0.0
	visual.position.y = 0.0
	var model := visual.get_node_or_null("Model")
	if model == null:
		return 0.0
	var min_y := INF
	var found := false
	for mesh in _mesh_instances(model):
		var inst := mesh as MeshInstance3D
		if inst == null or not inst.visible or inst.mesh == null:
			continue
		var aabb: AABB = inst.global_transform * inst.get_aabb()
		min_y = minf(min_y, aabb.position.y)
		found = true
	if not found or not is_finite(min_y):
		return visual.position.y
	var target := host.global_position.y + clearance
	visual.position.y += target - min_y
	return visual.position.y


static func mesh_min_y(host: Node3D) -> float:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return INF
	var model := visual.get_node_or_null("Model")
	if model == null:
		return INF
	var min_y := INF
	for mesh in _mesh_instances(model):
		var inst := mesh as MeshInstance3D
		if inst == null or inst.mesh == null:
			continue
		var aabb: AABB = inst.global_transform * inst.get_aabb()
		min_y = minf(min_y, aabb.position.y)
	return min_y


static func _mesh_instances(node: Node) -> Array:
	var out: Array = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_mesh_instances(child))
	return out
