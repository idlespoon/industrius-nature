extends SceneTree

## Buildings moved between versions. Nobody who left the game where one stands now may come back inside it, and
## neither may a parked vehicle or something a player built. Run with tests/headless.sh.

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		failed += 1


func _initialize() -> void:
	await process_frame
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	await create_timer(16.0).timeout
	var world: Node3D = current_scene
	var spawner: Node = world.get_node("Spawner")
	var solids: Node = world.get_node("Outpost/SkylineSolids")
	var space := world.get_world_3d().direct_space_state
	_check(solids.get_child_count() > 5, "the valley's new buildings are solid on the server")
	var inside := 0
	var stuck := []
	var far := 0.0
	for body: Node3D in solids.get_children():
		for x in range(-10, 11, 2):
			for z in range(-10, 11, 2):
				var at := body.global_position + Vector3(x, 0, z)
				var ground := 0.0
				var terrain: Node = world.get_node_or_null("Terrain3D")
				if terrain != null and not is_nan(terrain.data.get_height(at)):
					ground = terrain.data.get_height(at)
				at.y = ground + 0.1
				if spawner._fits(space, at):
					continue
				inside += 1
				var out: Vector3 = spawner.out_of_walls(at)
				far = maxf(far, out.distance_to(at))
				if not spawner._fits(space, out):
					stuck.append([body.name, at])
	_check(inside > 50 and stuck.is_empty(), "%d places inside buildings all lead out, at most %.1f m away; stuck: %s" % [inside, far, stuck.slice(0, 4)])
	var open := Vector3(0, 0, 100)
	_check(spawner.out_of_walls(open) == open or not spawner._fits(space, open), "somebody on open ground stays where they were")
	var vehicles: Node = root.get_node("Vehicles")
	for vehicle: Node3D in vehicles.all():
		if vehicle.global_position.x > 200.0:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = BoxShape3D.new()
		query.shape.size = (vehicle.def.body as Vector3) * 0.8
		query.collision_mask = 1
		query.exclude = [(vehicle as CollisionObject3D).get_rid()]
		query.transform = Transform3D(vehicle.global_basis.orthonormalized(), vehicle.global_position + Vector3.UP * ((vehicle.def.body as Vector3).y * 0.5 + 0.5))
		_check(space.intersect_shape(query, 1).is_empty(), "%s in the valley stands free at %s" % [vehicle.name, vehicle.global_position])
	for piece: Node3D in get_nodes_in_group("building"):
		if piece.global_position.y < 300.0:
			var near := solids.get_children().filter(func(body: Node3D) -> bool: return body.global_position.distance_to(piece.global_position) < 14.0)
			_check(near.is_empty(), "%s was built away from the moved buildings" % piece.name)
	print("TEST DONE" if failed == 0 else "TEST DONE with %d failures" % failed)
	quit()
