extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world: Node3D = load("res://scenes/world/ramp_test.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	await physics_frame
	for ramp_name in ["Ramp15", "Ramp25", "Ramp35", "Ramp45", "Ramp55"]:
		await _climb(world, ramp_name)
	world.free()
	quit(0)


func _climb(world: Node3D, ramp_name: String) -> void:
	var ramp := world.get_node(ramp_name) as Node3D
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = ramp.global_position + Vector3(0.0, 0.3, -3.2)
	world.add_child(player)
	for _i in 12:
		await physics_frame
	var start := player.global_position
	for _j in 70:
		player.set("_wish", Vector2(0, 1))
		player.set("_yaw", 0.0)
		await physics_frame
	print(ramp_name, " start=", start, " end=", player.global_position, " climbed=", player.global_position.y - start.y, " floor=", player.is_on_floor())
	player.queue_free()
	await physics_frame
