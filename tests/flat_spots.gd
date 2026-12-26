extends SceneTree

## Prints the flattest free circles of a world: SITES="cinder:14,rustfall:12" (site:radius), nearest the class's yard first.


func _initialize() -> void:
	_find()


func _find() -> void:
	await process_frame
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	for i in 60:
		await physics_frame
	var Galaxy: GDScript = load("res://game/galaxy.gd")
	var Data: GDScript = load("res://game/quests/origins.gd")
	var Story: GDScript = load("res://game/quests/story.gd")
	var space := world.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = SphereShape3D.new()
	body.shape.radius = 0.9
	body.collision_mask = 1
	for one: String in OS.get_environment("SITES").split(","):
		var site := one.get_slice(":", 0)
		var radius := float(one.get_slice(":", 1))
		var base: Vector3 = Galaxy.SITES[site].at
		var yard := Vector2.ZERO
		for id: String in Data.YARDS:
			if str(Data.YARDS[id].site) == site:
				yard = Data.YARDS[id].at
		var taken := []
		for id: String in Story.SPOTS:
			if str(Story.SPOTS[id].site) == site and not Data.SPOTS.has(id):
				taken.append(Story.SPOTS[id].at)
		for id: String in Story.CAMPS:
			if str(Story.CAMPS[id].site) == site:
				taken.append(Story.CAMPS[id].at)
		var found := []
		for x in range(-140, 141, 4):
			for z in range(-140, 141, 4):
				var at := Vector2(x, z)
				if at.distance_to(yard) < radius + 16.0 or at.distance_to(yard) > 90.0 or absf(at.x) < 68.0 and at.y > 8.0 and at.y < 42.0:
					continue
				if taken.any(func(other: Vector2) -> bool: return other.distance_to(at) < radius + 9.0):
					continue
				var low := INF
				var high := -INF
				var hits := 0
				for i in 60:
					var way := Vector2.from_angle(i * 2.4) * sqrt(i / 60.0) * radius
					var h: float = world.ground_height(site, base.x + x + way.x, base.z + z + way.y)
					low = minf(low, h)
					high = maxf(high, h)
					body.transform.origin = Vector3(base.x + x + way.x, h + 1.5, base.z + z + way.y)
					if not space.intersect_shape(body, 1).is_empty():
						hits += 1
				found.append([high - low + hits * 0.25, high - low, hits, at, at.distance_to(yard)])
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] + a[4] * 0.012 < b[0] + b[4] * 0.012)
		print("FLAT %s radius %d, yard %s" % [site, radius, yard])
		for f: Array in found.slice(0, 14):
			print("FLAT   %s differs %.1f m, %d blocked, %d m from the yard" % [f[3], f[1], f[2], f[4]])
	quit()
