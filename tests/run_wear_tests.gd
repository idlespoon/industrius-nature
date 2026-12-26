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
			var cloth: ArrayMesh = Suit._cut(data, kinds, Boots.top(data.bones, false))
			_check(cloth.get_surface_count() == 1 and cloth.surface_get_array_index_len(0) > 600, "%s: coverall, %s" % [id, slot])
		var began := Time.get_ticks_msec()
		var collar: ArrayMesh = Collar._build(data)
		var wide := collar.get_aabb().size
		_check(collar.get_surface_count() == 1 and wide.x < 0.3 and wide.y < 0.25, "%s: a collar of %s in %d ms" % [id, wide.snappedf(0.01), Time.get_ticks_msec() - began])
		host.free()
	_check(Catalog.sanitize_hair("regular_female", "female_bob:auburn") == "female_bob:auburn", "a hair color is kept")
	_check(Catalog.sanitize_hair("regular_female", "female_bob:lava") == "female_bob", "an unknown color is dropped")
	_check(Catalog.sanitize_hair("regular_male", "female_bob:teal") == "none:teal", "another body's style is dropped, the color stays")
	_check(Catalog.sanitize_hair("regular_female", "female_bob") == "female_bob", "hair from an old save still works")
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit(0 if _bad == 0 else 1)
