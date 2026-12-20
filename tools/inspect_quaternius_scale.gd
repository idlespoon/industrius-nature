extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	for path in [
		"res://assets/quaternius_runtime/bodies/Regular_Male_FullBody.gltf",
		"res://assets/quaternius_runtime/bodies/Regular_Female_FullBody.gltf",
		"res://assets/quaternius_runtime/bodies/Teen_Male_FullBody.gltf",
		"res://assets/quaternius_runtime/bodies/Superhero_Male_FullBody.gltf",
	]:
		var node := (load(path) as PackedScene).instantiate() as Node3D
		root.add_child(node)
		await process_frame
		var aabb := AABB()
		var first := true
		for mesh_node in node.find_children("*", "MeshInstance3D", true, false):
			var mesh := mesh_node as MeshInstance3D
			var box := mesh.global_transform * mesh.get_aabb()
			aabb = box if first else aabb.merge(box)
			first = false
		var skeleton := node.find_child("Skeleton3D", true, false) as Skeleton3D
		print("SCALE ", path.get_file(), " aabb=", aabb, " skeleton_path=", node.get_path_to(skeleton), " head=", skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin)
		node.queue_free()
	quit()
