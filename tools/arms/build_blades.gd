extends SceneTree

## Builds the energy blades and other melee weapons from simple shapes and saves them in art/weapons.
## The grip is at the origin, the blade points along +Y and the edge faces +Z.

const Arsenal = preload("res://game/combat/arsenal.gd")

var _root: Node3D


func _initialize() -> void:
	for id: String in ["arc_blade_azure", "arc_blade_verdant", "arc_blade_violet", "arc_blade_solar", "arc_blade_crimson"]:
		_begin(id)
		_hilt(id == "arc_blade_crimson")
		_light_blade(Arsenal.WEAPONS[id].color, 0.13, 0.98, 1.0)
		if id == "arc_blade_crimson":
			for side: float in [-1.0, 1.0]:
				_box(Vector3(0.05, 0.03, 0.035), Vector3(side * 0.035, 0.1, 0), _metal(Color(0.12, 0.12, 0.13)))
				var vent := _glow_rod(0.008, 0.11, Vector3(side * 0.115, 0.1, 0), Arsenal.WEAPONS[id].color)
				vent.rotation.z = PI * 0.5
		_save(id)
	_begin("arc_staff")
	_rod(0.019, 0.34, Vector3.ZERO, _metal(Color(0.16, 0.16, 0.18)))
	for y: float in [-0.14, -0.07, 0.0, 0.07, 0.14]:
		_rod(0.023, 0.018, Vector3(0, y, 0), _metal(Color(0.6, 0.6, 0.63)))
	_light_blade(Arsenal.WEAPONS.arc_staff.color, 0.18, 0.8, 1.0)
	_light_blade(Arsenal.WEAPONS.arc_staff.color, 0.18, 0.8, -1.0)
	_save("arc_staff")

	_begin("shock_baton")
	_rod(0.017, 0.2, Vector3.ZERO, _metal(Color(0.1, 0.1, 0.12), 0.7))
	_rod(0.027, 0.02, Vector3(0, 0.11, 0), _metal(Color(0.7, 0.6, 0.2)))
	_rod(0.013, 0.36, Vector3(0, 0.3, 0), _metal(Color(0.2, 0.22, 0.26)))
	for i in 5:
		_ring(0.019, Vector3(0, 0.2 + i * 0.065, 0), Arsenal.CYAN)
	_ball(0.02, Vector3(0, 0.49, 0), _emit(Arsenal.CYAN, 5.0))
	_save("shock_baton")

	_begin("plasma_axe")
	_rod(0.017, 0.82, Vector3(0, 0.24, 0), _metal(Color(0.14, 0.14, 0.16)))
	_rod(0.021, 0.16, Vector3.ZERO, _metal(Color(0.07, 0.06, 0.06), 0.9))
	_box(Vector3(0.045, 0.2, 0.12), Vector3(0, 0.56, 0.03), _metal(Color(0.45, 0.46, 0.5)))
	_box(Vector3(0.05, 0.08, 0.08), Vector3(0, 0.56, -0.07), _metal(Color(0.3, 0.3, 0.33)))
	_crescent(Vector3(0, 0.56, 0.08), 0.21, 0.13, _emit(Arsenal.ORANGE, 4.0))
	_save("plasma_axe")

	_begin("gravity_maul")
	_rod(0.018, 0.86, Vector3(0, 0.26, 0), _metal(Color(0.12, 0.12, 0.15)))
	_rod(0.022, 0.18, Vector3.ZERO, _metal(Color(0.06, 0.05, 0.08), 0.9))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.15, 0.17, 0.1), Vector3(0, 0.66, side * 0.105), _metal(Color(0.36, 0.36, 0.42)))
		_box(Vector3(0.17, 0.19, 0.025), Vector3(0, 0.66, side * 0.165), _metal(Color(0.2, 0.2, 0.24)))
	_ball(0.075, Vector3(0, 0.66, 0), _emit(Arsenal.VIOLET, 4.0))
	_save("gravity_maul")

	_begin("mono_katana")
	_rod(0.015, 0.26, Vector3(0, -0.02, 0), _metal(Color(0.08, 0.09, 0.11), 0.85))
	_box(Vector3(0.05, 0.012, 0.075), Vector3(0, 0.115, 0), _metal(Color(0.5, 0.42, 0.2)))
	_box(Vector3(0.007, 0.78, 0.03), Vector3(0, 0.51, 0), _metal(Color(0.3, 0.33, 0.36), 0.2))
	_box(Vector3(0.003, 0.78, 0.004), Vector3(0, 0.51, 0.017), _emit(Color(0.6, 1.0, 0.95), 3.0))
	var tip := _box(Vector3(0.0065, 0.035, 0.021), Vector3(0, 0.905, -0.003), _metal(Color(0.3, 0.33, 0.36), 0.2))
	tip.rotation.x = 0.6
	_save("mono_katana")
	_older_tools()
	quit()


## Sturdy field tools with a lit cutting edge, for the axes, pickaxes and other gear from before.
func _older_tools() -> void:
	var dark := _metal(Color(0.12, 0.13, 0.15))
	var steel := _metal(Color(0.5, 0.53, 0.57), 0.35)
	var paint := _metal(Color(0.85, 0.52, 0.1), 0.5)
	var rubber := _metal(Color(0.05, 0.05, 0.06), 0.9)
	_begin("field_axe")
	_rod(0.016, 0.66, Vector3(0, 0.2, 0), dark)
	_rod(0.021, 0.17, Vector3.ZERO, rubber)
	_box(Vector3(0.04, 0.13, 0.11), Vector3(0, 0.47, 0.015), paint)
	_box(Vector3(0.046, 0.05, 0.05), Vector3(0, 0.47, -0.065), steel)
	_crescent(Vector3(0, 0.47, 0.06), 0.13, 0.1, steel)
	_crescent(Vector3(0, 0.47, 0.085), 0.135, 0.095, _emit(Arsenal.CYAN, 2.4))
	_save("field_axe")
	_begin("field_pick")
	_rod(0.016, 0.7, Vector3(0, 0.22, 0), dark)
	_rod(0.021, 0.17, Vector3.ZERO, rubber)
	_box(Vector3(0.05, 0.09, 0.12), Vector3(0, 0.53, 0), paint)
	for side: float in [-1.0, 1.0]:
		var arm := _box(Vector3(0.03, 0.045, 0.17), Vector3(0, 0.515, side * 0.13), steel)
		arm.rotation.x = side * 0.22
		var spike := _rod(0.012, 0.11, Vector3(0, 0.478, side * 0.25), _emit(Arsenal.CYAN, 2.4))
		(spike.mesh as CylinderMesh).top_radius = 0.002 if side > 0.0 else 0.012
		(spike.mesh as CylinderMesh).bottom_radius = 0.012 if side > 0.0 else 0.002
		spike.rotation.x = PI * 0.5 + side * 0.32
	_save("field_pick")
	_begin("power_wrench")
	_rod(0.017, 0.34, Vector3(0, 0.07, 0), dark)
	_rod(0.022, 0.16, Vector3.ZERO, rubber)
	_box(Vector3(0.036, 0.06, 0.06), Vector3(0, 0.26, 0), paint)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.03, 0.1, 0.022), Vector3(0, 0.33, side * 0.036), steel)
	_ring(0.022, Vector3(0, 0.21, 0), Arsenal.CYAN)
	_save("power_wrench")
	_begin("scrap_blade")
	_rod(0.016, 0.18, Vector3.ZERO, rubber)
	_box(Vector3(0.03, 0.03, 0.12), Vector3(0, 0.1, 0), paint)
	_box(Vector3(0.012, 0.56, 0.05), Vector3(0, 0.39, 0), steel)
	_box(Vector3(0.006, 0.54, 0.008), Vector3(0, 0.39, 0.028), _emit(Arsenal.CYAN, 2.0))
	_save("scrap_blade")
	_begin("spike_bat")
	_rod(0.017, 0.24, Vector3.ZERO, rubber)
	var club := _rod(0.034, 0.5, Vector3(0, 0.36, 0), dark)
	(club.mesh as CylinderMesh).bottom_radius = 0.02
	for i in 10:
		var way := i * 2.4
		var spike := _rod(0.005, 0.1, Vector3(cos(way) * 0.03, 0.34 + i * 0.025, sin(way) * 0.03), _emit(Arsenal.ORANGE, 2.0))
		spike.rotation = Vector3(sin(way) * PI * 0.5, 0, -cos(way) * PI * 0.5)
	_ring(0.03, Vector3(0, 0.27, 0), Arsenal.ORANGE)
	_save("spike_bat")


func _begin(id: String) -> void:
	_root = Node3D.new()
	_root.name = id.to_pascal_case()


func _save(id: String) -> void:
	var packed := PackedScene.new()
	packed.pack(_root)
	print(id, " ", error_string(ResourceSaver.save(packed, "res://art/weapons/%s.tscn" % id)))
	_root.free()


func _hilt(dark: bool) -> void:
	var body := _metal(Color(0.1, 0.1, 0.11) if dark else Color(0.55, 0.57, 0.6), 0.35)
	var trim := _metal(Color(0.35, 0.08, 0.07) if dark else Color(0.72, 0.58, 0.28), 0.3)
	_rod(0.0175, 0.24, Vector3(0, 0.0, 0), body)
	for i in 5:
		_rod(0.0205, 0.012, Vector3(0, -0.075 + i * 0.028, 0), _metal(Color(0.05, 0.05, 0.06), 0.8))
	_rod(0.0225, 0.022, Vector3(0, -0.115, 0), trim)
	_rod(0.0225, 0.03, Vector3(0, 0.085, 0), trim)
	_rod(0.025, 0.012, Vector3(0, 0.122, 0), body)
	_box(Vector3(0.012, 0.035, 0.014), Vector3(0, 0.055, 0.018), trim)


func _light_blade(color: Color, from: float, length: float, dir: float) -> void:
	var core := _capsule(0.0105, length, Vector3(0, dir * (from + length * 0.5), 0), _emit(color.lerp(Color.WHITE, 0.8), 3.0))
	core.name = "Core" if dir > 0.0 else "Core2"
	var halo := StandardMaterial3D.new()
	halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.albedo_color = Color(color, 0.5)
	halo.emission_enabled = true
	halo.emission = color
	halo.emission_energy_multiplier = 2.5
	halo.rim_enabled = false
	_capsule(0.021, length + 0.02, Vector3(0, dir * (from + length * 0.5), 0), halo)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = 3.2
	light.position = Vector3(0, dir * (from + length * 0.5), 0)
	_add(light)


func _add(node: Node3D) -> void:
	_root.add_child(node, true)
	node.owner = _root


func _mesh(mesh: PrimitiveMesh, at: Vector3, material: Material) -> MeshInstance3D:
	mesh.material = material
	var inst := MeshInstance3D.new()
	inst.mesh = mesh
	inst.position = at
	_add(inst)
	return inst


func _rod(radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 0
	return _mesh(mesh, at, material)


func _glow_rod(radius: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	return _capsule(radius, height, at, _emit(color.lerp(Color.WHITE, 0.35), 4.0))


func _capsule(radius: float, height: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 3
	var inst := _mesh(mesh, at, material)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return inst


func _box(size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(mesh, at, material)


func _ball(radius: float, at: Vector3, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _mesh(mesh, at, material)


func _ring(radius: float, at: Vector3, color: Color) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.004
	mesh.outer_radius = radius + 0.004
	mesh.rings = 16
	mesh.ring_segments = 6
	_mesh(mesh, at, _emit(color, 4.0))


## A curved axe edge in the Y-Z plane.
func _crescent(at: Vector3, radius: float, depth: float, material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 10
	for i in steps:
		var a := lerpf(-1.05, 1.05, float(i) / steps)
		var b := lerpf(-1.05, 1.05, float(i + 1) / steps)
		var out_a := Vector3(0, sin(a) * radius, cos(a) * depth)
		var out_b := Vector3(0, sin(b) * radius, cos(b) * depth)
		var in_a := Vector3(0, sin(a) * radius * 0.45, 0.0)
		var in_b := Vector3(0, sin(b) * radius * 0.45, 0.0)
		for side: float in [-1.0, 1.0]:
			var thick := Vector3(side * 0.013, 0, 0)
			var tri := [in_a + thick, out_a, out_b, in_a + thick, out_b, in_b + thick]
			if side < 0.0:
				tri.reverse()
			for point: Vector3 in tri:
				tool.set_normal(Vector3(side, 0, 0.3).normalized())
				tool.add_vertex(point)
	tool.set_material(material)
	var inst := MeshInstance3D.new()
	inst.mesh = tool.commit()
	inst.position = at
	_add(inst)


func _metal(color: Color, rough: float = 0.4) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.75 if rough < 0.6 else 0.1
	material.roughness = rough
	return material


func _emit(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material
