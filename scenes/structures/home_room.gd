extends RefCounted

## The inside of cabins, houses and manors, in the materials that show through their windows from outside, and the
## door that leads out of every structure.

const Exterior = preload("res://scenes/structures/structure_exterior.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const LOOKS := {
	"cabin": {"wall": Color(0.62, 0.45, 0.29), "foot": Color(0.36, 0.23, 0.14), "trim": Color(0.27, 0.17, 0.1), "deck": Color(0.42, 0.28, 0.17), "top": Color(0.5, 0.37, 0.25)},
	"house": {"wall": Color(0.76, 0.71, 0.61), "foot": Color(0.4, 0.49, 0.4), "trim": Color(0.36, 0.24, 0.15), "deck": Color(0.47, 0.32, 0.2), "top": Color(0.78, 0.75, 0.68)},
	"manor": {"wall": Color(0.7, 0.64, 0.54), "foot": Color(0.8, 0.77, 0.7), "trim": Color(0.82, 0.79, 0.72), "deck": Color(0.3, 0.18, 0.11), "top": Color(0.82, 0.8, 0.75)},
}
const WIDE := 2.9 # of a window
const LOW := 1.1
const HIGH := 3.2

static var _matt := {}
static var _view: ShaderMaterial


static func set_dark(dark: float) -> void:
	if _view != null:
		_view.set_shader_parameter("dark", dark)


static func build(walls: Node3D, ground: Node3D, type: String, cells: Vector2i, make: RefCounted, light: Color) -> void:
	var look: Dictionary = LOOKS[type]
	var wide := cells.x * Catalog.CELL
	var deep := cells.y * Catalog.CELL
	var floor_root := Node3D.new()
	ground.add_child(floor_root)
	if not Exterior._joined.has("deck_" + type): # made once, then only shown again
		_planks(floor_root, wide, deep, look.deck)
	Exterior._join(floor_root, "deck_" + type)
	var root := Node3D.new()
	walls.add_child(root)
	for i in cells.y:
		for x: float in ([-5.0, 5.0] if cells.x > 3 else [0.0]):
			make.light(Vector3(x, 3.4, -(i + 0.5) * Catalog.CELL), light, 2.4, 11.0)
	if not Exterior._joined.has("room_" + type):
		_shell(root, type, cells)
	Exterior._join(root, "room_" + type)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 2.4, -deep * 0.5)
	probe.size = Vector3(wide + 0.6, 5.6, deep + 0.6)
	probe.interior = true
	probe.box_projection = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.78, 0.72, 0.64)
	probe.ambient_color_energy = 0.55
	walls.add_child(probe)


## The plain parts behind a key, for putting them together ahead of time: see prepare() of the outside.
static func parts(nowhere: Node3D, key: String) -> Node3D:
	var root := Node3D.new()
	nowhere.add_child(root)
	if key.begins_with("way_out_"):
		_leaves(root, key.trim_prefix("way_out_"))
		return root
	var type := key.trim_prefix("deck_").trim_prefix("room_")
	var cells: Vector2i = Catalog.spec(type).inner
	if key.begins_with("deck_"):
		_planks(root, cells.x * Catalog.CELL, cells.y * Catalog.CELL, LOOKS[type].deck)
	else:
		_shell(root, type, cells)
	return root


static func _shell(root: Node3D, type: String, cells: Vector2i) -> void:
	var look: Dictionary = LOOKS[type]
	var wide := cells.x * Catalog.CELL
	var deep := cells.y * Catalog.CELL
	_wall(root, Vector3(-wide * 0.5 + 0.04, 0, -deep * 0.5), 90.0, cells.y, type, false)
	_wall(root, Vector3(wide * 0.5 - 0.04, 0, -deep * 0.5), -90.0, cells.y, type, false)
	_wall(root, Vector3(0, 0, -deep + 0.04), 0.0, cells.x, type, false)
	_wall(root, Vector3(0, 0, -0.55), 180.0, cells.x, type, true)
	# Under the ceiling: beams from wall to wall and a lamp on a cord below every second one.
	_box(root, Vector3(0, 5.1, -deep * 0.5), Vector3(wide + 0.6, 0.2, deep + 0.6), look.top)
	for i in range(0, cells.y * 2 + 1):
		if type == "cabin" or i % 2 == 0:
			_box(root, Vector3(0, 4.88, -i * 2.0 - (0.6 if i == 0 else 0.0)), Vector3(wide, 0.24, 0.2), look.trim)
	for i in cells.y:
		for x: float in ([-5.0, 5.0] if cells.x > 3 else [0.0]):
			_lamp(root, Vector3(x, 3.75, -(i + 0.5) * Catalog.CELL), look.trim)


static func _planks(root: Node3D, wide: float, deep: float, color: Color) -> void:
	_box(root, Vector3(0, -0.12, -deep * 0.5), Vector3(wide + 0.4, 0.2, deep + 0.4), color.darkened(0.6))
	var rows := int(wide / 0.4)
	for i in rows:
		var x := (i + 0.5) * 0.4 - wide * 0.5
		var from := 0.0
		var number := i
		while from < deep: # boards of unequal length, so that the joints do not line up
			var long := minf(2.2 + float((i * 7 + number * 5) % 9) * 0.35, deep - from)
			_box(root, Vector3(x, -0.02, -from - long * 0.5), Vector3(0.392, 0.04, long - 0.01), color.lightened([0.0, 0.05, 0.1, 0.02][(i * 3 + number) % 4]))
			from += long
			number += 1


## A wall seen from the room. at is the middle of its foot and the room lies on its +Z side.
static func _wall(root: Node3D, at: Vector3, yaw: float, many: int, type: String, door: bool) -> void:
	var look: Dictionary = LOOKS[type]
	var holder := Node3D.new()
	holder.position = at
	holder.rotation_degrees.y = yaw
	root.add_child(holder)
	var wide := many * Catalog.CELL
	for i in many:
		var x := (i + 0.5) * Catalog.CELL - wide * 0.5
		if door and i == many / 2:
			continue
		var opening := i % 2 == 0 or door
		if opening:
			_window(holder, x, type)
		else:
			_box(holder, Vector3(x, 2.5, -0.15), Vector3(4.0, 5.0, 0.3), look.wall)
		if type == "cabin": # boards
			for row in 9:
				var y := 1.25 + row * 0.42
				var low: float = 1.78 if opening and y < HIGH + 0.15 else 0.0
				for side: float in ([-1.0, 1.0] if low > 0.0 else [0.0]):
					_box(holder, Vector3(x + side * low, y, 0.005), Vector3(0.44 if low > 0.0 else 4.0, 0.025, 0.012), look.wall.darkened(0.45))
		elif type == "manor" and not opening: # a raised panel
			for y: float in [1.35, 4.2]:
				_box(holder, Vector3(x, y, 0.015), Vector3(2.8, 0.06, 0.03), look.trim)
			for side: float in [-1.4, 1.4]:
				_box(holder, Vector3(x + side, 2.775, 0.015), Vector3(0.06, 2.9, 0.03), look.trim)
		# Wainscot up to the sill, with upright joints.
		_box(holder, Vector3(x, 0.5, 0.02), Vector3(4.0, 1.0, 0.04), look.foot)
		for joint in 8:
			_box(holder, Vector3(x - 1.75 + joint * 0.5, 0.55, 0.042), Vector3(0.02, 0.8, 0.008), look.foot.darkened(0.4))
		_box(holder, Vector3(x, 1.02, 0.045), Vector3(4.0, 0.06, 0.09), look.trim)
		_box(holder, Vector3(x, 0.09, 0.045), Vector3(4.0, 0.18, 0.07), look.trim)
		_box(holder, Vector3(x, 4.9, 0.06), Vector3(4.0, 0.2, 0.14), look.trim)
	for side: float in [-1.0, 1.0]: # half of a corner post
		_box(holder, Vector3(side * (wide * 0.5 - 0.09), 2.5, 0.0), Vector3(0.2, 5.0, 0.24), look.trim)


static func _window(holder: Node3D, x: float, type: String) -> void:
	var look: Dictionary = LOOKS[type]
	var middle := (LOW + HIGH) * 0.5
	var tall := HIGH - LOW
	_box(holder, Vector3(x, LOW * 0.5, -0.15), Vector3(4.0, LOW, 0.3), look.wall)
	_box(holder, Vector3(x, (HIGH + 5.0) * 0.5, -0.15), Vector3(4.0, 5.0 - HIGH, 0.3), look.wall)
	for side: float in [-1.0, 1.0]:
		_box(holder, Vector3(x + side * (WIDE + 4.0) * 0.25, middle, -0.15), Vector3((4.0 - WIDE) * 0.5, tall, 0.3), look.wall)
		_box(holder, Vector3(x + side * (WIDE * 0.5 + 0.04), middle, 0.02), Vector3(0.1, tall + 0.2, 0.06), look.trim)
		Exterior._drape(holder, Vector3(x + side * (WIDE * 0.5 - 0.2), middle - 0.02, 0.13), Vector2(0.62, tall + 0.36), Exterior.TONES[type].cloth, 0.0)
	pane(holder, Vector3(x, middle, -0.25), Vector2(WIDE, tall))
	for bar: float in [-0.5, 0.0, 0.5]:
		_box(holder, Vector3(x + bar * WIDE, middle, -0.2), Vector3(0.08, tall, 0.08), look.trim)
	for y: float in [LOW + 0.03, LOW + tall * 0.7, HIGH - 0.03]:
		_box(holder, Vector3(x, y, -0.2), Vector3(WIDE, 0.08, 0.08), look.trim)
	_box(holder, Vector3(x, HIGH + 0.06, 0.03), Vector3(WIDE + 0.3, 0.12, 0.08), look.trim)
	_box(holder, Vector3(x, LOW - 0.02, 0.06), Vector3(WIDE + 0.3, 0.05, 0.2), look.trim)
	_box(holder, Vector3(x, HIGH + 0.17, 0.13), Vector3(WIDE + 0.7, 0.035, 0.035), Color(0.2, 0.17, 0.14))


## A pane with the view out of it.
static func pane(holder: Node3D, at: Vector3, size: Vector2) -> void:
	if _view == null:
		_view = ShaderMaterial.new()
		_view.shader = load("res://scenes/structures/view_outside.gdshader")
		_view.set_shader_parameter("dark", Exterior._dark)
	var glass := MeshInstance3D.new()
	glass.mesh = QuadMesh.new()
	glass.mesh.size = size
	glass.position = at
	glass.set_surface_override_material(0, _view)
	holder.add_child(glass)


static func _lamp(root: Node3D, at: Vector3, trim: Color) -> void:
	_box(root, Vector3(at.x, (at.y + 5.0) * 0.5, at.z), Vector3(0.03, 5.0 - at.y, 0.03), Color(0.08, 0.07, 0.06))
	var shade := _box(root, at, Vector3.ONE, trim.lerp(Color(0.85, 0.75, 0.58), 0.6))
	shade.mesh = CylinderMesh.new()
	shade.mesh.top_radius = 0.12
	shade.mesh.bottom_radius = 0.42
	shade.mesh.height = 0.34
	shade.mesh.radial_segments = 20
	shade.mesh.cap_bottom = false
	var bulb := MeshInstance3D.new()
	bulb.mesh = SphereMesh.new()
	bulb.mesh.radius = 0.13
	bulb.mesh.height = 0.26
	bulb.mesh.radial_segments = 12
	bulb.mesh.rings = 6
	bulb.position = at - Vector3(0, 0.12, 0)
	bulb.set_surface_override_material(0, _bright(Color(1.0, 0.84, 0.6)))
	root.add_child(bulb)


## The way out, in the wall cell around x = 0: the same pair of leaves as outside, with a lit sign above.
static func way_out(walls: Node3D, type: String, kind: String) -> void:
	var root := Node3D.new()
	walls.add_child(root)
	if not Exterior._joined.has("way_out_" + type):
		_leaves(root, type)
	Exterior._join(root, "way_out_" + type)
	var words := Label3D.new()
	words.text = "EXIT"
	words.font_size = 48
	words.pixel_size = 0.005
	words.outline_size = 0
	words.modulate = Exterior.GLOW[kind].lightened(0.5)
	words.rotation_degrees.y = 180.0
	words.position = Vector3(0, 4.21, -0.66)
	root.add_child(words)


static func _leaves(root: Node3D, type: String) -> void:
	var kind := str(Catalog.spec(type).kind)
	var home := kind == "home"
	var glow: Color = Exterior.GLOW[kind]
	var leaf: Color = Exterior.TONES[type].door if home else Color(0.3, 0.34, 0.39)
	var wall: Color = LOOKS[type].wall if home else Color(0.27, 0.29, 0.32)
	var trim: Color = LOOKS[type].trim if home else Color(0.13, 0.15, 0.18)
	var holder := Node3D.new()
	holder.rotation_degrees.y = 180.0
	root.add_child(holder)
	for side: float in [-1.0, 1.0]:
		_box(holder, Vector3(side * 1.77, 2.5, 0.22), Vector3(0.48, 5.0, 0.68), wall)
		_box(holder, Vector3(side * 1.52, 1.85, 0.56), Vector3(0.16, 3.7, 0.1), trim)
	_box(holder, Vector3(0, 4.35, 0.22), Vector3(3.1, 1.3, 0.68), wall)
	_box(holder, Vector3(0, 3.72, 0.56), Vector3(3.2, 0.18, 0.1), trim)
	_box(holder, Vector3(0, 1.8, 0.2), Vector3(3.06, 3.7, 0.3), leaf.darkened(0.3))
	_box(holder, Vector3(0, 1.8, 0.36), Vector3(0.05, 3.6, 0.04), Color(0.05, 0.05, 0.06))
	_box(holder, Vector3(0, 0.02, 0.5), Vector3(3.0, 0.05, 0.3), Color(0.45, 0.46, 0.48))
	for side: float in [-1.0, 1.0]:
		var x := side * 0.74
		_box(holder, Vector3(x, 0.75, 0.37), Vector3(1.08, 1.1, 0.06), leaf)
		_box(holder, Vector3(x, 2.55, 0.37), Vector3(1.08, 1.5, 0.06), leaf)
		pane(holder, Vector3(x, 2.6, 0.41), Vector2(0.62, 0.9))
		for edge: float in [-1.0, 1.0]:
			_box(holder, Vector3(x + edge * 0.34, 2.6, 0.41), Vector3(0.06, 1.02, 0.06), leaf.darkened(0.35))
			_box(holder, Vector3(x, 2.6 + edge * 0.48, 0.41), Vector3(0.74, 0.06, 0.06), leaf.darkened(0.35))
		_box(holder, Vector3(side * 0.16, 1.25, 0.45), Vector3(0.05, 0.6, 0.06), Color(0.7, 0.72, 0.75))
	_box(holder, Vector3(0, 4.2, 0.6), Vector3(1.3, 0.34, 0.1), Color(0.1, 0.11, 0.13))
	var strip := _box(holder, Vector3(0, 4.0, 0.62), Vector3(1.3, 0.05, 0.12), glow)
	strip.set_surface_override_material(0, _bright(glow))


## A post in each corner of a room made from the kit, whose panels do not meet there.
static func corners(walls: Node3D, wide: float, deep: float) -> void:
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.08, -deep + 0.08]:
			_box(walls, Vector3(side * (wide * 0.5 - 0.08), 2.5, z), Vector3(0.36, 5.0, 0.36), Color(0.13, 0.15, 0.18))


static func _box(root: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.position = at
	if not _matt.has(color):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.roughness = 0.62
		made.metallic_specular = 0.35
		_matt[color] = made
	mesh.set_surface_override_material(0, _matt[color])
	root.add_child(mesh)
	return mesh


static func _bright(color: Color) -> StandardMaterial3D:
	var key := "lit %s" % color
	if not _matt.has(key):
		_matt[key] = preload("res://game/art.gd").tint(color, 3.0)
	return _matt[key]
