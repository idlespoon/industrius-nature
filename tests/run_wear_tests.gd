extends SceneTree

## Every body keeps its head under the clothes, and gets boots and a coverall that fit.

const Look = preload("res://scenes/player/character_visual.gd")
const Gear = preload("res://scenes/player/gear_visual.gd")
const Boots = preload("res://scenes/player/boots.gd")
const Suit = preload("res://scenes/player/suit.gd")
const Collar = preload("res://scenes/player/collar.gd")
const Catalog = preload("res://game/character_catalog.gd")

var _bad := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	_bad += int(not ok)


func _initialize() -> void:
	for id: String in ["regular_male", "regular_female", "superhero_male", "superhero_female", "teen_male", "teen_female"]:
		var host := Node3D.new()
		var visual := Node3D.new()
		visual.name = "Visual"
		host.add_child(visual)
		root.add_child(host)
		Look.rebuild(host, id, "light", "none")
		var skeleton := host.find_child("Skeleton3D", true, false) as Skeleton3D
		var body: MeshInstance3D = Gear._body_mesh(skeleton)
		var data: Dictionary = Gear._body_data(skeleton, body, id)
		var before: int = body.mesh.surface_get_array_index_len(0)
		Gear._leave_head(body, data, id)
		_check(body.mesh.get_surface_count() == 1 and body.mesh.surface_get_array_index_len(0) > 1000, "%s has a head" % id)
		_check(body.mesh.surface_get_array_index_len(0) < before / 1.5, "%s: the covered skin is not drawn" % id)
		for armored: bool in [false, true]:
			var boots: ArrayMesh = Boots._build(data, armored)
			var box := boots.get_aabb()
			_check(boots.get_surface_count() == 1 and box.size.y > 0.1 and box.size.y < 0.4 and box.size.z < 0.42, "%s: boots %s are %s" % [id, "for armor" if armored else "of leather", box.size.snappedf(0.01)])
		for slot in ["chest", "arms", "legs"]:
			var kinds := PackedByteArray()
			for bone: String in data.names:
				kinds.append(2 if Gear._in_slot(slot, bone) else 1)
			var cloth: ArrayMesh = Suit._cut(data, kinds, Boots.top(data.bones, false), slot == "chest")
			_check(cloth.get_surface_count() == 1 and cloth.surface_get_array_index_len(0) > 600, "%s: coverall, %s" % [id, slot])
		var began := Time.get_ticks_msec()
		var collar: ArrayMesh = Collar._build(data)
		var wide := collar.get_aabb().size
		_check(collar.get_surface_count() == 1 and wide.x < 0.3 and wide.y < 0.25, "%s: a collar of %s in %d ms" % [id, wide.snappedf(0.01), Time.get_ticks_msec() - began])
		# Between the end of the cloth and the skin there may be no gap: both have corners a little above and below that line.
		var neck: Vector3 = data.bones.neck_01
		var kinds := PackedByteArray()
		for bone: String in data.names:
			kinds.append(2 if Gear._in_slot("chest", bone) else (0 if bone in ["Head", "neck_01"] else 1))
		var chest: ArrayMesh = Suit._cut(data, kinds, Boots.top(data.bones, false), true)
		var gaps := [_gaps(chest, data, neck), _gaps(body.mesh, data, neck), _gaps(Gear._build_shell(skeleton, body, id, "chest", 0.012), data, neck)]
		_check(gaps == [0, 0, 0], "%s: cloth, skin and armor reach the line at the neck all around, gaps %s" % [id, gaps])
		host.free()
	_check(Catalog.sanitize_hair("regular_female", "female_bob:auburn") == "female_bob:auburn", "a hair color is kept")
	_check(Catalog.sanitize_hair("regular_female", "female_bob:lava") == "female_bob", "an unknown color is dropped")
	_check(Catalog.sanitize_hair("regular_male", "female_bob:teal") == "none:teal", "another body's style is dropped, the color stays")
	_check(Catalog.sanitize_hair("regular_female", "female_bob") == "female_bob", "hair from an old save still works")
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit(0 if _bad == 0 else 1)


## In how many of 24 directions around the neck no triangle crosses the line where the cloth ends.
func _gaps(mesh: ArrayMesh, data: Dictionary, neck: Vector3) -> int:
	var verts: PackedVector3Array = data.verts
	var index: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var found := {}
	for t in range(0, index.size(), 3):
		var low := INF
		var high := -INF
		var from := INF
		var to := -INF
		var first := 0.0
		for e in 3:
			var v := verts[index[t + e]] - neck
			if absf(v.x) > 0.13 or absf(v.z) > 0.2:
				low = INF
				break
			var over := v.y + v.z * 0.5 - Suit.NECK_LINE
			low = minf(low, over)
			high = maxf(high, over)
			var turn := atan2(v.x, v.z)
			if e == 0:
				first = turn
			from = minf(from, angle_difference(first, turn))
			to = maxf(to, angle_difference(first, turn))
		if low <= 0.0 and high >= 0.0:
			for i in 24:
				var way := angle_difference(first, TAU * i / 24.0)
				if way >= from - 0.02 and way <= to + 0.02:
					found[i] = true
	return 24 - found.size()
