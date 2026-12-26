extends RefCounted

## A stand-up collar that closes a suit at the neck, open a little at the front. Shaped after the wearer's own neck.

const AROUND := 32
const LOW := -0.045
const SLOPE := 0.5 # lower under the chin, higher at the nape
const HIGH := 0.06
const RINGS := 10

static var _made := {}
static var _waiting := {}


static func add(skeleton: Skeleton3D, body: MeshInstance3D, data: Dictionary, model_id: String, color: Color) -> void:
	var inst := MeshInstance3D.new()
	inst.name = "Gear_collar"
	if _made.has(model_id):
		inst.mesh = _made[model_id]
	else:
		# Made beside the game, like the boots.
		if not _waiting.has(model_id):
			_waiting[model_id] = []
			WorkerThreadPool.add_task(func() -> void: _ready_for.call_deferred(model_id, _build(data)))
		_waiting[model_id].append(weakref(inst))
	inst.skin = body.skin
	skeleton.add_child(inst)
	inst.skeleton = NodePath("..")
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	inst.material_override = material


static func _ready_for(model_id: String, mesh: ArrayMesh) -> void:
	_made[model_id] = mesh
	for one: WeakRef in _waiting[model_id]:
		var inst: MeshInstance3D = one.get_ref()
		if inst != null:
			inst.mesh = mesh
	_waiting.erase(model_id)


static func _build(data: Dictionary) -> ArrayMesh:
	var verts: PackedVector3Array = data.verts
	var neck: Vector3 = data.bones.neck_01
	var ways := PackedVector2Array()
	for a in AROUND:
		ways.append(Vector2.from_angle(PI * 0.5 + TAU * a / AROUND))
	# Only the neck itself, not the shoulders below it.
	var near := PackedInt32Array()
	var reach := PackedFloat32Array()
	reach.resize(AROUND)
	reach.fill(0.0)
	var lean := Vector2(neck.x, neck.z)
	for i in verts.size():
		var by := verts[i] - neck
		if absf(by.x) < 0.14 and by.y > -0.09 and by.y < 0.09 and absf(by.z) < 0.16:
			near.append(i)
			if by.y + by.z * SLOPE > 0.025 and by.y + by.z * SLOPE < 0.06:
				for a in AROUND:
					reach[a] = maxf(reach[a], (Vector2(verts[i].x, verts[i].z) - lean).dot(ways[a]))
	var places := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := []
	var weights := []
	var index := PackedInt32Array()
	var ids: Variant = data.arrays[Mesh.ARRAY_BONES]
	var loads: Variant = data.arrays[Mesh.ARRAY_WEIGHTS]
	var per := int(ids.size() / float(verts.size()))
	for r in RINGS + 1:
		# Up on the outside, over the edge, and a little down again on the inside.
		var share := float(r) / RINGS
		var up := minf(share / 0.8, 1.0)
		var inner := maxf(0.0, (share - 0.8) / 0.2)
		for a in AROUND:
			var slope := (reach[(a + 1) % AROUND] - reach[(a + AROUND - 1) % AROUND]) / (2.0 * TAU / AROUND)
			# At the throat the lower edge goes into the hollow over the breastbone, or it would hang in the air.
			var foot := lerpf(0.03, -0.012, smoothstep(0.1, 0.75, ways[a].y))
			var out := reach[a] + lerpf(foot, 0.009, smoothstep(0.0, 0.7, up)) + 0.003 * sin(up * PI) - 0.012 * inner
			var flat := ways[a] * out + ways[a].orthogonal() * -slope
			var y := lerpf(LOW, HIGH, up) - 0.016 * inner - flat.y * SLOPE
			places.append(Vector3(neck.x + flat.x, neck.y + y, neck.z + flat.y))
			var shade := 1.0 - 0.45 * inner
			if a == 0 or up > 0.86 and inner <= 0.0:
				shade *= 0.72
			colors.append(Color(shade, shade, shade))
			var best := 0
			var gap := INF
			for i in near:
				var by := verts[i].distance_squared_to(places[-1])
				if by < gap:
					gap = by
					best = i
			for k in per:
				bones.append(ids[best * per + k])
				weights.append(loads[best * per + k])
	for r in RINGS:
		for a in AROUND:
			var i := r * AROUND + a
			var n := r * AROUND + (a + 1) % AROUND
			for one: int in [i, n, i + AROUND, n, n + AROUND, i + AROUND]:
				index.append(one)
	var normals := PackedVector3Array()
	normals.resize(places.size())
	for t in range(0, index.size(), 3):
		var face := (places[index[t + 2]] - places[index[t]]).cross(places[index[t + 1]] - places[index[t]])
		for e in 3:
			normals[index[t + e]] += face
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array(bones)
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(weights)
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return mesh
