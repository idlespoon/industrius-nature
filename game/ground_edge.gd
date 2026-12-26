extends Object

## Terrain3D leaves the outermost row of its ground shapes without a height. A ray that comes out there
## makes the engine write a warning to disk each time, and aiming casts ten rays a second, which froze
## the game for moments whenever a player looked at the rim of the valley.


## Gives every point without a height the height of the point beside it. Returns how many there were.
static func close(terrain: Object) -> int:
	var closed := 0
	var body: RID = terrain.collision.get_rid()
	if not body.is_valid():
		return 0
	for i in PhysicsServer3D.body_get_shape_count(body):
		var shape := PhysicsServer3D.body_get_shape(body, i)
		var data: Dictionary = PhysicsServer3D.shape_get_data(shape)
		var heights: PackedFloat32Array = data.heights
		var width := int(data.width)
		var depth := int(data.depth)
		var before := closed
		var pairs: Array[Vector2i] = [] # point, and the one beside it
		for x in width:
			pairs.append(Vector2i(x, x + width))
			pairs.append(Vector2i(x + (depth - 1) * width, x + (depth - 2) * width))
		for z in depth:
			pairs.append(Vector2i(z * width, z * width + 1))
			pairs.append(Vector2i(z * width + width - 1, z * width + width - 2))
		for pair in pairs:
			if is_nan(heights[pair.x]) and not is_nan(heights[pair.y]):
				heights[pair.x] = heights[pair.y]
				closed += 1
		if closed > before:
			data.heights = heights
			PhysicsServer3D.shape_set_data(shape, data)
	return closed



## Closes the edges now and again whenever the ground comes back into the world.
static func keep_closed(terrain: Node) -> void:
	if terrain == null:
		return # Small test worlds have no ground of this kind.
	var redo := func() -> void:
		for i in 40:
			await terrain.get_tree().physics_frame
			if not is_instance_valid(terrain) or not terrain.is_inside_tree():
				return
			if PhysicsServer3D.body_get_shape_count(terrain.collision.get_rid()) > 0 and close(terrain) > 0:
				return
	terrain.tree_entered.connect(redo)
	redo.call()
