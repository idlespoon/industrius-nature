extends SceneTree

## Compares what stands in the home valley with what stops a player. Rays go into every visible model and every
## collision shape from four sides at three heights. Reports models a player walks into, and walls nobody can see.
## godot --headless --path . -s tools/world/solid_sweep.gd [-- words of the names to look at]
## SITE=tidewater needs ALL_ART=1.
## SITE=cinder looks at a planet instead, inside REACH metres of its middle.

const HEIGHTS := [0.45, 1.0, 1.6]
const NEAR := 0.35

var area := Rect2(-75, -190, 160, 330)
var place: Node3D
var host: Node3D

var world: Node3D
var space: PhysicsDirectSpaceState3D
var solids := [] # {box, meshes: TriangleMesh, to_local, name}
var shapes := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	await process_frame
	var site := OS.get_environment("SITE")
	if not site.is_empty():
		_build_place(site)
	elif DisplayServer.get_name() == "headless":
		load("res://scenes/world/colony.gd").dress(world)
	for i in 8:
		await physics_frame
	space = world.get_world_3d().direct_space_state
	_collect(place if place != null else host if host != null else world)
	if place != null:
		for label: String in place._zones:
			var data: Dictionary = place._zones[label]
			for key: String in data.batches:
				for at: Transform3D in data.batches[key].at:
					_add(data.batches[key].mesh, data.node.global_transform * at, "%s %s" % [key, at.origin.snappedf(0.1)])
	print("%d models, first has %d triangles" % [solids.size(), solids[0].tri.get_faces().size() / 3 if not solids.is_empty() else 0])
	var words := OS.get_cmdline_user_args()
	var open := {}
	var early := {}
	for one: Dictionary in solids:
		if not words.is_empty() and not Array(words).any(func(w: String) -> bool: return str(one.name).contains(w)):
			continue
		_probe(one.box, one.name, open, one)
	for body: CollisionObject3D in (host if host != null else world).find_children("*", "CollisionObject3D", true, false):
		if body is Area3D or str(body.name) == "Ground" or not body.collision_layer & 1:
			continue
		for shape: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			if shape.shape == null or shape.disabled or shape.shape is HeightMapShape3D or shape.shape is WorldBoundaryShape3D:
				continue
			var box: AABB = shape.global_transform * shape.shape.get_debug_mesh().get_aabb()
			var label := _label(shape)
			if host != null:
				label = "%s %s" % [label.get_slice("/", 1) + "/" + label.get_slice("/", 2), (shape.global_position - host.global_position).snappedf(0.1)]
			if words.is_empty() or Array(words).any(func(w: String) -> bool: return label.contains(w)):
				_probe(box, label, early, {})
	_report("WALK INTO (rays that reach the model without being stopped)", open)
	_report("INVISIBLE WALL (rays stopped with nothing to see there)", early)
	quit()


## A place without a window builds only what is solid, so it is made a second time with its models, and without solids.
func _build_place(site: String) -> void:
	host = world.sites[site]
	var first: Node3D
	for child in host.get_children():
		if child.has_method("finish_art"):
			first = child
	var reach := float(OS.get_environment("REACH")) if OS.has_environment("REACH") else 75.0
	area = Rect2(host.global_position.x - reach, host.global_position.z - reach, reach * 2.0, reach * 2.0)
	if first == null:
		return
	place = load(first.scene_file_path).instantiate() if not first.scene_file_path.is_empty() else first.get_script().new()
	place.set_meta("draw", true)
	host.add_child(place)
	for label: String in place._zones:
		var data: Dictionary = place._zones[label]
		data.node.visible = true
		data.ready = true
		for job: Callable in data.jobs:
			job.call()
		data.jobs.clear()
	place.get_node("Solids").free()
	for body in place.find_children("*", "CollisionObject3D", true, false):
		body.free()


func _file_of(node: Node) -> String:
	while node != null and node.scene_file_path.is_empty() and node != host:
		node = node.get_parent()
	return node.scene_file_path.get_file() if node != null and node != host else "drawn"


func _label(node: Node) -> String:
	var parts := str(world.get_path_to(node)).split("/")
	return "/".join(parts.slice(0, 3 if parts[0] != "Facility" else 6))


func _collect(at: Node) -> void:
	if at is Node3D and not at.visible or at.name == "Terrain3D" or at is Label3D:
		return
	if at is MultiMeshInstance3D and at.multimesh != null and at.multimesh.mesh != null:
		for i in at.multimesh.instance_count:
			_add(at.multimesh.mesh, at.global_transform * at.multimesh.get_instance_transform(i), "%s %d" % [_label(at), i])
	if at is MeshInstance3D and at.mesh != null:
		var box: AABB = at.global_transform * at.get_aabb()
		var middle := Vector2(box.get_center().x, box.get_center().z)
		if area.has_point(middle) and box.position.y < 60.0 and box.size.y > 0.4 and maxf(box.size.x, box.size.z) > 0.25 and box.size.length() < 90.0:
			if not shapes.has(at.mesh):
				shapes[at.mesh] = at.mesh.generate_triangle_mesh()
			if shapes[at.mesh] != null:
				solids.append({"box": box, "tri": shapes[at.mesh], "to": at.global_transform.affine_inverse(), "name": _label(at) if host == null else "%s at %s" % [_file_of(at), (box.get_center() - host.global_position).snappedf(0.1)]})
	for child in at.get_children():
		_collect(child)


func _add(mesh: Mesh, at: Transform3D, label: String) -> void:
	var box: AABB = at * mesh.get_aabb()
	if not area.has_point(Vector2(box.get_center().x, box.get_center().z)) or box.size.y < 0.4 or maxf(box.size.x, box.size.z) < 0.25 or box.size.length() > 90.0:
		return
	if not shapes.has(mesh):
		shapes[mesh] = mesh.generate_triangle_mesh()
	if shapes[mesh] != null:
		solids.append({"box": box, "tri": shapes[mesh], "to": at.affine_inverse(), "name": label})


func _probe(box: AABB, label: String, into: Dictionary, only: Dictionary) -> void:
	var middle := box.get_center()
	if not area.has_point(Vector2(middle.x, middle.z)):
		return
	var ground := _floor(middle, box)
	if host != null and (box.position.y < ground - 12.0 or box.position.y > _floor(middle, AABB(box.position - Vector3(0, 99, 0), box.size)) + 1.8):
		return
	if box.position.y > ground + 1.8 or box.end.y < ground + 0.45:
		return
	for along: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var side := Vector3.BACK if along.x != 0.0 else Vector3.RIGHT
		var wide: float = box.size.dot(side.abs())
		var deep: float = box.size.dot(along.abs())
		var count := clampi(ceili(wide / 0.7), 3, 20)
		for i in count:
			var start := middle + side * ((i + 0.5) / count - 0.5) * wide - along * (deep * 0.5 + 0.5)
			for height: float in HEIGHTS:
				start.y = ground + height
				var seen: float = _see(start, along, deep + 1.0, only)
				var ask := PhysicsRayQueryParameters3D.create(start, start + along * (deep + 1.0), 1)
				ask.hit_from_inside = true
				var hit := space.intersect_ray(ask)
				var stop: float = start.distance_to(hit.position) if not hit.is_empty() else INF
				var row: Array = into.get_or_add(label, [0, 0, middle, box.size, 0.0])
				if only.is_empty():
					if hit.is_empty() or hit.collider is Terrain3D or stop < 0.05 or str(hit.collider.name) == "Ground":
						continue
					row[0] += 1
					if stop < seen - NEAR and not _anything_near(start + along * stop):
						row[1] += 1
						row[4] = maxf(row[4], minf(seen - stop, 9.0))
				elif seen < INF:
					row[0] += 1
					if stop > seen + NEAR:
						row[1] += 1
						row[4] = maxf(row[4], minf(stop - seen, 9.0))


## Height of the ground a player would stand on beside it.
func _floor(middle: Vector3, box: AABB) -> float:
	var terrain := world.get_node_or_null("Terrain3D")
	var low: float = terrain.data.get_height(middle) if terrain != null else 0.0
	if host != null:
		low = host.global_position.y + _height(middle)
	return maxf(low if not is_nan(low) else -99.0, minf(box.position.y, low + 6.0 if not is_nan(low) else box.position.y))


func _height(middle: Vector3) -> float:
	var at := Vector2(middle.x - host.global_position.x, middle.z - host.global_position.z)
	if host.has_method("ground_at"):
		return host.ground_at(at)
	return host.height(at.x, at.y) if host.has_method("height") else 0.0


func _see(from: Vector3, along: Vector3, length: float, only: Dictionary) -> float:
	var best := INF
	for one: Dictionary in ([only] if not only.is_empty() else solids):
		if only.is_empty() and not (one.box as AABB).grow(0.05).intersects_segment(from, from + along * length):
			continue
		var there: Transform3D = one.to
		var a := there * from
		var b := there * (from + along * length)
		var hit: Dictionary = one.tri.intersect_segment(a, b)
		if not hit.is_empty():
			best = minf(best, from.distance_to(there.affine_inverse() * (hit.position as Vector3)))
	return best


## True if some model has a surface within reach of this point, seen from any side.
func _anything_near(at: Vector3) -> bool:
	for way: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.UP, Vector3(1, 0, 1).normalized(), Vector3(1, 0, -1).normalized()]:
		if _see(at - way * NEAR, way, NEAR * 2.0, {}) < INF:
			return true
	return false


func _report(title: String, found: Dictionary) -> void:
	print("== ", title)
	var names := found.keys().filter(func(n: String) -> bool: return found[n][1] >= 3)
	names.sort_custom(func(a: String, b: String) -> bool: return found[a][1] > found[b][1])
	for name: String in names:
		var row: Array = found[name]
		print("%4d of %4d  up to %.1f m  %s  at %s size %s" % [row[1], row[0], row[4], name, row[2].snappedf(0.1), row[3].snappedf(0.1)])
