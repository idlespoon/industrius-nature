extends RefCounted

## Keeps the grass of the home valley from growing through houses, machines and squares. The grass is one planted
## cover, so its blades fold away in the shader wherever something stands.

const Catalog = preload("res://game/structure_catalog.gd")
const Exterior = preload("res://scenes/structures/structure_exterior.gd")
const MOST := 64 # the nearest ones, within the distance that grass is drawn
const FAR := 75.0
const EDGE := 0.3 # a tuft reaches this far past its middle
const CODE := """shader_type spatial;
render_mode cull_disabled;
uniform vec4 places[64]; // middle x, middle z, half width, half depth
uniform vec2 turns[64]; // cosine and sine of the yaw
uniform int count = 0;
varying vec3 blade;
void vertex() {
	blade = pow((COLOR.rgb + vec3(0.055)) / 1.055, vec3(2.4));
	vec2 foot = MODEL_MATRIX[3].xz;
	for (int i = 0; i < count; i++) {
		vec2 away = foot - places[i].xy;
		vec2 own = vec2(away.x * turns[i].x - away.y * turns[i].y, away.x * turns[i].y + away.y * turns[i].x);
		if (abs(own.x) < places[i].z && abs(own.y) < places[i].w) {
			VERTEX = vec3(0.0, -1.0, 0.0);
		}
	}
}
void fragment() {
	ALBEDO = blade;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
"""

static var _grass: ShaderMaterial
static var _world: Node # whose grass has the shader
static var _shown := 0


static func update(land: Node, eye: Vector3) -> void:
	if DisplayServer.get_name() == "headless" or not _dress(land.fleet.world):
		return
	var near := areas(land, eye, FAR)
	if near.hash() == _shown:
		return
	_shown = near.hash()
	var places := PackedVector4Array()
	var turns := PackedVector2Array()
	for one: Dictionary in near:
		places.append(Vector4(one.middle.x, one.middle.y, one.half.x, one.half.y))
		turns.append(Vector2(cos(one.turn), sin(one.turn)))
	places.resize(MOST)
	turns.resize(MOST)
	_grass.set_shader_parameter("places", places)
	_grass.set_shader_parameter("turns", turns)
	_grass.set_shader_parameter("count", near.size())


## The ground that structures, their stairs and players' foundations cover near a point, nearest first and at most
## MOST of them: middle and half size as Vector2(x, z), turn in radians, EDGE included.
static func areas(land: Node, eye: Vector3, reach: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for index: int in land.structures:
		var data: Dictionary = land.structures[index]
		if not land.standing(data):
			continue
		var spot: Vector3 = land.at(data)
		var turn := deg_to_rad(float(data.yaw))
		_add(found, eye, reach, spot, Catalog.half(str(data.type)), turn)
		if str(data.type) == "settlement": # its ramp
			_add(found, eye, reach, spot + Basis(Vector3.UP, turn).z * (Catalog.half("settlement").y + 0.8), Vector2(2.2, 0.8), turn)
		elif float(data.steps) <= 0.0 and Exterior.ramp(float(data.ground)).y > 0.0 and not land.bare(str(data.type)):
			var long := (0.3 - float(data.ground)) * 1.0
			for x: float in Exterior._ramps(str(data.type)):
				_add(found, eye, reach, spot + Basis(Vector3.UP, turn) * Vector3(x, 0, Catalog.half(str(data.type)).y + long), Vector2(1.7, long), turn)
		if float(data.get("steps", 0.0)) > 0.0:
			var stairs: Array = land._stairs(str(data.type), spot, Basis(Vector3.UP, turn), float(data.steps))
			_add(found, eye, reach, stairs[0], stairs[1], turn)
		# The path that people have trodden to the door, see worn_ground.gd.
		if str(data.type) == "settlement" or not land.bare(str(data.type)):
			var square: bool = str(data.type) == "settlement"
			var way: float = Exterior.PORCH + float(data.steps) if float(data.get("steps", 0.0)) > 0.0 else (1.6 if square else Exterior.ramp(float(data.ground)).y)
			var long := 3.5 if square else 1.5
			_add(found, eye, reach, spot + Basis(Vector3.UP, turn).z * (Catalog.half(str(data.type)).y + way + long), Vector2(1.3 if square else 0.7, long), turn)
			if square:
				_add(found, eye, reach, spot, Catalog.half("settlement") + Vector2(0.7, 0.7), turn)
	for piece: Node in land.get_tree().get_nodes_in_group("building"):
		if str(piece.get("role")) == "foundation":
			_add(found, eye, reach, (piece as Node3D).global_position, Vector2.ONE, deg_to_rad(float(piece.get("yaw_deg"))))
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	return found.slice(0, MOST)


## Whether something built stands on this point of the ground, so that nothing should grow there.
static func covered(land: Node, point: Vector3) -> bool:
	for one in areas(land, point, 20.0):
		var own: Vector2 = (Vector2(point.x, point.z) - one.middle).rotated(one.turn)
		if absf(own.x) < one.half.x and absf(own.y) < one.half.y:
			return true
	return false


static func _add(found: Array[Dictionary], eye: Vector3, reach: float, spot: Vector3, half: Vector2, turn: float) -> void:
	# Rooms and other worlds lie far above or below.
	var far := Vector2(spot.x - eye.x, spot.z - eye.z).length()
	if far < reach and absf(spot.y - eye.y) < 200.0:
		found.append({"middle": Vector2(spot.x, spot.z), "half": half + Vector2.ONE * EDGE, "turn": turn, "far": snappedf(far, 5.0)})


## Puts the shader on the grass of a world once. False where there is none.
static func _dress(world: Node) -> bool:
	if world == null:
		return false
	if world == _world:
		return _grass != null
	_world = world
	_shown = 0
	_grass = null
	var ground := world.get_node_or_null("Terrain3D")
	if ground == null or ground.get("assets") == null:
		return false
	var made := ShaderMaterial.new()
	made.shader = Shader.new()
	made.shader.code = CODE
	for i in int(ground.assets.get_mesh_count()):
		var kind: Object = ground.assets.get_mesh_asset(i)
		var mesh: Mesh = kind.get_mesh(0) if kind != null else null
		if mesh != null and str(kind.name).to_lower().contains("grass"):
			mesh.surface_set_material(0, made)
			_grass = made
	return _grass != null
