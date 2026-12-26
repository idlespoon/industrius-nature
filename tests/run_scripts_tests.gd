extends SceneTree

## Loads every script of the game, because two changes that fit together line by line can still break a script.


func _initialize() -> void:
	await process_frame
	var bad := 0
	var seen := 0
	var folders := ["res://game", "res://net", "res://scenes", "res://tools"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for sub in DirAccess.get_directories_at(folder):
			folders.append(folder.path_join(sub))
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			seen += 1
			var script: Variant = load(folder.path_join(file))
			if script == null or not (script as GDScript).can_instantiate() and not (script as GDScript).is_abstract():
				bad += 1
				print("FAIL %s does not load" % folder.path_join(file))
	print("%s run_scripts_tests checks=%d failed=%d" % ["OK" if bad == 0 else "FAIL", seen, bad])
	quit(1 if bad else 0)
