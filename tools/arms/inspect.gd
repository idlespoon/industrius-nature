extends SceneTree
## Prints sizes of the gun models and the character skeleton rest pose.
func _initialize() -> void:
	var dir := "res://assets/scifi_runtime/essentials/"
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gltf") or not (f.begins_with("Gun") or f.begins_with("Enemy") or f in ["Prop_Grenade.gltf","Prop_Mine.gltf","Prop_HealthPack.gltf","Prop_Ammo_Small.gltf","Prop_Syringe.gltf"]):
			continue
		var s := (load(dir + f) as PackedScene).instantiate()
		var box := AABB()
		var tris := 0
		var first := true
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			var xf := m.transform
			var n := m.get_parent()
			while n != null and n is Node3D:
				xf = (n as Node3D).transform * xf
				n = n.get_parent()
			var b := xf * m.get_aabb()
			box = b if first else box.merge(b)
			first = false
			for i in m.mesh.get_surface_count():
				tris += (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print(f, " size ", box.size.snapped(Vector3.ONE * 0.001), " min ", box.position.snapped(Vector3.ONE * 0.001), " tris ", tris)
		var ap := s.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap: print("   anims ", ap.get_animation_list())
		s.free()
	for id in ["regular_male", "superhero_female"]:
		var body := (load(load("res://game/character_catalog.gd").model_path(id)) as PackedScene).instantiate()
		var sk := body.find_child("Skeleton3D", true, false) as Skeleton3D
		for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			print(id, " mesh ", m.name, " surf ", m.mesh.get_surface_count(), " aabb ", m.get_aabb(), " verts ", m.mesh.surface_get_arrays(0)[0].size(), " skin ", m.skin.get_bind_count(), " fmt ", m.mesh.surface_get_format(0), " parent ", m.get_parent().name, " xf ", m.transform)
		for i in sk.get_bone_count():
			if not ("0" in sk.get_bone_name(i) and not "spine" in sk.get_bone_name(i) and not "neck" in sk.get_bone_name(i)):
				print("  ", sk.get_bone_name(i), " ", sk.get_bone_global_rest(i).origin.snapped(Vector3.ONE * 0.001))
		body.free()
	quit()
