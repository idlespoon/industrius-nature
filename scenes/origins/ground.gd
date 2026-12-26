extends RefCounted

## Builds the yard where a class trains into a hand-made place: a deck with an entrance, the discs that throw the
## holograms, light round the rim and room for the trainer. What makes a yard its class's own is in
## scenes/origins/sets/<site>.gd, together with the other places that the class's first missions need.

const Data = preload("res://game/quests/origins.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const SETS := "res://scenes/origins/sets/%s.gd"
const Moving = preload("res://scenes/origins/moving_piece.gd")

var place: Node3D
var yard: Dictionary
var class_id := ""
var color := Color.WHITE
var top := 0.0
var yaw := 0.0
var _turn := Basis.IDENTITY


## Called by place.gd once a place has built itself.
static func dress(on_place: Node3D) -> void:
	var here: String = on_place.site_name()
	for id: String in Data.YARDS:
		if str(Data.YARDS[id].site) == here:
			var ground: RefCounted = load("res://scenes/origins/ground.gd").new()
			ground._build(on_place, id)


func _build(on_place: Node3D, id: String) -> void:
	place = on_place
	class_id = id
	yard = Data.YARDS[id]
	color = Abilities.class_def(id).color
	var at: Vector2 = yard.at
	var ahead := (at - (yard.gate as Vector2)).normalized()
	yaw = rad_to_deg(atan2(-ahead.x, -ahead.y))
	_turn = Basis(Vector3.UP, deg_to_rad(yaw))
	var radius := float(yard.radius)
	place.zone("Yard_" + id, Vector3(at.x, 0, at.y), 190.0)
	place.clear(at.x, at.y, radius + 4.0)
	place.clear_way([yard.gate, at - ahead * radius], 7.0)
	var look: Object = load(SETS % str(yard.site))
	var deck: Material = look.deck(place)
	top = place.terrace(at.x, at.y, radius, deck, 0.28)
	_skirt(radius, deck)
	_entrance(radius, deck)
	_floor_marks(radius)
	place.anchor("yard_" + id, Vector3(at.x, top, at.y))
	place.anchor(str(yard.trainer), spot(yard.stand.x, yard.stand.y), yaw + 180.0 + float(yard.get("turn", 0.0)))
	_teacher_light()
	look.build(self)


## Whoever comes in for the first time should see at once who is waiting: a lit ring to stand in, and a light from the front.
func _teacher_light() -> void:
	var at: Vector2 = yard.stand
	place.ring(spot(at.x, at.y, 0.02), 0.85, 0.05, place.paint(color.lerp(Color.WHITE, 0.35), 2.4))
	place.light(spot(at.x * 0.75, at.y - 2.0, 2.7), Color(1.0, 0.93, 0.82), 2.6, 5.5)


## From how the yard is seen from its entrance to the place's own metres: x right, ahead, and up from the deck.
func spot(x: float, ahead: float, up := 0.0) -> Vector3:
	var at: Vector2 = yard.at
	return Vector3(at.x, top + up, at.y) + _turn * Vector3(x, 0, -ahead)


## A direction in degrees, where 0 looks back at whoever comes in. Signs and screens use it as it is.
func facing(degrees := 0.0) -> float:
	return yaw + degrees


func box(x: float, ahead: float, up: float, size: Vector3, material: Material, turn := 0.0, blocks := true, tilt := Vector3.ZERO) -> void:
	place.block(spot(x, ahead, up), size, material, yaw + turn, blocks, tilt)


func prop(piece: String, x: float, ahead: float, turn := 0.0, scale := 1.0, tone := Color.WHITE, up := 0.0) -> void:
	place.prop(piece, spot(x, ahead, up), yaw + turn, scale, tone)


## Earth banked up against the deck, so that one can walk onto it from any side.
func _skirt(radius: float, material: Material) -> void:
	var low := top
	for i in 24:
		var way := Vector2.from_angle(TAU * i / 24.0) * (radius + 1.5)
		low = minf(low, place.on(yard.at.x + way.x, yard.at.y + way.y).y)
	var rise := top - low + 0.3
	var out := radius + rise * 2.2
	place.bank(Vector3(yard.at.x, low - 0.32, yard.at.y), out, radius, rise, material)


## A ramp wide enough for four people, with a lit strip on both sides so that it is found at night.
func _entrance(radius: float, material: Material) -> void:
	var edge := spot(0, -radius + 0.35)
	var foot: Vector3 = place.on(spot(0, -radius - 3.0).x, spot(0, -radius - 3.0).z)
	var rise := maxf(0.15, top - foot.y)
	var run := maxf(2.4, rise * 3.2)
	place.ramp(edge, yaw, 4.6, run, rise + 0.12, material)
	var lit: Material = place.paint(color, 3.0)
	for side in [-1.0, 1.0]:
		var from := spot(side * 2.35, -radius + 0.35, 0.05)
		place.bar(from, from + _turn * Vector3(0, -rise - 0.05, run), 0.09, lit)
		_post(side * 3.1, -radius + 0.7, 1.15)


func _post(x: float, ahead: float, tall: float) -> void:
	var steel: Material = place.paint(Color(0.13, 0.14, 0.16), 0.0, 0.5, 0.5)
	place.tube(spot(x, ahead, -0.1), 0.17, tall, steel, 0.8, true, 12)
	place.tube(spot(x, ahead, tall - 0.12), 0.15, 0.12, place.paint(color, 4.0), 1.0, false, 12)


## A lit line round the rim, and a disc under every hologram.
func _floor_marks(radius: float) -> void:
	var dark: Material = place.paint(Color(0.05, 0.055, 0.065), 0.0, 0.6, 0.35)
	var lit: Material = place.paint(color, 2.6)
	var around := 40
	for i in around:
		var angle := TAU * (i + 0.5) / around
		if absf(wrapf(angle - PI, -PI, PI)) < 0.3:
			continue # the entrance
		if bool(yard.get("stones", false)):
			continue # stones stand on the rim, and the edging would stick out under them
		var out := Vector2(sin(angle), cos(angle)) * (radius - 0.3)
		place.block(spot(out.x, out.y, 0.07), Vector3(1.1, 0.16, 0.24), dark, yaw - rad_to_deg(angle), false)
		if i % 2 == 0:
			place.block(spot(out.x, out.y, 0.16), Vector3(0.7, 0.03, 0.07), lit, yaw - rad_to_deg(angle), false)
	for seen: Vector2 in yard.ring:
		place.tube(spot(seen.x, seen.y), 0.78, 0.07, dark, 0.94, false, 28)
		place.ring(spot(seen.x, seen.y, 0.075), 0.68, 0.05, lit)
		place.tube(spot(seen.x, seen.y, 0.05), 0.3, 0.04, place.paint(color.lerp(Color.WHITE, 0.4), 2.0), 1.0, false, 20)
	place.light(spot(0, 4.5, 2.2), color, 0.9, 8.0)


## Something that changes when this player's own mission does, such as a hatch that closes. Drawn only.
## ready_call gets the node, whose children may be moved; "until" is [quest, stage] from which it is changed.
func moving(at: Vector3, turn: float, until: Array, change: Dictionary, ready_call: Callable) -> void:
	place.job(func(data: Dictionary) -> void:
		var node := Moving.new()
		node.until = until
		node.change = change
		node.transform = place.pose(at, turn)
		data.node.add_child(node)
		ready_call.call(node))


static func mesh(into: Node3D, shape: Mesh, material: Material, at: Vector3, tilt := Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material
	node.position = at
	node.rotation_degrees = tilt
	into.add_child(node)
	return node


static func box_mesh(size: Vector3) -> BoxMesh:
	var made := BoxMesh.new()
	made.size = size
	return made


static func round_mesh(radius: float, tall: float, top_radius := -1.0) -> CylinderMesh:
	var made := CylinderMesh.new()
	made.bottom_radius = radius
	made.top_radius = radius if top_radius < 0.0 else top_radius
	made.height = tall
	made.radial_segments = 32
	return made


## A lamp that this player's mission lights: the goal at "index" of a stage, or all of them once the stage is over.
func lantern(at: Vector3, quest: String, stage: int, index: int, _of: int, glow := Color(1.0, 0.74, 0.34), radius := 0.32) -> void:
	moving(at, 0.0, [quest, stage, index], {"path": "Lit", "property": "visible", "to": true, "seconds": 0.1, "sound": "forceField_003"}, func(node: Node3D) -> void:
		var lit := Node3D.new()
		lit.name = "Lit"
		lit.visible = false
		node.add_child(lit)
		var ball := SphereMesh.new()
		ball.radius = radius
		ball.height = radius * 2.0
		mesh(lit, ball, place.paint(glow, 6.0), Vector3.ZERO)
		var lamp := OmniLight3D.new()
		lamp.light_color = glow
		lamp.light_energy = 12.0 * radius
		lamp.omni_range = 44.0 * radius
		lit.add_child(lamp))


## A flat piece of any outline, such as a wing: points in metres, x right and y up, from its foot. Drawn only.
func plate(x: float, ahead: float, up: float, outline: PackedVector2Array, thick: float, material: Material, turn := 0.0, tilt := Vector3.ZERO) -> void:
	var at := spot(x, ahead, up)
	place.job(func(data: Dictionary) -> void:
		var node := mesh(data.node, plate_mesh(outline, thick), material, at)
		node.transform = place.pose(at, yaw + turn, 1.0, tilt))


static func plate_mesh(outline: PackedVector2Array, thick: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := thick * 0.5
	var order := Geometry2D.triangulate_polygon(outline)
	for i in range(0, order.size(), 3):
		var three: Array[Vector2] = [outline[order[i]], outline[order[i + 1]], outline[order[i + 2]]]
		if (three[1] - three[0]).cross(three[2] - three[0]) > 0.0:
			three.reverse()
		tool.set_normal(Vector3.BACK)
		for p: Vector2 in three:
			tool.add_vertex(Vector3(p.x, p.y, half))
		three.reverse()
		tool.set_normal(Vector3.FORWARD)
		for p: Vector2 in three:
			tool.add_vertex(Vector3(p.x, p.y, -half))
	var way := -1.0 if Geometry2D.is_polygon_clockwise(outline) else 1.0
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var out := Vector2(b.y - a.y, a.x - b.x).normalized() * way
		tool.set_normal(Vector3(out.x, out.y, 0))
		for p: Vector3 in [Vector3(a.x, a.y, half), Vector3(a.x, a.y, -half), Vector3(b.x, b.y, half), Vector3(b.x, b.y, half), Vector3(a.x, a.y, -half), Vector3(b.x, b.y, -half)]:
			tool.add_vertex(p)
	return tool.commit()
