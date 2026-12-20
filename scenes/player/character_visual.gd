extends RefCounted

## Presentation only. Gameplay authority stays on the CharacterBody3D.

const CharacterCatalog = preload("res://game/character_catalog.gd")

const BONE_RIGHT_HAND := "hand_r"
const BONE_LEFT_HAND := "hand_l"
const BONE_BACK := "spine_03"
const BONE_HIP := "pelvis"
const BONE_HEAD := "Head"

const CLIP_IDLE := "Idle_No"
const CLIP_WALK := "Walk_Fwd"
const CLIP_JUMP := "NinjaJump_Start"
const CLIP_FALL := "LiftAir_Fall_Air"
const CLIP_PRONE_ENTER := "IdleToLay"
const CLIP_PRONE_EXIT := "LayToIdle"
const CLIP_PRONE_HOLD := "ProneHold"
const CLIP_PUNCH := "Melee_Hook"
const CLIP_MELEE := "Sword_Regular_A"
const CLIP_MINE := "Mining"
const CLIP_CHOP := "TreeChopping"
const CLIP_HARVEST := "Farm_Harvest"
const CLIP_INTERACT := "Chest_Open"
const CLIP_HIT := "Hit_Knockback"
const CLIP_ZOMBIE_IDLE := "Zombie_Idle"
const CLIP_ZOMBIE_WALK := "Zombie_Walk_Fwd"
const CLIP_ZOMBIE_RUN := "Zombie_Run_Fwd"
const CLIP_ZOMBIE_ATTACK := "Zombie_Scratch"

## Clips this milestone asked for that the installed UAL2 edition does not contain.
const MISSING_CLIPS := [
	"Idle",
	"Jog",
	"Sprint",
	"Jump",
	"Fall",
	"Crouch",
	"CrouchMove",
	"Prone",
	"Crawl",
	"Death",
	"Shoot",
]

const HOLD_OFFSETS := {
	"basic_melee": {"position": Vector3.ZERO},
	"basic_firearm": {"position": Vector3.ZERO},
	"hunting_rifle": {"position": Vector3.ZERO},
	"pump_shotgun": {"position": Vector3.ZERO},
	"primitive_axe": {"position": Vector3.ZERO},
	"primitive_pickaxe": {"position": Vector3.ZERO},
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


static func play_locomotion(anim: AnimationPlayer, locomotion: int, action: String = "") -> void:
	if anim == null:
		return
	var tree := _tree(anim)
	if tree == null:
		return
	tree.active = true
	if not action.is_empty():
		_fire_action(tree, action)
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
		"mine":
			return CLIP_MINE
		"chop":
			return CLIP_CHOP
		"harvest":
			return CLIP_HARVEST
		"interact":
			return CLIP_INTERACT
		"hit":
			return CLIP_HIT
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
	attach.add_child(hold)
	_place_held(host, hold, def.id)


static func missing_clips() -> PackedStringArray:
	return PackedStringArray(MISSING_CLIPS)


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
	var WorldModels = load("res://game/world_models.gd")
	var gun := def_id in ["basic_firearm", "hunting_rifle", "pump_shotgun"]
	var grip_info := _grip_info(points, gun)
	var grip: Vector3 = grip_info.grip
	var tip: Vector3 = grip_info.tip
	var model_forward := tip - grip
	if model_forward.length() < 0.0001:
		model_forward = Vector3.UP
	model_forward = model_forward.normalized()
	var model_length := float(grip_info.length)
	if model_length < 0.0001:
		model_length = 1.0
	var world_scale: float = WorldModels.item_length(def_id) / model_length
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var finger := hand.basis.y.normalized()
	var palm := hand.origin + finger * 0.04
	var visual := host.get_node_or_null("Visual") as Node3D
	var facing := Vector3.FORWARD
	if visual:
		facing = -visual.global_transform.basis.z.normalized()
	var world_forward := finger
	var world_up := facing
	if gun:
		world_forward = facing
		world_up = Vector3.UP
	world_up = world_up - world_forward * world_up.dot(world_forward)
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
	var offset: Dictionary = HOLD_OFFSETS.get(def_id, {})
	if offset.has("rotation_degrees"):
		var extra: Vector3 = offset.rotation_degrees
		hold.rotate_object_local(Vector3.RIGHT, deg_to_rad(extra.x))
		hold.rotate_object_local(Vector3.UP, deg_to_rad(extra.y))
		hold.rotate_object_local(Vector3.BACK, deg_to_rad(extra.z))
	if offset.has("position"):
		hold.global_position += hold.global_transform.basis * offset.position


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
	var idle := CLIP_ZOMBIE_IDLE if role == "scavenger" else CLIP_IDLE
	if player.has_animation(idle):
		player.play(idle)
		player.advance(0.0)
	return player


static func _load_ual_library(model: Node, player: AnimationPlayer) -> AnimationLibrary:
	var packed := load(CharacterCatalog.UAL2_PATH) as PackedScene
	if packed == null:
		push_error("UAL2 failed to load")
		return null
	var donor := packed.instantiate()
	var source := _find_player(donor)
	if source == null:
		donor.free()
		return null
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var skeleton_path := "Skeleton3D"
	if skeleton:
		skeleton_path = str(model.get_path_to(skeleton))
	var library := AnimationLibrary.new()
	for clip_name in source.get_animation_list():
		var animation := source.get_animation(clip_name).duplicate()
		_retarget_tracks(animation, skeleton_path)
		library.add_animation(clip_name, animation)
	if library.has_animation(CLIP_PRONE_ENTER):
		library.add_animation(CLIP_PRONE_HOLD, _hold_pose(library.get_animation(CLIP_PRONE_ENTER)))
	donor.free()
	return library


static func _retarget_tracks(animation: Animation, skeleton_path: String) -> void:
	for track in animation.get_track_count():
		var path := str(animation.track_get_path(track))
		var bone := path.get_slice(":", 1)
		if bone.is_empty():
			continue
		animation.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))
		if bone == "root" and animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			animation.track_set_enabled(track, false)


static func _hold_pose(source: Animation) -> Animation:
	var hold := Animation.new()
	hold.length = 0.2
	hold.loop_mode = Animation.LOOP_LINEAR
	var sample_time := maxf(source.length - 0.001, 0.0)
	for track in source.get_track_count():
		var kind := source.track_get_type(track)
		var index := hold.add_track(kind)
		hold.track_set_path(index, source.track_get_path(track))
		if source.track_get_key_count(track) <= 0:
			continue
		match kind:
			Animation.TYPE_POSITION_3D:
				var position := source.position_track_interpolate(track, sample_time)
				hold.position_track_insert_key(index, 0.0, position)
				hold.position_track_insert_key(index, hold.length, position)
			Animation.TYPE_ROTATION_3D:
				var rotation := source.rotation_track_interpolate(track, sample_time)
				hold.rotation_track_insert_key(index, 0.0, rotation)
				hold.rotation_track_insert_key(index, hold.length, rotation)
			Animation.TYPE_SCALE_3D:
				var scale := source.scale_track_interpolate(track, sample_time)
				hold.scale_track_insert_key(index, 0.0, scale)
				hold.scale_track_insert_key(index, hold.length, scale)
	return hold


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
	var run := CLIP_ZOMBIE_RUN if role == "scavenger" else CLIP_WALK
	var locomotion := AnimationNodeBlendSpace1D.new()
	locomotion.min_space = 0.0
	locomotion.max_space = 1.0
	locomotion.add_blend_point(_clip_node(idle), 0.0, -1, "idle")
	locomotion.add_blend_point(_clip_node(walk), 0.45, -1, "walk")
	locomotion.add_blend_point(_clip_node(run), 1.0, -1, "move")
	machine.add_node("Locomotion", locomotion)
	if library.has_animation(CLIP_JUMP):
		machine.add_node("Jump", _clip_node(CLIP_JUMP))
		machine.add_transition("Locomotion", "Jump", _transition())
		machine.add_transition("Jump", "Locomotion", _transition())
	if library.has_animation(CLIP_FALL):
		machine.add_node("Fall", _clip_node(CLIP_FALL))
		machine.add_transition("Locomotion", "Fall", _transition())
		machine.add_transition("Fall", "Locomotion", _transition())
		if library.has_animation(CLIP_JUMP):
			machine.add_transition("Jump", "Fall", _transition())
			machine.add_transition("Fall", "Jump", _transition())
	if role != "scavenger" and library.has_animation(CLIP_PRONE_ENTER) and library.has_animation(CLIP_PRONE_HOLD):
		machine.add_node("ProneEnter", _clip_node(CLIP_PRONE_ENTER))
		machine.add_node("ProneHold", _clip_node(CLIP_PRONE_HOLD))
		for from_state in ["Locomotion", "Jump", "Fall"]:
			if machine.has_node(from_state):
				machine.add_transition(from_state, "ProneEnter", _transition())
		machine.add_transition("ProneEnter", "ProneHold", _transition(true))
		for to_state in ["Locomotion", "Jump", "Fall"]:
			if machine.has_node(to_state):
				machine.add_transition("ProneHold", to_state, _transition())
				machine.add_transition("ProneEnter", to_state, _transition())
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = 0.08
	shot.fadeout_time = 0.1
	blend.add_node("Locomotion", machine)
	blend.add_node("Action", _clip_node(CLIP_PUNCH if role != "scavenger" else CLIP_ZOMBIE_ATTACK))
	blend.add_node("OneShot", shot)
	blend.connect_node("OneShot", 0, "Locomotion")
	blend.connect_node("OneShot", 1, "Action")
	blend.connect_node("output", 0, "OneShot")
	return blend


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


static func _drive_locomotion(anim: AnimationPlayer, tree: AnimationTree, locomotion: int) -> void:
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		return
	var role := "player"
	if anim.get_parent() and anim.get_parent().has_meta("role"):
		role = str(anim.get_parent().get_meta("role"))
	var state := "Locomotion"
	if role != "scavenger":
		match locomotion:
			2:
				state = "Fall"
			6:
				state = "ProneEnter" if playback.get_current_node() != "ProneHold" else "ProneHold"
			_:
				state = "Locomotion"
	if state == "ProneEnter" and playback.get_current_node() == "ProneHold":
		state = "ProneHold"
	if playback.get_current_node() != state and _has_state(tree, state):
		playback.travel(state)
	if state == "Locomotion":
		var blend := 0.0
		match locomotion:
			4, 7:
				blend = 0.45
			1, 3, 5, 6:
				blend = 1.0 if locomotion != 5 and locomotion != 6 else 0.45
			_:
				blend = 0.0
		if locomotion == 5:
			blend = 0.45 if _host_moving(anim) else 0.0
		tree.set("parameters/Locomotion/Locomotion/blend_position", blend)


static func _has_state(tree: AnimationTree, state: String) -> bool:
	var machine := tree.tree_root as AnimationNodeBlendTree
	if machine == null:
		return false
	var locomotion := machine.get_node("Locomotion") as AnimationNodeStateMachine
	return locomotion != null and locomotion.has_node(state)


static func _fire_action(tree: AnimationTree, action: String) -> void:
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
	var current := str(tree.get("parameters/OneShot/current_state"))
	if current == "0" or tree.get("parameters/OneShot/active") == false:
		tree.set("parameters/OneShot/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


static func _host_moving(anim: AnimationPlayer) -> bool:
	var node: Node = anim
	while node:
		if node is CharacterBody3D:
			var body := node as CharacterBody3D
			return Vector2(body.velocity.x, body.velocity.z).length() > 0.3
		node = node.get_parent()
	return false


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


static func _grip_info(points: PackedVector3Array, gun: bool) -> Dictionary:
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
		var grip := Vector3.ZERO
		var count := 0
		var cut := lo.y + size.y * 0.34
		for point in points:
			if point.y <= cut:
				grip += point
				count += 1
		if count == 0:
			grip = (lo + hi) * 0.5
		else:
			grip /= float(count)
		var low_end := grip
		var high_end := grip
		low_end[axis] = lo[axis]
		high_end[axis] = hi[axis]
		var tip := high_end if grip.distance_to(high_end) >= grip.distance_to(low_end) else low_end
		return {"grip": grip, "tip": tip, "length": length}
	var grip := Vector3.ZERO
	var count := 0
	var edge := lo[axis]
	for point in points:
		if absf(point[axis] - edge) <= length * 0.2:
			grip += point
			count += 1
	if count == 0:
		grip = (lo + hi) * 0.5
	else:
		grip /= float(count)
	var tip := grip
	tip[axis] = hi[axis] if absf(grip[axis] - lo[axis]) <= absf(grip[axis] - hi[axis]) else lo[axis]
	return {"grip": grip, "tip": tip, "length": length}
