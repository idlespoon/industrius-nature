extends RefCounted

## The belt of the coverall: a strap that spans from one high point of the hips to the next, a buckle, and two pouches.

const AROUND := 40
const OVER := 0.035 # above the pelvis, where the coverall has its waist
const OFF := 0.019 # the cloth lies in between
const LEATHER := Color(0.17, 0.12, 0.085)
const STEEL := Color(0.62, 0.6, 0.55)
## Across the strap: height and how far out. Rounded edges catch the light.
const PROFILE := [[-0.021, -0.012], [-0.023, 0.001], [-0.02, 0.005], [0.02, 0.005], [0.023, 0.001], [0.021, -0.012]]
## Angle from the front, half the width, half the height, thickness.
const POUCHES := [[1.75, 0.036, 0.042, 0.03], [-2.05, 0.028, 0.036, 0.026]]

static var _made := {}
static var _waiting := {}


static func add(skeleton: Skeleton3D, body: MeshInstance3D, data: Dictionary, model_id: String) -> void:
	var inst := MeshInstance3D.new()
	inst.name = "Gear_belt"
	if _made.has(model_id):
		inst.mesh = _made[model_id]
	else:
		if not _waiting.has(model_id):
			_waiting[model_id] = []
			WorkerThreadPool.add_task(func() -> void: _ready_for.call_deferred(model_id, build(data)))
		_waiting[model_id].append(weakref(inst))
	inst.skin = body.skin
	skeleton.add_child(inst)
	inst.skeleton = NodePath("..")
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.8
	material.metallic_specular = 0.2 # else the leather takes on the color of the sky
	inst.material_override = material


static func _ready_for(model_id: String, mesh: ArrayMesh) -> void:
	_made[model_id] = mesh
	for one: WeakRef in _waiting[model_id]:
		var inst: MeshInstance3D = one.get_ref()
		if inst != null:
			inst.mesh = mesh
	_waiting.erase(model_id)


static func _ways() -> PackedVector2Array:
	var ways := PackedVector2Array()
	for a in AROUND:
		ways.append(Vector2.from_angle(PI * 0.5 + TAU * a / AROUND)) # the front first
	return ways


## How far the body reaches at the lower and at the upper edge. A strap lies slanted where the body gets wider below.
static func _reaches(data: Dictionary) -> Array[PackedFloat32Array]:
	var ways := _ways()
	var hips: Vector3 = data.bones.pelvis
	var reaches: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]
	for reach in reaches:
		reach.resize(AROUND)
	for v: Vector3 in data.verts:
		for edge in 2:
			if absf(v.x) < 0.26 and absf(v.y - hips.y - OVER - (0.022 if edge == 1 else -0.03)) < 0.024:
				for a in AROUND:
					reaches[edge][a] = maxf(reaches[edge][a], Vector2(v.x, v.z - hips.z).dot(ways[a]))
	return reaches


## A belt pulls the cloth in. Moves these places of the coverall inside the strap, less and less above and below it.
static func pull_in(places: PackedVector3Array, data: Dictionary) -> void:
	var ways := _ways()
	var reaches := _reaches(data)
	var hips: Vector3 = data.bones.pelvis
	for i in places.size():
		var high := places[i].y - hips.y - OVER
		if absf(high) > 0.07 or absf(places[i].x) > 0.26:
			continue
		var firm := 1.0 - smoothstep(0.028, 0.07, absf(high))
		var up := clampf((high + 0.023) / 0.046, 0.0, 1.0)
		var flat := Vector2(places[i].x, places[i].z - hips.z)
		for a in AROUND:
			var over := flat.dot(ways[a]) - lerpf(reaches[0][a], reaches[1][a], up) - OFF + 0.007
			if over > 0.0:
				flat -= ways[a] * over * firm
		places[i] = Vector3(flat.x, places[i].y, hips.z + flat.y)


static func build(data: Dictionary) -> ArrayMesh:
	var verts: PackedVector3Array = data.verts
	var hips: Vector3 = data.bones.pelvis
	var waist := hips.y + OVER
	var ways := _ways()
	var reaches := _reaches(data)
	var near := PackedInt32Array()
	for i in verts.size():
		if absf(verts[i].y - waist) < 0.09 and absf(verts[i].x) < 0.26:
			near.append(i)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var per := int(data.arrays[Mesh.ARRAY_BONES].size() / float(verts.size()))
	if per == 8:
		tool.set_skin_weight_count(SurfaceTool.SKIN_8_WEIGHTS)
	var spot := func(a: int, out: float, high: float = 0.0) -> Vector3:
		a = posmod(a, AROUND)
		var up := clampf((high + 0.023) / 0.046, 0.0, 1.0)
		var far := func(b: int) -> float: return lerpf(reaches[0][posmod(b, AROUND)], reaches[1][posmod(b, AROUND)], up)
		var slope: float = (far.call(a + 1) - far.call(a - 1)) / (2.0 * TAU / AROUND)
		var flat: Vector2 = ways[a] * (far.call(a) + OFF + out) + ways[a].orthogonal() * -slope
		return Vector3(flat.x, 0.0, hips.z + flat.y)
	var outward := func(a: int) -> Vector3: return Vector3.UP.cross((spot.call(a - 1, 0.0) as Vector3).direction_to(spot.call(a + 1, 0.0)))
	for a in AROUND:
		for p in PROFILE.size() - 1:
			var low: Array = PROFILE[p]
			var top: Array = PROFILE[p + 1]
			var here: Vector3 = spot.call(a, low[1], low[0]) + Vector3.UP * (waist + low[0])
			var next: Vector3 = spot.call(a + 1, low[1], low[0]) + Vector3.UP * (waist + low[0])
			var over: Vector3 = spot.call(a, top[1], top[0]) + Vector3.UP * (waist + top[0])
			var beyond: Vector3 = spot.call(a + 1, top[1], top[0]) + Vector3.UP * (waist + top[0])
			_quad(tool, data, near, per, [next, here, over, beyond], LEATHER if p == 2 else LEATHER.lightened(0.12), -1, [outward.call(a + 1), outward.call(a), outward.call(a), outward.call(a + 1)])
	_box(tool, data, near, per, spot.call(0, 0.004) + Vector3.UP * waist, Vector3.BACK, Vector3(0.029, 0.024, 0.005), STEEL)
	_box(tool, data, near, per, spot.call(0, 0.0085) + Vector3.UP * waist, Vector3.BACK, Vector3(0.018, 0.013, 0.0015), LEATHER)
	for pouch: Array in POUCHES:
		var turn: float = pouch[0]
		var a := roundi(-turn / TAU * AROUND)
		var out := Vector3(sin(turn), 0.0, cos(turn))
		var middle: Vector3 = spot.call(a, 0.004) + Vector3.UP * (waist - 0.022)
		out = (spot.call(a + 1, 0.0) as Vector3).direction_to(spot.call(a - 1, 0.0)).cross(Vector3.UP).normalized() * -1.0
		if out.dot(middle - Vector3(0.0, middle.y, hips.z)) < 0.0:
			out = -out
		var size := Vector3(pouch[1], pouch[2], pouch[3] * 0.5)
		_box(tool, data, near, per, middle + out * size.z, out, size, LEATHER.lightened(0.06))
		# The lid hangs over it a little, with a stud.
		_box(tool, data, near, per, middle + out * (size.z + 0.002) + Vector3.UP * size.y * 0.55, out, Vector3(size.x + 0.003, size.y * 0.5, size.z + 0.002), LEATHER.darkened(0.2))
		_box(tool, data, near, per, middle + out * (size.z * 2.0 + 0.005) + Vector3.UP * size.y * 0.2, out, Vector3(0.005, 0.005, 0.002), STEEL)
	return tool.commit()


## A box that moves as one piece with the closest place of the body. Its outer edges are cut off.
static func _box(tool: SurfaceTool, data: Dictionary, near: PackedInt32Array, per: int, at: Vector3, out: Vector3, size: Vector3, color: Color) -> void:
	var side := Vector3.UP.cross(out).normalized()
	var hold := _closest(data, near, at)
	var cut := minf(0.005, minf(size.x, minf(size.y, size.z)) * 0.6)
	var ring := func(depth: float, less: float) -> Array:
		var made := []
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			made.append(at + side * corner.x * (size.x - less) + Vector3.UP * corner.y * (size.y - less) + out * depth)
		return made
	var rings := [ring.call(-size.z, 0.0), ring.call(size.z - cut, 0.0), ring.call(size.z, cut)]
	for r in 2:
		for e in 4:
			var f := (e + 1) % 4
			_quad(tool, data, near, per, [rings[r][e], rings[r][f], rings[r + 1][f], rings[r + 1][e]], color if r == 0 else color.lightened(0.15), hold)
	_quad(tool, data, near, per, rings[2], color, hold)


## Four corners, counted against the clock as seen from outside.
static func _quad(tool: SurfaceTool, data: Dictionary, near: PackedInt32Array, per: int, corners: Array, color: Color, hold: int, round: Array = []) -> void:
	var normal := ((corners[1] - corners[0]) as Vector3).cross(corners[2] - corners[0]).normalized()
	var ids: Variant = data.arrays[Mesh.ARRAY_BONES]
	var loads: Variant = data.arrays[Mesh.ARRAY_WEIGHTS]
	for c: int in [0, 2, 1, 0, 3, 2]:
		var from := hold if hold >= 0 else _closest(data, near, corners[c])
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		for k in per:
			bones.append(ids[from * per + k])
			weights.append(loads[from * per + k])
		# Around the strap the light changes evenly, not from one flat piece to the next.
		var flat := Vector2(normal.x, normal.z).length()
		tool.set_normal(normal if round.is_empty() else Vector3(round[c].x * flat, normal.y, round[c].z * flat).normalized())
		tool.set_color(color)
		tool.set_bones(bones)
		tool.set_weights(weights)
		tool.add_vertex(corners[c])


static func _closest(data: Dictionary, near: PackedInt32Array, at: Vector3) -> int:
	var best := 0
	var gap := INF
	for i in near:
		var by: float = data.verts[i].distance_squared_to(at)
		if by < gap:
			gap = by
			best = i
	return best
