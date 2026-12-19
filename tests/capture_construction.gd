extends SceneTree

## Windowed capture of a completed industrial outpost.

class Actor extends Node3D:
	var owner_peer_id := 2
	var character_id := "alpha"
	var inventory := InventoryGrid.new()
	var level := 1
	func _push_inventory() -> void:
		pass
	func _mark_persist_dirty() -> void:
		pass
	func server_add_xp(_amount: int) -> void:
		pass
	func show_build_message(_message: String) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world: Node3D = load("res://scenes/world/test_range.tscn").instantiate()
	root.add_child(world)
	await process_frame
	await process_frame
	var actor := Actor.new()
	actor.add_to_group("player")
	world.add_child(actor)
	actor.inventory.setup(8, 10, "player_alpha")
	for entry in [
		["wood_plank", 10], ["wood_plank", 10], ["wood_plank", 10], ["wood_plank", 10], ["wood_plank", 10],
		["wood_plank", 10], ["wood_plank", 10], ["wood_plank", 10],
		["fastener", 20], ["stone_brick", 8], ["iron_plate", 4], ["machine_frame", 1],
	]:
		actor.inventory.add_or_stack(Items.catalog().make_instance(str(entry[0]), int(entry[1])))
	var construction: Node = root.get_node("Construction")
	var plan := [
		["wood_foundation", Vector3(0.0, 0.1, -10.0)],
		["wood_foundation", Vector3(2.1, 0.1, -10.0)],
		["wood_foundation", Vector3(0.0, 0.1, -12.1)],
		["wood_foundation", Vector3(2.1, 0.1, -12.1)],
		["doorway_frame", Vector3(0.0, 0.2, -8.8)],
		["wood_wall", Vector3(2.0, 0.2, -8.8)],
		["wood_wall", Vector3(-1.2, 0.2, -10.0)],
		["wood_wall", Vector3(3.2, 0.2, -10.0)],
		["wood_wall", Vector3(0.0, 0.2, -13.2)],
		["wood_wall", Vector3(2.0, 0.2, -13.2)],
		["wood_wall", Vector3(-1.2, 0.2, -12.0)],
		["wood_wall", Vector3(3.2, 0.2, -12.0)],
		["wood_door", Vector3(0.0, 1.2, -9.0)],
		["flat_roof", Vector3(0.0, 2.4, -9.0)],
		["flat_roof", Vector3(2.0, 2.4, -9.0)],
		["flat_roof", Vector3(0.0, 2.4, -12.0)],
		["flat_roof", Vector3(2.0, 2.4, -12.0)],
		["storage_crate", Vector3(0.0, 0.3, -10.0)],
		["furnace_install", Vector3(2.0, 0.3, -10.0)],
		["workbench_install", Vector3(0.0, 0.3, -12.0)],
		["fabricator_install", Vector3(2.0, 0.3, -12.0)],
	]
	var step := 0
	for entry in plan:
		step += 1
		var aim: Vector3 = entry[1]
		actor.global_position = Vector3(aim.x, 0.15, aim.z + 1.3)
		construction.request_place_local(2, str(entry[0]), aim, 0.0, "shot-%d" % step)
	var overview := world.get_node_or_null("OverviewCamera") as Camera3D
	if overview:
		overview.current = false
	var camera := Camera3D.new()
	camera.name = "CaptureCamera"
	world.add_child(camera)
	camera.global_position = Vector3(6.2, 3.6, -5.4)
	camera.look_at(Vector3(1.0, 1.2, -10.6))
	camera.current = true
	for _i in 8:
		await process_frame
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var image := root.get_viewport().get_texture().get_image()
	var path := results.path_join("construction_outpost.png")
	image.save_png(path)
	camera.global_position = Vector3(0.0, 1.7, -6.0)
	camera.look_at(Vector3(0.0, 1.2, -9.0))
	for _j in 6:
		await process_frame
	var image2 := root.get_viewport().get_texture().get_image()
	image2.save_png(results.path_join("construction_door.png"))
	print("OK ", path)
	quit()
