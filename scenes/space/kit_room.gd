extends RefCounted

## Puts together rooms from the modular wall kit. Art only; collision is added by the caller.

const Art = preload("res://game/art.gd")
const CELL := 4.0
const HEIGHT := 5.0
const TURN := {"W": 0.0, "N": -90.0, "E": 180.0, "S": 90.0}

var root: Node3D
var closed_ends := false ## The deep west and east walls get a plate at both ends, or one sees out past them.

static var _worn := {}


func _init(parent: Node3D) -> void:
	root = parent


func kit(piece: String, at: Vector3, yaw := 0.0, tilt := Vector3.ZERO) -> Node3D:
	var turn := Basis.from_euler(Vector3(deg_to_rad(tilt.x), deg_to_rad(yaw), deg_to_rad(tilt.z)))
	var made := Art.place(root, Art.KIT + piece + ".gltf", Transform3D(turn, at))
	if piece.begins_with("WallAstra_Straight_Flat") or piece == "WallPipe_Straight":
		_wear(made)
	return made


## Seams, bolts and dirt on the big white panels.
static func _wear(piece: Node3D) -> void:
	for part: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count() if part.mesh != null else 0:
			if part.mesh.surface_get_material(i) == null or part.mesh.surface_get_material(i).resource_name != "MI_Trim_03":
				continue
			var paint := part.get_active_material(i)
			if not _worn.has(paint):
				var copy := paint.duplicate() as Material
				copy.next_pass = ShaderMaterial.new()
				copy.next_pass.shader = load("res://scenes/space/shaders/wall_wear.gdshader")
				_worn[paint] = copy
			part.set_surface_override_material(i, _worn[paint])


func prop(piece: String, at: Vector3, yaw := 0.0) -> Node3D:
	return Art.place(root, Art.ESSENTIALS + piece + ".gltf", Art.at(at, yaw))


## One room of kit pieces. sides maps N/S/E/W to a list of [wall, top] per cell; null leaves a gap.
func room(from: Vector2, cells: Vector2i, floors: Array, ceiling: String, sides: Dictionary) -> void:
	for x in cells.x:
		for z in cells.y:
			var middle := Vector3(from.x + (x + 0.5) * CELL, 0, from.y + (z + 0.5) * CELL)
			kit(floors[(x + z) % floors.size()], middle, 90.0 if (x + z) % 2 else 0.0)
			kit(ceiling, middle + Vector3(0, HEIGHT, 0), 0.0, Vector3(180, 0, 0))
	for side: String in sides:
		var row: Array = sides[side]
		for i in row.size():
			if row[i] == null:
				continue
			var cell := Vector2(i, 0 if side == "N" else cells.y - 1) if side in ["N", "S"] else Vector2(0 if side == "W" else cells.x - 1, i)
			var at := Vector3(from.x + (cell.x + 0.5) * CELL, 0, from.y + (cell.y + 0.5) * CELL)
			for piece: String in row[i]:
				kit(piece, at, TURN[side])
	var size := Vector2(cells) * CELL
	if closed_ends:
		for side: String in ["W", "E"]:
			var ends := [[0.06, sides[side][0]], [size.y - 0.06, sides[side][-1]]]
			for i in range(1, cells.y): # and where a straight wall meets a leaning one
				if str(sides[side][i]) != str(sides[side][i - 1]):
					ends.append([i * CELL, "Window"])
			for end: Array in ends:
				var z := float(end[0])
				var beside: Variant = end[1]
				var deep := 0.95 if beside == null or "Window" in str(beside) else 2.4 # longer, but not in view of a window
				var plate := MeshInstance3D.new()
				plate.mesh = BoxMesh.new()
				plate.mesh.size = Vector3(deep, HEIGHT, 0.08)
				plate.mesh.material = Art.tint(Color(0.05, 0.06, 0.08), 0.0)
				plate.position = Vector3(from.x - deep * 0.5 if side == "W" else from.x + size.x + deep * 0.5, HEIGHT * 0.5, from.y + z)
				root.add_child(plate)
	var probe := ReflectionProbe.new()
	probe.position = Vector3(from.x + size.x * 0.5, 2.4, from.y + size.y * 0.5)
	probe.size = Vector3(size.x + 0.6, 5.6, size.y + 0.6)
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.4
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.55, 0.68, 0.8)
	probe.ambient_color_energy = 0.55
	root.add_child(probe)


func light(at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.35
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	root.add_child(light)
	return light
