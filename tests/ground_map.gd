extends "res://tests/run_course_tests.gd"

## Prints where a vehicle can stand on a site: . is free, # is blocked. Env MAP_SITE and MAP_BOX (x0,z0,x1,z1), MAP_STEP metres a letter, MAP_RADIUS how wide the walker is.


func _world_path() -> String:
	return "res://scenes/world/galaxy.tscn"


func _initialize() -> void:
	_map()


func _map() -> void:
	await process_frame
	var world: Node3D = load(_world_path()).instantiate()
	root.add_child(world)
	for i in 60:
		await physics_frame
	var site := OS.get_environment("MAP_SITE")
	var box := OS.get_environment("MAP_BOX").split_floats(",")
	var base: Vector3 = load("res://game/galaxy.gd").SITES[site].at
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = CylinderShape3D.new()
	var step := maxf(0.5, float(OS.get_environment("MAP_STEP")) if OS.has_environment("MAP_STEP") else 3.0)
	shape.shape.radius = float(OS.get_environment("MAP_RADIUS")) if OS.has_environment("MAP_RADIUS") else 2.4
	shape.shape.height = 1.4
	shape.collision_mask = 1
	print("MAP x from %d, %.1f m a letter" % [box[0], step])
	var z := box[1]
	while z <= box[3]:
		var line := ""
		var x := box[0]
		while x <= box[2]:
			var at := base + Vector3(x, 0, z)
			at.y = world.ground_height(site, at.x, at.z) + 1.7
			shape.transform.origin = at
			line += "." if world.get_world_3d().direct_space_state.intersect_shape(shape, 1).is_empty() else "#"
			x += step
		print("MAP %5d  %s" % [z, line])
		z += step
	quit()
