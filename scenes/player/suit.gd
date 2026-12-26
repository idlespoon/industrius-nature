extends RefCounted

## The coverall that everybody wears where there is no armor. It hangs on the body instead of being painted on it: the
## body's surface is moved outwards, evened out like cloth that spans from one high point to the next, and pushed out
## again wherever it came too close to the skin.

const SHADER := preload("res://scenes/player/suit.gdshader")
const Belt := preload("res://scenes/player/belt.gd")
const NEAR := 0.004
const ROUNDS := 36
## The cloth ends this far above the joint of the neck. Lower down the line would run out over the shoulders of the men.
const NECK_LINE := 0.05
## Work clothes: cloth, trim.
const COLORS := [
	[Color(0.2, 0.225, 0.26), Color(0.62, 0.36, 0.12)],
	[Color(0.27, 0.265, 0.19), Color(0.12, 0.12, 0.11)],
	[Color(0.36, 0.2, 0.12), Color(0.13, 0.12, 0.12)],
	[Color(0.33, 0.34, 0.35), Color(0.12, 0.3, 0.36)],
	[Color(0.13, 0.22, 0.24), Color(0.55, 0.53, 0.46)],
	[Color(0.4, 0.35, 0.26), Color(0.2, 0.13, 0.09)],
]

static var _made := {}
static var _waiting := {}


## Puts the coverall on this shell as soon as it is cut. Until then the thin one is seen.
static func dress(inst: MeshInstance3D, data: Dictionary, model_id: String, slot: String, slots: PackedByteArray, cuff: float, who: String) -> void:
	var key := model_id + "/" + slot
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var pair := colors(who)
	material.set_shader_parameter("cloth", pair[0])
	material.set_shader_parameter("trim", pair[1])
	var b: Dictionary = data.bones
	material.set_shader_parameter("tall", Vector4(b.pelvis.y, b.calf_l.y, b.spine_03.y, b.neck_01.y))
	material.set_shader_parameter("wide", Vector4(absf(b.upperarm_l.x), absf(b.lowerarm_l.x), absf(b.hand_l.x), absf(b.thigh_l.x)))
	material.set_shader_parameter("deep", Vector2(b.lowerarm_l.z, b.calf_l.z))
	if slot == "chest":
		material.set_shader_parameter("neck", Vector2(b.neck_01.y + NECK_LINE, b.neck_01.z))
	if _made.has(key):
		_put(inst, _made[key], material)
		return
	if not _waiting.has(key):
		_waiting[key] = []
		WorkerThreadPool.add_task(func() -> void: _ready_for.call_deferred(key, _cut(data, slots, cuff, slot == "chest")))
	_waiting[key].append([weakref(inst), material])


static func colors(who: String) -> Array:
	return COLORS[absi((who + "suit").hash()) % COLORS.size()]

static func _put(inst: MeshInstance3D, mesh: ArrayMesh, material: Material) -> void:
	inst.mesh = mesh
	inst.material_override = material


static func _ready_for(key: String, mesh: ArrayMesh) -> void:
	_made[key] = mesh
	for one: Array in _waiting[key]:
		var inst: MeshInstance3D = one[0].get_ref()
		if inst != null:
			_put(inst, mesh, one[1])
	_waiting.erase(key)


## Around the neck, skin and cloth overlap. The shader ends the cloth there along a clean line, hidden by the collar.
static func at_neck(v: Vector3, neck: Vector3) -> bool:
	var over := v.y - neck.y + (v.z - neck.z) * 0.5
	return absf(v.x) < 0.13 and absf(v.z - neck.z) < 0.16 and absf(over - NECK_LINE) < 0.05


## slots says for each bone of the skin: 0 bare (head, hands), 1 cloth, 2 cloth of this slot, 3 a glove of this slot.
static func _cut(data: Dictionary, slots: PackedByteArray, cuff: float, chest: bool) -> ArrayMesh:
	var verts: PackedVector3Array = data.verts
	var arrays: Array = data.arrays
	var ids: Variant = arrays[Mesh.ARRAY_BONES]
	var loads: Variant = arrays[Mesh.ARRAY_WEIGHTS]
	var per := int(ids.size() / float(verts.size()))
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var b: Dictionary = data.bones
	# Seams split corners. Everything is worked out once for each place.
	var group := PackedInt32Array()
	group.resize(verts.size())
	var spots := {}
	var skin := PackedVector3Array()
	var out := PackedVector3Array()
	for i in verts.size():
		var spot := verts[i].snapped(Vector3.ONE * 0.0004)
		if not spots.has(spot):
			spots[spot] = skin.size()
			skin.append(verts[i])
			out.append(data.smooth[i])
		group[i] = spots[spot]
	var many := skin.size()
	var ours := PackedFloat32Array()
	ours.resize(many)
	var room := PackedFloat32Array()
	room.resize(many)
	var tight := PackedFloat32Array()
	tight.resize(many)
	var soft := PackedFloat32Array()
	soft.resize(many)
	for i in verts.size():
		var mine := 0.0
		var bare := 0.0
		for k in range(i * per, i * per + per):
			var kind := slots[ids[k]]
			mine += loads[k] if kind >= 2 else 0.0
			bare += loads[k] if kind == 0 or kind == 3 else 0.0
		var g := group[i]
		ours[g] = mine
		tight[g] = bare
		var at := verts[i]
		var x := absf(at.x)
		var gap := 0.011
		if x < absf(b.upperarm_l.x) + 0.02 or at.y < float(b.spine_03.y) - 0.12:
			var belt := float(b.pelvis.y) + 0.035
			gap = lerpf(0.013, 0.019, clampf((absf(at.y - belt) - 0.04) / 0.1, 0.0, 1.0))
			if at.y < belt:
				# Trousers: wide over the knee, gathered above the boot, and little room between the legs.
				gap = lerpf(0.009, 0.026, smoothstep(0.03, 0.1, x))
				gap = lerpf(NEAR, gap, smoothstep(cuff - 0.005, cuff + 0.05, at.y))
			gap = lerpf(gap, 0.007, smoothstep(float(b.neck_01.y) - 0.06, float(b.neck_01.y), at.y))
		else:
			gap = lerpf(0.012, 0.004, smoothstep(absf(b.hand_l.x) - 0.035, absf(b.hand_l.x) - 0.015, x))
		# Spanned over the hips and the chest, close to the arms.
		soft[g] = 0.7 if (x < absf(b.upperarm_l.x) - 0.02 or at.y < float(b.spine_03.y) - 0.12) and at.y > float(b.calf_l.y) + 0.15 else 0.3
		room[g] = lerpf(gap, NEAR, smoothstep(0.2, 0.7, bare))
		if at_neck(at, b.neck_01):
			room[g] = maxf(room[g], 0.009)
	var beside: Array[PackedInt32Array] = []
	beside.resize(many)
	for t in range(0, index.size(), 3):
		for e in 3:
			var p := group[index[t + e]]
			var q := group[index[t + (e + 1) % 3]]
			if p != q:
				beside[p].append(q)
				beside[q].append(p)
	var hang := PackedVector3Array()
	hang.resize(many)
	for g in many:
		hang[g] = skin[g] + out[g] * room[g]
	for turn in ROUNDS:
		var last := hang.duplicate()
		for g in many:
			if tight[g] > 0.6 or beside[g].is_empty():
				continue
			var middle := Vector3.ZERO
			for n in beside[g]:
				middle += last[n]
			var at: Vector3 = last[g].lerp(middle / beside[g].size(), soft[g])
			var off := at - skin[g]
			var clear := off.dot(out[g])
			var least := room[g] * 0.72
			if clear < least:
				at += out[g] * (least - clear)
			off = (at - skin[g]).limit_length(0.06)
			hang[g] = skin[g] + off
	Belt.pull_in(hang, data)
	var kept := PackedInt32Array()
	for t in range(0, index.size(), 3):
		var high := maxf(verts[index[t]].y, maxf(verts[index[t + 1]].y, verts[index[t + 2]].y))
		if high < cuff - 0.03:
			continue
		var rim := chest and (at_neck(verts[index[t]], b.neck_01) or at_neck(verts[index[t + 1]], b.neck_01) or at_neck(verts[index[t + 2]], b.neck_01))
		if not rim and maxf(ours[group[index[t]]], maxf(ours[group[index[t + 1]]], ours[group[index[t + 2]]])) <= (0.12 if chest else 0.35): # where chest, arm and neck meet, no part has much
			continue
		for e in 3:
			kept.append(index[t + e])
	var facing := PackedVector3Array()
	facing.resize(many)
	for t in range(0, index.size(), 3):
		var a := group[index[t]]
		var c := group[index[t + 1]]
		var d := group[index[t + 2]]
		var face := (hang[d] - hang[a]).cross(hang[c] - hang[a])
		facing[a] += face
		facing[c] += face
		facing[d] += face
	var places := PackedVector3Array()
	places.resize(verts.size())
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	var uv := PackedVector2Array()
	uv.resize(verts.size())
	var uv2 := PackedVector2Array()
	uv2.resize(verts.size())
	for i in verts.size():
		var g := group[i]
		places[i] = hang[g]
		normals[i] = facing[g].normalized()
		uv[i] = Vector2(hang[g].x, hang[g].y)
		uv2[i] = Vector2(hang[g].z, tight[g])
	var shell := []
	shell.resize(Mesh.ARRAY_MAX)
	shell[Mesh.ARRAY_VERTEX] = places
	shell[Mesh.ARRAY_NORMAL] = normals
	shell[Mesh.ARRAY_TEX_UV] = uv
	shell[Mesh.ARRAY_TEX_UV2] = uv2
	shell[Mesh.ARRAY_BONES] = ids
	shell[Mesh.ARRAY_WEIGHTS] = loads
	shell[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shell, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return mesh
