extends RefCounted

## Collision helpers so dressed meshes and building pieces share the same openings and ramps.


static func add_box(body: CollisionObject3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = at
	body.add_child(shape)
	return shape


static func wedge_points(size: Vector3, bottom_y: float) -> PackedVector3Array:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var top := bottom_y + size.y
	# Low edge is -Z. High edge is +Z, matching cliff slopes and open stairs.
	return PackedVector3Array([
		Vector3(-hx, bottom_y, -hz),
		Vector3(hx, bottom_y, -hz),
		Vector3(-hx, bottom_y, hz),
		Vector3(hx, bottom_y, hz),
		Vector3(-hx, top, hz),
		Vector3(hx, top, hz),
	])


static func add_wedge(body: CollisionObject3D, size: Vector3, bottom_y: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = wedge_points(size, bottom_y)
	shape.shape = wedge
	body.add_child(shape)
	return shape


static func add_doorway(body: StaticBody3D, size: Vector3, bottom_y: float) -> void:
	var along_x := size.x >= size.z
	var length := size.x if along_x else size.z
	var thickness := size.z if along_x else size.x
	var post := minf(0.32, length * 0.22)
	var lintel := minf(0.36, size.y * 0.16)
	var opening := length - post * 2.0
	var post_offset := (length - post) * 0.5
	var mid_y := bottom_y + size.y * 0.5
	if along_x:
		add_box(body, Vector3(post, size.y, thickness), Vector3(-post_offset, mid_y, 0.0))
		add_box(body, Vector3(post, size.y, thickness), Vector3(post_offset, mid_y, 0.0))
		add_box(body, Vector3(opening, lintel, thickness), Vector3(0.0, bottom_y + size.y - lintel * 0.5, 0.0))
	else:
		add_box(body, Vector3(thickness, size.y, post), Vector3(0.0, mid_y, -post_offset))
		add_box(body, Vector3(thickness, size.y, post), Vector3(0.0, mid_y, post_offset))
		add_box(body, Vector3(thickness, lintel, opening), Vector3(0.0, bottom_y + size.y - lintel * 0.5, 0.0))
