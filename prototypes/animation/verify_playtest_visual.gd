extends SceneTree

const CharacterVisual := preload("res://scenes/player/character_visual.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var host := Node3D.new()
	var visual := Node3D.new()
	visual.name = "Visual"
	host.add_child(visual)
	root.add_child(host)
	var anim := CharacterVisual.rebuild(host, "medium", "adventurer")
	await process_frame
	await process_frame
	if anim == null:
		print("VISUAL_FAIL no animation player")
		quit(1)
		return
	var tree := anim.get_parent().get_node_or_null("LocomotionTree") as AnimationTree
	if tree == null or not tree.active:
		print("VISUAL_FAIL locomotion tree missing")
		quit(1)
		return
	CharacterVisual.play_locomotion(anim, 1)
	for _i in 8:
		await process_frame
	var skeleton := anim.get_parent().find_child("Skeleton3D", true, false) as Skeleton3D
	skeleton.force_update_all_bone_transforms()
	var hips := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	var playback := tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	print("VISUAL_JOG state=", playback.get_current_node() if playback else "none", " hips=", hips, " head=", head, " tree=", tree.active)
	if head.y <= hips.y or hips.y < 0.4:
		print("VISUAL_FAIL jog pose")
		quit(1)
		return
	CharacterVisual.play_locomotion(anim, 5)
	for _j in 12:
		await process_frame
	skeleton.force_update_all_bone_transforms()
	var crouch_hips := skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin
	print("VISUAL_CROUCH state=", playback.get_current_node() if playback else "none", " hips=", crouch_hips)
	if crouch_hips.y > 0.85:
		print("VISUAL_FAIL crouch did not lower hips")
		quit(1)
		return
	print("VISUAL_OK")
	quit(0)
