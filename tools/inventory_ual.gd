extends SceneTree

const BODY := "res://assets/quaternius_runtime/bodies/Regular_Male_FullBody.gltf"
const UAL1 := "res://assets/quaternius_runtime/ual1/UAL1.glb"
const UAL2 := "res://assets/quaternius_runtime/ual2/UAL2.glb"
const OUT := "res://tests/results/ual_inventory.txt"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var lines: PackedStringArray = []
	lines.append_array(_inspect_body())
	lines.append_array(_inspect_library(UAL1, "UAL1"))
	lines.append_array(_inspect_library(UAL2, "UAL2"))
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var file := FileAccess.open(OUT, FileAccess.WRITE)
	if file:
		file.store_string("\n".join(lines))
	for line in lines:
		print(line)
	quit()


func _inspect_body() -> PackedStringArray:
	var lines: PackedStringArray = ["BODY_START"]
	if not ResourceLoader.exists(BODY):
		lines.append("BODY_MISSING")
		return lines
	var packed := load(BODY) as PackedScene
	var node := packed.instantiate()
	root.add_child(node)
	var skeleton := node.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		lines.append("BODY_NO_SKELETON")
		node.queue_free()
		return lines
	lines.append("BODY_BONES %d" % skeleton.get_bone_count())
	lines.append("BODY_SCALE %s" % str(node.scale if node is Node3D else Vector3.ONE))
	var names := PackedStringArray()
	for i in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(i)
		var rest := skeleton.get_bone_rest(i)
		names.append("%s parent=%s rest_origin=%s rest_rot=%s" % [
			skeleton.get_bone_name(i),
			skeleton.get_bone_name(parent) if parent >= 0 else "-",
			str(rest.origin),
			str(rest.basis.get_euler()),
		])
	lines.append("BODY_ROOT %s" % skeleton.get_bone_name(0))
	var pelvis := skeleton.find_bone("pelvis")
	if pelvis >= 0:
		lines.append("BODY_PELVIS_REST %s" % str(skeleton.get_bone_global_rest(pelvis)))
	lines.append("BODY_BONE_LIST")
	lines.append_array(names)
	node.queue_free()
	return lines


func _inspect_library(path: String, label: String) -> PackedStringArray:
	var lines: PackedStringArray = ["LIB_START %s %s exists=%s" % [label, path, ResourceLoader.exists(path)]]
	if not ResourceLoader.exists(path):
		return lines
	var packed := load(path) as PackedScene
	if packed == null:
		lines.append("%s_LOAD_FAIL" % label)
		return lines
	var node := packed.instantiate()
	root.add_child(node)
	var skeleton := node.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton:
		lines.append("%s_BONES %d" % [label, skeleton.get_bone_count()])
		var names := PackedStringArray()
		for i in skeleton.get_bone_count():
			names.append(skeleton.get_bone_name(i))
		lines.append("%s_BONE_ALL %s" % [label, ",".join(names)])
		var pelvis := skeleton.find_bone("pelvis")
		if pelvis >= 0:
			lines.append("%s_PELVIS_REST %s" % [label, str(skeleton.get_bone_global_rest(pelvis))])
		lines.append("%s_ROOT %s" % [label, skeleton.get_bone_name(0) if skeleton.get_bone_count() > 0 else "-"])
	else:
		lines.append("%s_NO_SKELETON" % label)
	var player := _find_player(node)
	if player == null:
		lines.append("%s_NO_PLAYER" % label)
		node.queue_free()
		return lines
	var clips := player.get_animation_list()
	lines.append("%s_CLIPS %d" % [label, clips.size()])
	for clip_name in clips:
		var anim := player.get_animation(clip_name)
		var root_pos := false
		var max_root_delta := 0.0
		var track_bones := PackedStringArray()
		var missing_on_body := PackedStringArray()
		for track in anim.get_track_count():
			var path_str := str(anim.track_get_path(track))
			var bone := path_str.get_slice(":", 1)
			if not bone.is_empty() and not track_bones.has(bone):
				track_bones.append(bone)
			if bone == "root" and anim.track_get_type(track) == Animation.TYPE_POSITION_3D and anim.track_get_key_count(track) > 0:
				root_pos = true
				var first: Vector3 = anim.track_get_key_value(track, 0)
				for key in anim.track_get_key_count(track):
					var value: Vector3 = anim.track_get_key_value(track, key)
					max_root_delta = maxf(max_root_delta, first.distance_to(value))
		lines.append("%s_CLIP name=%s len=%.3f loop=%d tracks=%d bones=%d root_pos=%s root_delta=%.3f path0=%s" % [
			label,
			clip_name,
			anim.length,
			anim.loop_mode,
			anim.get_track_count(),
			track_bones.size(),
			str(root_pos),
			max_root_delta,
			str(anim.track_get_path(0)) if anim.get_track_count() > 0 else "",
		])
		if not missing_on_body.is_empty():
			lines.append("%s_MISSING %s %s" % [label, clip_name, ",".join(missing_on_body)])
	node.queue_free()
	return lines


func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found:
			return found
	return null
