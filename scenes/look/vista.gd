extends RefCounted

## The land beyond the edge of a place, out to the horizon. It is only a picture: nobody can go there.
## make() joins it to the last points of the real ground, so there is no gap and no wall.

const RINGS := 84
const SPOKES := 360


## rim(way: Vector2) -> float gives how far out the real ground ends in that direction, height(x, z) how high it is
## there. form holds: relief (metres), wave (size of the shapes), base (height of the plain), far (metres), kind.
static func make(material: Material, rim: Callable, height: Callable, form: Dictionary) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Vista"
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rims := PackedFloat32Array()
	var edges := PackedFloat32Array()
	for spoke in SPOKES:
		var way := Vector2.from_angle(TAU * spoke / SPOKES)
		rims.append(rim.call(way))
		edges.append(height.call(way.x * rims[spoke], way.y * rims[spoke]))
	# The sums run beside the game, so that opening a world does not wait for its horizon.
	var work := func() -> void:
		var arrays := _shape(rims, edges, form)
		(func() -> void:
			if is_instance_valid(node):
				var mesh := ArrayMesh.new()
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				node.mesh = mesh
				if node.has_meta("then"):
					(node.get_meta("then") as Callable).call(arrays)
		).call_deferred()
	WorkerThreadPool.add_task(work)
	return node


static func _shape(rims: PackedFloat32Array, edges: PackedFloat32Array, form: Dictionary) -> Array:
	var hills := FastNoiseLite.new()
	hills.seed = int(form.get("seed", 1))
	hills.frequency = 1.0
	hills.fractal_octaves = 5
	hills.fractal_gain = 0.48
	var peaks := FastNoiseLite.new()
	peaks.seed = int(form.get("seed", 1)) + 9
	peaks.frequency = 1.0
	peaks.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	peaks.fractal_octaves = 5
	var relief: float = form.get("relief", 60.0)
	var wave: float = form.get("wave", 700.0)
	var base: float = form.get("base", 0.0)
	var far: float = form.get("far", 3600.0)
	var mesa: bool = form.get("mesa", false)
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	for ring in RINGS + 1:
		var t := float(ring) / RINGS
		for spoke in SPOKES + 1:
			var way := Vector2.from_angle(TAU * (spoke % SPOKES) / SPOKES)
			var from: float = rims[spoke % SPOKES]
			var out := from + (far - from) * pow(t, 2.0)
			if ring == 0:
				out = from - float(form.get("under", 3.0))
			var at := way * out
			var edge: float = edges[spoke % SPOKES]
			var h := hills.get_noise_2d(at.x / wave, at.y / wave)
			var p := peaks.get_noise_2d(at.x / (wave * 1.7) + 40.0, at.y / (wave * 1.7))
			var tall := smoothstep(0.02, 0.4, t)
			var y := base + h * relief * 0.7 + pow(clampf(p * 0.5 + 0.5, 0.0, 1.0), 2.6) * relief * 2.4 * tall + hills.get_noise_2d(at.x / wave * 5.0, at.y / wave * 5.0) * relief * 0.28 * tall
			if mesa: # table mountains on a plain
				var step := smoothstep(0.07, 0.15, h) * 0.5 + smoothstep(0.17, 0.24, h) * 0.3 + smoothstep(0.27, 0.33, h) * 0.2
				y = base + h * relief * 0.18 + step * relief * 2.0 * tall + p * relief * 0.16 + hills.get_noise_2d(at.x / wave * 6.0, at.y / wave * 6.0) * relief * 0.12
			y = lerpf(edge, y, smoothstep(0.0, 1.0, (out - from) / float(form.get("join", 160.0))))
			if ring == 0:
				y = edge - 1.5
			y -= out * out / 2.6e6 * 4.0 # the world is round
			points.append(Vector3(at.x, y, at.y))
	for ring in RINGS:
		for spoke in SPOKES:
			var a := ring * (SPOKES + 1) + spoke
			var b := a + SPOKES + 1
			index.append_array([a, a + 1, b, a + 1, b + 1, b])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for p in points:
		tool.add_vertex(p)
	for i in index:
		tool.add_index(i)
	tool.generate_normals()
	return tool.commit_to_arrays()
