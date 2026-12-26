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
const GLOW := {"home": Color(1.0, 0.76, 0.42), "shop": Color(0.3, 0.9, 1.0), "workshop": Color(1.0, 0.5, 0.2), "hall": Color(0.7, 0.5, 1.0), "work": Color(0.5, 0.9, 1.0), "town": Color(0.4, 1.0, 0.85)}

var index := 0
var type := "cabin"
var finish := -1
var steps := 0.0 # length of the stairs, 0 without any
var _art: Node3D
var _sign: Label3D


func setup(structure_index: int, structure_type: String, slot: int, ground: float, stairs := 0.0) -> void:
	index = structure_index
	steps = stairs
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
		_sign = Label3D.new()
		_sign.pixel_size = 0.008
		_sign.font_size = 64
		_sign.outline_size = 10
		_sign.modulate = GLOW[str(Catalog.spec(type).kind)]
		_sign.position = Vector3(0, 4.42, Catalog.spec(type).outer.y * 2.0 + 1.12)
		_sign.visibility_range_end = 70.0
		add_child(_sign)
	_sign.text = title
	if finish != paint:
		finish = paint
		load("res://game/furniture_models.gd").paint(_art, finish)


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
	var looks: Dictionary = {
		"home": [["WallAstra_Straight_Window", "TopAstra_Straight"], ["WallAstra_Straight", "TopAstra_Straight"]],
		"shop": [["WallWindow_Straight", "TopWindow_Straight"], ["WallWideBand_Straight", "TopSimple_Straight"]],
		"workshop": [["WallPipe_Straight", "TopCables_Straight"], ["WallBand_Straight", "TopPlates_Straight"]],
		"hall": [["WallWideBand_Straight_TallBand", "TopSimple_Straight"], ["WallWindow_Straight", "TopWindow_Straight"]],
	}
	_block(root, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH - 0.02, half.y * 2.0), STEEL)
	_block(root, Vector3(0, 0.06, half.y - 0.35), Vector3(4.4, 0.12, 1.3), STEEL.lightened(0.12))
	_storey(root, cells, 0.0, looks[kind], true, glow)
	var top := Catalog.HEIGHT
	if int(spec.storeys) > 1:
		var upper := Vector2i(cells.x - 2, maxi(2, cells.y - 1)) if cells.x > 3 else Vector2i(cells.x, cells.y - 1)
		var holder := Node3D.new()
		holder.position = Vector3(0, top + 0.6, (upper.y - cells.y) * 2.0)
		root.add_child(holder)
		_storey(holder, upper, 0.0, looks[kind], false, glow)
	_trimmings(root, kind, cells, top + 0.6, half, glow, int(spec.storeys))
	return root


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
static func _storey(root: Node3D, cells: Vector2i, y: float, look: Array, door: bool, glow: Color) -> void:
	var make := KitRoom.new(root)
	var wide := cells.x * 4.0
	var deep := cells.y * 4.0
	for i in cells.x:
		var x := (i + 0.5) * 4.0 - wide * 0.5
		for piece: String in look[(i + 1) % 2]:
			make.kit(piece, Vector3(x, y, -deep * 0.5 - 2.4), KitRoom.TURN["S"])
			if not (door and i == cells.x / 2):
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
			_lamp(root, Vector3(0, roof + 1.5, 0), Vector3(5.0, 1.6, 0.12), glow, 0.8)
			_block(root, Vector3(0, roof + 1.5, 0), Vector3(5.4, 2.0, 0.08), STEEL)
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
				_block(root, Vector3(x * wide * 0.62, 3.0, deep + 0.98), Vector3(1.5, 3.6, 0.06), glow.darkened(0.55))
				_lamp(root, Vector3(x * wide * 0.62, 4.0, deep + 1.02), Vector3(0.9, 0.12, 0.04), glow)
				_lamp(root, Vector3(x * wide * 0.62, 2.0, deep + 1.02), Vector3(0.9, 0.12, 0.04), glow)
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
