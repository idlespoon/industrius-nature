extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for path in [
		"res://art/world/cliff_blockSlope_rock.glb",
		"res://art/world/building/stairs-open.glb",
		"res://art/world/building/wall-doorway-square.glb",
		"res://art/world/factory/structure-doorway.glb",
	]:
		_dump(path)
	quit(0)


func _dump(path: String) -> void:
	var packed := load(path) as PackedScene
	var node := packed.instantiate() as Node3D
	root.add_child(node)
	var points: Array[Vector3] = []
	_collect(node, Transform3D.IDENTITY, points)
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	for point in points:
		min_v = min_v.min(point)
		max_v = max_v.max(point)
	print("MESH ", path, " verts=", points.size(), " min=", min_v, " max=", max_v)
	# Sample the high edge: average xz of vertices near max y, and near min y.
	var high := Vector3.ZERO
	var low := Vector3.ZERO
	var high_n := 0
	var low_n := 0
	var y_hi := min_v.y + (max_v.y - min_v.y) * 0.85
	var y_lo := min_v.y + (max_v.y - min_v.y) * 0.15
	for point in points:
		if point.y >= y_hi:
			high += point
			high_n += 1
		if point.y <= y_lo:
			low += point
			low_n += 1
	if high_n > 0:
		high /= float(high_n)
	if low_n > 0:
		low /= float(low_n)
	print("  high_avg=", high, " n=", high_n, " low_avg=", low, " n=", low_n)
	node.free()


func _collect(node: Node, parent_xf: Transform3D, points: Array[Vector3]) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var mesh := (node as MeshInstance3D).mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vert in verts:
				points.append(xf * vert)
	for child in node.get_children():
		_collect(child, xf, points)
