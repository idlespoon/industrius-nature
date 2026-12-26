extends SceneTree

## Times the aiming ray in every direction from a few places, to find ground that answers slowly.
## Run: godot --headless --path . -s res://tests/aim_probe.gd -- --world galaxy


func _initialize() -> void:
	_run()


func _run() -> void:
	var world: Node = (load("res://scenes/world/valley.tscn") as PackedScene).instantiate()
	world.set_script(null)
	root.add_child(world)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.global_position = Vector3(-15, 3, 40)
	camera.current = true
	for terrain in world.find_children("*", "Terrain3D", true, false):
		terrain.set_camera(camera)
		print("terrain at %s, collision mode %s, layer %s" % [terrain.global_position, terrain.get("collision_mode"), terrain.get("collision_layer")])
	for i in 20:
		await physics_frame
	if not OS.has_environment("OPEN_EDGE"):
		for terrain in world.find_children("*", "Terrain3D", true, false):
			print("closed %d points" % load("res://game/ground_edge.gd").close(terrain))
	for shape: CollisionShape3D in world.find_children("*", "CollisionShape3D", true, false):
		var size := absf(shape.global_basis.determinant())
		if size < 0.00001 or not shape.global_position.is_finite() or shape.shape is HeightMapShape3D:
			print("odd shape %s, size %f, %s" % [shape.get_path(), size, shape.shape])
	var suspects := {}
	var spot := Vector3(-15, 3.1, 40)
	var view := camera.get_world_3d().direct_space_state
	for step in 72:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * step / 72.0)
		var full := _time(view, spot, dir, 0xffffffff, [])
		if full < 5000:
			continue
		# Halve the ray to see where the time goes.
		var line := "slow yaw %d: %.1f ms;" % [step * 5, full / 1000.0]
		for part in 10:
			line += " %.1f" % (_time(view, spot + dir * part * 10.0, dir, 0xffffffff, [], 10.0) / 1000.0)
		var without: Array[RID] = []
		for terrain in world.find_children("*", "Terrain3D", true, false):
			if terrain.has_method("get_collision_rid"):
				without.append(terrain.get_collision_rid())
			elif terrain.get("collision") != null and terrain.collision.has_method("get_rid"):
				without.append(terrain.collision.get_rid())
		line += "; without the ground %.1f ms" % (_time(view, spot, dir, 0xffffffff, without) / 1000.0)
		print(line)
	for from: Vector3 in [Vector3(-15, 3.1, 40), Vector3(17, 3.1, 40), Vector3(0, 2, 70), Vector3(-10, 3, 0), Vector3(0, 3, -120)]:
		camera.global_position = from
		for i in 6:
			await physics_frame
		var space := camera.get_world_3d().direct_space_state
		var worst := 0
		var slow := 0
		var bad := 0
		var where := ""
		for pitch in [-0.5, -0.15, 0.0, 0.2]:
			for step in 72:
				var dir := Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, TAU * step / 72.0)
				var began := Time.get_ticks_usec()
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 100.0, 0xffffffff))
				var took := Time.get_ticks_usec() - began
				if not hit.is_empty() and (not (hit.position as Vector3).is_finite() or not (hit.normal as Vector3).is_finite() or hit.normal == Vector3.ZERO):
					bad += 1
				if took > 5000:
					slow += 1
				if took > worst:
					worst = took
					where = "yaw %d pitch %.2f, hit %s at %s normal %s" % [step * 5, pitch, hit.get("collider"), hit.get("position"), hit.get("normal")]
		print("from %s: worst %.2f ms (%s), %d of 288 slow, %d bad answers" % [from, worst / 1000.0, where, slow, bad])
	quit()


func _time(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, mask: int, skip: Array[RID], reach := 100.0) -> int:
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * reach, mask)
	query.exclude = skip
	var began := Time.get_ticks_usec()
	space.intersect_ray(query)
	return Time.get_ticks_usec() - began
