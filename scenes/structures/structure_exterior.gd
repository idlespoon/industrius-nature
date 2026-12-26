extends Node3D

## The outside of a structure. The origin is the middle of its floor and the door is on the +Z side.
## The server builds only the solid parts and the door; clients add the art.

const Art = preload("res://game/art.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const KitRoom = preload("res://scenes/space/kit_room.gd")
const DEPTH := 16.0 # how far the foundation reaches down a slope
## The porch and stairs that lead up to a high door: metres.
const PORCH := 2.4
const STAIRS_WIDE := 4.4
const STAIRS_LONG := 16.0
const STAIRS_FALL := 0.62 # down for every metre forward
const STAIRS_SINK := 1.5 # the flight runs on into the ground, so no edge is left to trip over
const STEEL := Color(0.13, 0.15, 0.18)
const CONCRETE := Color(0.33, 0.33, 0.32)
const GLOW := {"home": Color(1.0, 0.76, 0.42), "shop": Color(0.3, 0.9, 1.0), "workshop": Color(1.0, 0.5, 0.2), "hall": Color(0.7, 0.5, 1.0), "work": Color(0.5, 0.9, 1.0), "town": Color(0.4, 1.0, 0.85)}
## Wall and top of each kind of building, by turns.
const LOOKS := {
	"home": [["WallAstra_Straight_Window", "TopAstra_Straight"], ["WallAstra_Straight", "TopAstra_Straight"]],
	"shop": [["WallWindow_Straight", "TopWindow_Straight"], ["WallWideBand_Straight", "TopSimple_Straight"]],
	"workshop": [["WallPipe_Straight", "TopCables_Straight"], ["WallBand_Straight", "TopPlates_Straight"]],
	"hall": [["WallAstra_Straight_Flat_Window", "TopSimple_Straight"], ["WallAstra_Straight_Divided", "TopSimple_Straight"]],
}
const GOODS := ["Prop_Crate", "Prop_HealthPack", "Prop_Ammo_Closed", "Gun_Rifle", "Prop_Barrel1", "Prop_HealthPack_Tube", "Gun_Pistol", "Prop_Ammo"] # in a shop window

var index := 0
var type := "cabin"
var finish := -1
var steps := 0.0 # length of the stairs, 0 without any
var soil := 0.0 # the ground at the door, measured from the floor
var _art: Node3D
var _sign: Label3D
var _board: Label3D


func setup(structure_index: int, structure_type: String, slot: int, ground: float, stairs := 0.0) -> void:
	index = structure_index
	steps = stairs
	soil = ground
	type = structure_type
	name = "Out_%d" % index
	var half := Catalog.half(type)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var cells: Vector2i = Catalog.spec(type).outer
	var tall := Catalog.HEIGHT * int(Catalog.spec(type).storeys) + 0.6
	_solid(body, Vector3(0, tall * 0.5, 0), Vector3(cells.x * 4.0 + 1.2, tall, cells.y * 4.0 + 1.2))
	# The plinth reaches down into a slope.
	_solid(body, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH, half.y * 2.0))
	if steps > 0.0:
		_add_stairs(body)
	elif ramp(ground).y > 0.0:
		var way := CollisionShape3D.new()
		way.shape = BoxShape3D.new()
		way.shape.size = _ramp_box(ramp(ground))
		way.transform = _ramp_pose(type, ramp(ground))
		body.add_child(way)
	# Low enough to use from the ground in front, wherever that is.
	add_child(Console.make("Door", slot, "structure_door", "Enter", Vector3(2.8, 3.4, 1.0), Vector3(0, clampf(ground, -1.6, 0.0) + 1.5, half.y - 0.4)))
	get_node("Door").max_range = 4.0


func _solid(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)


func dress(paint: int, title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _art == null:
		_art = make_art(self, type)
		show_stairs(self, type, steps)
		if steps <= 0.0 and ramp(soil).y > 0.0:
			_show_ramp(ramp(soil))
		_sign = Label3D.new()
		_sign.font_size = 64
		_sign.outline_size = 12
		_sign.modulate = GLOW[str(Catalog.spec(type).kind)].lightened(0.55)
		_sign.position = Vector3(0, 4.42, Catalog.spec(type).outer.y * 2.0 + 1.12)
		_sign.visibility_range_end = 70.0
		add_child(_sign)
		if str(Catalog.spec(type).kind) == "shop": # the board on the roof
			_board = _sign.duplicate()
			_board.position = Vector3(0, Catalog.HEIGHT + 2.1, 0.1)
			_board.visibility_range_end = 140.0
			add_child(_board)
	_sign.text = title
	_sign.pixel_size = minf(0.011 if type == "hall" else 0.0085, (5.8 if type == "hall" else 4.0) / maxf(1.0, title.length() * 34.0))
	if _board != null:
		_board.text = title
		_board.pixel_size = minf(0.016, 4.9 / maxf(1.0, title.length() * 34.0))
	if finish != paint:
		finish = paint
		load("res://game/furniture_models.gd").paint(_art, finish)


## Every model a building uses, for reading them before the first one is needed.
static func models() -> Array:
	var out := []
	for look: Array in LOOKS.values():
		for pair: Array in look:
			for piece: String in pair:
				if not out.has(Art.KIT + piece + ".gltf"):
					out.append(Art.KIT + piece + ".gltf")
	for thing: String in GOODS + ["Prop_SatelliteDish"]:
		out.append(Art.ESSENTIALS + thing + ".gltf")
	for thing: String in ["SolarPanel_Roof", "Roof_Antenna", "Bush_1", "Roof_Radar", "Roof_VentL"]:
		out.append(Art.NATURE + thing + ".gltf")
	return out


## The look alone, also used by the preview in build mode.
static func make_art(parent: Node3D, what: String) -> Node3D:
	if str(Catalog.spec(what).kind) == "work":
		return load("res://scenes/structures/works_exterior.gd").make_art(parent, what)
	if str(Catalog.spec(what).kind) == "town":
		return load("res://scenes/structures/town_exterior.gd").make_art(parent, what)
	var root := Node3D.new()
	root.name = "Art"
	parent.add_child(root)
	var spec := Catalog.spec(what)
	var cells: Vector2i = spec.outer
	var kind := str(spec.kind)
	var half := Catalog.half(what)
	var glow: Color = GLOW[kind]
	_plinth(root, half)
	_block(root, Vector3(0, 0.06, half.y - 0.35), Vector3(4.4, 0.12, 1.3), STEEL.lightened(0.12))
	_storey(root, cells, 0.0, LOOKS[kind], true, glow, kind)
	var top := Catalog.HEIGHT
	if int(spec.storeys) > 1:
		var upper := Vector2i(cells.x - 2, maxi(2, cells.y - 1)) if cells.x > 3 else Vector2i(cells.x, cells.y - 1)
		var holder := Node3D.new()
		holder.position = Vector3(0, top + 0.6, (upper.y - cells.y) * 2.0)
		root.add_child(holder)
		_storey(holder, upper, 0.0, looks[kind], false, glow, kind)
	_trimmings(root, kind, cells, top + 0.6, half, glow, int(spec.storeys))
	_join(root, what)
	return root


static var _joined := {}


## Makes one mesh of all the plain parts, one surface for each material, so that a whole street stays cheap to draw.
static func _join(root: Node3D, key: String) -> void:
	var parts: Array[MeshInstance3D] = []
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh is PrimitiveMesh and not mesh.has_meta("keep") and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON and mesh.get_child_count() == 0:
			parts.append(mesh)
	if not _joined.has(key):
		var tools := {}
		for mesh in parts:
			var material := mesh.get_active_material(0)
			if not tools.has(material):
				tools[material] = SurfaceTool.new()
				tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
			var pose := mesh.transform
			var above := mesh.get_parent()
			while above != root:
				pose = (above as Node3D).transform * pose
				above = above.get_parent()
			tools[material].append_from(mesh.mesh, 0, pose)
		var whole := ArrayMesh.new()
		for material: Material in tools:
			tools[material].set_material(material)
			tools[material].commit(whole)
		_joined[key] = whole
	for mesh in parts:
		mesh.free()
	var one := MeshInstance3D.new()
	one.name = "Plain"
	one.mesh = _joined[key]
	root.add_child(one)


## Drop and length of the ramp to a door that is higher than a step, or nothing. It runs on into the ground.
static func ramp(ground: float) -> Vector2:
	return Vector2(0.9 - ground, 1.8 - ground * 2.0) if ground < -0.25 else Vector2.ZERO


static func _ramp_box(size: Vector2) -> Vector3:
	return Vector3(3.6, 0.3, size.length())


static func _ramp_pose(what: String, size: Vector2) -> Transform3D:
	var tilt := Basis(Vector3.RIGHT, atan(size.x / size.y))
	return Transform3D(tilt, Vector3(0, -size.x * 0.5, Catalog.half(what).y + size.y * 0.5) - tilt.y * 0.15)


func _show_ramp(size: Vector2) -> void:
	var box := _ramp_box(size)
	var pose := _ramp_pose(type, size)
	_block(_art, Vector3.ZERO, box, CONCRETE.lightened(0.06)).transform = pose
	for side: float in [-1.0, 1.0]:
		_block(_art, Vector3.ZERO, Vector3(0.12, 0.42, box.z), STEEL.lightened(0.1)).transform = pose.translated_local(Vector3(side * box.x * 0.5, 0.0, 0))


## A concrete foundation with a cap, ribs and joints, so that a deep one is not one bare wall.
static func _plinth(root: Node3D, half: Vector2) -> void:
	_block(root, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH - 0.02, half.y * 2.0), CONCRETE)
	_block(root, Vector3(0, -0.15, 0), Vector3(half.x * 2.0 + 0.14, 0.28, half.y * 2.0 + 0.14), CONCRETE.lightened(0.12))
	for y: float in [-3.0, -6.0]:
		_block(root, Vector3(0, y, 0), Vector3(half.x * 2.0 + 0.04, 0.1, half.y * 2.0 + 0.04), CONCRETE.darkened(0.45))
	var many := ceili(half.x / 1.6)
	for i in many + 1:
		_block(root, Vector3(lerpf(-half.x + 0.2, half.x - 0.2, float(i) / many), -DEPTH * 0.5 - 0.2, 0), Vector3(0.4, DEPTH - 0.4, half.y * 2.0 + 0.1), CONCRETE.darkened(0.12))
	many = ceili(half.y / 1.6)
	for i in range(1, many):
		_block(root, Vector3(0, -DEPTH * 0.5 - 0.2, lerpf(-half.y + 0.2, half.y - 0.2, float(i) / many)), Vector3(half.x * 2.0 + 0.1, DEPTH - 0.4, 0.4), CONCRETE.darkened(0.12))


## The part of the front beside the door that shows what the building is. False where the plain wall stays.
static func _bay(root: Node3D, kind: String, number: int, at: Vector3, glow: Color) -> bool:
	var frame := STEEL.lightened(0.1)
	match kind:
		"home":
			var wall := Color(0.62, 0.5, 0.38)
			_block(root, at + Vector3(0, 0.55, 0.15), Vector3(4.0, 1.1, 0.5), wall)
			_block(root, at + Vector3(0, 4.05, 0.15), Vector3(4.0, 1.7, 0.5), wall)
			for side: float in [-1.0, 1.0]:
				_block(root, at + Vector3(side * 1.75, 2.15, 0.15), Vector3(0.5, 2.1, 0.5), wall)
				_block(root, at + Vector3(side * 1.18, 2.15, 0.12), Vector3(0.5, 2.1, 0.05), Color(0.72, 0.3, 0.2)) # curtains
			_back(root, at + Vector3(0, 2.15, 0.02), Vector3(3.0, 2.1, 0.04), Color(1.0, 0.7, 0.4))
			_pane(root, at + Vector3(0, 2.15, 0.3), Vector3(3.0, 2.1, 0.03))
			for x: float in [-1.5, 0.0, 1.5]:
				_block(root, at + Vector3(x, 2.15, 0.36), Vector3(0.09, 2.2, 0.12), frame)
			for y: float in [1.1, 2.6, 3.2]:
				_block(root, at + Vector3(0, y, 0.36), Vector3(3.1, 0.09, 0.12), frame)
			_block(root, at + Vector3(0, 1.06, 0.48), Vector3(3.3, 0.08, 0.34), frame)
			return true
		"shop":
			_block(root, at + Vector3(0, 0.4, 0.3), Vector3(4.0, 0.8, 0.9), frame)
			_block(root, at + Vector3(0, 4.15, 0.2), Vector3(4.0, 1.5, 0.6), STEEL)
			_back(root, at + Vector3(0, 2.1, -0.1), Vector3(3.8, 2.6, 0.04), Color(0.55, 0.75, 0.85), 0.45)
			_block(root, at + Vector3(0, 2.02, 0.12), Vector3(3.7, 0.05, 0.34), Color(0.7, 0.72, 0.75))
			for i in 8:
				_model(root, Art.ESSENTIALS + str(GOODS[(i + number * 3) % 8]) + ".gltf", 0.62 if i < 4 else 0.5, at + Vector3(-1.35 + (i % 4) * 0.9, 0.81 if i < 4 else 2.06, 0.2))
			_pane(root, at + Vector3(0, 2.1, 0.62), Vector3(3.8, 2.6, 0.03))
			for x: float in [-1.92, 0.0, 1.92]:
				_block(root, at + Vector3(x, 2.1, 0.6), Vector3(0.12, 2.7, 0.2), STEEL)
			_lamp(root, at + Vector3(0, 0.84, 0.7), Vector3(3.8, 0.04, 0.04), glow)
			return true
		"workshop":
			if number > 0:
				return false
			for i in 14: # a roller door, ribbed
				_block(root, at + Vector3(0, 0.14 + i * 0.25, 0.18 + (i % 2) * 0.05), Vector3(3.3, 0.25, 0.2), Color(0.5, 0.47, 0.43) if i % 2 else Color(0.43, 0.4, 0.37))
			_block(root, at + Vector3(0, 3.85, 0.35), Vector3(3.9, 0.7, 0.8), STEEL.lightened(0.08))
			_block(root, at + Vector3(0, 4.55, 0.15), Vector3(4.0, 0.7, 0.5), STEEL)
			_block(root, at + Vector3(0, 0.35, 0.36), Vector3(0.7, 0.08, 0.1), STEEL)
			for side: float in [-1.0, 1.0]:
				for i in 10:
					_block(root, at + Vector3(side * 1.82, 0.18 + i * 0.35, 0.28), Vector3(0.36, 0.35, 0.4), Color(0.9, 0.62, 0.1) if i % 2 else Color(0.08, 0.08, 0.09))
			_lamp(root, at + Vector3(0, 3.42, 0.6), Vector3(2.4, 0.07, 0.1), glow)
			return true
	return false


static func _porch(root: Node3D, half: Vector2) -> void:
	var wood := Color(0.42, 0.28, 0.17)
	_block(root, Vector3(0, 3.62, half.y - 0.35), Vector3(5.0, 0.14, 1.5), STEEL.lightened(0.08))
	_block(root, Vector3(0, 3.5, half.y + 0.34), Vector3(5.0, 0.2, 0.12), wood)
	for x: float in [-1.0, 1.0]:
		_block(root, Vector3(x * 2.38, 1.75, half.y - 0.12), Vector3(0.16, 3.5, 0.16), wood)
	# A bench beside the door.
	for i in 3:
		_block(root, Vector3(3.35, 0.46, half.y - 0.5 + i * 0.15), Vector3(1.5, 0.05, 0.12), wood.lightened(0.1))
	for x: float in [2.75, 3.95]:
		_block(root, Vector3(x, 0.22, half.y - 0.35), Vector3(0.08, 0.44, 0.4), STEEL.lightened(0.1))


static var _backs := {}


## A lit wall behind glass. Dark itself, so that the sun does not bleach it.
static func _back(root: Node3D, at: Vector3, size: Vector3, color: Color, power := 0.7) -> void:
	if not _backs.has(color):
		var made := StandardMaterial3D.new()
		made.albedo_color = color.darkened(0.8)
		made.emission_enabled = true
		made.emission = color
		made.emission_energy_multiplier = power
		_backs[color] = made
	_block(root, at, size, Color.WHITE).set_surface_override_material(0, _backs[color])


static var _glass: StandardMaterial3D


static func _pane(root: Node3D, at: Vector3, size: Vector3) -> void:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(0.5, 0.65, 0.75, 0.16)
		_glass.metallic = 0.2
		_glass.roughness = 0.05
	var pane := _block(root, at, size, Color.WHITE)
	pane.set_surface_override_material(0, _glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The porch and the slope people walk on.
func _add_stairs(body: StaticBody3D) -> void:
	var half := Catalog.half(type)
	_solid(body, Vector3(0, -DEPTH * 0.5, half.y + PORCH * 0.5), Vector3(STAIRS_WIDE, DEPTH, PORCH))
	var ramp := CollisionShape3D.new()
	var from := half.y + PORCH
	var long := steps + STAIRS_SINK
	var drop := long * STAIRS_FALL
	var points := PackedVector3Array()
	for x: float in [-STAIRS_WIDE * 0.5, STAIRS_WIDE * 0.5]:
		points.append_array([Vector3(x, 0, from), Vector3(x, -drop, from + long), Vector3(x, -drop - 2.0, from + long), Vector3(x, -drop - 2.0, from)])
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	ramp.shape = hull
	body.add_child(ramp)


## Porch, steps and lights in front of a high door. Asking again with another length replaces them.
static func show_stairs(parent: Node3D, what: String, length: float) -> void:
	var old := parent.get_node_or_null("Stairs")
	if old != null:
		if is_equal_approx(float(old.get_meta("length")), length):
			return
		parent.remove_child(old)
		old.queue_free()
	var root := Node3D.new()
	root.name = "Stairs"
	root.set_meta("length", length)
	parent.add_child(root)
	if length <= 0.0:
		return
	var glow: Color = GLOW[str(Catalog.spec(what).kind)]
	var from := Catalog.half(what).y + PORCH
	_block(root, Vector3(0, -DEPTH * 0.5 + 0.01, from - PORCH * 0.5), Vector3(STAIRS_WIDE, DEPTH, PORCH), STEEL.lightened(0.06))
	var treads := MultiMeshInstance3D.new()
	treads.multimesh = MultiMesh.new()
	treads.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	treads.multimesh.mesh = BoxMesh.new()
	treads.multimesh.instance_count = ceili((length + STAIRS_SINK) / 0.5)
	treads.material_override = _paint(STEEL.lightened(0.14))
	for i in treads.multimesh.instance_count:
		# The top of a tread lies on the slope people walk on.
		var top := -(i + 0.5) * 0.5 * STAIRS_FALL
		treads.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(STAIRS_WIDE, 2.0, 0.5)), Vector3(0, top - 1.0, from + (i + 0.5) * 0.5)))
	root.add_child(treads)
	for side: float in [-1.0, 1.0]:
		for i in ceili(length / 2.0) + 1:
			var along := minf(i * 2.0, length)
			var foot := Vector3(side * (STAIRS_WIDE * 0.5 - 0.12), -along * STAIRS_FALL, from + along)
			_block(root, foot + Vector3(0, 0.45, 0), Vector3(0.1, 0.9, 0.1), STEEL)
			_lamp(root, foot + Vector3(0, 0.95, 0), Vector3(0.14, 0.1, 0.14), glow)


## One floor of outward facing wall pieces between steel corners, under a flat roof.
static func _storey(root: Node3D, cells: Vector2i, y: float, look: Array, door: bool, glow: Color, kind := "") -> void:
	var make := KitRoom.new(root)
	var wide := cells.x * 4.0
	var deep := cells.y * 4.0
	for i in cells.x:
		var x := (i + 0.5) * 4.0 - wide * 0.5
		for piece: String in look[(i + 1) % 2]:
			make.kit(piece, Vector3(x, y, -deep * 0.5 - 2.4), KitRoom.TURN["S"])
			if not door and kind != "home":
				make.kit(piece, Vector3(x, y, deep * 0.5 + 2.4), KitRoom.TURN["N"])
		if not door and kind == "home":
			_bay(root, kind, i, Vector3(x, y, deep * 0.5), glow)
		elif door and i != cells.x / 2 and not _bay(root, kind, i, Vector3(x, y, deep * 0.5), glow):
			for piece: String in look[(i + 1) % 2]:
				make.kit(piece, Vector3(x, y, deep * 0.5 + 2.4), KitRoom.TURN["N"])
	for i in cells.y:
		var z := (i + 0.5) * 4.0 - deep * 0.5
		for piece: String in look[i % 2]:
			make.kit(piece, Vector3(-wide * 0.5 - 2.4, y, z), KitRoom.TURN["E"])
			make.kit(piece, Vector3(wide * 0.5 + 2.4, y, z), KitRoom.TURN["W"])
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_block(root, Vector3(x * (wide * 0.5 + 0.2), y + 2.5, z * (deep * 0.5 + 0.2)), Vector3(0.9, 5.0, 0.9), STEEL)
	# A dark core, so nothing shows through windows and gaps.
	_block(root, Vector3(0, y + 2.45, 0), Vector3(wide - 0.3, 4.9, deep - 0.3), Color(0.05, 0.06, 0.08))
	_block(root, Vector3(0, y + 5.15, 0), Vector3(wide + 1.7, 0.35, deep + 1.7), STEEL)
	_block(root, Vector3(0, y + 5.4, 0), Vector3(wide + 0.9, 0.3, deep + 0.9), STEEL.lightened(0.08))
	_lamp(root, Vector3(0, y + 4.95, deep * 0.5 + 0.86), Vector3(wide * 0.9, 0.06, 0.06), glow)
	if door:
		var front := deep * 0.5 + 0.35
		for side: float in [-1.0, 1.0]:
			_block(root, Vector3(side * 1.75, y + 2.2, front), Vector3(0.5, 4.4, 0.9), STEEL)
			_lamp(root, Vector3(side * 1.45, y + 1.9, front + 0.47), Vector3(0.07, 3.2, 0.05), glow)
		_block(root, Vector3(0, y + 4.25, front), Vector3(4.0, 1.3, 0.9), STEEL)
		_block(root, Vector3(0, y + 1.8, front - 0.1), Vector3(3.0, 3.6, 0.3), Color(0.24, 0.28, 0.33))
		_block(root, Vector3(0, y + 1.8, front + 0.07), Vector3(0.06, 3.6, 0.04), Color(0.05, 0.06, 0.08))
		for side: float in [-1.0, 1.0]: # two leaves with panels, a small window and a handle
			_block(root, Vector3(side * 0.74, y + 0.75, front + 0.06), Vector3(1.08, 1.1, 0.06), Color(0.3, 0.34, 0.39))
			_block(root, Vector3(side * 0.74, y + 1.52, front + 0.06), Vector3(1.08, 0.14, 0.05), glow.darkened(0.45))
			_block(root, Vector3(side * 0.74, y + 2.55, front + 0.06), Vector3(1.08, 1.5, 0.06), Color(0.3, 0.34, 0.39))
			_back(root, Vector3(side * 0.74, y + 2.6, front + 0.1), Vector3(0.62, 0.9, 0.03), glow.lerp(Color(1.0, 0.85, 0.65), 0.5))
			_block(root, Vector3(side * 0.16, y + 1.25, front + 0.13), Vector3(0.05, 0.6, 0.06), Color(0.7, 0.72, 0.75))
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, y + 3.6, front + 1.4)
		lamp.light_color = glow
		lamp.light_energy = 1.4
		lamp.omni_range = 8.0
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 45.0
		root.add_child(lamp)


## What tells the kinds apart from afar.
static func _trimmings(root: Node3D, kind: String, cells: Vector2i, roof: float, half: Vector2, glow: Color, storeys: int) -> void:
	var wide := cells.x * 2.0
	var deep := cells.y * 2.0
	var high := roof + 5.55 if storeys > 1 else roof
	match kind:
		"home":
			_model(root, Art.NATURE + "SolarPanel_Roof.gltf", 3.0, Vector3(-wide * 0.35 if storeys == 1 else 0.0, high, -deep * 0.25))
			_model(root, Art.NATURE + "Roof_Antenna.gltf", 2.6, Vector3(wide * 0.4, high, -deep * 0.5))
			_porch(root, half)
			for x: float in [-1.0, 1.0]:
				_block(root, Vector3(x * (half.x - 1.6), 0.3, half.y - 0.35), Vector3(2.0, 0.6, 0.6), STEEL.lightened(0.1))
				_model(root, Art.NATURE + "Bush_1.gltf", 1.5, Vector3(x * (half.x - 1.6), 0.5, half.y - 0.35))
		"shop":
			# A bright awning over the whole front, in stripes.
			var count := int(wide)
			for i in count:
				var color := glow.darkened(0.35) if i % 2 == 0 else Color(0.85, 0.87, 0.9)
				var part := _block(root, Vector3((i + 0.5) * 2.0 - wide, 3.95, deep + 1.0), Vector3(2.0, 0.08, 1.9), color)
				part.rotation_degrees.x = 16.0
			_block(root, Vector3(0, roof + 1.5, 0), Vector3(5.4, 1.5, 0.1), STEEL)
			for y: float in [-0.7, 0.7]:
				_lamp(root, Vector3(0, roof + 1.5 + y, 0.06), Vector3(5.2, 0.06, 0.04), glow)
			for x: float in [-1.0, 1.0]:
				_block(root, Vector3(x * 2.0, roof + 0.4, -0.2), Vector3(0.15, 1.6, 0.15), STEEL)
		"workshop":
			for x: float in [-1.0, 0.0]:
				var stack := MeshInstance3D.new()
				stack.mesh = CylinderMesh.new()
				stack.mesh.top_radius = 0.42
				stack.mesh.bottom_radius = 0.6
				stack.mesh.height = 4.6
				stack.set_surface_override_material(0, _paint(Color(0.32, 0.3, 0.3)))
				stack.position = Vector3(x * 1.8 - 1.5, roof + 2.2, -deep * 0.5)
				root.add_child(stack)
				_lamp(root, stack.position + Vector3(0, 1.7, 0), Vector3(1.0, 0.14, 1.0), glow)
			_model(root, Art.NATURE + "Roof_Radar.gltf", 2.4, Vector3(wide * 0.55, roof, deep * 0.4))
			_model(root, Art.NATURE + "Roof_VentL.gltf", 2.0, Vector3(wide * 0.5, roof, -deep * 0.4))
		"hall":
			for x: float in [-1.0, 1.0]:
				_block(root, Vector3(x * (wide + 0.25), 4.8, deep + 0.25), Vector3(1.5, 9.6, 1.5), STEEL)
				_lamp(root, Vector3(x * (wide + 0.25), 9.8, deep + 0.25), Vector3(1.1, 0.5, 1.1), glow)
				var cloth := MeshInstance3D.new() # a banner on each side of the door
				cloth.mesh = PlaneMesh.new()
				cloth.mesh.size = Vector2(1.3, 3.7)
				cloth.mesh.orientation = PlaneMesh.FACE_Z
				cloth.mesh.subdivide_depth = 12
				cloth.mesh.subdivide_width = 3
				cloth.position = Vector3(x * 6.0, 2.75, deep + 1.0)
				cloth.set_surface_override_material(0, load("res://scenes/structures/town_exterior.gd")._cloth(Color(0.36, 0.2, 0.6)))
				cloth.set_meta("keep", true)
				root.add_child(cloth)
				_block(root, Vector3(x * 6.0, 4.65, deep + 0.95), Vector3(1.6, 0.08, 0.12), STEEL.lightened(0.2))
			_block(root, Vector3(0, 4.42, deep + 0.98), Vector3(6.2, 0.9, 0.16), STEEL)
			_lamp(root, Vector3(0, 3.94, deep + 1.0), Vector3(6.2, 0.05, 0.12), glow)
			_model(root, Art.ESSENTIALS + "Prop_SatelliteDish.gltf", 4.0, Vector3(0, high, -deep * 0.3))


static func _model(root: Node3D, path: String, longest: float, at: Vector3) -> void:
	if ResourceLoader.exists(path):
		Art.place_sized(root, path, longest, at)


static func _block(root: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.set_surface_override_material(0, _paint(color))
	mesh.position = at
	root.add_child(mesh)
	return mesh


static var _paints := {}


static func _paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.metallic = 0.3
		made.roughness = 0.6
		_paints[color] = made
	return _paints[color]


static func _lamp(root: Node3D, at: Vector3, size: Vector3, color: Color, power := 2.4) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.set_surface_override_material(0, Art.tint(color, power))
	mesh.position = at
	root.add_child(mesh)
