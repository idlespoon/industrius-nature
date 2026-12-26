extends RefCounted

## The land beyond the edge of a place, out to the horizon. It is only a picture: nobody can go there.
## make() joins it to the last points of the real ground, so there is no gap and no wall.

const RINGS := 84
const SPOKES := 600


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
	peaks.fractal_octaves = 4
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
			index.append_array([a, b, a + 1, a + 1, b, b + 1])
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for p in points:
		tool.add_vertex(p)
	for i in index:
		tool.add_index(i)
	tool.generate_normals()
	var made := tool.commit_to_arrays()
	if form.has("woods"): # the ground is dark where trees stand, also where they are too far to be drawn
		var stands := _stands(int(form.woods.seed))
		var shades := PackedColorArray()
		var normals: PackedVector3Array = made[Mesh.ARRAY_NORMAL]
		var all: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
		for i in all.size():
			var p := all[i]
			var grown := smoothstep(-0.1, 0.08, stands.get_noise_2d(p.x, p.z)) * smoothstep(0.62, 0.8, normals[i].y)
			grown *= smoothstep(float(form.woods.low), float(form.woods.low) + 4.0, p.y) * smoothstep(float(form.woods.top), float(form.woods.top) - 45.0, p.y)
			shades.append(Color(grown, 0, 0))
		made[Mesh.ARRAY_COLOR] = shades
	return made


static func _stands(from: int) -> FastNoiseLite:
	var stands := FastNoiseLite.new()
	stands.seed = from
	stands.frequency = 0.0045
	stands.fractal_octaves = 3
	return stands


## Woods on far slopes, thick at the foot and thin towards the top. land is a mesh of make(), shape its arrays.
## spec: seed, count, reach (metres), low and top (heights between which trees stand), kinds: [[label, colors, metres]].
static func woods(shape: Array, land: MeshInstance3D, spec: Dictionary) -> void:
	var trees: Script = load("res://scenes/look/trees.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(spec.seed)
	var stands := _stands(int(spec.seed))
	var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
	var kinds: Array = spec.kinds
	var ends := Vector2(points[RINGS * (SPOKES + 1)].x, points[RINGS * (SPOKES + 1)].z).length() - Vector2(points[SPOKES + 1].x, points[SPOKES + 1].z).length()
	var batches := {}
	var last := Time.get_ticks_msec()
	for i in int(spec.count):
		if Time.get_ticks_msec() - last > 3: # never a long frame for scenery
			await land.get_tree().process_frame
			if not is_instance_valid(land) or not land.is_inside_tree():
				return
			last = Time.get_ticks_msec()
		var spoke := rng.randi() % SPOKES
		var start := points[(SPOKES + 1) * 2 + spoke]
		var from := Vector2(start.x, start.z).length()
		var out := lerpf(from, float(spec.reach), pow(rng.randf(), 0.8))
		var ring := clampi(int(sqrt(maxf(0.0, out - from) / ends) * RINGS), 2, RINGS - 1)
		var a := points[ring * (SPOKES + 1) + spoke]
		var b := points[(ring + 1) * (SPOKES + 1) + spoke]
		var c := points[ring * (SPOKES + 1) + spoke + 1]
		var u := rng.randf()
		var v := rng.randf() * (1.0 - u)
		var at := a + (b - a) * u + (c - a) * v
		var slope := absf((b - a).cross(c - a).normalized().y)
		var stand := stands.get_noise_2d(at.x, at.z)
		if slope < 0.72 or at.y < float(spec.low) or at.y > float(spec.top) - rng.randf() * 40.0 or stand < -0.1 + rng.randf() * 0.18:
			continue
		var which := clampi(int((stands.get_noise_2d(at.z * 0.7 + 900.0, at.x * 0.7) + 0.5 + rng.randf_range(-0.2, 0.2)) * kinds.size()), 0, kinds.size() - 1)
		var key := which * 100 + int(float(spoke) / SPOKES * 12.0)
		var size := rng.randf_range(0.75, 1.3)
		if not batches.has(key):
			batches[key] = []
		batches[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.15), size)), at))
	for key: int in batches:
		var kind: Array = kinds[key / 100]
		var mesh: Mesh = trees.far(kind[0], kind[1])
		if mesh == null:
			continue
		var scale := float(kind[2]) / maxf(1.0, mesh.get_aabb().end.y)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = mesh
		many.instance_count = batches[key].size()
		for i in many.instance_count:
			var at: Transform3D = batches[key][i]
			many.set_instance_transform(i, Transform3D(at.basis * scale, at.origin - Vector3(0, 0.3, 0)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = many
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		land.add_child(node)
