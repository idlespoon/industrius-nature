extends SceneTree
## Prints the size of every model in the folders given: godot --headless --path . -s tools/scifi/sizes.gd -- <folder…>
func _initialize() -> void:
	await process_frame
	var Art = load("res://game/art.gd")
	var Models = load("res://game/world_models.gd")
	for folder in OS.get_cmdline_user_args():
		for file in ResourceLoader.list_directory(folder):
			if not file.get_extension() in ["gltf", "glb", "fbx"]:
				continue
			var host := Node3D.new()
			root.add_child(host)
			var model: Node3D = Art.place(host, folder.path_join(file))
			var box: AABB = Models.parent_aabb(model)
			print("SIZE %s/%s %.2f %.2f %.2f  low %.2f %.2f %.2f" % [folder.get_file(), file.get_basename(), box.size.x, box.size.y, box.size.z, box.position.x, box.position.y, box.position.z])
			host.free()
	quit()
