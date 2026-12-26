extends SceneTree

## Prints a map of a site for laying out race courses: "#" is in the way of a car, a digit is how many tens of
## metres high something above stands. One letter is 4 m. Run: godot --headless --path . -s res://tools/site_map.gd -- <site>

const Galaxy = preload("res://game/galaxy.gd")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var site := OS.get_cmdline_user_args()[0]
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 90:
		await physics_frame
	var base: Vector3 = Galaxy.SITES[site].at
	var space := world.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 1.4, 4.0)
	for high in [false, true]:
		print("MAP     x from -120" if not high else "MAP high")
		for z in range(-120, 121, 4):
			var line := ""
			for x in range(-120, 121, 4):
				var y: float = world.ground_height(site, base.x + x, base.z + z)
				if high:
					var from := base + Vector3(x, 199, z)
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 260.0, 1))
					var tall := 0 if hit.is_empty() else int((hit.position.y - base.y) / 10.0)
					line += "." if tall <= 0 else char(48 + tall if tall < 10 else 55 + tall)
				else:
					var query := PhysicsShapeQueryParameters3D.new()
					query.shape = box
					query.transform.origin = base + Vector3(x, y - base.y + 1.6, z)
					query.collision_mask = 1
					line += "." if space.intersect_shape(query, 1).is_empty() else "#"
			print("MAP %4d %s" % [z, line])
	quit()
