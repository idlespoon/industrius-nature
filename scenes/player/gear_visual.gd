extends RefCounted

## Draws worn armor. Each piece is grown from the wearer's own body mesh, so it fits every body and
## follows every animation. Helmets and shoulder guards are solid shapes sized to the wearer.

const Arsenal = preload("res://game/combat/arsenal.gd")
const PLATE_SHADER := preload("res://scenes/player/armor_plate.gdshader")
const HELMET_SHADER := preload("res://scenes/player/armor_helmet.gdshader")
const PART_SHADER := preload("res://scenes/player/armor_part.gdshader")
const Boots = preload("res://scenes/player/boots.gd")
const Suit = preload("res://scenes/player/suit.gd")
const Collar = preload("res://scenes/player/collar.gd")
const Belt = preload("res://scenes/player/belt.gd")
const CLOTH := 0.004

static var _cache := {}
static var _bodies := {}


## look is the replicated text: one set id per slot, in Arsenal.SLOTS order, empty where nothing is worn.
static func apply(host: Node3D, look: String, who := "") -> void:
	if DisplayServer.get_name() == "headless":
		return
	var model := host.get_node_or_null("Visual/Model") as Node3D
	if model == null:
		return
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var body := _body_mesh(skeleton)
	if body == null:
		return
	for old in skeleton.find_children("Gear*", "", false, false):
		old.free()
	var sets := look.split(",")
	sets.resize(Arsenal.SLOTS.size())
	var model_id := str(model.get_meta("model_id", ""))
	if who.is_empty():
		who = str(host.get("character_id") if host.get("character_id") != null else host.get("npc_id"))
	for i in range(1, Arsenal.SLOTS.size()):
		# A coverall covers whatever has no armor yet.
		_add_shell(skeleton, body, str(model.get_meta("model_id", "")), Arsenal.SLOTS[i], sets[i], who)
	Boots.add(skeleton, body, _body_data(skeleton, body, model_id), model_id, Arsenal.SETS.get(sets[3], {}), who)
	Collar.add(skeleton, body, _body_data(skeleton, body, model_id), model_id, Arsenal.SETS[sets[1]].base if Arsenal.SETS.has(sets[1]) else (Suit.colors(who)[1] as Color).darkened(0.12))
	if not Arsenal.SETS.has(sets[3]):
		Belt.add(skeleton, body, _body_data(skeleton, body, model_id), model_id)
	_leave_head(body, _body_data(skeleton, body, model_id), model_id)
	var hair := skeleton.get_node_or_null("Hair") as Node3D
	var helmet := str(Arsenal.SETS[sets[0]].helmet) if Arsenal.SETS.has(sets[0]) else ""
	if hair:
		hair.visible = helmet in ["", "mask", "dome"]
	if not helmet.is_empty():
		_add_helmet(skeleton, body, str(model.get_meta("model_id", "")), Arsenal.SETS[sets[0]])
	if Arsenal.SETS.has(sets[1]):
		_add_shoulders(skeleton, Arsenal.SETS[sets[1]])
		_add_pack(skeleton, Arsenal.SETS[sets[1]])


static func _body_mesh(skeleton: Skeleton3D) -> MeshInstance3D:
	if skeleton == null:
		return null
	var best: MeshInstance3D = null
	for node in skeleton.find_children("*", "MeshInstance3D", true, false):
		var inst := node as MeshInstance3D
		if inst.skin == null or inst.mesh == null or str(inst.name).begins_with("Hair") or str(inst.name).begins_with("Gear"):
			continue
		if best == null or inst.mesh.surface_get_array_len(0) > best.mesh.surface_get_array_len(0):
			best = inst
	return best


## Something covers all of the body below the neck, so only the head is still drawn. Skin cannot poke through that way.
static func _leave_head(body: MeshInstance3D, data: Dictionary, model_id: String) -> void:
	var key := model_id + "/head"
	if body.mesh == _cache.get(key) or body.mesh.get_surface_count() != 1 or body.mesh.get_blend_shape_count() > 0:
		return
	if not _cache.has(key):
		var bare: Array[bool] = []
		for bone: String in data.names:
			bare.append(not (_in_slot("chest", bone) or _in_slot("arms", bone) or _in_slot("legs", bone)))
		var arrays: Array = data.arrays.duplicate()
		var ids: Variant = arrays[Mesh.ARRAY_BONES]
		var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		var many: int = data.verts.size()
		var per := int(ids.size() / float(many))
		var seen := PackedByteArray()
		seen.resize(many)
		for i in many:
			var share := 0.0
			for k in range(i * per, i * per + per):
				if bare[ids[k]]:
					share += weights[k]
			seen[i] = 1 if share > 0.5 or Suit.at_neck(data.verts[i], data.bones.neck_01) else 0
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, index.size(), 3):
			if seen[index[t]] + seen[index[t + 1]] + seen[index[t + 2]] > 0:
				kept.append_array(index.slice(t, t + 3))
		arrays[Mesh.ARRAY_INDEX] = kept
		for extra in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[extra] = null
		var head := ArrayMesh.new()
		head.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
		if head.get_surface_count() == 0:
			head = body.mesh # better all of the body than none of it
			_cache[key] = head
			return
		head.surface_set_material(0, body.mesh.surface_get_material(0))
		_cache[key] = head
	var tone := body.get_surface_override_material(0)
	body.mesh = _cache[key]
	body.set_surface_override_material(0, tone)

static func _add_shell(skeleton: Skeleton3D, body: MeshInstance3D, model_id: String, slot: String, set_id: String, who: String) -> void:
	var s: Dictionary = Arsenal.SETS.get(set_id, {})
	var thick := float(s.get("thick", 0.0))
	var key := "%s/%s/%.3f" % [model_id, slot, thick]
	if not _cache.has(key):
		_cache[key] = _build_shell(skeleton, body, model_id, slot, thick)
	var inst := MeshInstance3D.new()
	inst.name = "Gear_" + slot
	inst.mesh = _cache[key]
	inst.skin = body.skin
	skeleton.add_child(inst)
	inst.skeleton = NodePath("..")
	var material := ShaderMaterial.new()
	material.shader = PLATE_SHADER
	material.set_shader_parameter("cloth", s.get("base", Color(0.13, 0.15, 0.18)))
	material.set_shader_parameter("plate", s.get("plate", Color(0.3, 0.33, 0.38)))
	material.set_shader_parameter("glow", s.get("glow", Color(0.35, 0.55, 0.65)))
	material.set_shader_parameter("glow_power", 2.2 if not s.is_empty() else 0.0)
	material.set_shader_parameter("part", ["chest", "arms", "legs"].find(slot))
	material.set_shader_parameter("lit_from", _body_data(skeleton, body, model_id).bones["spine_02"].y + 0.03)
	if slot == "chest":
		var neck: Vector3 = _body_data(skeleton, body, model_id).bones.neck_01
		material.set_shader_parameter("neck", Vector2(neck.y + Suit.NECK_LINE, neck.z))
	inst.material_override = material
	if s.is_empty():
		var data := _body_data(skeleton, body, model_id)
		var kinds := PackedByteArray()
		for bone: String in data.names:
			var glove := _in_slot("arms", bone) and not bone.begins_with("lowerarm")
			if _in_slot(slot, bone):
				kinds.append(3 if glove else 2)
			else:
				kinds.append(0 if glove or bone in ["Head", "neck_01"] else 1)
		Suit.dress(inst, data, model_id, slot, kinds, Boots.top(data.bones, false), who)


## Rest pose data for one body, read once.
static func _body_data(skeleton: Skeleton3D, body: MeshInstance3D, model_id: String) -> Dictionary:
	if _bodies.has(model_id):
		return _bodies[model_id]
	var arrays := body.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	# Seams split vertices. Sharing one direction per position keeps the shell closed.
	var shared := {}
	for i in verts.size():
		var spot := verts[i].snapped(Vector3.ONE * 0.0004)
		shared[spot] = shared.get(spot, Vector3.ZERO) + normals[i]
	var smooth := PackedVector3Array()
	smooth.resize(verts.size())
	for i in verts.size():
		smooth[i] = (shared[verts[i].snapped(Vector3.ONE * 0.0004)] as Vector3).normalized()
	var names: Array[String] = []
	for bind in body.skin.get_bind_count():
		var index := body.skin.get_bind_bone(bind)
		names.append(skeleton.get_bone_name(index) if index >= 0 else str(body.skin.get_bind_name(bind)))
	var bones := {}
	for bone in skeleton.get_bone_count():
		bones[skeleton.get_bone_name(bone)] = skeleton.get_bone_global_rest(bone).origin
	_bodies[model_id] = {"arrays": arrays, "verts": verts, "smooth": smooth, "names": names, "bones": bones}
	return _bodies[model_id]


static func _in_slot(slot: String, bone: String) -> bool:
	match slot:
		"chest":
			return bone.begins_with("spine") or bone.begins_with("clavicle") or bone.begins_with("upperarm")
		"arms":
			return bone.begins_with("lowerarm") or bone.begins_with("hand") or bone.begins_with("index") or bone.begins_with("middle") or bone.begins_with("ring") or bone.begins_with("pinky") or bone.begins_with("thumb")
		"legs":
			return bone == "pelvis" or bone == "root" or bone.begins_with("thigh") or bone.begins_with("calf") or bone.begins_with("foot") or bone.begins_with("ball")
	return false


static func _build_shell(skeleton: Skeleton3D, body: MeshInstance3D, model_id: String, slot: String, thick: float) -> ArrayMesh:
	var data := _body_data(skeleton, body, model_id)
	var arrays: Array = data.arrays
	var verts: PackedVector3Array = data.verts
	var smooth: PackedVector3Array = data.smooth
	var bone_ids: Variant = arrays[Mesh.ARRAY_BONES]
	var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
	var per := int(bone_ids.size() / float(verts.size()))
	var inside := PackedByteArray()
	inside.resize(verts.size())
	var out_verts := PackedVector3Array()
	out_verts.resize(verts.size())
	var masks := PackedColorArray()
	masks.resize(verts.size())
	var slots: Array[bool] = []
	for bone: String in data.names:
		slots.append(_in_slot(slot, bone))
	for i in verts.size():
		var share := 0.0
		for k in range(i * per, i * per + per):
			if slots[bone_ids[k]]:
				share += weights[k]
		inside[i] = 1 if share > 0.35 else 0
		var edge := _plate_edge(slot, verts[i], data.bones) if thick > 0.0 and inside[i] == 1 else -0.05
		var lift := CLOTH + thick * smoothstep(-0.006, 0.014, edge)
		if slot == "chest" and Suit.at_neck(verts[i], data.bones.neck_01):
			lift = maxf(lift, 0.009)
		out_verts[i] = verts[i] + smooth[i] * lift
		masks[i] = Color(clampf(0.5 + edge * 10.0, 0.0, 1.0), share, 0.0, 1.0)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	var flat := PackedVector2Array()
	var deep := PackedVector2Array()
	for v in verts:
		flat.append(Vector2(v.x, v.y))
		deep.append(Vector2(v.z, 0.0))
	# The boots cover the feet.
	var below := Boots.top(data.bones, thick > 0.0) - 0.02 if slot == "legs" else -INF
	for t in range(0, index.size(), 3):
		if maxf(verts[index[t]].y, maxf(verts[index[t + 1]].y, verts[index[t + 2]].y)) < below:
			continue
		var rim := slot == "chest" and (Suit.at_neck(verts[index[t]], data.bones.neck_01) or Suit.at_neck(verts[index[t + 1]], data.bones.neck_01) or Suit.at_neck(verts[index[t + 2]], data.bones.neck_01))
		if rim or inside[index[t]] + inside[index[t + 1]] + inside[index[t + 2]] >= 1:
			kept.append(index[t])
			kept.append(index[t + 1])
			kept.append(index[t + 2])
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for t in range(0, kept.size(), 3):
		var a := out_verts[kept[t]]
		var face := (out_verts[kept[t + 2]] - a).cross(out_verts[kept[t + 1]] - a)
		for k in 3:
			normals[kept[t + k]] += face
	var by_spot := {}
	for i in kept:
		var spot := verts[i].snapped(Vector3.ONE * 0.0004)
		by_spot[spot] = by_spot.get(spot, Vector3.ZERO) + normals[i]
	for i in kept:
		normals[i] = (by_spot[verts[i].snapped(Vector3.ONE * 0.0004)] as Vector3).normalized()
	var shell := []
	shell.resize(Mesh.ARRAY_MAX)
	shell[Mesh.ARRAY_VERTEX] = out_verts
	shell[Mesh.ARRAY_NORMAL] = normals
	shell[Mesh.ARRAY_COLOR] = masks
	shell[Mesh.ARRAY_TEX_UV] = flat
	shell[Mesh.ARRAY_TEX_UV2] = deep
	shell[Mesh.ARRAY_BONES] = bone_ids
	shell[Mesh.ARRAY_WEIGHTS] = weights
	shell[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shell, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	return mesh


## Distance in metres to the nearest plate border in the rest pose. Positive is on a plate.
static func _plate_edge(slot: String, v: Vector3, b: Dictionary) -> float:
	var side := "_l" if v.x > 0.0 else "_r"
	if (b["hand_l"] as Vector3).x < 0.0:
		side = "_r" if v.x > 0.0 else "_l"
	var x := absf(v.x)
	match slot:
		"chest":
			var arm: Vector3 = b["upperarm" + side]
			var elbow: Vector3 = b["lowerarm" + side]
			var low: float = b["spine_02"].y
			var neck: float = b["neck_01"].y
			var shoulder := absf(arm.x)
			var chest := minf(minf(v.y - low - 0.03, neck - 0.035 - v.y), shoulder - 0.045 - x)
			chest = minf(chest, x - 0.007) if v.z > 0.0 else minf(chest, x - 0.02)
			var belly := minf(minf(v.y - (b["spine_01"].y - 0.035), low + 0.012 - v.y), 0.085 - x)
			var sleeve := minf(x - shoulder - 0.13, absf(elbow.x) - 0.035 - x)
			sleeve = minf(sleeve, v.y - arm.y + 0.02)
			return maxf(maxf(chest, belly), sleeve)
		"arms":
			var elbow: Vector3 = b["lowerarm" + side]
			var hand: Vector3 = b["hand" + side]
			var guard := minf(x - absf(elbow.x) - 0.045, absf(hand.x) - 0.012 - x)
			var pad := minf(0.028 - absf(x - absf(elbow.x)), elbow.z - v.z + 0.012)
			var knuckle := minf(minf(x - absf(hand.x) - 0.03, absf(hand.x) + 0.092 - x), v.y - hand.y - 0.006)
			return maxf(maxf(guard, pad), knuckle)
		"legs":
			var hip: Vector3 = b["thigh" + side]
			var knee: Vector3 = b["calf" + side]
			var foot: Vector3 = b["foot" + side]
			var thigh := minf(minf(v.y - knee.y - 0.085, hip.y - 0.1 - v.y), maxf(v.z - knee.z + 0.0, x - absf(hip.x) - 0.015))
			var cap := minf(0.05 - absf(v.y - knee.y - 0.005), v.z - knee.z - 0.005)
			var shin := minf(minf(v.y - foot.y - 0.075, knee.y - 0.075 - v.y), v.z - foot.z + 0.045)
			var belt := minf(0.022 - absf(v.y - b["pelvis"].y - 0.035), 0.3 - x)
			return maxf(maxf(maxf(thigh, cap), shin), belt)
	return -0.05


## The size of the wearer's skull, from the vertices that follow the head bone.
static func _head_box(skeleton: Skeleton3D, body: MeshInstance3D, model_id: String) -> AABB:
	var data := _body_data(skeleton, body, model_id)
	if data.has("head"):
		return data.head
	var head_bind: int = data.names.find("Head")
	var ids: Variant = data.arrays[Mesh.ARRAY_BONES]
	var weights: Variant = data.arrays[Mesh.ARRAY_WEIGHTS]
	var per := int(ids.size() / float(data.verts.size()))
	var box := AABB()
	var first := true
	for i in data.verts.size():
		for k in range(i * per, i * per + per):
			if ids[k] == head_bind and weights[k] > 0.9:
				var point: Vector3 = data.verts[i]
				if first:
					box = AABB(point, Vector3.ZERO)
					first = false
				else:
					box = box.expand(point)
	data.head = box
	return box


static func _attach(skeleton: Skeleton3D, bone: String, name: String) -> BoneAttachment3D:
	var attach := BoneAttachment3D.new()
	attach.name = name
	attach.bone_name = bone
	skeleton.add_child(attach)
	return attach


static func _add_helmet(skeleton: Skeleton3D, body: MeshInstance3D, model_id: String, s: Dictionary) -> void:
	var box := _head_box(skeleton, body, model_id)
	if box.size.length() < 0.05:
		return
	var attach := _attach(skeleton, "Head", "GearHelmet")
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("Head"))
	var kind := str(s.helmet)
	var pad := {"visor": 0.02, "bucket": 0.028, "mask": 0.006, "hood": 0.034, "dome": 0.05}[kind] as float
	var size := box.size * 0.5 + Vector3.ONE * pad
	var center := box.get_center()
	var inst := MeshInstance3D.new()
	inst.mesh = _helmet_mesh(kind, size)
	inst.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, center)
	attach.add_child(inst)
	var material := ShaderMaterial.new()
	material.shader = HELMET_SHADER
	material.set_shader_parameter("plate", s.plate)
	material.set_shader_parameter("cloth", s.base)
	material.set_shader_parameter("glow", s.glow)
	material.set_shader_parameter("half_size", size)
	material.set_shader_parameter("kind", ["visor", "bucket", "mask", "hood", "dome"].find(kind))
	inst.material_override = material
	if kind == "dome":
		var glass := StandardMaterial3D.new()
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(0.7, 0.88, 1.0, 0.16)
		glass.metallic = 0.3
		glass.roughness = 0.04
		glass.rim_enabled = true
		glass.rim = 0.8
		var ball := MeshInstance3D.new()
		ball.mesh = _helmet_mesh("dome", size * 0.985)
		ball.material_override = glass
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.transform = inst.transform
		attach.add_child(ball)


static func _helmet_mesh(kind: String, size: Vector3) -> ArrayMesh:
	# Higher powers square the shape off.
	var power := {"visor": 2.5, "bucket": 3.6, "mask": 2.2, "hood": 2.1, "dome": 2.0}[kind] as float
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 28
	var segments := 44
	for r in rings + 1:
		var lat := lerpf(-PI * 0.5, PI * 0.5, float(r) / rings)
		for c in segments + 1:
			var lon := TAU * c / segments
			var way := Vector3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon))
			var reach := pow(pow(absf(way.x), power) + pow(absf(way.y), power) + pow(absf(way.z), power), -1.0 / power)
			var point := way * reach
			if kind in ["visor", "bucket"] and point.y < -0.25 and point.z > 0.0:
				# A jaw guard that comes forward to a soft point.
				point.z += 0.1 * (1.0 - absf(point.x)) * smoothstep(-0.25, -0.6, point.y)
			if kind == "hood":
				point.z -= 0.14 * smoothstep(0.2, 1.0, point.y)
				point.y += 0.08 * smoothstep(0.2, -1.0, point.z)
			tool.set_uv(Vector2(float(c) / segments, float(r) / rings))
			tool.set_smooth_group(0)
			tool.add_vertex(point * size)
	for r in rings:
		for c in segments:
			var a := r * (segments + 1) + c
			var b := a + segments + 1
			for i: int in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(i)
	tool.generate_normals()
	return tool.commit()


static func _metal(color: Color, size: Vector3 = Vector3.ONE) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PART_SHADER
	material.set_shader_parameter("plate", color)
	material.set_shader_parameter("size", size)
	return material


static func _lit(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 3.0
	return material


static func _add_shoulders(skeleton: Skeleton3D, s: Dictionary) -> void:
	var bulk := 0.75 + float(s.thick) * 16.0
	for bone: String in ["upperarm_l", "upperarm_r"]:
		var index := skeleton.find_bone(bone)
		if index < 0:
			continue
		var rest := skeleton.get_bone_global_rest(index)
		var out := signf(rest.origin.x)
		var attach := _attach(skeleton, bone, "Gear_" + bone)
		var guard := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 1.0
		mesh.is_hemisphere = true
		mesh.radial_segments = 24
		mesh.rings = 10
		guard.mesh = mesh
		guard.material_override = _metal(s.plate, Vector3(0.098, 0.09, 0.088) * bulk)
		# In the rest pose the arm points sideways, so the guard sits on top and leans outward.
		var tilt := Basis(Vector3.BACK, -out * 0.45)
		var at := rest.origin + Vector3(out * 0.045, 0.012, 0.0)
		guard.transform = rest.affine_inverse() * Transform3D(tilt.scaled_local(Vector3(0.098, 0.09, 0.088) * bulk), at)
		attach.add_child(guard)
		var rim := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.94
		ring.outer_radius = 1.03
		ring.rings = 28
		ring.ring_segments = 6
		rim.mesh = ring
		rim.material_override = _metal((s.base as Color).darkened(0.3), Vector3.ONE * 0.09 * bulk)
		rim.transform = guard.transform
		attach.add_child(rim)


static func _add_pack(skeleton: Skeleton3D, s: Dictionary) -> void:
	var index := skeleton.find_bone("spine_03")
	if index < 0:
		return
	var rest := skeleton.get_bone_global_rest(index)
	var attach := _attach(skeleton, "spine_03", "GearPack")
	var bulk := 0.8 + float(s.thick) * 12.0
	var parts := [
		[Vector3(0.2, 0.25, 0.07), Vector3(0, 0.03, -0.155), false],
		[Vector3(0.055, 0.21, 0.06), Vector3(0.115, 0.02, -0.165), false],
		[Vector3(0.055, 0.21, 0.06), Vector3(-0.115, 0.02, -0.165), false],
		[Vector3(0.012, 0.15, 0.012), Vector3(0, 0.04, -0.194), true],
	]
	for part: Array in parts:
		var inst := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = part[0] * bulk
		inst.mesh = mesh
		inst.material_override = _lit(s.glow) if part[2] else _metal(s.plate if part[0].x > 0.1 else (s.base as Color).lightened(0.12))
		var at: Vector3 = part[1]
		inst.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, rest.origin + Vector3(at.x * bulk, at.y, at.z * lerpf(1.0, bulk, 0.35)))
		attach.add_child(inst)
