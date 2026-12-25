extends Node3D

## Places worth finding on Tidewater, and its race courses. Each place suits a different vehicle. Everything is
## the same on every computer. Markers in the group "quest_anchor" show where quests may put things.

const Course = preload("res://scenes/world/race_course.gd")
const PlaceName = preload("res://scenes/world/place_name.gd")
const Look = preload("res://scenes/vehicles/vehicle_look.gd")
const ART := "res://art/vehicles/tidewater/"
const HULKS: Array[String] = ["res://assets/scifi_runtime/vehicles/Zenith.gltf", "res://art/vehicles/kenney/craft_cargoB.glb"]
const RELAY := Vector3(-130, -44, 215)
const LIGHT := Vector3(-60, 4, 275)
const SHELF := Vector3(-140, 92, -30)
const ARRAY := Vector3(-255, 22, -165)
const WRECK := Vector3(125, -23, 150)
const STONES := Vector3(265, 5, -70)
const SUMMIT := Vector3(24, 40, -90)

const LAND_RUN: Array[Vector3] = [
	Vector3(56, 5, 32), Vector3(80, 5, 8), Vector3(74, 5, -22), Vector3(40, 5, -30), Vector3(0, 5, -34), Vector3(-42, 5, -36),
	Vector3(-80, 5, -14), Vector3(-82, 5, 24), Vector3(-56, 5, 46), Vector3(-18, 5, 44), Vector3(22, 5, 38), Vector3(56, 5, 32),
]
const SEA_RUN: Array[Vector3] = [
	Vector3(0, 0, 150), Vector3(70, 0, 170), Vector3(140, 0, 128), Vector3(195, 0, 70), Vector3(205, 0, 5), Vector3(238, 0, 90),
	Vector3(130, 0, 175), Vector3(60, 0, 225), Vector3(-10, 0, 235), Vector3(-80, 0, 205), Vector3(-60, 0, 160), Vector3(0, 0, 150),
]
const SKY_RUN: Array[Vector3] = [
	Vector3(-34, 34, 40), Vector3(-90, 66, 6), Vector3(-140, 112, -30), Vector3(-170, 70, -110), Vector3(-255, 42, -165),
	Vector3(-120, 60, -170), Vector3(24, 62, -90), Vector3(120, 44, -50), Vector3(190, 30, 50), Vector3(90, 24, 150), Vector3(0, 24, 160), Vector3(-34, 34, 40),
]
const DEEP_RUN: Array[Vector3] = [
	Vector3(-8, -4, 136), Vector3(-48, -9, 158), Vector3(-90, -18, 192), Vector3(-130, -34, 215), Vector3(-112, -16, 246),
	Vector3(-60, -13, 222), Vector3(0, -14, 200), Vector3(60, -14, 178), Vector3(108, -14, 168), Vector3(70, -10, 140), Vector3(-8, -4, 136),
]


## True beside a course, where nothing solid may stand.
static func near_course(at: Vector2, gap: float) -> bool:
	for run: Array[Vector3] in [LAND_RUN, SEA_RUN, DEEP_RUN]:
		for i in run.size() - 1:
			var a := Vector2(run[i].x, run[i].z)
			var b := Vector2(run[i + 1].x, run[i + 1].z)
			if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) < gap:
				return true
	return false


var _solid := StaticBody3D.new()
var _shown := DisplayServer.get_name() != "headless"
var _beam: Node3D


func _ready() -> void:
	_solid.name = "Solid"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	_harbor()
	_relay()
	_lighthouse()
	_shelf()
	_array()
	_wreck()
	_stones()
	_summit()
	_course("shoreline", "Shoreline Dash", "ground", "", LAND_RUN, 8.0, [19.0, 25.0, 38.0])
	_course("harbor_run", "Harbor Run", "water", "boat", SEA_RUN, 13.0, [36.0, 44.0, 60.0])
	_course("high_circuit", "High Circuit", "sky", "", SKY_RUN, 15.0, [41.0, 50.0, 70.0])
	_course("deep_road", "The Deep Road", "water", "sub", DEEP_RUN, 9.0, [46.0, 56.0, 80.0])


func _process(delta: float) -> void:
	if _beam:
		_beam.rotate_y(delta * 0.6)


# --- places --------------------------------------------------------------------------------------

func _harbor() -> void:
	_title("Breakwater Harbor", "Where every boat on Tidewater comes home", Vector3(0, 4, 40), 55.0)
	_put("hangar_largeA", Vector3(62, 4, 34), 200.0, 13.0)
	_put("hangar_smallB", Vector3(-64, 4, 12), 90.0, 9.0)
	_put("hangar_roundA", Vector3(-17, 3.2, 38), 60.0, 8.0)
	_put("structure_detailed", Vector3(19, 1.8, 66), 0.0, 4.5)
	_put("machine_generatorLarge", Vector3(22, 3.2, 28), 30.0, 3.5)
	_put("barrels", Vector3(13.5, 1.8, 62), 10.0, 1.6)
	_put("barrels", Vector3(-9, 1.8, 66), 70.0, 1.6)
	_put("satelliteDish_large", Vector3(-22, 4, 28), 140.0, 5.0)
	_anchor("giver", Vector3(-6, 3.2, 38), 0.0)
	_anchor("board", Vector3(8, 3.2, 40), 0.0)
	_anchor("vendor", Vector3(-10.5, 3.2, 34), -90.0)


## The world's dead relay, at the bottom of the deepest trench. Only the submarine gets down here.
func _relay() -> void:
	_title("The Drowned Relay", "It went quiet forty years ago, and then the sea took it", RELAY, 34.0)
	for i in 6:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6.0 + 0.3)
		var tall := 9.0 + 5.0 * absf(sin(i * 2.3))
		_column(RELAY + way * 19.0, 0.9, tall, Color(0.16, 0.2, 0.26), 0.12 * sin(i * 4.1))
		_glow_column(RELAY + way * 18.0, 0.25, tall * 0.8, Color(0.3, 1.0, 0.85))
	_column(RELAY, 3.2, 3.0, Color(0.14, 0.17, 0.22))
	_glow_column(RELAY + Vector3.UP * 3.0, 0.8, 7.0, Color(0.35, 0.9, 1.0))
	_light(RELAY + Vector3.UP * 8.0, Color(0.3, 0.95, 0.9), 34.0, 5.0)
	_put("rock_crystalsLargeA", RELAY + Vector3(-10, 0, 9), 40.0, 5.0)
	_put("rock_crystalsLargeB", RELAY + Vector3(11, 0, -8), 120.0, 5.5)
	_anchor("landmark_1", RELAY + Vector3(0, 1, 9), 0.0)


## Stands on the far southern islet. The turning light shows the way from anywhere on the water.
func _lighthouse() -> void:
	_title("Keeper's Light", "Someone still winds the lamp", LIGHT, 30.0)
	_column(LIGHT, 3.4, 5.0, Color(0.32, 0.3, 0.36))
	_column(LIGHT + Vector3.UP * 5.0, 2.3, 17.0, Color(0.78, 0.74, 0.7))
	_column(LIGHT + Vector3.UP * 22.0, 3.2, 0.6, Color(0.32, 0.3, 0.36))
	_glow_column(LIGHT + Vector3.UP * 22.6, 1.3, 2.6, Color(1.0, 0.85, 0.5))
	_column(LIGHT + Vector3.UP * 25.2, 2.2, 0.8, Color(0.6, 0.2, 0.16))
	_put("structure_closed", LIGHT + Vector3(8, 0, 2), 20.0, 4.0)
	_anchor("landmark_2", LIGHT + Vector3(0, 0.2, -6), 180.0)
	_anchor("terminal_1", LIGHT + Vector3(4.6, 0.2, -3), 180.0)
	if not _shown:
		return
	_beam = Node3D.new()
	_beam.position = LIGHT + Vector3.UP * 23.9
	add_child(_beam)
	for side: float in [0.0, PI]:
		var lamp := SpotLight3D.new()
		lamp.light_color = Color(1.0, 0.88, 0.6)
		lamp.light_energy = 14.0
		lamp.spot_range = 130.0
		lamp.spot_angle = 9.0
		lamp.rotation = Vector3(-0.12, side, 0)
		_beam.add_child(lamp)
		var ray := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.5
		cone.bottom_radius = 7.0
		cone.height = 70.0
		cone.cap_top = false
		cone.cap_bottom = false
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.albedo_color = Color(1.0, 0.85, 0.55, 0.07)
		cone.material = paint
		ray.mesh = cone
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.basis = Basis(Vector3.UP, side) * Basis(Vector3.RIGHT, PI * 0.5)
		ray.position = Basis(Vector3.UP, side) * Vector3(0, 0, -35.0)
		_beam.add_child(ray)


## Three islands in the air. Only flyers reach them.
func _shelf() -> void:
	_title("The High Shelf", "Nothing holds it up. Nobody agrees why", SHELF, 60.0)
	_floating(SHELF, 25.0, 30.0, 11)
	_floating(SHELF + Vector3(-46, 13, 14), 14.0, 18.0, 12)
	_floating(SHELF + Vector3(-22, 24, -40), 11.0, 15.0, 13)
	_put("gate_complex", SHELF + Vector3(0, 0, -15), 0.0, 7.0)
	_put("rock_crystalsLargeA", SHELF + Vector3(14, 0, -8), 30.0, 4.0)
	_put("rocks_smallA", SHELF + Vector3(-13, 0, 10), 75.0, 2.6)
	_put("rock_crystalsLargeB", SHELF + Vector3(-50, 13, 9), 75.0, 3.5)
	_put("hangar_roundA", SHELF + Vector3(-23, 24, -43), 180.0, 6.0)
	_anchor("landmark_3", SHELF + Vector3(0, 0.2, -11), 0.0)
	_anchor("vault", SHELF + Vector3(-22, 24.2, -36), 0.0)
	_light(SHELF + Vector3(0, 5, -13), Color(0.6, 0.7, 1.0), 22.0, 3.0)


## A field of dishes on the tall north-west island.
func _array() -> void:
	_title("The Quiet Array", "Nine dishes, all pointed at the same empty patch of sky", ARRAY, 42.0)
	for i in 9:
		var row := Vector3((i % 3 - 1) * 14.0, 0, (i / 3 - 1) * 12.0 - 2.0)
		if i != 4:
			_put("satelliteDish_large", ARRAY + row, 25.0, 7.0)
	_put("hangar_smallA", ARRAY + Vector3(0, 0, 0), 0.0, 6.0)
	_put("machine_wireless", ARRAY + Vector3(6, 0, 3), 0.0, 4.0)
	_anchor("landmark_4", ARRAY + Vector3(0, 0.2, 18), 0.0)
	_anchor("terminal_2", ARRAY + Vector3(0, 0.2, 6.5), 0.0)


## A starship that never made it to the pad, lying on the sea floor.
func _wreck() -> void:
	_title("The Long Tide", "Registry: none. Crew: none. Lights: still on", WRECK, 34.0)
	var file: String = HULKS[0] if ResourceLoader.exists(HULKS[0]) else HULKS[1]
	_model(file, Transform3D(Basis.from_euler(Vector3(0.16, 0.9, 0.3)), WRECK + Vector3(0, -1.5, 0)), 34.0, Color(0.42, 0.46, 0.5))
	var part := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(11, 6, 26)
	part.shape = box
	part.transform = Transform3D(Basis.from_euler(Vector3(0.16, 0.9, 0.3)), WRECK + Vector3(0, 1.0, 0))
	_solid.add_child(part)
	_put("barrels", WRECK + Vector3(14, -0.5, 9), 20.0, 2.0)
	_put("structure_detailed", WRECK + Vector3(-15, -1.2, 12), 47.0, 4.0)
	_light(WRECK + Vector3(5, 7, 5), Color(1.0, 0.35, 0.2), 26.0, 3.5)
	_light(WRECK + Vector3(-8, 6, -7), Color(0.4, 0.8, 1.0), 22.0, 3.0)
	_anchor("secret_1", WRECK + Vector3(11, 2, -9), 0.0)


## Standing stones on the eastern islet.
func _stones() -> void:
	_title("The Tide Stones", "Older than the relay. Older than the harbor. Warm to the touch", STONES, 26.0)
	for i in 9:
		var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 9.0)
		var tall := 5.0 + 2.2 * absf(sin(i * 1.7))
		var turned := Basis(Vector3.UP, TAU * i / 9.0)
		_block(Transform3D(turned * Basis(Vector3.RIGHT, 0.06 * sin(i * 3.0)), STONES + way * 13.0 + Vector3.UP * tall * 0.45), Vector3(1.9, tall, 0.9), Color(0.3, 0.27, 0.36))
		if i % 3 == 0:
			_glow_box(Transform3D(turned, STONES + way * 12.5 + Vector3.UP * tall * 0.5), Vector3(0.18, tall * 0.6, 0.06), Color(0.8, 0.45, 1.0))
	_block(Transform3D(Basis(Vector3.UP, 0.4), STONES + Vector3.UP * 0.5), Vector3(3.0, 1.2, 1.8), Color(0.24, 0.22, 0.3))
	_light(STONES + Vector3.UP * 3.0, Color(0.75, 0.45, 1.0), 16.0, 2.5)
	_anchor("secret_2", STONES + Vector3(0, 0.2, 3.5), 0.0)


## The weather station on top of the mountain.
func _summit() -> void:
	_title("Cragwatch Station", "You can see the whole sea from here", SUMMIT, 24.0)
	_put("hangar_roundA", SUMMIT + Vector3(-4, 0, -5), 160.0, 7.0)
	_put("satelliteDish_detailed", SUMMIT + Vector3(6, 0, -6), 210.0, 4.0)
	_put("machine_wireless", SUMMIT + Vector3(8, 0, 2), 0.0, 5.0)
	_light(SUMMIT + Vector3(-2, 4, 1), Color(1.0, 0.75, 0.4), 14.0, 2.5)
	_anchor("secret_3", SUMMIT + Vector3(0, 0.2, 5), 180.0)


# --- parts ---------------------------------------------------------------------------------------

func _course(id: String, title: String, domain: String, drive: String, gates: Array[Vector3], reach: float, pars: Array[float]) -> void:
	var course := Course.new()
	course.name = "Course_" + id
	course.course_id = "tidewater_" + id
	course.title = title
	course.domain = domain
	course.drive = drive
	course.gates = gates
	course.reach = reach
	course.pars = pars
	add_child(course)


func _anchor(id: String, at: Vector3, degrees: float) -> void:
	var mark := Marker3D.new()
	mark.name = "Anchor_" + id
	mark.position = at
	mark.rotation_degrees.y = degrees
	mark.set_meta("anchor", id)
	mark.add_to_group("quest_anchor")
	add_child(mark)


func _title(title: String, line: String, at: Vector3, radius: float) -> void:
	if _shown:
		var place := PlaceName.new()
		place.title = title
		place.line = line
		place.radius = radius
		place.position = at
		add_child(place)


## One open model, resized so that its longest side is `size` metres, with a box to walk into.
func _put(piece: String, at: Vector3, degrees: float, size: float) -> void:
	var tint := Color(0.5, 0.52, 0.95) if piece.begins_with("rock") else Color.WHITE
	var box := _model(ART + piece + ".glb", Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), at), size, tint)
	var part := CollisionShape3D.new()
	part.shape = BoxShape3D.new()
	(part.shape as BoxShape3D).size = box.size * 0.92
	part.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), at) * Transform3D(Basis.IDENTITY, Vector3(0, box.size.y * 0.5, 0))
	_solid.add_child(part)


## Places a model standing on `at` and returns its size. The server loads it too, for the size alone.
func _model(file: String, at: Transform3D, size: float, tint: Color) -> AABB:
	var art := (load(file) as PackedScene).instantiate() as Node3D
	var box := Look.bounds(art, art)
	var by := size / maxf(0.01, maxf(box.size.x, maxf(box.size.y, box.size.z)))
	var out := AABB(Vector3.ZERO, box.size * by)
	if not _shown:
		art.free()
		return out
	var holder := Node3D.new()
	holder.transform = at
	add_child(holder)
	holder.add_child(art)
	art.scale *= by
	art.position = Vector3(-box.get_center().x, -box.position.y, -box.get_center().z) * by
	if tint != Color.WHITE:
		for mesh: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				var paint := mesh.mesh.surface_get_material(i) as BaseMaterial3D
				if paint:
					paint = paint.duplicate()
					paint.albedo_color *= tint
					mesh.set_surface_override_material(i, paint)
	return out


func _paint(color: Color, lit: bool) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.8
	if lit:
		paint.emission_enabled = true
		paint.emission = color
		paint.emission_energy_multiplier = 2.2
	return paint


func _column(at: Vector3, radius: float, tall: float, color: Color, lean := 0.0) -> void:
	var where := Transform3D(Basis(Vector3.RIGHT, lean), at + Vector3.UP * tall * 0.5)
	var part := CollisionShape3D.new()
	part.shape = CylinderShape3D.new()
	(part.shape as CylinderShape3D).radius = radius
	(part.shape as CylinderShape3D).height = tall
	part.transform = where
	_solid.add_child(part)
	if _shown:
		_draw_column(where, radius, tall, _paint(color, false))


func _glow_column(at: Vector3, radius: float, tall: float, color: Color) -> void:
	if _shown:
		_draw_column(Transform3D(Basis.IDENTITY, at + Vector3.UP * tall * 0.5), radius, tall, _paint(color, true))


func _draw_column(where: Transform3D, radius: float, tall: float, paint: Material) -> void:
	var drawn := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.92
	mesh.bottom_radius = radius
	mesh.height = tall
	mesh.radial_segments = 12
	mesh.material = paint
	drawn.mesh = mesh
	drawn.transform = where
	add_child(drawn)


func _block(where: Transform3D, size: Vector3, color: Color) -> void:
	var part := CollisionShape3D.new()
	part.shape = BoxShape3D.new()
	(part.shape as BoxShape3D).size = size
	part.transform = where
	_solid.add_child(part)
	if _shown:
		_draw_box(where, size, _paint(color, false))


func _glow_box(where: Transform3D, size: Vector3, color: Color) -> void:
	if _shown:
		_draw_box(where, size, _paint(color, true))


func _draw_box(where: Transform3D, size: Vector3, paint: Material) -> void:
	var drawn := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = paint
	drawn.mesh = mesh
	drawn.transform = where
	add_child(drawn)


func _light(at: Vector3, color: Color, reach: float, power: float) -> void:
	if not _shown:
		return
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.light_energy = power
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 140.0
	add_child(lamp)


## An island with a flat top at `top` and a ragged underside.
func _floating(top: Vector3, radius: float, deep: float, roll: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = roll
	var around := 14
	var rings: Array[PackedVector3Array] = []
	for level in 4:
		var ring := PackedVector3Array()
		var share: float = [1.0, 0.86, 0.5, 0.16][level]
		var down: float = [0.0, 0.22, 0.62, 1.0][level]
		for i in around:
			var way := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / around)
			var wide := radius * share * rng.randf_range(0.86, 1.08)
			ring.append(top + way * wide - Vector3.UP * deep * down * (rng.randf_range(0.8, 1.15) if level > 0 else 1.0))
		rings.append(ring)
	var faces := PackedVector3Array()
	for i in around:
		var j := (i + 1) % around
		faces.append_array(PackedVector3Array([top, rings[0][j], rings[0][i]]))
		for level in 3:
			faces.append_array(PackedVector3Array([rings[level][i], rings[level][j], rings[level + 1][i], rings[level][j], rings[level + 1][j], rings[level + 1][i]]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var part := CollisionShape3D.new()
	part.shape = shape
	_solid.add_child(part)
	if not _shown:
		return
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in range(0, faces.size(), 3):
		var tint := Color(0.22, 0.48, 0.45) if (i / 3) % 7 == 0 else Color(0.36, 0.31, 0.42).lightened(rng.randf() * 0.12)
		for k in 3:
			tool.set_color(tint)
			tool.add_vertex(faces[i + k])
	tool.generate_normals()
	var paint := _paint(Color.WHITE, false)
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var drawn := MeshInstance3D.new()
	drawn.mesh = tool.commit()
	drawn.material_override = paint
	add_child(drawn)
