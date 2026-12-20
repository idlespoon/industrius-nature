extends SceneTree

const BODY := "res://assets/quaternius_runtime/bodies/Regular_Male_FullBody.gltf"
const UAL := "res://assets/quaternius_runtime/ual2/UAL2.glb"
const HAIR := "res://assets/quaternius_runtime/hair/Male/Hair_SimpleParted.gltf"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	_inspect(BODY, "BODY")
	_inspect(UAL, "UAL2")
	_inspect(HAIR, "HAIR")
	quit()


func _inspect(path: String, label: String) -> void:
	print("INSPECT ", label, " ", path, " exists=", ResourceLoader.exists(path))
	if not ResourceLoader.exists(path):
		return
	var packed := load(path) as PackedScene
	if packed == null:
		print("LOAD_FAIL ", path)
		return
	var node := packed.instantiate()
	root.add_child(node)
	var skeletons := node.find_children("*", "Skeleton3D", true, false)
	print(label, "_SKELETONS ", skeletons.size())
	for skeleton_node in skeletons:
		var skeleton := skeleton_node as Skeleton3D
		print(label, "_BONES ", skeleton.get_bone_count())
		var hips := skeleton.find_bone("Hips")
		if hips < 0:
			hips = skeleton.find_bone("pelvis")
		if hips >= 0:
			print(label, "_HIPS ", skeleton.get_bone_name(hips), " ", skeleton.get_bone_global_rest(hips).origin)
		var names := PackedStringArray()
		for i in mini(skeleton.get_bone_count(), 12):
			names.append(skeleton.get_bone_name(i))
		print(label, "_BONE_HEAD ", ",".join(names))
		var all := PackedStringArray()
		for i in skeleton.get_bone_count():
			all.append(skeleton.get_bone_name(i))
		print(label, "_BONE_ALL ", ",".join(all))
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	print(label, "_MESHES ", meshes.size())
	for mesh_node in meshes:
		var mesh := mesh_node as MeshInstance3D
		var mats := PackedStringArray()
		if mesh.mesh:
			for surface in mesh.mesh.get_surface_count():
				var mat := mesh.get_active_material(surface)
				mats.append(mat.resource_name if mat else "<none>")
		print(label, "_MESH ", mesh.name, " surfaces=", mesh.mesh.get_surface_count() if mesh.mesh else 0, " mats=", ",".join(mats))
	var player := _find_player(node)
	if player:
		var clips := player.get_animation_list()
		print(label, "_CLIPS ", clips.size())
		for clip_name in clips:
			var anim := player.get_animation(clip_name)
			var root_motion := false
			if anim.get_track_count() > 0:
				var track_path := str(anim.track_get_path(0))
				root_motion = track_path.contains("root") or track_path.ends_with(":root")
			print(label, "_CLIP ", clip_name, " len=", snappedf(anim.length, 0.001), " loop=", anim.loop_mode, " tracks=", anim.get_track_count(), " path0=", anim.track_get_path(0) if anim.get_track_count() > 0 else "")
	node.queue_free()


func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found:
			return found
	return null
