extends RefCounted

const CharacterCatalog = preload("res://game/character_catalog.gd")

const _CLIP_SCENES := {
	"idle": "res://art/characters/idle.glb",
	"walk": "res://art/characters/walk.glb",
	"run": "res://art/characters/run.glb",
	"jump": "res://art/characters/jump.glb",
	"crouch": "res://art/characters/crouch.glb",
	"attack": "res://art/characters/attack.glb",
	"punch": "res://art/characters/punch.glb",
	"shoot": "res://art/characters/shoot.glb",
	"kick": "res://art/characters/kick.glb",
	"death": "res://art/characters/death.glb",
}
const _CLIP_SOURCE_NAMES := {
	"idle": "Idle",
	"walk": "Walk",
	"run": "Run",
	"jump": "Jump",
	"crouch": "Crouch",
	"attack": "Attack",
	"punch": "Punch",
	"shoot": "Shoot",
	"kick": "Kick",
	"death": "Death",
}
const _MODEL_SCALE := 0.48
const _LOOPING := ["idle", "walk", "run", "crouch"]


static func rebuild(host: Node3D, model_id: String, skin_id: String) -> AnimationPlayer:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return null
	var old := visual.get_node_or_null("Model")
	if old:
		old.free()
	var packed := load(CharacterCatalog.model_path(model_id)) as PackedScene
	if packed == null:
		packed = load(CharacterCatalog.model_path("medium")) as PackedScene
	var model := packed.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * _MODEL_SCALE
	model.rotation.y = PI
	visual.add_child(model)
	_apply_skin(model, skin_id)
	_setup_ik(model)
	return _build_animations(model)


static func play_locomotion(anim: AnimationPlayer, locomotion: int, action: String = "") -> void:
	if anim == null:
		return
	if not action.is_empty() and anim.has_animation(action):
		if anim.current_animation != action:
			anim.play(action)
		return
	var clip := "idle"
	match locomotion:
		1, 4:
			clip = "walk" if locomotion == 4 else "run"
		2:
			clip = "jump"
		3:
			clip = "run"
		5, 6:
			clip = "crouch"
		7:
			clip = "walk"
		_:
			clip = "idle"
	if anim.has_animation(clip) and anim.current_animation != clip:
		anim.play(clip)


static func attach_held(host: Node3D, def: ItemDef) -> void:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	_clear_held(host)
	if def == null:
		return
	if def.equip_slot != "firearm" and def.equip_slot != "tool" and def.equip_slot != "melee":
		return
	var WorldModels = load("res://game/world_models.gd")
	var packed := load(WorldModels.item_path(def.id)) as PackedScene
	if packed == null:
		return
	var hold := packed.instantiate() as Node3D
	hold.name = "HeldItem"
	visual.add_child(hold)
	_bind_held_to_hand(host, hold, def.id)


static func _apply_skin(model: Node, skin_id: String) -> void:
	var texture := load(CharacterCatalog.skin_path(skin_id)) as Texture2D
	if texture == null:
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var source := mesh.get_active_material(0)
		var skin: StandardMaterial3D
		if source is StandardMaterial3D:
			skin = (source as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			skin = StandardMaterial3D.new()
		skin.albedo_texture = texture
		skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mesh.material_override = skin


static func _setup_ik(model: Node) -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	if ClassDB.class_exists("LookAtModifier3D") and skeleton.find_bone("Head") >= 0:
		var look: Node = ClassDB.instantiate("LookAtModifier3D")
		look.name = "HeadLook"
		skeleton.add_child(look)
		if look.has_method("set_bone_name"):
			look.call("set_bone_name", "Head")
		elif "bone_name" in look:
			look.set("bone_name", "Head")
	if not ClassDB.class_exists("TwoBoneIK3D"):
		return
	_add_leg_ik(skeleton, "LeftLegIK", "LeftUpLeg", "LeftLeg", "LeftFoot")
	_add_leg_ik(skeleton, "RightLegIK", "RightUpLeg", "RightLeg", "RightFoot")
	_add_leg_ik(skeleton, "RightArmIK", "RightArm", "RightForeArm", "RightHand")


static func _add_leg_ik(skeleton: Skeleton3D, node_name: String, root_bone: String, mid_bone: String, end_bone: String) -> void:
	if skeleton.find_bone(root_bone) < 0 or skeleton.find_bone(mid_bone) < 0 or skeleton.find_bone(end_bone) < 0:
		return
	var ik: Node = ClassDB.instantiate("TwoBoneIK3D")
	ik.name = node_name
	skeleton.add_child(ik)
	if ik.has_method("set_setting_count"):
		ik.call("set_setting_count", 1)
	if ik.has_method("set_root_bone_name"):
		ik.call("set_root_bone_name", 0, root_bone)
	if ik.has_method("set_middle_bone_name"):
		ik.call("set_middle_bone_name", 0, mid_bone)
	if ik.has_method("set_end_bone_name"):
		ik.call("set_end_bone_name", 0, end_bone)
	_set_if_present(ik, "root_bone_name", root_bone)
	_set_if_present(ik, "middle_bone_name", mid_bone)
	_set_if_present(ik, "end_bone_name", end_bone)


static func _set_if_present(node: Node, property: String, value: Variant) -> void:
	if property in node:
		node.set(property, value)


static func _clear_held(host: Node3D) -> void:
	for node in host.find_children("HeldItem", "", true, false):
		node.free()
	for node in host.find_children("HeldAttach", "BoneAttachment3D", true, false):
		node.free()


static func _bind_held_to_hand(host: Node3D, hold: Node3D, def_id: String) -> void:
	var skeleton := host.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var bone := skeleton.find_bone("RightHand")
	if bone < 0:
		return
	if skeleton.has_method("force_update_all_bone_transforms"):
		skeleton.force_update_all_bone_transforms()
	var attach := BoneAttachment3D.new()
	attach.name = "HeldAttach"
	attach.bone_name = "RightHand"
	skeleton.add_child(attach)
	attach.transform = skeleton.get_bone_global_pose(bone)
	hold.reparent(attach)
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
	var palm := hand.origin + finger * 0.038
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
	if gun:
		model_up = Vector3.UP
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


static func _hold_points(hold: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var meshes: Array[Node] = hold.find_children("*", "MeshInstance3D", true, false)
	if hold is MeshInstance3D:
		meshes.append(hold)
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var xf := _xform_to_hold(hold, mesh)
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vertex in verts:
				points.append(xf * vertex)
	return points


static func _xform_to_hold(hold: Node3D, mesh: MeshInstance3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var node: Node = mesh
	while node != null and node != hold:
		if node is Node3D:
			xf = (node as Node3D).transform * xf
		node = node.get_parent()
	return xf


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
	var slices := 8
	var best_slice := 0
	var best_radius := -1.0
	for slice in slices:
		var a := lo[axis] + length * float(slice) / float(slices)
		var b := lo[axis] + length * float(slice + 1) / float(slices)
		var center := Vector3.ZERO
		var count := 0
		for point in points:
			if point[axis] < a or point[axis] > b:
				continue
			center += point
			count += 1
		if count == 0:
			continue
		center /= float(count)
		var radius := 0.0
		for point in points:
			if point[axis] < a or point[axis] > b:
				continue
			var delta := point - center
			delta[axis] = 0.0
			radius += delta.length()
		radius /= float(count)
		if radius > best_radius:
			best_radius = radius
			best_slice = slice
	var handle_at_low := best_slice >= slices / 2
	if best_slice <= 1 or best_slice >= slices - 2:
		handle_at_low = best_slice >= slices / 2
	else:
		handle_at_low = best_slice < slices / 2
	var handle_edge := lo[axis] if handle_at_low else hi[axis]
	var inward := 1.0 if handle_at_low else -1.0
	var band_a := handle_edge + inward * length * 0.06
	var band_b := handle_edge + inward * length * 0.22
	var grip := Vector3.ZERO
	var tip := Vector3.ZERO
	var grip_count := 0
	var tip_count := 0
	var tip_edge := hi[axis] if handle_at_low else lo[axis]
	for point in points:
		var along := point[axis]
		var in_grip := along >= minf(band_a, band_b) and along <= maxf(band_a, band_b)
		if in_grip:
			grip += point
			grip_count += 1
		if absf(along - tip_edge) <= length * 0.16:
			tip += point
			tip_count += 1
	if grip_count == 0:
		grip = (lo + hi) * 0.5
		grip[axis] = handle_edge + inward * length * 0.14
	else:
		grip /= float(grip_count)
	if tip_count == 0:
		tip = (lo + hi) * 0.5
		tip[axis] = tip_edge
	else:
		tip /= float(tip_count)
	return {"grip": grip, "tip": tip, "length": length}


static func _build_animations(model: Node) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	var library := AnimationLibrary.new()
	for clip_name: String in _CLIP_SCENES:
		var packed := load(str(_CLIP_SCENES[clip_name])) as PackedScene
		if packed == null:
			continue
		var donor := packed.instantiate()
		var source := donor.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if source == null:
			donor.free()
			continue
		var source_name := str(_CLIP_SOURCE_NAMES[clip_name])
		if not source.has_animation(source_name):
			donor.free()
			continue
		var animation := source.get_animation(source_name).duplicate()
		animation.loop_mode = Animation.LOOP_LINEAR if clip_name in _LOOPING else Animation.LOOP_NONE
		library.add_animation(clip_name, animation)
		donor.free()
	player.add_animation_library("", library)
	if player.has_animation("idle"):
		player.play("idle")
	return player
