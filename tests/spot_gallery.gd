extends SceneTree

## Takes a picture of every quest place without a server. SITE picks one world, OUT is the picture folder.
##   SITE=cinder OUT=C:/pictures godot --path . -s tests/spot_gallery.gd

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var story: GDScript = load("res://game/quests/story.gd")
	var journal := root.get_node("Journal")
	var out := OS.get_environment("OUT")
	DirAccess.make_dir_recursive_absolute(out)
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 30:
		await process_frame
	var camera := Camera3D.new()
	camera.fov = 65.0
	current_scene.add_child(camera)
	camera.make_current()
	var wanted := OS.get_environment("SITE")
	var view: Node = current_scene.get_node_or_null("SpaceView")
	if view != null:
		view.set_process(false)
		view._enter(wanted)
	var list: Array = journal.spots.keys().filter(func(id: String) -> bool: return str(story.SPOTS[id].site) == wanted)
	var targets := []
	for id: String in list:
		targets.append([id, journal.spots[id]])
	for id: String in story.NPCS:
		if str(story.NPCS[id].site) == wanted:
			targets.append([id, get_nodes_in_group("town_npc").filter(func(n: Node) -> bool: return n.npc_id == id)[0]])
	for target: Array in targets:
		var node: Node3D = target[1]
		var kind := str(story.SPOTS.get(target[0], {}).get("kind", "npc"))
		var far: float = {"echo": 3.5, "shard": 4.0, "relay": 14.0, "landmark": 1.0, "npc": 4.5, "salvage": 8.0, "lamp": 11.0}.get(kind, 7.0)
		if story.SPOTS.get(target[0], {}).has("look") and kind == "landmark":
			far = 24.0
			kind = "sunken"
		var face := node.global_basis.z * (-1.0 if kind == "npc" else 1.0)
		var from := node.global_position + face * far + node.global_basis.x * far * 0.35 + Vector3(0, 1.7, 0)
		var ground: float = current_scene.ground_height(wanted, from.x, from.z) if wanted != "industria" else node.global_position.y
		if node.global_position.y > ground - 6.0:
			from.y = maxf(from.y, ground + 1.2)
		camera.global_position = from
		camera.look_at(node.global_position + (Vector3(face.x, 1.0, face.z) * -9.0 if kind == "landmark" else Vector3(0, 0.6 if kind in ["echo", "cache"] else 1.2, 0)))
		for i in 45:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, target[0]], 0.85)
	quit()
