extends RefCounted

## Assembles textured buildings with thick walls, real openings and matching box collision.
## All sizes are metres. Create one per building, add parts, then call finish().

const WALL := 0.24
const SURFACE_DIR := "res://art/world/surfaces/"
const MATERIAL_DIR := "res://world/materials/"
## Metres covered by one repeat of each texture.
const TILE := {"metal_green": 3.2, "metal_roof": 3.2, "brick": 2.0, "concrete": 3.0, "concrete_worn": 3.0, "planks": 1.6}
const PLAIN := {
	"steel": Color(0.2, 0.21, 0.22), "trim": Color(0.62, 0.6, 0.54), "sign": Color(0.13, 0.16, 0.17),
	"glass": Color(0.42, 0.55, 0.6, 0.45), "lamp": Color(1.0, 0.9, 0.7),
}

var node := Node3D.new()
var _surfaces := {}
var _body := StaticBody3D.new()


func _init(label: String) -> void:
	node.name = label
	_body.name = "Body"
	_body.collision_layer = 1
	_body.collision_mask = 0
	node.add_child(_body)


## Adds a box. inner is used on the -Z face, for walls whose inside differs from the outside.
func box(center: Vector3, size: Vector3, material: String, solid := true, at := Transform3D.IDENTITY, inner := "", uv_from := Vector3.ZERO) -> void:
	var h := size * 0.5
	for axis in 3:
		for side in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			if axis == 1:
				u = Vector3.RIGHT
				v = Vector3.BACK
			else:
				v = Vector3.UP
				u = Vector3.RIGHT if axis == 2 else Vector3.BACK
			var middle := center + normal * h[axis]
			var du := u * h.dot(u)
			var dv := v * h.dot(v)
			var name := inner if inner != "" and axis == 2 and side < 0.0 else material
			_quad(name, [middle - du - dv, middle + du - dv, middle + du + dv, middle - du + dv], normal, u, v, at, uv_from)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		_collide(shape, at * Transform3D(Basis.IDENTITY, center))


## Builds a wall from a to b (x, z), its outside on the right when looking from a to b.
## openings: [{at, width, bottom, top, kind}] where at is the centre measured from a, and kind is
## "open", "window" or "shutter" (closed roller door).
func wall(a: Vector2, b: Vector2, base: float, height: float, outer: String, inner: String, openings: Array = [], thickness := WALL, solid := true, framed := true) -> void:
	var length := a.distance_to(b)
	var along := Vector3(b.x - a.x, 0, b.y - a.y) / length
	var at := Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(a.x, base, a.y))
	var cursor := 0.0
	for gap: Dictionary in openings:
		var left: float = gap.at - gap.width * 0.5
		var right: float = gap.at + gap.width * 0.5
		var bottom: float = minf(gap.bottom, height)
		var top: float = minf(gap.top, height)
		_wall_part(cursor, left, 0.0, height, thickness, outer, inner, at, solid)
		_wall_part(left, right, 0.0, bottom, thickness, outer, inner, at, solid)
		_wall_part(left, right, top, height, thickness, outer, inner, at, solid)
		if framed:
			_frame(gap, at)
		cursor = right
	_wall_part(cursor, length, 0.0, height, thickness, outer, inner, at, solid)


func _wall_part(left: float, right: float, bottom: float, top: float, thickness: float, outer: String, inner: String, at: Transform3D, solid: bool) -> void:
	if right - left < 0.01 or top - bottom < 0.01:
		return
	box(Vector3((left + right) * 0.5, (bottom + top) * 0.5, 0), Vector3(right - left, top - bottom, thickness), outer, solid, at, inner)


func _frame(gap: Dictionary, at: Transform3D) -> void:
	var w: float = gap.width
	var tall: float = gap.top - gap.bottom
	var mid: float = (gap.top + gap.bottom) * 0.5
	var depth := WALL + 0.1
	for side in [-1.0, 1.0]:
		box(Vector3(gap.at + side * (w * 0.5 + 0.03), mid, 0), Vector3(0.12, tall + 0.18, depth), "trim", false, at)
	box(Vector3(gap.at, gap.top + 0.03, 0), Vector3(w, 0.12, depth), "trim", false, at)
	if gap.kind == "open":
		return
	box(Vector3(gap.at, gap.bottom - 0.03, 0), Vector3(w, 0.12, depth + 0.1), "trim", false, at)
	if gap.kind == "shutter":
		box(Vector3(gap.at, mid, 0), Vector3(w, tall, 0.1), "metal_roof", true, at)
		return
	box(Vector3(gap.at, mid, 0), Vector3(w, tall, 0.03), "glass", true, at)
	box(Vector3(gap.at, mid, 0), Vector3(w, 0.05, 0.07), "steel", false, at)
	var panes := maxi(2, roundi(w / 0.7))
	for i in range(1, panes):
		box(Vector3(gap.at - w * 0.5 + w * i / panes, mid, 0), Vector3(0.05, tall, 0.07), "steel", false, at)


## Triangular wall end that closes a pitched roof. a to b runs along its base, outside on the right.
func gable(a: Vector2, b: Vector2, base: float, rise: float, outer: String, inner: String) -> void:
	var length := a.distance_to(b)
	var along := Vector3(b.x - a.x, 0, b.y - a.y) / length
	var at := Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), Vector3(a.x, base, a.y))
	var points := PackedVector3Array()
	for side in [1.0, -1.0]:
		var z: float = WALL * 0.5 * side
		var face := [Vector3(0, 0, z), Vector3(length, 0, z), Vector3(length * 0.5, rise, z)]
		_polygon(outer if side > 0.0 else inner, face, Vector3(0, 0, side), Vector3.RIGHT, Vector3.UP, at, Vector3(0, -base, 0))
		points.append_array(PackedVector3Array(face))
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	_collide(hull, at)


## Pitched roof over a footprint centred on the origin, with its ridge along X.
func pitched_roof(width: float, depth: float, eaves: float, rise: float, overhang: float, material: String, under: String) -> void:
	var run := depth * 0.5
	var angle := atan2(rise, run)
	var slab := run / cos(angle) + overhang
	for side in [-1.0, 1.0]:
		var tilt := Basis(Vector3.RIGHT, side * angle)
		var out := tilt * Vector3(0, 0, side)
		var middle: Vector3 = Vector3(0, eaves + rise, 0) + out * slab * 0.5 + tilt * Vector3.UP * 0.07
		var at := Transform3D(tilt, middle)
		box(Vector3.ZERO, Vector3(width + overhang * 2.0, 0.08, slab), material, true, at)
		box(Vector3(0, -0.06, 0), Vector3(width + overhang * 2.0 - 0.06, 0.04, slab - 0.06), under, false, at)
	box(Vector3(0, eaves + rise + 0.14, 0), Vector3(width + overhang * 2.0 + 0.04, 0.1, 0.36), "steel", false)


func sign_board(text: String, at: Transform3D, width: float, height := 0.62) -> void:
	box(Vector3.ZERO, Vector3(width, height, 0.08), "sign", false, at)
	box(Vector3(0, height * 0.5 + 0.02, 0), Vector3(width + 0.08, 0.05, 0.12), "trim", false, at)
	box(Vector3(0, -height * 0.5 - 0.02, 0), Vector3(width + 0.08, 0.05, 0.12), "trim", false, at)
	var label := Label3D.new()
	label.name = "Sign " + text.capitalize()
	label.text = text
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = height * 0.62 / 96.0
	label.modulate = Color(0.93, 0.87, 0.7)
	label.shaded = true
	label.transform = at * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.05))
	node.add_child(label)


func lamp(at: Vector3, reach := 8.0, energy := 1.1) -> void:
	box(at, Vector3(1.1, 0.08, 0.22), "steel", false)
	box(at - Vector3(0, 0.05, 0), Vector3(1.0, 0.04, 0.15), "lamp", false)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.position = at - Vector3(0, 0.35, 0)
	light.light_color = Color(1.0, 0.88, 0.7)
	light.light_energy = energy
	light.omni_range = reach
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	node.add_child(light)


## Writes the meshes into one node and returns the building, ready to pack or place.
func finish() -> Node3D:
	var mesh := ArrayMesh.new()
	for material: String in _surfaces:
		var tool: SurfaceTool = _surfaces[material]
		tool.index()
		tool.generate_tangents()
		tool.set_material(material_for(material))
		tool.commit(mesh)
	var instance := MeshInstance3D.new()
	instance.name = "Mesh"
	instance.mesh = mesh
	node.add_child(instance)
	return node


static func material_for(label: String) -> Material:
	var path := MATERIAL_DIR + label + ".tres"
	if ResourceLoader.exists(path):
		return load(path)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MATERIAL_DIR))
	var material := StandardMaterial3D.new()
	if PLAIN.has(label):
		material.albedo_color = PLAIN[label]
		material.roughness = 0.7
		if label == "glass":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.roughness = 0.12
		elif label == "lamp":
			material.emission_enabled = true
			material.emission = PLAIN[label]
			material.emission_energy_multiplier = 1.6
	else:
		material.albedo_texture = load(SURFACE_DIR + label + "_albedo.png")
		material.normal_enabled = true
		material.normal_texture = load(SURFACE_DIR + label + "_normal.png")
		material.roughness_texture = load(SURFACE_DIR + label + "_rough.png")
	ResourceSaver.save(material, path)
	return load(path)


func _quad(material: String, corners: Array, normal: Vector3, u: Vector3, v: Vector3, at: Transform3D, uv_from: Vector3) -> void:
	_polygon(material, [corners[0], corners[1], corners[2]], normal, u, v, at, uv_from)
	_polygon(material, [corners[0], corners[2], corners[3]], normal, u, v, at, uv_from)


func _polygon(material: String, corners: Array, normal: Vector3, u: Vector3, v: Vector3, at: Transform3D, uv_from: Vector3) -> void:
	if not _surfaces.has(material):
		var made := SurfaceTool.new()
		made.begin(Mesh.PRIMITIVE_TRIANGLES)
		_surfaces[material] = made
	var tool: SurfaceTool = _surfaces[material]
	var tile: float = TILE.get(material, 1.0)
	# Godot draws the side whose corners run clockwise.
	if (corners[1] - corners[0]).cross(corners[2] - corners[0]).dot(normal) > 0.0:
		corners = [corners[0], corners[2], corners[1]]
	for corner: Vector3 in corners:
		var spot := corner - uv_from
		tool.set_normal((at.basis * normal).normalized())
		tool.set_uv(Vector2(spot.dot(u), -spot.dot(v)) / tile)
		tool.add_vertex(at * corner)


func _collide(shape: Shape3D, at: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.name = "Shape%d" % _body.get_child_count()
	collision.shape = shape
	collision.transform = at
	_body.add_child(collision)
