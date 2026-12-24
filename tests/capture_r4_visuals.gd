extends SceneTree

const CharacterVisual = preload("res://scenes/player/character_visual.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dir := ProjectSettings.globalize_path("res://docs/0_1_0a_r4")
	DirAccess.make_dir_recursive_absolute(dir)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 0.2, 12)
	shape.shape = box
	shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, 30, 0)
	world.add_child(light)
	var fill := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.5, 0.58)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.74, 0.76)
	fill.environment = env
	world.add_child(fill)
	var camera := Camera3D.new()
	world.add_child(camera)
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.05, 0)
	world.add_child(player)
	for _i in 18:
		await physics_frame
		await process_frame
	_lock_camera(player, camera)
	var hand := _hand(player)
	print("CAPTURE hand=", hand, " player=", player.global_position)
	for item_id in ["basic_firearm", "basic_melee", "primitive_axe", "primitive_pickaxe"]:
		CharacterVisual.attach_held(player, Items.catalog().get_def(item_id))
		for _j in 6:
			await process_frame
			_lock_camera(player, camera)
		hand = _hand(player)
		camera.look_at_from_position(hand + Vector3(0.85, 0.25, 1.15), hand)
		await _save(dir.path_join("%s.png" % item_id))
		camera.look_at_from_position(hand + Vector3(1.25, 0.08, 0.05), hand)
		await _save(dir.path_join("%s_side.png" % item_id))
		camera.look_at_from_position(Vector3(1.7, 1.25, 2.4), Vector3(0.1, 0.9, 0))
		await _save(dir.path_join("%s_full.png" % item_id))
	player.queue_free()
	quit(0)


func _lock_camera(player: Node3D, camera: Camera3D) -> void:
	var player_camera := player.find_child("Camera3D", true, false) as Camera3D
	if player_camera:
		player_camera.current = false
	camera.current = true


func _hand(player: Node3D) -> Vector3:
	var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return player.global_position + Vector3(0.3, 0.9, 0)
	skeleton.force_update_all_bone_transforms()
	var bone := skeleton.find_bone("hand_r")
	if bone < 0:
		return player.global_position + Vector3(0.3, 0.9, 0)
	return (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).origin


func _save(path: String) -> void:
	await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image:
		image.save_png(path)
		print("SAVED ", path)
