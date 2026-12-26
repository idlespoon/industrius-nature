extends RefCounted

## Boots for every body. The shape is taken from the wearer's own foot, level by level, so that nothing ever pokes
## through, and moves with the same bones as the skin below it. The sole lies as low as the bare foot did.

const SHADER := preload("res://scenes/player/boots.gdshader")
const AROUND := 36
const SOLE := 0.026
const CELL := 0.02
## Leathers for people without armor.
const LEATHERS := [Color(0.25, 0.16, 0.105), Color(0.13, 0.125, 0.125), Color(0.36, 0.26, 0.165), Color(0.19, 0.2, 0.17)]

static var _made := {}
static var _waiting := {}


## Height of the cuff. Under armor the boot is short, because the shin guard comes down over it.
static func top(bones: Dictionary, armored: bool) -> float:
	return float(bones.foot_l.y) + (0.085 if armored else 0.185)


static func add(skeleton: Skeleton3D, body: MeshInstance3D, data: Dictionary, model_id: String, set_of: Dictionary, who: String) -> void:
	var armored := not set_of.is_empty()
	var key := "%s/%s" % [model_id, armored]
	var inst := MeshInstance3D.new()
	inst.name = "Gear_boots"
	if _made.has(key):
		inst.mesh = _made[key]
	else:
		# Half a second of work, so it is done beside the game and put on when it is ready.
		if not _waiting.has(key):
			_waiting[key] = []
			WorkerThreadPool.add_task(func() -> void: _ready_for.call_deferred(key, _build(data, armored)))
		_waiting[key].append(weakref(inst))
	inst.skin = body.skin
	skeleton.add_child(inst)
	inst.skeleton = NodePath("..")
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var leather: Color = (set_of.base as Color).lerp(Color(0.1, 0.09, 0.085), 0.35) if armored else LEATHERS[absi(who.hash()) % LEATHERS.size()]
	material.set_shader_parameter("leather", leather)
	material.set_shader_parameter("cap", set_of.get("plate", leather.darkened(0.25)))
	material.set_shader_parameter("cap_metal", 0.5 if armored else 0.0)
	material.set_shader_parameter("glow", set_of.get("glow", Color.BLACK))
	material.set_shader_parameter("glow_power", 1.6 if armored else 0.0)
	inst.material_override = material


static func _ready_for(key: String, mesh: ArrayMesh) -> void:
	_made[key] = mesh
	for one: WeakRef in _waiting[key]:
		var inst: MeshInstance3D = one.get_ref()
		if inst != null:
			inst.mesh = mesh
	_waiting.erase(key)


static func _build(data: Dictionary, armored: bool) -> ArrayMesh:
	var bones: Dictionary = data.bones
	var high := top(bones, armored)
	var out := {"verts": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "colors": PackedColorArray(), "bones": [], "weights": [], "index": PackedInt32Array(), "seams": []}
	for side: float in [1.0, -1.0]:
		_one(data, side, high, out)
	var verts: PackedVector3Array = out.verts
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, out.index.size(), 3):
		var a: int = out.index[t]
		var b: int = out.index[t + 1]
		var c: int = out.index[t + 2]
		var face := (verts[c] - verts[a]).cross(verts[b] - verts[a])
		for i: int in [a, b, c]:
			normals[i] += face
	for pair: Vector2i in out.seams:
		normals[pair.x] += normals[pair.y]
		normals[pair.y] = normals[pair.x]
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = out.uv
	arrays[Mesh.ARRAY_TEX_UV2] = out.uv2
	arrays[Mesh.ARRAY_COLOR] = out.colors
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array(out.bones)
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(out.weights)
	arrays[Mesh.ARRAY_INDEX] = out.index
	var mesh := ArrayMesh.new()
	var per := int(out.bones.size() / float(verts.size()))
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return mesh


## One level: height in the boot, height on the foot it is measured at, extra room, and the part it belongs to
## (0 outsole, 0.25 welt, 0.5 upper, 0.75 strap, 1 cuff).
static func _levels(low: float, high: float, ankle: float) -> Array:
	var list := [[low - 0.002, 0.0, 0.004, 0.0], [low + 0.003, 0.0, 0.0105, 0.0], [low + SOLE - 0.003, 0.0, 0.0115, 0.0], [low + SOLE, 0.0, 0.0095, 0.25], [low + SOLE + 0.001, 0.0, 0.006, 0.25]]
	var y := low + SOLE + 0.004
	var strap := ankle + 0.035
	while y < high - 0.038:
		var on := absf(y - strap) < 0.013 or absf(y - strap - 0.07) < 0.013
		list.append([y, 0.0, 0.0065 + 0.004 * smoothstep(ankle, ankle + 0.06, y) + (0.0032 if on else 0.0), 0.75 if on else 0.5])
		y += 0.0035 if y < ankle else 0.0055
	# A padded roll at the top that closes against the leg.
	for i in 11:
		var turn := PI * i / 10.0
		list.append([high - 0.018 - 0.019 * cos(turn), 0.0, 0.0105 + 0.0065 * pow(sin(turn), 0.5), 1.0])
	list.append([high - 0.004, 0.0, -0.001, 1.0])
	return list


static func _one(data: Dictionary, side: float, high: float, out: Dictionary) -> void:
	var verts: PackedVector3Array = data.verts
	var foot: Vector3 = data.bones.foot_l
	if signf(foot.x) != side:
		foot = data.bones.foot_r
	var near := PackedInt32Array()
	var low := INF
	for i in verts.size():
		if signf(verts[i].x) == side and verts[i].y < high + 0.06:
			near.append(i)
			low = minf(low, verts[i].y)
	# How far the foot reaches in every direction, for slices of 4 mm. A boot is round where toes are not.
	var slices := []
	var count := ceili((high + 0.05 - low) / 0.004)
	for s in count:
		var far := PackedFloat32Array()
		far.resize(AROUND)
		far.fill(-INF)
		slices.append(far)
	var ways := PackedVector2Array()
	for a in AROUND:
		ways.append(Vector2.from_angle(TAU * a / AROUND))
	var index: PackedInt32Array = data.arrays[Mesh.ARRAY_INDEX]
	for t in range(0, index.size(), 3):
		var tri := [verts[index[t]], verts[index[t + 1]], verts[index[t + 2]]]
		if signf(tri[0].x) != side or minf(tri[0].y, minf(tri[1].y, tri[2].y)) > high + 0.05:
			continue
		for e in 3:
			var p: Vector3 = tri[e]
			var q: Vector3 = tri[(e + 1) % 3]
			var pieces := maxi(1, ceili(absf(p.y - q.y) / 0.003))
			for i in pieces + 1:
				var at := p.lerp(q, float(i) / pieces)
				var slice := int((at.y - low) / 0.004)
				if slice < 0 or slice >= count:
					continue
				var flat := Vector2(at.x - foot.x, at.z - foot.z)
				for a in AROUND:
					slices[slice][a] = maxf(slices[slice][a], flat.dot(ways[a]))
	var parts := int(data.arrays[Mesh.ARRAY_BONES].size() / float(verts.size()))
	var levels := _levels(low, high, foot.y)
	var first: int = out.verts.size()
	for level: Array in levels:
		var y: float = level[0]
		# The sole follows the widest part of the foot, the upper has room above the toes.
		var from := y - 0.021
		var to := y + 0.008
		if y <= low + SOLE + 0.012:
			from = low
			to = maxf(low + 0.034, y + 0.006)
		var reach := PackedFloat32Array()
		reach.resize(AROUND)
		reach.fill(0.0)
		# The widest of a few slices, evened out over the next ones, so that the instep is one slope and no staircase.
		var tries := [0.0] if y <= low + SOLE + 0.004 else [-0.008, -0.004, 0.0, 0.004, 0.008]
		for off: float in tries:
			var widest := PackedFloat32Array()
			widest.resize(AROUND)
			widest.fill(-INF)
			for s in range(clampi(int((from + off - low) / 0.004), 0, count - 1), clampi(int((to + off - low) / 0.004), 0, count - 1) + 1):
				for a in AROUND:
					widest[a] = maxf(widest[a], slices[s][a])
			for a in AROUND:
				reach[a] += widest[a] / tries.size()
		for turn in 7:
			var soft := reach.duplicate()
			for a in AROUND:
				soft[a] = maxf(reach[a], (reach[(a + AROUND - 1) % AROUND] + reach[a] * 2.0 + reach[(a + 1) % AROUND]) * 0.25)
			reach = soft
		for a in AROUND + 1:
			var i := a % AROUND
			var way := ways[i]
			var slope := (reach[(i + 1) % AROUND] - reach[(i + AROUND - 1) % AROUND]) / (2.0 * TAU / AROUND)
			var flat := way * (reach[i] + float(level[2])) + way.orthogonal() * -slope
			var lift := 0.0
			if y < low + 0.004:
				# The heel and the ball carry the weight, and the toe turns up a little.
				lift = 0.005 * smoothstep(0.055, 0.1, flat.y - (float(data.bones.ball_l.z) - foot.z)) + 0.004 * smoothstep(0.03, 0.05, flat.y) * (1.0 - smoothstep(0.07, 0.09, flat.y))
			out.verts.append(Vector3(foot.x + flat.x, y + lift, foot.z + flat.y))
			out.uv.append(Vector2(float(a) / AROUND, y - low))
			out.uv2.append(Vector2(flat.x * side, flat.y))
			out.colors.append(Color(level[3], clampf((y - low) / (high - low), 0.0, 1.0), 0.0))
	# Bones of the nearest skin.
	var cells := {}
	for i in near:
		var cell := Vector3i((verts[i] / CELL).floor())
		if not cells.has(cell):
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	var source: Variant = data.arrays[Mesh.ARRAY_BONES]
	var loads: Variant = data.arrays[Mesh.ARRAY_WEIGHTS]
	for v in range(first, out.verts.size()):
		var best := -1
		var gap := INF
		var at := Vector3i((out.verts[v] / CELL).floor())
		var wide := 1
		while best < 0 and wide < 6:
			for x in range(at.x - wide, at.x + wide + 1):
				for y in range(at.y - wide, at.y + wide + 1):
					for z in range(at.z - wide, at.z + wide + 1):
						for i: int in cells.get(Vector3i(x, y, z), []):
							var by := verts[i].distance_squared_to(out.verts[v])
							if by < gap:
								gap = by
								best = i
			wide += 1
		for k in parts:
			out.bones.append(source[best * parts + k])
			out.weights.append(loads[best * parts + k])
	var ring := AROUND + 1
	for r in levels.size():
		out.seams.append(Vector2i(first + r * ring, first + r * ring + AROUND))
	for r in levels.size() - 1:
		for a in AROUND:
			var i := first + r * ring + a
			for one: int in [i, i + 1, i + ring, i + 1, i + ring + 1, i + ring]:
				out.index.append(one)
	# The bottom.
	var middle: int = out.verts.size()
	out.verts.append(Vector3(foot.x, low - 0.002, foot.z + 0.06))
	out.uv.append(Vector2.ZERO)
	out.uv2.append(Vector2(0.0, 0.06))
	out.colors.append(Color(0, 0, 0))
	for k in parts:
		out.bones.append(out.bones[first * parts + k])
		out.weights.append(out.weights[first * parts + k])
	for a in AROUND:
		for one: int in [middle, first + a + 1, first + a]:
			out.index.append(one)
