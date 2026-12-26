extends RefCounted

## Palms, which the nature pack does not have: a leaning ringed trunk and a crown of feathered fronds.

const LEAVES := "res://scenes/look/shaders/leaves.gdshader"


static func mesh(which: int, colors: Dictionary, weather: Texture2D) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60 + which
	var made := ArrayMesh.new()
	var lean := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.6, 2.4)
	var tall := 7.0
	var spine := func(t: float) -> Vector3: return Vector3(lean.x * t * t, tall * t, lean.y * t * t)
	# trunk
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 30
	for i in rings + 1:
		var t := float(i) / rings
		var at: Vector3 = spine.call(t)
		var wide := lerpf(0.2, 0.115, pow(t, 0.6)) + 0.13 * exp(-t * 16.0) + (0.014 if i % 2 == 0 else 0.0) + 0.05 * exp(-(1.0 - t) * 22.0)
		for k in 9:
			var way := TAU * k / 8.0
			tool.set_uv(Vector2(k / 4.0, t * 5.0))
			tool.add_vertex(at + Vector3(cos(way), 0, sin(way)) * wide)
	for i in rings:
		for k in 8:
			var a := i * 9 + k
			for n in [a, a + 1, a + 9, a + 1, a + 10, a + 9]:
				tool.add_index(n)
	tool.generate_normals()
	tool.generate_tangents()
	tool.commit(made)
	var bark := StandardMaterial3D.new()
	bark.albedo_color = colors.get("bark", Color(0.42, 0.35, 0.28))
	bark.roughness = 0.95
	var file := "res://assets/scifi_runtime/nature/CommonTree_1.gltf"
	if ResourceLoader.exists(file):
		var shader := ShaderMaterial.new()
		shader.shader = load("res://scenes/look/shaders/bark.gdshader")
		var scene: Node = (load(file) as PackedScene).instantiate()
		var tree: Mesh = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		for i in tree.get_surface_count():
			var base := tree.surface_get_material(i) as BaseMaterial3D
			if base != null and base.resource_name.begins_with("Bark"):
				shader.set_shader_parameter("bark_tex", base.albedo_texture)
				shader.set_shader_parameter("bark_normal", base.normal_texture)
		scene.free()
		shader.set_shader_parameter("tint", colors.get("bark", Color(1.0, 0.95, 0.85)))
		shader.set_shader_parameter("mossy", 0.0)
		shader.set_shader_parameter("give", 0.006)
		shader.set_shader_parameter("wind_noise", weather)
		made.surface_set_material(0, shader)
	else:
		made.surface_set_material(0, bark)
	# fronds
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Vector3 = spine.call(1.0)
	var count := 17
	for i in count:
		var way := i * 2.39996 + rng.randf_range(-0.2, 0.2)
		var rise := lerpf(1.25, -0.35, float(i) / count) + rng.randf_range(-0.1, 0.1)
		var long := rng.randf_range(2.7, 3.4) * lerpf(0.8, 1.0, minf(1.0, i / 5.0))
		var out := Vector3(cos(way), 0, sin(way))
		var side := out.cross(Vector3.UP).normalized()
		var rib := func(t: float) -> Vector3: return top + (out * (t * cos(rise * 0.7) + 0.0) + Vector3.UP * (sin(rise) * t - (0.62 + 0.25 * (1.25 - rise)) * t * t)) * long
		var pairs := 24
		for j in pairs:
			var t := (j + 0.8) / (pairs + 0.6)
			var at: Vector3 = rib.call(t)
			var ahead: Vector3 = ((rib.call(t + 0.02) as Vector3) - at).normalized()
			var up := side.cross(ahead).normalized()
			if up.y < 0.0:
				up = -up
			var reach := long * 0.27 * sin(PI * clampf(t * 0.86 + 0.13, 0.0, 1.0)) + 0.05
			for s: float in [-1.0, 1.0]:
				var tip: Vector3 = at + (side * s * 0.86 + ahead * 0.55 - up * 0.42 * (0.7 + t * 0.6)) * reach * rng.randf_range(0.9, 1.08)
				var half := ahead * (long / pairs * 0.46)
				var mid := at.lerp(tip, 0.45) + up * reach * 0.08
				var normal := (up + side * s * 0.35).normalized()
				for p: Vector3 in [at - half * 0.6, at + half * 0.6, mid + half, at - half * 0.6, mid + half, mid - half, mid - half, mid + half, tip]:
					leaf.set_normal(normal)
					leaf.set_uv(Vector2(0.5, 0.5))
					leaf.add_vertex(p)
			var next: Vector3 = rib.call(t + 1.0 / pairs)
			for p: Vector3 in [at - side * 0.025, at + side * 0.025, next]:
				leaf.set_normal(up)
				leaf.set_uv(Vector2(0.5, 0.5))
				leaf.add_vertex(p)
	leaf.commit(made)
	var white := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color(0.7, 0.7, 0.7, 1.0))
	var green := ShaderMaterial.new()
	green.shader = load(LEAVES)
	for row: Array in [["leaf_tex", ImageTexture.create_from_image(white)], ["wind_noise", weather], ["crown_low", tall - 2.6], ["crown_high", tall + 1.6], ["crown_wide", 2.6], ["round_light", 0.25], ["give", 0.006], ["flutter", 0.035], ["gloss", 0.45], ["through", 0.6],
		["color", colors.get("leaf", Color(0.12, 0.25, 0.05))], ["color_two", colors.get("leaf_two", Color(0.26, 0.38, 0.09))]]:
		green.set_shader_parameter(row[0], row[1])
	made.surface_set_material(1, green)
	return made
