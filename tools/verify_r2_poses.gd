extends SceneTree

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const Movement = preload("res://net/movement.gd")
const Items = preload("res://items/items.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Node3D.new()
	var visual := Node3D.new()
	visual.name = "Visual"
	host.add_child(visual)
	root.add_child(host)
	var anim := CharacterVisual.rebuild(host, "regular_male", "dark", "none")
	var tree := host.get_node_or_null("Visual/Model/LocomotionTree") as AnimationTree
	var skeleton := host.find_child("Skeleton3D", true, false) as Skeleton3D
	if anim == null or tree == null or skeleton == null:
		print("POSE_FAIL missing visual")
		quit(1)
		return
	var idle := await _sample(anim, tree, skeleton, Movement.LOCO_IDLE, ["Locomotion"])
	var crouch := await _sample(anim, tree, skeleton, Movement.LOCO_CROUCH, ["Crouch"])
	var prone := await _sample(anim, tree, skeleton, Movement.LOCO_PRONE, ["Crawl"])
	print("POSE idle hips=%.3f head=%.3f state=%s" % [idle.hips, idle.head, idle.state])
	print("POSE crouch hips=%.3f head=%.3f state=%s" % [crouch.hips, crouch.head, crouch.state])
	print("POSE prone hips=%.3f head=%.3f state=%s" % [prone.hips, prone.head, prone.state])
	var failed := false
	if idle.head <= idle.hips or idle.hips < 0.4:
		print("POSE_FAIL idle collapsed")
		failed = true
	if crouch.state != "Crouch" or crouch.hips >= idle.hips - 0.12:
		print("POSE_FAIL crouch did not lower hips")
		failed = true
	if prone.state != "Crawl" or prone.hips >= crouch.hips - 0.08:
		print("POSE_FAIL prone did not lower hips")
		failed = true
	var arm := skeleton.find_bone("upperarm_l")
	skeleton.force_update_all_bone_transforms()
	var rest := skeleton.get_bone_global_rest(arm).basis.get_rotation_quaternion()
	CharacterVisual.play_locomotion(anim, Movement.LOCO_IDLE)
	await process_frame
	await process_frame
	skeleton.force_update_all_bone_transforms()
	var posed := skeleton.get_bone_global_pose(arm).basis.get_rotation_quaternion()
	print("POSE idle_arm_delta=%.3f" % rest.angle_to(posed))
	if rest.angle_to(posed) < 0.05:
		print("POSE_FAIL idle looks like rest pose")
		failed = true
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	await process_frame
	var right := player.find_child("AttachRight", true, false) as BoneAttachment3D
	for item_id in ["basic_melee", "basic_firearm", "primitive_axe", "primitive_pickaxe"]:
		var def: ItemDef = Items.catalog().get_def(item_id)
		CharacterVisual.attach_held(player, def)
		var held := player.find_child("HeldItem", true, false) as Node3D
		if held == null or right == null:
			print("POSE_FAIL %s missing held item" % item_id)
			failed = true
			continue
		var mesh_point := _held_mesh_point(held)
		var dist := mesh_point.distance_to(right.global_position)
		print("HOLD %s mesh_dist=%.3f scale=%.3f" % [item_id, dist, held.global_transform.basis.get_scale().x])
		if dist > 0.45:
			print("POSE_FAIL %s floated from the hand" % item_id)
			failed = true
	player.free()
	host.free()
	print("POSE_OK" if not failed else "POSE_FAIL")
	quit(0 if not failed else 1)


func _held_mesh_point(held: Node3D) -> Vector3:
	var closest := held.global_position
	var best := INF
	var meshes: Array[Node] = held.find_children("*", "MeshInstance3D", true, false)
	if held is MeshInstance3D:
		meshes.append(held)
	var hand := held.get_parent() as Node3D
	var target := hand.global_position if hand else held.global_position
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		var point := box.get_center()
		var dist := point.distance_to(target)
		if dist < best:
			best = dist
			closest = point
	return closest


func _sample(anim: AnimationPlayer, tree: AnimationTree, skeleton: Skeleton3D, locomotion: int, allowed: Array) -> Dictionary:
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	for _i in 180:
		CharacterVisual.play_locomotion(anim, locomotion)
		await process_frame
		if playback and playback.get_current_node() in allowed and playback.get_fading_from_node().is_empty():
			break
	skeleton.force_update_all_bone_transforms()
	var hips := skeleton.find_bone("pelvis")
	var head := skeleton.find_bone("Head")
	return {
		"state": playback.get_current_node() if playback else "none",
		"hips": skeleton.get_bone_global_pose(hips).origin.y,
		"head": skeleton.get_bone_global_pose(head).origin.y,
	}
