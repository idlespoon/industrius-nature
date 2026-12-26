extends MeshInstance3D

## A round pool or puddle. It is only seen and splashed in: nobody can swim in water this shallow.

const Fx = preload("res://scenes/world/water_fx.gd")

var radius := 1.0
static var _paints := {}
static var _disc: ArrayMesh


static func make(wide: float, color: Color, glow: float) -> MeshInstance3D:
	var pool := new()
	pool.radius = wide
	pool.mesh = disc()
	pool.scale = Vector3(wide, 1.0, wide)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.visibility_range_end = 60.0 + wide * 12.0
	var key := "%s %.2f" % [color.to_html(), glow]
	if not _paints.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = load("res://scenes/world/water_pool.gdshader")
		paint.set_shader_parameter("color", color)
		paint.set_shader_parameter("glow", glow)
		Fx.follow(paint)
		_paints[key] = paint
	pool.material_override = _paints[key]
	return pool


func _ready() -> void:
	add_to_group("water_pool")
	Fx.start(get_tree())


func surface_height(at: Vector3) -> float:
	var here := global_position
	if absf(at.y - here.y) > 3.0 or Vector2(at.x - here.x, at.z - here.z).length_squared() > radius * radius:
		return NAN
	return here.y if is_visible_in_tree() else NAN


static func disc() -> ArrayMesh:
	if _disc != null:
		return _disc
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 40:
		var a := Vector2.from_angle(TAU * i / 40.0)
		var b := Vector2.from_angle(TAU * (i + 1) / 40.0)
		for at: Vector2 in [Vector2.ZERO, a, b]:
			tool.set_normal(Vector3.UP)
			tool.set_tangent(Plane(1, 0, 0, 1))
			tool.set_uv(at * 0.5 + Vector2(0.5, 0.5))
			tool.add_vertex(Vector3(at.x, 0, at.y))
	_disc = tool.commit()
	return _disc
