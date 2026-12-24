extends SceneTree

## Records idle player position variance on a flat floor.


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 1, 12)
	shape.shape = box
	floor_body.position = Vector3(0, -0.5, 0)
	floor_body.add_child(shape)
	world.add_child(floor_body)
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	player.position = Vector3(0, 0.05, 0)
	world.add_child(player)
	for _i in 20:
		await physics_frame
	var samples: Array[Vector3] = []
	for _j in 90:
		await physics_frame
		samples.append(player.global_position)
	var origin := samples[0]
	var max_d := 0.0
	var sum := Vector3.ZERO
	for p in samples:
		sum += p
		max_d = maxf(max_d, p.distance_to(origin))
	var mean := sum / float(samples.size())
	print("IDLE_SAMPLES=", samples.size())
	print("IDLE_MEAN=", mean)
	print("IDLE_MAX_DELTA=", max_d)
	print("IDLE_Y_SPAN=", _span_y(samples))
	quit(0)


func _span_y(samples: Array[Vector3]) -> float:
	var lo := INF
	var hi := -INF
	for p in samples:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	return hi - lo
