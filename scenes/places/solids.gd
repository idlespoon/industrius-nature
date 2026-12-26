extends RefCounted

## Turns the baked outlines of models into collision shapes, the same on the server and on every player's computer.

const PARTS = preload("res://scenes/places/piece_solids.gd").PARTS
## Rocks lower than this do not stop anybody.
const STEP := 0.7


## parts: blocks of [bottom, top, outline] in metres from the origin of the model.
static func add(body: Node, parts: Array, at: Transform3D, scale := 1.0) -> void:
	for part: Array in parts:
		var points := PackedVector3Array()
		for i in range(0, part[2].size(), 2):
			points.append(Vector3(part[2][i], part[0], part[2][i + 1]) * scale)
			points.append(Vector3(part[2][i], part[1], part[2][i + 1]) * scale)
		var form := ConvexPolygonShape3D.new()
		form.points = points
		var shape := CollisionShape3D.new()
		shape.shape = form
		shape.transform = at
		body.add_child(shape)


## A rock is as solid as it looks. at may hold its size too.
static func add_rock(body: Node, piece: String, at: Transform3D) -> void:
	var parts: Array = PARTS.get(piece, [])
	var scale := at.basis.get_scale().y
	if not parts.is_empty() and float(parts[-1][1]) * scale > STEP:
		add(body, parts, Transform3D(at.basis.orthonormalized(), at.origin), scale)


## How far a model spreads from its middle, at its own size.
static func reach(piece: String) -> float:
	var far := 0.0
	for part: Array in PARTS.get(piece, []):
		for i in range(0, part[2].size(), 2):
			far = maxf(far, Vector2(part[2][i], part[2][i + 1]).length())
	return far
