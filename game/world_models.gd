extends RefCounted

const Arsenal = preload("res://game/combat/arsenal.gd")

## Places imported 3D assets in place of primitive block meshes.


static func show(parent: Node3D, path: String, model_scale: float = 1.0, offset: Vector3 = Vector3.ZERO, yaw_deg: float = 0.0) -> Node3D:
	var model := _place(parent, path, Vector3.ONE * model_scale, yaw_deg)
	if model == null:
		return null
	ground(model, offset)
	return model


static func show_fitted(parent: Node3D, path: String, target: Vector3, offset: Vector3 = Vector3.ZERO, yaw_deg: float = 0.0) -> Node3D:
	var model := _place(parent, path, Vector3.ONE, yaw_deg)
	if model == null:
		return null
	fit(model, target)
	ground(model, offset)
	return model


static func show_prop(parent: Node3D, path: String, longest: float, offset: Vector3 = Vector3.ZERO, yaw_deg: float = 0.0) -> Node3D:
	var model := _place(parent, path, Vector3.ONE, yaw_deg)
	if model == null:
		return null
	var box := parent_aabb(model)
	var span := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if span > 0.001:
		model.scale *= longest / span
	ground(model, offset)
	return model


static func hide_mesh(node: Node) -> void:
	if node == null:
		return
	var mesh := node.get_node_or_null("Mesh") as MeshInstance3D
	if mesh:
		mesh.visible = false


static func fit(model: Node3D, target: Vector3) -> void:
	var yaw := model.rotation_degrees.y
	model.rotation_degrees.y = 0.0
	var box := parent_aabb(model)
	var local_target := target
	var quarter := int(round(yaw / 90.0)) % 4
	if quarter < 0:
		quarter += 4
	if quarter % 2 == 1:
		local_target = Vector3(target.z, target.y, target.x)
	var next := model.scale
	if box.size.x > 0.001:
		next.x *= local_target.x / box.size.x
	if box.size.y > 0.001:
		next.y *= local_target.y / box.size.y
	if box.size.z > 0.001:
		next.z *= local_target.z / box.size.z
	model.scale = next
	model.rotation_degrees.y = yaw


static func ground(model: Node3D, offset: Vector3 = Vector3.ZERO) -> void:
	var box := parent_aabb(model)
	model.position += Vector3(
		offset.x - box.get_center().x,
		offset.y - box.position.y,
		offset.z - box.get_center().z
	)


static func parent_aabb(model: Node3D) -> AABB:
	var merged := AABB()
	var started := false
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		meshes.append(model)
	var use_global := model.is_inside_tree()
	var parent := model.get_parent() as Node3D
	if parent == null or not parent.is_inside_tree():
		use_global = false
	var inv := Transform3D.IDENTITY
	if use_global:
		inv = parent.global_transform.affine_inverse()
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var local := mesh.get_aabb()
		var xf := _mesh_xform(model, mesh, use_global, inv)
		for x in [local.position.x, local.position.x + local.size.x]:
			for y in [local.position.y, local.position.y + local.size.y]:
				for z in [local.position.z, local.position.z + local.size.z]:
					var corner: Vector3 = xf * Vector3(x, y, z)
					if not started:
						merged = AABB(corner, Vector3.ZERO)
						started = true
					else:
						merged = merged.expand(corner)
	return merged


static func _mesh_xform(model: Node3D, mesh: MeshInstance3D, use_global: bool, inv: Transform3D) -> Transform3D:
	if use_global:
		return inv * mesh.global_transform
	var xf := Transform3D.IDENTITY
	var node: Node = mesh
	var parent := model.get_parent()
	while node != null and node != parent:
		if node is Node3D:
			xf = (node as Node3D).transform * xf
		node = node.get_parent()
	return xf


static func item_path(def_id: String) -> String:
	var arms := Arsenal.model_path(def_id)
	if not arms.is_empty() and ResourceLoader.exists(arms):
		return arms
	match def_id:
		"wood", "tool_handle":
			return "res://art/props/survival/resource-wood.glb"
		"wood_plank", "reinforced_plank":
			return "res://art/props/survival/resource-planks.glb"
		"stone", "iron_ore", "copper_ore", "charcoal", "stone_brick", "concrete":
			return "res://art/props/survival/resource-stone.glb"
		"primitive_axe":
			return "res://art/props/survival/tool-axe.glb"
		"iron_axe", "steel_axe":
			return "res://art/props/survival/tool-axe-upgraded.glb"
		"primitive_pickaxe":
			return "res://art/props/survival/tool-pickaxe.glb"
		"iron_pickaxe", "steel_pickaxe":
			return "res://art/props/survival/tool-pickaxe-upgraded.glb"
		"iron_hammer":
			return "res://art/props/survival/tool-hammer-upgraded.glb"
		"wrench":
			return "res://art/props/survival/tool-shovel.glb"
		"ration_pack":
			return "res://art/props/survival/bottle.glb"
		"combat_knife":
			return "res://art/props/weapons/knife/cooking-knife.glb"
		"basic_melee", "iron_blade", "nail_bat", "hunting_bow":
			return "res://art/props/weapons/sword/weapon-sword.glb"
		"basic_firearm":
			return "res://art/props/weapons/guns/weapon_gun.glb"
		"hunting_rifle", "pump_shotgun":
			return "res://art/props/weapons/guns/weapon_rifle.glb"
		"industrial_generator", "generator_housing", "machine_frame":
			return "res://art/props/factory/machine-fortified.glb"
		"iron_gear", "copper_coil", "circuit_board", "steel_component", "iron_plate", "copper_wire", "iron_ingot", "copper_ingot", "fastener":
			return "res://art/props/factory/cog-a.glb"
		"scrap_metal", "scavenger_parts", "repair_kit":
			return "res://art/props/survival/box.glb"
		"wildlife_hide":
			return "res://art/props/survival/bedroll-packed.glb"
		"ammo_ball", "ammo_rifle", "ammo_shell", "arrow":
			return "res://art/props/survival/box.glb"
		_:
			return "res://art/props/survival/box.glb"


static func item_length(def_id: String) -> float:
	if Arsenal.WEAPONS.has(def_id):
		return float(Arsenal.WEAPONS[def_id].get("length", 0.9))
	match def_id:
		"primitive_axe", "iron_axe", "steel_axe", "primitive_pickaxe", "iron_pickaxe", "steel_pickaxe", "iron_hammer", "wrench":
			return 0.46
		"combat_knife":
			return 0.28
		"basic_melee", "iron_blade", "nail_bat", "hunting_bow":
			return 0.34
		"basic_firearm":
			return 0.24
		"hunting_rifle", "pump_shotgun":
			return 0.56
		_:
			return 0.32


static func piece_path(def_id: String) -> String:
	match def_id:
		"wood_foundation", "wood_floor", "concrete_foundation", "industrial_foundation", "industrial_floor":
			return "res://art/world/building/floor.glb"
		"wood_wall", "reinforced_wall":
			return "res://art/world/building/wall.glb"
		"window_wall":
			return "res://art/world/building/wall-window-square.glb"
		"doorway_frame":
			return "res://art/world/building/wall-doorway-square.glb"
		"flat_roof":
			return "res://art/world/building/roof-flat-center.glb"
		"sloped_roof":
			return "res://art/props/survival/structure-roof.glb"
		"wood_door", "reinforced_door":
			return "res://art/world/building/door-rotate-square-a.glb"
		"stairs":
			return "res://art/world/building/stairs-open.glb"
		"storage_crate":
			return "res://art/props/survival/chest.glb"
		"storage_container":
			return "res://art/world/industrial/shipping-container-a.glb"
		"furnace_install":
			return "res://art/props/factory/machine-window.glb"
		"workbench_install":
			return "res://art/props/survival/workbench.glb"
		"fabricator_install":
			return "res://art/props/factory/machine.glb"
		_:
			return "res://art/world/building/floor.glb"


static func piece_yaw(def_id: String) -> float:
	if def_id in ["wood_wall", "reinforced_wall", "window_wall", "doorway_frame", "wood_door", "reinforced_door"]:
		return 90.0
	if def_id == "storage_container":
		return 90.0
	return 0.0


static func _place(parent: Node3D, path: String, model_scale: Vector3, yaw_deg: float) -> Node3D:
	if parent == null:
		return null
	var existing := parent.get_node_or_null("AssetModel")
	if existing:
		existing.free()
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var model := packed.instantiate() as Node3D
	model.name = "AssetModel"
	model.scale = model_scale
	model.rotation_degrees.y = yaw_deg
	parent.add_child(model)
	_strip_collision(model)
	return model


static func _strip_collision(node: Node) -> void:
	if node is CollisionObject3D:
		var body := node as CollisionObject3D
		body.collision_layer = 0
		body.collision_mask = 0
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = true
	for child in node.get_children():
		_strip_collision(child)
