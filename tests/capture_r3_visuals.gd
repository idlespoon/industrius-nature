extends SceneTree

## Windowed visual capture for Build 0.1.0a.R3. Not used during normal play.

const CharacterVisual = preload("res://scenes/player/character_visual.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dir := ProjectSettings.globalize_path("res://docs/0_1_0a_r3")
	DirAccess.make_dir_recursive_absolute(dir)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var world := Node3D.new()
	root.add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40, 35, 0)
	world.add_child(light)
	var fill := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.5, 0.58)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.72, 0.75)
	fill.environment = env
	world.add_child(fill)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(12, 0.2, 12)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(floor_shape)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor_mesh.mesh = plane
	floor_body.add_child(floor_mesh)
	world.add_child(floor_body)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.current = true
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.05, 0)
	world.add_child(player)
	await process_frame
	await process_frame
	await process_frame
	print("PLAYER_SKELETON ", player.find_child("Skeleton3D", true, false) != null, " pos ", player.global_position)
	CharacterVisual.attach_held(player, Items.catalog().get_def("basic_melee"))
	player.set("locomotion", 0)
	camera.look_at_from_position(Vector3(1.8, 1.35, 2.6), Vector3(0, 0.95, 0))
	await _settle()
	await _save(dir.path_join("equipped_blade.png"))
	CharacterVisual.attach_held(player, Items.catalog().get_def("basic_firearm"))
	await _settle()
	await _save(dir.path_join("equipped_firearm.png"))
	CharacterVisual.attach_held(player, Items.catalog().get_def("primitive_axe"))
	await _settle()
	await _save(dir.path_join("equipped_axe.png"))
	CharacterVisual.attach_held(player, Items.catalog().get_def("primitive_pickaxe"))
	await _settle()
	await _save(dir.path_join("equipped_pickaxe.png"))
	camera.look_at_from_position(Vector3(1.15, 1.05, 0.15), Vector3(0.25, 0.95, 0.05))
	CharacterVisual.attach_held(player, Items.catalog().get_def("basic_melee"))
	await _settle()
	await _save(dir.path_join("equipped_blade_side.png"))
	CharacterVisual.attach_held(player, Items.catalog().get_def("basic_firearm"))
	await _settle()
	await _save(dir.path_join("equipped_firearm_side.png"))
	CharacterVisual.attach_held(player, Items.catalog().get_def("primitive_axe"))
	await _settle()
	await _save(dir.path_join("equipped_axe_side.png"))
	player.set_physics_process(false)
	player.set("locomotion", 5)
	player.set("stance", 1)
	if player.has_method("_apply_stance_shape"):
		player.call("_apply_stance_shape")
	var anim := player.find_child("AnimationPlayer", true, false) as AnimationPlayer
	CharacterVisual.play_locomotion(anim, 5)
	CharacterVisual.attach_held(player, Items.catalog().get_def("primitive_axe"))
	camera.look_at_from_position(Vector3(1.35, 0.85, 1.7), Vector3(0.1, 0.45, 0))
	for _i in 30:
		CharacterVisual.play_locomotion(anim, 5)
		await process_frame
	await _save(dir.path_join("equipped_axe_crouch.png"))
	player.queue_free()
	await process_frame
	var scavenger: CharacterBody3D = load("res://scenes/enemies/enemy.gd").new()
	scavenger.set("kind", 1)
	scavenger.position = Vector3(0, 0.05, 0)
	world.add_child(scavenger)
	await process_frame
	scavenger.call("_face", Vector3(0, 0, -1))
	scavenger.set("locomotion", 1)
	scavenger.set("state", "patrol")
	camera.look_at_from_position(Vector3(1.8, 1.5, -2.6), Vector3(0, 0.9, 0))
	await _settle()
	await _save(dir.path_join("npc_scavenger.png"))
	scavenger.queue_free()
	await process_frame
	var wildlife: CharacterBody3D = load("res://scenes/enemies/enemy.gd").new()
	wildlife.set("kind", 0)
	wildlife.position = Vector3(0, 0.05, 0)
	world.add_child(wildlife)
	await process_frame
	wildlife.call("_face", Vector3(0, 0, -1))
	camera.look_at_from_position(Vector3(0.15, 0.45, -1.35), Vector3(0, 0.28, 0))
	print("WILDLIFE_MESH ", wildlife.find_child("WildlifeBody", true, false) != null)
	await _settle()
	await _save(dir.path_join("npc_wildlife.png"))
	quit()


func _settle() -> void:
	for _i in 8:
		await process_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image:
		image.save_png(path)
		print("SAVED ", path)
