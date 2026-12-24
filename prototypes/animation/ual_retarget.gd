extends RefCounted

## Bakes UAL clips onto a Kenney skeleton with global rest-pose correction.
## The production player controller is not referenced.

const UalBoneMap := preload("res://prototypes/animation/ual_bone_map.gd")
const SAMPLE_FPS := 30.0


static func find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := find_skeleton(child)
		if found:
			return found
	return null


static func find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := find_animation_player(child)
		if found:
			return found
	return null


static func skeleton_path(anim_root: Node, skeleton: Skeleton3D) -> NodePath:
	return anim_root.get_path_to(skeleton)


static func mapping_report(source: Skeleton3D, target: Skeleton3D) -> Dictionary:
	var mapped := 0
	var missing_source := PackedStringArray()
	var missing_target := PackedStringArray()
	for source_name in UalBoneMap.UAL_TO_KENNEY:
		var target_name := str(UalBoneMap.UAL_TO_KENNEY[source_name])
		var source_ok := source.find_bone(str(source_name)) >= 0
		var target_ok := target.find_bone(target_name) >= 0
		if source_ok and target_ok:
			mapped += 1
		if not source_ok:
			missing_source.append(str(source_name))
		if not target_ok:
			missing_target.append(target_name)
	var unmapped_source := PackedStringArray()
	for i in source.get_bone_count():
		var bone_name := source.get_bone_name(i)
		if not UalBoneMap.UAL_TO_KENNEY.has(bone_name):
			unmapped_source.append(bone_name)
	var unmapped_target := PackedStringArray()
	for i in target.get_bone_count():
		var bone_name := target.get_bone_name(i)
		if bone_name not in UalBoneMap.mapped_kenney_bones():
			unmapped_target.append(bone_name)
	return {
		"mapped": mapped,
		"missing_source": missing_source,
		"missing_target": missing_target,
		"unmapped_source": unmapped_source,
		"unmapped_target": unmapped_target,
	}


static func rest_report(source: Skeleton3D, target: Skeleton3D) -> Dictionary:
	var source_hips := source.find_bone("DEF-hips")
	var target_hips := target.find_bone("Hips")
	var source_head := source.find_bone("DEF-head")
	var target_head := target.find_bone("Head")
	var source_height := 0.0
	var target_height := 0.0
	var source_hips_y := 0.0
	var target_hips_y := 0.0
	if source_hips >= 0 and source_head >= 0:
		source_height = source.get_bone_global_rest(source_head).origin.distance_to(source.get_bone_global_rest(source_hips).origin)
		source_hips_y = source.get_bone_global_rest(source_hips).origin.y
	if target_hips >= 0 and target_head >= 0:
		target_height = target.get_bone_global_rest(target_head).origin.distance_to(target.get_bone_global_rest(target_hips).origin)
		target_hips_y = target.get_bone_global_rest(target_hips).origin.y
	return {
		"source_hips_global": source.get_bone_global_rest(source_hips).origin if source_hips >= 0 else Vector3.ZERO,
		"target_hips_global": target.get_bone_global_rest(target_hips).origin if target_hips >= 0 else Vector3.ZERO,
		"source_head_span": source_height,
		"target_head_span": target_height,
		"height_scale": (target_height / source_height) if source_height > 0.001 else 1.0,
		"hips_scale": (target_hips_y / source_hips_y) if source_hips_y > 0.001 else 1.0,
		"source_hips_rest_euler": source.get_bone_rest(source_hips).basis.get_euler() if source_hips >= 0 else Vector3.ZERO,
		"target_hips_rest_euler": target.get_bone_rest(target_hips).basis.get_euler() if target_hips >= 0 else Vector3.ZERO,
	}


static func bake_library(source_root: Node, target_root: Node, clip_names: PackedStringArray) -> AnimationLibrary:
	var source_skeleton := find_skeleton(source_root)
	var target_skeleton := find_skeleton(target_root)
	var source_player := find_animation_player(source_root)
	var library := AnimationLibrary.new()
	if source_skeleton == null or target_skeleton == null or source_player == null:
		return library
	var rest := rest_report(source_skeleton, target_skeleton)
	var height_scale := float(rest.hips_scale)
	var target_path := skeleton_path(target_root, target_skeleton)
	for clip_name in clip_names:
		if not source_player.has_animation(clip_name):
			continue
		var baked := _bake_clip(source_player, source_skeleton, target_skeleton, target_path, clip_name, height_scale)
		if baked:
			library.add_animation(clip_name, baked)
	_reset_pose(target_skeleton)
	return library


static func track_compatibility(library: AnimationLibrary, target_root: Node) -> Dictionary:
	var skeleton := find_skeleton(target_root)
	var resolved := 0
	var missing := PackedStringArray()
	if skeleton == null:
		return {"resolved": 0, "missing": PackedStringArray(["no skeleton"])}
	for clip_name in library.get_animation_list():
		var clip := library.get_animation(clip_name)
		for track_index in clip.get_track_count():
			var path := clip.track_get_path(track_index)
			var bone_name := str(path.get_concatenated_subnames())
			if skeleton.find_bone(bone_name) >= 0:
				resolved += 1
			else:
				missing.append("%s %s" % [clip_name, path])
	return {"resolved": resolved, "missing": missing}


static func _bake_clip(
	source_player: AnimationPlayer,
	source_skeleton: Skeleton3D,
	target_skeleton: Skeleton3D,
	target_path: NodePath,
	clip_name: String,
	height_scale: float
) -> Animation:
	var source_clip := source_player.get_animation(clip_name)
	if source_clip == null:
		return null
	var baked := Animation.new()
	baked.length = source_clip.length
	baked.loop_mode = Animation.LOOP_NONE if clip_name.begins_with("Jump") else source_clip.loop_mode
	var rotation_tracks := {}
	var hips_position_track := -1
	for source_name in UalBoneMap.UAL_TO_KENNEY:
		var target_name := str(UalBoneMap.UAL_TO_KENNEY[source_name])
		if source_skeleton.find_bone(str(source_name)) < 0 or target_skeleton.find_bone(target_name) < 0:
			continue
		var track := baked.add_track(Animation.TYPE_ROTATION_3D)
		baked.track_set_path(track, NodePath("%s:%s" % [target_path, target_name]))
		rotation_tracks[target_name] = track
		if target_name == "Hips":
			hips_position_track = baked.add_track(Animation.TYPE_POSITION_3D)
			baked.track_set_path(hips_position_track, NodePath("%s:%s" % [target_path, target_name]))
	source_player.play(clip_name)
	var step := 1.0 / SAMPLE_FPS
	var time := 0.0
	while time <= source_clip.length + 0.0001:
		var sample_time := minf(time, source_clip.length)
		source_player.seek(sample_time, true)
		source_player.advance(0.0)
		source_skeleton.force_update_all_bone_transforms()
		var local_poses := _retarget_pose(source_skeleton, target_skeleton, height_scale)
		for target_name in rotation_tracks:
			var pose: Transform3D = local_poses[target_name]
			baked.rotation_track_insert_key(int(rotation_tracks[target_name]), sample_time, pose.basis.get_rotation_quaternion())
			if target_name == "Hips" and hips_position_track >= 0:
				baked.position_track_insert_key(hips_position_track, sample_time, pose.origin)
		time += step
	source_player.stop()
	_reset_pose(source_skeleton)
	return baked


static func _retarget_pose(source: Skeleton3D, target: Skeleton3D, height_scale: float) -> Dictionary:
	var target_global := {}
	var local_poses := {}
	for i in target.get_bone_count():
		target_global[i] = target.get_bone_global_rest(i)
	var ordered := _mapped_target_indices(target)
	for target_index in ordered:
		var target_name := target.get_bone_name(target_index)
		var source_name := _source_name_for(target_name)
		var source_index := source.find_bone(source_name)
		var source_rest := source.get_bone_global_rest(source_index)
		var source_pose := source.get_bone_global_pose(source_index)
		var target_rest := target.get_bone_global_rest(target_index)
		var delta := source_pose.basis.get_rotation_quaternion() * source_rest.basis.get_rotation_quaternion().inverse()
		var pose_rotation := delta * target_rest.basis.get_rotation_quaternion()
		var parent := target.get_bone_parent(target_index)
		var parent_global := Transform3D.IDENTITY
		if parent >= 0:
			parent_global = target_global[parent]
		# Keep each bone on its parent. Only the pelvis receives scaled source translation.
		var pose_origin := parent_global * target.get_bone_rest(target_index).origin
		if target_name == "Hips":
			pose_origin = target_rest.origin + (source_pose.origin - source_rest.origin) * height_scale
		var global_pose := Transform3D(Basis(pose_rotation), pose_origin)
		target_global[target_index] = global_pose
		local_poses[target_name] = parent_global.affine_inverse() * global_pose
	return local_poses


static func _mapped_target_indices(target: Skeleton3D) -> Array[int]:
	var indices: Array[int] = []
	for i in target.get_bone_count():
		if target.get_bone_name(i) in UalBoneMap.mapped_kenney_bones():
			indices.append(i)
	indices.sort_custom(func(a: int, b: int) -> bool:
		return _bone_depth(target, a) < _bone_depth(target, b)
	)
	return indices


static func _bone_depth(skeleton: Skeleton3D, bone_index: int) -> int:
	var depth := 0
	var current := bone_index
	while current >= 0:
		current = skeleton.get_bone_parent(current)
		depth += 1
	return depth


static func _source_name_for(target_name: String) -> String:
	for source_name in UalBoneMap.UAL_TO_KENNEY:
		if str(UalBoneMap.UAL_TO_KENNEY[source_name]) == target_name:
			return str(source_name)
	return ""


static func _reset_pose(skeleton: Skeleton3D) -> void:
	for i in skeleton.get_bone_count():
		skeleton.reset_bone_pose(i)
