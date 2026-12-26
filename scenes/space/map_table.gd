extends Node3D

## The map over the table in the cockpit: the worlds of the system the ship is in, where they really are, and the ship among
## them. Its middle lies on the table. Art only, on the players' side.

const Galaxy = preload("res://game/galaxy.gd")

const REACH := 0.78 ## Metres from the middle to the farthest world.
const SIZE := {"gas": 0.12, "planet": 0.082, "moon": 0.045, "station": 0.035}
const LIFT := 0.3 ## Height of the plane that the ship flies in.

var slot := -1
var _system := ""
var _middle := Vector3.ZERO
var _scale := 1.0
var _worlds: Node3D
var _ship: Node3D
var _drop: MeshInstance3D
var _wait := 0.0

static var _made := {}


func _ready() -> void:
	var plate := MeshInstance3D.new()
	plate.mesh = QuadMesh.new()
	plate.mesh.size = Vector2.ONE * (REACH + 0.14) * 2.0
	plate.mesh.orientation = PlaneMesh.FACE_Y
	plate.material_override = _paint("plate")
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plate)
	_ship = Node3D.new()
	add_child(_ship)
	var arrow := MeshInstance3D.new()
	arrow.mesh = PrismMesh.new()
	arrow.mesh.size = Vector3(0.05, 0.085, 0.012)
	arrow.rotation.x = -PI * 0.5
	arrow.material_override = _light(Color(1.0, 0.72, 0.25), 1.0)
	_ship.add_child(arrow)
	_drop = _line(Color(1.0, 0.72, 0.25), 0.55)
	add_child(_drop)


## The table's own top is one bright blue light, which drowns the map: dark glass instead.
static func darken(desk: Node3D) -> void:
	var parts: Array = desk.find_children("*", "MeshInstance3D", true, false)
	if desk is MeshInstance3D:
		parts.append(desk)
	for part: MeshInstance3D in parts:
		for i in part.mesh.get_surface_count():
			var paint := part.get_active_material(i) as BaseMaterial3D
			if paint == null or not paint.emission_enabled:
				continue
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.012, 0.03, 0.045)
			glass.metallic = 0.2
			glass.roughness = 0.22
			part.set_surface_override_material(i, glass)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not Fleet.ships.has(slot):
		return
	var data: Dictionary = Fleet.ships[slot]
	if str(data.system) != _system and Galaxy.SYSTEMS.has(str(data.system)):
		_build(str(data.system))
	_wait -= delta
	if _wait > 0.0 or _system.is_empty():
		return
	_wait = 0.05
	var at := _place(data.pos)
	var turn := Basis(data.rot as Quaternion)
	var body: Dictionary = Galaxy.site_body(str(data.site)) if Galaxy.SITES.has(str(data.site)) else {}
	if not body.is_empty() and str(data.mode) != "flying": # holding above a world, or standing on it
		var round := Time.get_ticks_msec() * 0.0004
		var far := float(SIZE.get(str(body.kind), 0.08)) + 0.045
		at = _place(body.at) + Vector3(cos(round), 0.12, sin(round)) * far
		turn = Basis(Vector3.UP, -round + PI)
	var flat := Vector2(at.x, at.z).limit_length(REACH + 0.08)
	at = Vector3(flat.x, clampf(at.y, 0.05, 0.75), flat.y)
	_ship.position = at
	_ship.basis = turn.orthonormalized()
	_stand(_drop, at)


func _place(at: Vector3) -> Vector3:
	return (at - _middle) * _scale + Vector3(0, LIFT, 0)


func _build(system: String) -> void:
	_system = system
	if _worlds != null:
		_worlds.queue_free()
	_worlds = Node3D.new()
	add_child(_worlds)
	var bodies: Dictionary = Galaxy.SYSTEMS[system].bodies
	var room := AABB(Vector3.ZERO, Vector3.ZERO) # ships arrive near the origin
	for body: Dictionary in bodies.values():
		room = room.expand(body.at)
	_middle = room.get_center()
	var far := 1.0
	for body: Dictionary in bodies.values():
		far = maxf(far, Vector2(body.at.x - _middle.x, body.at.z - _middle.z).length())
	_scale = REACH / maxf(far, Vector2(_middle.x, _middle.z).length())
	var taken: Array[Vector3] = []
	for body: Dictionary in bodies.values():
		var at := _place(body.at)
		at.y = clampf(at.y, 0.13, 0.6)
		for other in taken: # one above the other rather than one name through the other
			if Vector2(at.x - other.x, at.z - other.z).length() < 0.34 and absf(at.y - other.y) < 0.2:
				at.y = other.y + 0.2
		taken.append(at)
		if str(body.kind) == "belt":
			_belt(at, hash(str(body.name)))
		else:
			_world(body, at)


func _world(body: Dictionary, at: Vector3) -> void:
	var size := float(SIZE.get(str(body.kind), 0.08))
	var color := Color(0.55, 0.85, 1.0)
	if body.has("colors"):
		color = (body.colors[1] as Color).lerp(body.colors[0], 0.35)
		color = Color.from_hsv(color.h, minf(color.s * 1.15, 1.0), 0.95)
	var ball := MeshInstance3D.new()
	if str(body.kind) == "station":
		ball.mesh = TorusMesh.new()
		ball.mesh.outer_radius = size
		ball.mesh.inner_radius = size * 0.72
		ball.material_override = _light(color, 0.9)
		ball.rotation.x = 0.4
	else:
		ball.mesh = SphereMesh.new()
		ball.mesh.radius = size
		ball.mesh.height = size * 2.0
		ball.material_override = _paint("ball").duplicate()
		ball.material_override.set_shader_parameter("tint", color)
	ball.position = at
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_worlds.add_child(ball)
	ball.create_tween().set_loops().tween_property(ball, "rotation:y", TAU, 40.0).from(0.0)
	if bool(body.get("rings", false)):
		var ring := MeshInstance3D.new()
		ring.mesh = TorusMesh.new()
		ring.mesh.outer_radius = size * 1.9
		ring.mesh.inner_radius = size * 1.45
		ring.scale.y = 0.03
		ring.rotation.z = 0.35
		ring.position = at
		ring.material_override = _light(color, 0.45)
		_worlds.add_child(ring)
	var stem := _line(Color(0.35, 0.8, 1.0), 0.4)
	_worlds.add_child(stem)
	_stand(stem, at - Vector3(0, size, 0))
	var name_tag := Label3D.new()
	name_tag.text = str(body.name)
	name_tag.font = load("res://scenes/ui/ui_theme.gd").font()
	name_tag.font_size = 40
	name_tag.pixel_size = 0.0011
	name_tag.outline_size = 8
	name_tag.outline_modulate = Color(0.0, 0.05, 0.1, 0.7)
	name_tag.modulate = Color(0.8, 0.95, 1.0)
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.position = at + Vector3(0, size + 0.045, 0)
	name_tag.visibility_range_end = 4.5
	_worlds.add_child(name_tag)


func _belt(at: Vector3, number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var stones := MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.mesh = SphereMesh.new()
	stones.mesh.radius = 0.0045
	stones.mesh.height = 0.007
	stones.mesh.radial_segments = 6
	stones.mesh.rings = 3
	stones.instance_count = 70
	for i in stones.instance_count:
		var out := Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * 0.12
		stones.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.6, 1.6)), Vector3(out.x, rng.randfn(0.0, 0.012), out.y)))
	var part := MultiMeshInstance3D.new()
	part.multimesh = stones
	part.position = at
	part.material_override = _light(Color(0.75, 0.7, 0.6), 0.6)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_worlds.add_child(part)


func _line(color: Color, power: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = BoxMesh.new()
	out.mesh.size = Vector3(0.0025, 1.0, 0.0025)
	out.material_override = _light(color, power)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


## From the table up to a point.
func _stand(line: MeshInstance3D, top: Vector3) -> void:
	line.scale.y = maxf(0.001, top.y)
	line.position = Vector3(top.x, top.y * 0.5, top.z)


func _light(color: Color, power: float) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	out.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	out.albedo_color = Color(color * power, 1.0)
	return out


func _paint(kind: String) -> ShaderMaterial:
	if not _made.has(kind):
		var code := Shader.new()
		code.code = PLATE if kind == "plate" else BALL
		var out := ShaderMaterial.new()
		out.shader = code
		_made[kind] = out
	return _made[kind]


const PLATE := "shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rings of distance, a turning sweep and marks at the rim, thinner than a pixel is wide where the table is far away.
float mark(float at, float every, float wide) {
	float off = abs(fract(at / every - 0.5) - 0.5) * every;
	float soft = max(fwidth(at), 0.0001);
	return (1.0 - smoothstep(wide, wide + soft, off)) * clamp(wide * 2.0 / soft, 0.0, 1.0);
}
void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float rings = mark(far, 0.2, 0.0025) * step(0.05, far);
	float rim = 1.0 - smoothstep(0.003, 0.003 + fwidth(far) * 1.5, abs(far - 0.965));
	float ticks = mark(turn / TAU, 1.0 / 72.0, 0.0011) * step(0.915, far) * step(far, 0.95);
	float rays = mark(turn / TAU + 0.5 / 12.0, 1.0 / 12.0, 0.0006 / max(far, 0.1)) * 0.35;
	float sweep = pow(clamp(fract((turn - TIME * 0.45) / TAU), 0.0001, 1.0), 14.0) * 0.16;
	float light = (rings * 0.4 + rays * 0.4 + sweep) * step(far, 0.965) + rim * 0.75 + ticks * 0.55 + 0.02;
	ALBEDO = vec3(0.22, 0.72, 1.0) * light * step(far, 0.968);
}"

const BALL := "shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// A world of light: bright at its rim, with lines of latitude and longitude.
uniform vec3 tint : source_color = vec3(0.4, 0.8, 1.0);
float mark(float at, float every, float wide) {
	float off = abs(fract(at / every - 0.5) - 0.5) * every;
	float soft = max(fwidth(at), 0.0001);
	return (1.0 - smoothstep(wide, wide + soft, off)) * clamp(wide * 2.0 / soft, 0.0, 1.0);
}
void fragment() {
	float rim = pow(clamp(1.0 - dot(normalize(NORMAL), normalize(VIEW)), 0.0001, 1.0), 2.2);
	float net = max(mark(UV.y, 1.0 / 8.0, 0.006), mark(UV.x, 1.0 / 12.0, 0.004) * step(0.08, UV.y) * step(UV.y, 0.92));
	ALBEDO = tint * (0.2 + rim * 1.1 + net * 0.4);
}"
