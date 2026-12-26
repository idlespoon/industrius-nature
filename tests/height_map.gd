extends SceneTree

## Prints the height of what one stands on, in metres, and ** where a person does not fit. MAP_BOX x0,z0,x1,z1 around
## the middle of MAP_SITE, MAP_STEP metres a number.


func _initialize() -> void:
	_map()


func _map() -> void:
	await process_frame
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	for i in 60:
		await physics_frame
	var space := world.get_world_3d().direct_space_state
	for one: String in OS.get_environment("MAPS").split(";"):
		var site := one.get_slice(":", 0)
		var box := one.get_slice(":", 1).split_floats(",")
		var step := box[4]
		var base: Vector3 = load("res://game/galaxy.gd").SITES[site].at
		var head := "MAP %s\n      " % site
		var x := box[0]
		while x <= box[2]:
			head += "%4d" % x
			x += step
		print(head)
		var z := box[1]
		while z <= box[3]:
			var line := "%5d " % z
			x = box[0]
			while x <= box[2]:
				var at := base + Vector3(x, 0, z)
				var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 60, 0), at - Vector3(0, 30, 0), 1))
				if down.is_empty():
					line += "  --"
				else:
					var body := PhysicsShapeQueryParameters3D.new()
					body.shape = CapsuleShape3D.new()
					body.shape.radius = 0.6
					body.shape.height = 1.7
					body.collision_mask = 1
					body.transform.origin = down.position + Vector3(0, 1.4, 0)
					line += "%4d" % roundi(down.position.y - base.y) if str(down.collider.name) in ["Ground", "Terrain3D", "Terrain", "@StaticBody3D@2"] else "%3d%s" % [roundi(down.position.y - base.y), str(down.collider.name).left(1).to_lower()]
				x += step
			print(line)
			z += step
	quit()
