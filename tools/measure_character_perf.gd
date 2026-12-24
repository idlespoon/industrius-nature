extends SceneTree

const CharacterCatalog = preload("res://game/character_catalog.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_measure_scene("kenney_medium", "res://art/characters/character-medium.glb")
	for model_id in CharacterCatalog.model_ids():
		_measure_scene(model_id, CharacterCatalog.model_path(model_id))
	var host := Node3D.new()
	var visual := Node3D.new()
	visual.name = "Visual"
	host.add_child(visual)
	root.add_child(host)
	var started := Time.get_ticks_usec()
	var anim := CharacterVisual.rebuild(host, "regular_male", "dark", "male_simple_parted")
	var elapsed := Time.get_ticks_usec() - started
	print("SPAWN_US quaternius_regular_male ", elapsed, " anim=", anim != null)
	var kenney_started := Time.get_ticks_usec()
	var kenney := load("res://art/characters/character-medium.glb") as PackedScene
	if kenney:
		var node := kenney.instantiate()
		root.add_child(node)
		print("SPAWN_US kenney_medium_instantiate ", Time.get_ticks_usec() - kenney_started)
		node.free()
	host.free()
	quit()


func _measure_scene(label: String, path: String) -> void:
	if not ResourceLoader.exists(path):
		print("PERF_MISSING ", label, " ", path)
		return
	var packed := load(path) as PackedScene
	if packed == null:
		print("PERF_LOAD_FAIL ", label)
		return
	var node := packed.instantiate()
	root.add_child(node)
	var triangles := 0
	var surfaces := 0
	var meshes := node.find_children("*", "MeshInstance3D", true, false)
	for mesh_node in meshes:
		var mesh := mesh_node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			surfaces += 1
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if arrays.is_empty():
				continue
			if arrays[Mesh.ARRAY_INDEX] != null and arrays[Mesh.ARRAY_INDEX].size() > 0:
				triangles += int(arrays[Mesh.ARRAY_INDEX].size() / 3)
			elif arrays[Mesh.ARRAY_VERTEX] != null:
				triangles += int(arrays[Mesh.ARRAY_VERTEX].size() / 3)
	print("PERF ", label, " meshes=", meshes.size(), " surfaces=", surfaces, " triangles=", triangles)
	node.free()
