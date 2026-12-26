extends Node3D

## Meridian Station as it hangs in space: a wheel of homes round a hub, spokes, docking arms and wings of solar cells.
## About 230 m across. Everything is made here, in metres, and drawn by one shader.

const HULL = preload("res://scenes/space/shaders/station_hull.gdshader")
const RIM := 95.0

var _skins := {}


func _ready() -> void:
	# The wheel, with a lit corridor all the way round and a smaller wheel above.
	_turned(_ring(RIM, 9.0, 8.0, 3.0), "homes", 128)
	_turned(_ring(RIM, 10.2, 1.6, 0.5), "dark", 128)
	_turned(_ring(47.0, 4.5, 3.6, 1.4), "homes", 96, 34.0)
	_turned([Vector2(105.35, -0.35), Vector2(105.35, 0.35)], "lamp", 128)
	# The hub.
	_turned([Vector2(0, -84), Vector2(3, -84), Vector2(5, -78), Vector2(5, -62), Vector2(13, -56), Vector2(13, -32), Vector2(9, -28), Vector2(9, -16)], "plates", 40)
	_turned([Vector2(9, -16), Vector2(20, -11), Vector2(20, 11), Vector2(14, 16), Vector2(14, 25)], "homes", 48)
	_turned([Vector2(14, 25), Vector2(22, 29), Vector2(22, 39), Vector2(15, 44), Vector2(10, 46), Vector2(10, 60), Vector2(6, 64)], "homes", 40)
	_turned([Vector2(6, 64), Vector2(2.2, 66), Vector2(1.4, 70), Vector2(0.5, 104), Vector2(0, 104)], "dark", 16)
	for y in [-44.0, 52.0]:
		_turned([Vector2(14.2 if y < 0.0 else 11.2, y - 0.5), Vector2(14.2 if y < 0.0 else 11.2, y + 0.5)], "lamp", 40)
	for i in 6:
		var way := Basis(Vector3.UP, TAU * i / 6.0)
		_tube(way * Vector3(18, 0, 0), way * Vector3(RIM - 8.0, 0, 0), 3.2 if i % 2 == 0 else 1.5, "homes" if i % 2 == 0 else "dark")
		_tube(way * Vector3(17, 9, 0), way * Vector3(RIM - 8.0, 5, 0), 0.6, "dark")
		_tube(way * Vector3(17, -9, 0), way * Vector3(RIM - 8.0, -5, 0), 0.6, "dark")
		if i % 2 == 0:
			_tube(way * Vector3(20, 34, 0), way * Vector3(43, 34, 0), 1.4, "plates")
			_box(Transform3D(way, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(RIM, 9.5, 0)), Vector3(12, 5, 22), "plates")
			_box(Transform3D(way, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(RIM, -9.5, 0)), Vector3(10, 5, 15), "dark")
	# Docking arms, each with a lit mouth.
	for i in 4:
		var way := Basis(Vector3.UP, TAU * (i + 0.5) / 4.0)
		_box(Transform3D(way, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(111, 0, 0)), Vector3(16, 6, 9), "plates")
		_box(Transform3D(way, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(120, 0, 0)), Vector3(4, 8, 12), "dark")
		_box(Transform3D(way, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(122.1, 0, 0)), Vector3(0.3, 5, 8), "lamp")
		_blink(way * Vector3(120, 5, 0), Color(1.0, 0.2, 0.12), i * 0.25)
	# Wings of solar cells on booms below the wheel.
	for i in 2:
		var way := Basis(Vector3.UP, PI * i + 0.35)
		_tube(way * Vector3(12, -46, 0), way * Vector3(96, -46, 0), 1.1, "dark")
		for k in 4:
			for side: float in [-1.0, 1.0]:
				_box(Transform3D(way, Vector3.ZERO) * Transform3D(Basis(Vector3.RIGHT, 0.28), Vector3(32 + k * 18.5, -46, side * 15.0)), Vector3(16.5, 0.4, 25), "cells")
	for spot: Vector3 in [Vector3(0, 104.5, 0), Vector3(0, -85, 0)]:
		_blink(spot, Color(1.0, 0.95, 0.85), 0.5)


func _process(delta: float) -> void:
	rotate_y(delta * 0.012)


func _skin(kind: String) -> Material:
	if _skins.has(kind):
		return _skins[kind]
	var out: Material
	if kind == "lamp":
		out = StandardMaterial3D.new()
		out.albedo_color = Color.BLACK
		out.emission_enabled = true
		out.emission = Color(0.45, 0.82, 1.0)
		out.emission_energy_multiplier = 1.8
	else:
		out = ShaderMaterial.new()
		out.shader = HULL
		out.set_shader_parameter("paint", {"homes": Color(0.52, 0.54, 0.57), "plates": Color(0.4, 0.42, 0.46), "dark": Color(0.16, 0.17, 0.2)}.get(kind, Color.WHITE))
		out.set_shader_parameter("windows", 0.42 if kind == "homes" else 0.0)
		out.set_shader_parameter("cells", kind == "cells")
	_skins[kind] = out
	return out


## A ring with cut corners, as a cut to turn round the middle.
func _ring(middle: float, wide: float, high: float, cut: float) -> Array:
	return [Vector2(middle - wide, -high + cut), Vector2(middle - wide + cut, -high), Vector2(middle + wide - cut, -high), Vector2(middle + wide, -high + cut),
		Vector2(middle + wide, high - cut), Vector2(middle + wide - cut, high), Vector2(middle - wide + cut, high), Vector2(middle - wide, high - cut), Vector2(middle - wide, -high + cut)]


## Turns a cut (distance from the middle, height) all the way round. It runs with the outside on its right.
func _turned(cut: Array, kind: String, steps: int, lift := 0.0) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in cut.size() - 1:
		var a: Vector2 = cut[i]
		var b: Vector2 = cut[i + 1]
		var way := (b - a).normalized()
		var out := Vector2(way.y, -way.x)
		# A whole number of plates goes round, so that there is no odd one at the end.
		var round_trip := maxf(9.0, roundf(TAU * (a.x + b.x) * 0.5 / 9.0) * 9.0)
		for k in steps:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]:
				var angle := TAU * (k + corner.x) / steps
				var spot: Vector2 = b if corner.y == 1 else a
				tool.set_normal(Vector3(cos(angle) * out.x, out.y, sin(angle) * out.x))
				tool.set_uv(Vector2(round_trip * (k + corner.x) / steps, along + (a.distance_to(b) if corner.y == 1 else 0.0)))
				tool.add_vertex(Vector3(cos(angle) * spot.x, spot.y + lift, sin(angle) * spot.x))
		along += a.distance_to(b)
	_show(tool.commit(), Transform3D.IDENTITY, kind)


func _tube(from: Vector3, to: Vector3, thick: float, kind: String) -> void:
	var long := from.distance_to(to)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 12:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]:
			var angle := TAU * (k + corner.x) / 12.0
			var out := Vector3(cos(angle), 0, sin(angle))
			tool.set_normal(out)
			tool.set_uv(Vector2(long * corner.y, thick * angle))
			tool.add_vertex(out * thick + Vector3.UP * long * corner.y)
	_show(tool.commit(), Transform3D(Basis(Quaternion(Vector3.UP, (to - from).normalized())), from), kind)


func _box(at: Transform3D, size: Vector3, kind: String) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI), Basis(Vector3.UP, PI * 0.5), Basis(Vector3.UP, -PI * 0.5), Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3.RIGHT, -PI * 0.5)]:
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var spot := face * Vector3(corner.x, corner.y, 1.0) * size * 0.5
			var flat := face.inverse() * spot
			tool.set_normal(face * Vector3.BACK)
			tool.set_uv(Vector2(flat.x, flat.y) + size.abs().length() * Vector2.ONE)
			tool.add_vertex(spot)
	_show(tool.commit(), at, kind)


func _show(mesh: Mesh, at: Transform3D, kind: String) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.transform = at
	part.material_override = _skin(kind)
	add_child(part)


## A warning light: bright for a moment, then dark.
func _blink(at: Vector3, color: Color, later: float) -> void:
	var part := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.9
	ball.height = 1.8
	ball.radial_segments = 12
	ball.rings = 6
	part.mesh = ball
	part.position = at
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color.BLACK
	paint.emission_enabled = true
	paint.emission = color
	part.material_override = paint
	add_child(part)
	var beat := create_tween().set_loops()
	beat.tween_interval(0.1 + later)
	beat.tween_property(paint, "emission_energy_multiplier", 6.0, 0.08)
	beat.tween_property(paint, "emission_energy_multiplier", 0.1, 0.5)
	beat.tween_interval(1.4 - later)
