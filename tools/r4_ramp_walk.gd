extends SceneTree

const Movement = preload("res://net/movement.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world: Node3D = load("res://scenes/world/ramp_test.tscn").instantiate()
	root.add_child(world)
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(-4, 0.2, -3.1)
	world.add_child(player)
	player.set("_yaw", PI)
	player.set("_gait", Movement.GAIT_WALK)
	for _i in 8:
		await physics_frame
	var start_y := player.global_position.y
	var start_z := player.global_position.z
	var climbed := start_y
	for _step in 150:
		player.set("_wish", Vector2(0, -1))
		player.set("_yaw", PI)
		await physics_frame
		climbed = maxf(climbed, player.global_position.y)
	print("RAMP25 start_y=%.2f climbed=%.2f end=%s on_floor=%s" % [start_y, climbed, str(player.global_position), str(player.is_on_floor())])
	var ok := climbed > start_y + 0.6 and player.global_position.z > start_z + 1.0
	print("OK" if ok else "FAIL")
	quit(0 if ok else 1)
