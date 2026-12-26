extends SceneTree

## Finds a way on foot between points of a site, round everything solid, and prints it for walker() in place.gd.
## Run: godot --headless --path . -s tools/world/find_way.gd -- <site> "x,z x,z x,z" ["another"]

const CELL := 0.5
const SPAN := 280


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var spec: Dictionary = load("res://game/galaxy.gd").SITES[args[0]]
	var site: Node3D = load("res://scenes/space/%s_site.gd" % spec.kind).new()
	site.setup(args[0])
	root.add_child(site)
	for i in 4:
		await physics_frame
	var space := site.get_world_3d().direct_space_state
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = CylinderShape3D.new()
	shape.shape.radius = 0.55
	shape.shape.height = 1.1
	shape.collision_mask = 1
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, SPAN, SPAN)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	var middle := Vector2.ZERO
	for text in args.slice(1):
		var points: Array[Vector2] = []
		for pair in text.split(" ", false):
			points.append(Vector2(float(pair.split(",")[0]), float(pair.split(",")[1])))
		middle = Vector2.ZERO
		for p in points:
			middle += p / points.size()
		grid.update()
		for x in SPAN:
			for z in SPAN:
				var at := middle + Vector2(x - SPAN / 2, z - SPAN / 2) * CELL
				var base: float = site.height(at.x, at.y)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(site.to_global(Vector3(at.x, base + 1.4, at.y)), site.to_global(Vector3(at.x, base - 1.0, at.y)), 1))
				var y: float = base if hit.is_empty() else site.to_local(hit.position).y
				shape.transform = Transform3D(Basis.IDENTITY, site.to_global(Vector3(at.x, y + 1.05, at.y)))
				grid.set_point_solid(Vector2i(x, z), y > base + 0.8 or not space.intersect_shape(shape, 1).is_empty())
		var out: Array[String] = []
		for i in points.size():
			var from := Vector2i(((points[i] - middle) / CELL).round()) + Vector2i.ONE * (SPAN / 2)
			var to := Vector2i(((points[(i + 1) % points.size()] - middle) / CELL).round()) + Vector2i.ONE * (SPAN / 2)
			if grid.is_point_solid(from):
				print("  blocked at ", points[i])
			var way := grid.get_id_path(from, to)
			if way.is_empty():
				print("  no way from ", points[i])
				continue
			var kept := 0
			out.append("[%.1f, %.1f, WAIT]" % [points[i].x, points[i].y])
			for k in range(1, way.size()):
				if not _clear_line(grid, way[kept], way[k]):
					kept = k - 1
					var spot := middle + Vector2(way[kept] - Vector2i.ONE * (SPAN / 2)) * CELL
					out.append("[%.1f, %.1f]" % [spot.x, spot.y])
		print("[", ", ".join(out), "]")
	quit()


func _clear_line(grid: AStarGrid2D, from: Vector2i, to: Vector2i) -> bool:
	var steps := maxi(1, int(Vector2(to - from).length() * 3.0))
	for i in steps + 1:
		if grid.is_point_solid(Vector2i(Vector2(from).lerp(Vector2(to), float(i) / steps).round())):
			return false
	return true
