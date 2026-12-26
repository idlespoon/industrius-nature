extends MeshInstance3D

## Trodden earth where people come and go: around the square of a settlement and before the doors. A thin sheet that
## follows the land, made when somebody comes near, because the land has no shape to measure before that.

const NEAR := 60.0
const STEP := 0.5
const LIFT := 0.045

static var _marks: ImageTexture
static var _earth: StandardMaterial3D

var size := Vector2.ONE
var _next := 0.0
var _tries := 0


static func lay(parent: Node3D, at: Vector3, wide: Vector2) -> void:
	var worn: MeshInstance3D = load("res://scenes/structures/worn_ground.gd").new()
	worn.name = "Worn"
	worn.size = wide
	worn.position = at
	parent.add_child(worn)


func _process(delta: float) -> void:
	_next -= delta
	if _next > 0.0:
		return
	_next = 1.0
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(global_position) > NEAR:
		return
	_tries += 1
	if _shape() or _tries > 8:
		set_process(false)


## False when the land is not there yet.
func _shape() -> bool:
	var many := Vector2i(ceili(size.x / STEP), ceili(size.y / STEP))
	var space := get_world_3d().direct_space_state
	var points := PackedVector3Array()
	var found := PackedByteArray()
	var hits := 0
	for z in many.y + 1:
		for x in many.x + 1:
			var at := Vector3((float(x) / many.x - 0.5) * size.x, 0, (float(z) / many.y - 0.5) * size.y)
			var from := to_global(at)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 7, 0), from - Vector3(0, 7, 0), 1))
			var land: bool = not hit.is_empty() and (str(hit.collider.name).begins_with("Ground") or hit.collider.get_class().begins_with("Terrain") or str(hit.collider.name).contains("Terrain"))
			points.append(to_local(hit.position + Vector3(0, LIFT, 0)) if land else at)
			found.append(1 if land else 0)
			hits += int(land)
	if hits < 12:
		return false
	var tools := SurfaceTool.new()
	tools.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		tools.set_uv(Vector2(points[i].x / size.x + 0.5, points[i].z / size.y + 0.5))
		tools.add_vertex(points[i])
	for z in many.y:
		for x in many.x:
			var a := z * (many.x + 1) + x
			var b := a + many.x + 1
			if found[a] + found[a + 1] + found[b] + found[b + 1] == 4:
				for corner: int in [a, a + 1, b, a + 1, b + 1, b]:
					tools.add_index(corner)
	tools.generate_normals()
	mesh = tools.commit()
	if _earth == null:
		_earth = StandardMaterial3D.new()
		_earth.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_earth.albedo_texture = _texture()
		_earth.roughness = 1.0
		_earth.metallic_specular = 0.1
		_earth.render_priority = -1
	material_override = _earth
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 75.0
	visibility_range_end_margin = 12.0
	visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	return true


## Brown earth that frays out towards the edges, with darker and paler spots.
static func _texture() -> ImageTexture:
	if _marks != null:
		return _marks
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.035
	noise.fractal_octaves = 4
	var fine := FastNoiseLite.new()
	fine.seed = 11
	fine.frequency = 0.22
	var picture := Image.create(128, 128, true, Image.FORMAT_RGBA8)
	for x in 128:
		for y in 128:
			var way := Vector2(absf(x - 63.5), absf(y - 63.5)) / 63.5
			var edge := pow(pow(way.x, 4.0) + pow(way.y, 4.0), 0.25)
			var cover := smoothstep(1.0, 0.55, edge + noise.get_noise_2d(x, y) * 0.45 + 0.08) if edge < 1.0 else 0.0
			cover *= smoothstep(1.0, 0.9, edge)
			var tone := 1.0 + noise.get_noise_2d(y + 300, x) * 0.35 + fine.get_noise_2d(x, y) * 0.2
			picture.set_pixel(x, y, Color(0.31 * tone, 0.21 * tone, 0.135 * tone, cover))
	picture.generate_mipmaps()
	_marks = ImageTexture.create_from_image(picture)
	return _marks
