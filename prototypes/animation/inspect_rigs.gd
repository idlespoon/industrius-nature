extends SceneTree

## Prints Kenney medium and local UAL rest poses, bone parents, and clip tracks.
## Raw UAL files stay in the gitignored local_assets folder.


func _init() -> void:
	print("INSPECT_START")
	_inspect_scene("res://art/characters/character-medium.glb", "KENNEY")
	_inspect_scene("res://prototypes/animation/local_assets/AnimationLibrary_Godot_Standard.glb", "UAL")
	print("INSPECT_END")
	quit()


func _inspect_scene(path: String, label: String) -> void:
	print("RIG ", label, " ", path)
	if not ResourceLoader.exists(path):
		print("RIG_MISSING ", path)
		return
	var packed := load(path) as PackedScene
	if packed == null:
		print("RIG_LOAD_FAIL ", path)
		return
	var node := packed.instantiate()
	root.add_child(node)
	var skeleton := _find_skeleton(node)
	if skeleton == null:
		print("RIG_NO_SKELETON ", label)
	else:
		print("BONE_COUNT ", label, " ", skeleton.get_bone_count())
		for i in skeleton.get_bone_count():
			var rest := skeleton.get_bone_rest(i)
			var pose := skeleton.get_bone_pose(i)
			print(
				"BONE ", label, " ", i, " ", skeleton.get_bone_name(i),
				" parent=", skeleton.get_bone_parent(i),
				" rest_origin=", rest.origin,
				" rest_euler=", rest.basis.get_euler(),
				" pose_origin=", pose.origin,
				" pose_euler=", pose.basis.get_euler()
			)
	var anim := _find_anim(node)
	if anim == null:
		print("ANIM_NONE ", label)
	else:
		var names := anim.get_animation_list()
		print("ANIM_COUNT ", label, " ", names.size())
		print("ANIM_NAMES ", label, " ", ",".join(names))
		for clip_name in ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Crouch_Idle", "Crouch_Fwd", "A_TPose"]:
			if not anim.has_animation(clip_name):
				print("CLIP_MISSING ", label, " ", clip_name)
				continue
			var clip := anim.get_animation(clip_name)
			print("CLIP ", label, " ", clip_name, " length=", clip.length, " tracks=", clip.get_track_count(), " loop=", clip.loop_mode)
			var shown := mini(clip.get_track_count(), 8)
			for t in shown:
				print("TRACK ", label, " ", clip_name, " ", clip.track_get_path(t), " type=", clip.track_get_type(t), " keys=", clip.track_get_key_count(t))
	node.queue_free()


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


func _find_anim(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_anim(child)
		if found:
			return found
	return null
