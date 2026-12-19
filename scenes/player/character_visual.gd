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
	var existing := visual.get_node_or_null("HeldItem")
	if existing:
		existing.free()
	if def == null:
		return
	var hold := Node3D.new()
	hold.name = "HeldItem"
	var mesh := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = def.color
	mesh.material_override = mat
	if def.equip_slot == "firearm":
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.12, 0.42 if def.range_m > 20.0 else 0.28)
		mesh.mesh = box
		mesh.position = Vector3(0.22, 1.05, -0.18)
	elif def.equip_slot == "tool" or def.equip_slot == "melee":
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.08, 0.7 if def.height >= 4 else 0.5)
		mesh.mesh = box
		mesh.rotation_degrees = Vector3(70, 0, 0)
		mesh.position = Vector3(0.24, 0.95, -0.12)
	else:
		hold.free()
		return
	hold.add_child(mesh)
	visual.add_child(hold)
	_bind_held_to_hand(host, hold)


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


static func _bind_held_to_hand(host: Node3D, hold: Node3D) -> void:
	var skeleton := host.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var bone := skeleton.find_bone("RightHand")
	if bone < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "HeldAttach"
	attach.bone_name = "RightHand"
	skeleton.add_child(attach)
	hold.reparent(attach)
	hold.position = Vector3(0.02, 0.08, 0.02)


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
