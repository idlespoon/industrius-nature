extends SceneTree

const UalBoneMap := preload("res://prototypes/animation/ual_bone_map.gd")
const Retarget := preload("res://prototypes/animation/ual_retarget.gd")

const KENNEY_PATH := "res://art/characters/character-medium.glb"
const UAL_PATH := "res://prototypes/animation/local_assets/AnimationLibrary_Godot_Standard.glb"
const KENNEY_IDLE := "res://art/characters/idle.glb"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	print("RETARGET_CHECK_START")
	var failures := 0
	var kenney := _instantiate(KENNEY_PATH)
	var ual := _instantiate(UAL_PATH)
	var kenney_idle := _instantiate(KENNEY_IDLE)
	if kenney == null or ual == null:
		print("RETARGET_CHECK_FAIL missing source scene")
		quit(1)
		return
	var target := Retarget.find_skeleton(kenney)
	var source := Retarget.find_skeleton(ual)
	var source_player := Retarget.find_animation_player(ual)
	if target == null or source == null or source_player == null:
		print("RETARGET_CHECK_FAIL missing skeleton or animation player")
		quit(1)
		return
	print("KENNEY_BONES ", target.get_bone_count())
	print("UAL_BONES ", source.get_bone_count())
	print("UAL_CLIPS ", source_player.get_animation_list().size())
	var mapping := Retarget.mapping_report(source, target)
	print("MAPPED ", mapping.mapped)
	print("MISSING_SOURCE ", ",".join(mapping.missing_source))
	print("MISSING_TARGET ", ",".join(mapping.missing_target))
	print("UNMAPPED_SOURCE ", ",".join(mapping.unmapped_source))
	print("UNMAPPED_TARGET ", ",".join(mapping.unmapped_target))
	if int(mapping.mapped) != UalBoneMap.UAL_TO_KENNEY.size() or not mapping.missing_source.is_empty() or not mapping.missing_target.is_empty():
		failures += 1
		print("CHECK_FAIL bone map")
	else:
		print("CHECK_OK bone map")
	var rest := Retarget.rest_report(source, target)
	print("REST_SOURCE_HIPS ", rest.source_hips_global)
	print("REST_TARGET_HIPS ", rest.target_hips_global)
	print("REST_SOURCE_SPAN ", rest.source_head_span)
	print("REST_TARGET_SPAN ", rest.target_head_span)
	print("REST_HEIGHT_SCALE ", rest.height_scale)
	print("REST_HIPS_SCALE ", rest.hips_scale)
	print("REST_SOURCE_HIPS_EULER ", rest.source_hips_rest_euler)
	print("REST_TARGET_HIPS_EULER ", rest.target_hips_rest_euler)
	if float(rest.source_head_span) <= 0.1 or float(rest.target_head_span) <= 0.1:
		failures += 1
		print("CHECK_FAIL rest span")
	else:
		print("CHECK_OK rest span")
	if kenney_idle:
		var idle_player := Retarget.find_animation_player(kenney_idle)
		if idle_player and idle_player.has_animation("Idle"):
			var idle := idle_player.get_animation("Idle")
			print("KENNEY_IDLE_TRACKS ", idle.get_track_count())
			if idle.get_track_count() > 0:
				print("KENNEY_IDLE_TRACK0 ", idle.track_get_path(0))
		else:
			print("KENNEY_IDLE_MISSING")
	for required in UalBoneMap.REQUIRED_UAL:
		if source_player.has_animation(required):
			print("CLIP_PRESENT ", required)
		else:
			failures += 1
			print("CHECK_FAIL missing clip ", required)
	var names := source_player.get_animation_list()
	for needle in UalBoneMap.MISSING_SEARCH:
		var hits := PackedStringArray()
		for clip_name in names:
			if str(clip_name).to_lower().contains(needle):
				hits.append(str(clip_name))
		print("MISSING_SEARCH ", needle, " hits=", ",".join(hits))
	var clip_names := PackedStringArray(UalBoneMap.PROTOTYPE_CLIPS.values())
	var library := Retarget.bake_library(ual, kenney, clip_names)
	print("BAKED_CLIPS ", ",".join(library.get_animation_list()))
	for required in UalBoneMap.REQUIRED_UAL:
		if library.has_animation(required):
			var baked := library.get_animation(required)
			print("BAKED ", required, " tracks=", baked.get_track_count(), " length=", baked.length, " loop=", baked.loop_mode)
		else:
			failures += 1
			print("CHECK_FAIL bake ", required)
	var tracks := Retarget.track_compatibility(library, kenney)
	print("TRACKS_RESOLVED ", tracks.resolved)
	print("TRACKS_MISSING ", tracks.missing.size())
	if int(tracks.resolved) <= 0 or not tracks.missing.is_empty():
		failures += 1
		print("CHECK_FAIL track compatibility")
	else:
		print("CHECK_OK track compatibility")
	failures += _check_baked_pose(kenney, library, "Idle", 0.2, 0.9, 2.8, 0.05)
	failures += _check_baked_pose(kenney, library, "Crouch_Idle", 0.4, 0.45, 1.7, -0.02)
	print("RETARGET_CHECK_FAILURES ", failures)
	print("RETARGET_CHECK_END")
	quit(0 if failures == 0 else 1)


func _check_baked_pose(target_root: Node, library: AnimationLibrary, clip_name: String, time: float, min_hips: float, max_head: float, min_foot: float) -> int:
	var skeleton := Retarget.find_skeleton(target_root)
	var player := target_root.get_node_or_null("RetargetCheckPlayer") as AnimationPlayer
	if player == null:
		player = AnimationPlayer.new()
		player.name = "RetargetCheckPlayer"
		target_root.add_child(player)
		player.add_animation_library("ual", library)
	player.play("ual/" + clip_name)
	player.seek(time, true)
	player.advance(0.0)
	skeleton.force_update_all_bone_transforms()
	var hips := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	var left_foot := skeleton.get_bone_global_pose(skeleton.find_bone("LeftFoot")).origin
	var right_foot := skeleton.get_bone_global_pose(skeleton.find_bone("RightFoot")).origin
	print("POSE_CHECK ", clip_name, " hips=", hips, " head=", head, " left_foot=", left_foot, " right_foot=", right_foot)
	if hips.y < min_hips or head.y > max_head or head.y <= hips.y or left_foot.y < min_foot or right_foot.y < min_foot:
		print("CHECK_FAIL pose ", clip_name)
		return 1
	print("CHECK_OK pose ", clip_name)
	return 0


func _instantiate(path: String) -> Node:
	if not ResourceLoader.exists(path):
		print("MISSING_RESOURCE ", path)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		print("LOAD_FAIL ", path)
		return null
	var node := packed.instantiate()
	root.add_child(node)
	return node
