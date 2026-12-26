extends SceneTree

## Works out what should stop a player for every new model in the home valley and writes scenes/world/colony_solids.gd.
## Each model is cut into layers. The parts of a layer that touch each other become one outline.
## godot --headless --path . -s tools/world/bake_colony_solids.gd

const Colony = preload("res://scenes/world/colony.gd")
const Models = preload("res://game/world_models.gd")
const CELL := 0.3
const LAYERS := [0.0, 1.0, 2.2, 4.0, 6.5, 9.5, 14.0]


func _initialize() -> void:
	await process_frame
	var world: Node3D = load("res://scenes/world/valley.tscn").instantiate()
	var sizes := {}
	for group in ["Yard", "Interiors", "BuildingField"]:
		for prop: Node in world.get_node("Outpost/" + group).get_children():
			var key: String = Colony.swap_for(str(prop.name))
			var solid := prop.get_node_or_null("Collision") as CollisionShape3D
			if not key.is_empty() and Colony.SWAPS[key][1] == "size" and solid != null and solid.shape is BoxShape3D:
				var size: Vector3 = solid.shape.size
				var longest := maxf(size.x, maxf(size.y, size.z))
				sizes["%s:%.2f" % [key, longest]] = [Colony.SWAPS[key][0], longest, Colony.SWAPS[key][2]]
	for i in Colony.SKYLINE.size():
		sizes["Skyline%d" % i] = [Colony.SKYLINE[i][0], Colony.SKYLINE[i][3], 0.0]
	world.free()
	var out := "extends RefCounted\n\n## Made by tools/world/bake_colony_solids.gd. Do not edit by hand.\n## Name of the model and its size: parts of [bottom, top, outline], in metres around the foot of the model.\n\nconst PARTS := {\n"
	for key: String in sizes:
		var parts := _parts(sizes[key][0], sizes[key][1], sizes[key][2])
		print("%s: %d parts" % [key, parts.size()])
		if parts.is_empty():
			push_error("Nothing solid found in %s" % key)
		out += _written(key, parts)
	var file := FileAccess.open("res://scenes/world/colony_solids.gd", FileAccess.WRITE)
	file.store_string(out + "}\n")
	file.close()
	quit()


func _written(key: String, parts: Array) -> String:
	var out := "\t\"%s\": [\n" % key
	for part: Array in parts:
		out += "\t\t[%.2f, %.2f, [%s]],\n" % [part[0], part[1], ", ".join(Array(part[2]).map(func(p: Vector2) -> String: return "%.2f, %.2f" % [p.x, p.y]))]
	return out + "\t],\n"


func _parts(path: String, longest: float, turn: float) -> Array:
	var stand := Node3D.new()
	root.add_child(stand)
	Models.show_prop(stand, path, longest, Vector3.ZERO, turn)
	var parts := _cut(stand)
	stand.free()
	if parts.is_empty():
		print("nothing found in ", path)
	return parts


func _cut(stand: Node3D) -> Array:
	var points := PackedVector3Array()
	for mesh: MeshInstance3D in stand.find_children("*", "MeshInstance3D", true, false):
		var to := stand.global_transform.affine_inverse() * mesh.global_transform
		var faces := mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			_scatter(to * faces[i], to * faces[i + 1], to * faces[i + 2], points)
	var parts := []
	for at in LAYERS.size() - 1:
		var low: float = LAYERS[at]
		var cells := {}
		var top := low
		for point in points:
			if point.y >= low and point.y < LAYERS[at + 1]:
				var cell := Vector2i(floori(point.x / CELL), floori(point.z / CELL))
				if not cells.has(cell):
					cells[cell] = []
				cells[cell].append(Vector2(point.x, point.z))
				top = maxf(top, point.y)
		if LAYERS[at + 1] - top < 0.25:
			top = LAYERS[at + 1] # no gap below the next layer
		while not cells.is_empty():
			var near: Array = [cells.keys()[0]]
			var island := PackedVector2Array()
			while not near.is_empty():
				var cell: Vector2i = near.pop_back()
				if not cells.has(cell):
					continue
				island.append_array(PackedVector2Array(cells[cell]))
				cells.erase(cell)
				for x in [-1, 0, 1]:
					for y in [-1, 0, 1]:
						near.append(cell + Vector2i(x, y))
			var outline := _simple(Geometry2D.convex_hull(island))
			if outline.size() >= 3 and top - low > 0.08:
				parts.append([low, top, outline])
	return parts


## Points over a triangle, close enough together to touch every cell it crosses.
func _scatter(a: Vector3, b: Vector3, c: Vector3, into: PackedVector3Array) -> void:
	var steps := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / (CELL * 0.7)), 1, 90)
	for i in steps + 1:
		for j in steps + 1 - i:
			into.append(a + (b - a) * (float(i) / steps) + (c - a) * (float(j) / steps))


## Drops corners that hardly change the outline.
func _simple(hull: PackedVector2Array) -> PackedVector2Array:
	var points := Array(hull)
	if points.size() > 1 and points[0].is_equal_approx(points[-1]):
		points.pop_back()
	while points.size() > 4:
		var least := INF
		var which := -1
		for i in points.size():
			var a: Vector2 = points[i - 1]
			var b: Vector2 = points[(i + 1) % points.size()]
			var off := absf((b - a).cross(points[i] - a)) * 0.5
			if off < least:
				least = off
				which = i
		if least > 0.02 and points.size() <= 14:
			break
		points.remove_at(which)
	return PackedVector2Array(points)
