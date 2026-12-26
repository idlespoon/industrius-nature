extends RefCounted

## Draws placeable pieces: pack models, a few made from simple shapes, and the finishes on them.

const Art = preload("res://game/art.gd")
const Furnishings = preload("res://game/furnishings.gd")

static var _painted := {}


## Adds the model for a piece as "AssetModel", standing on the bottom of its size box.
static func show_piece(parent: Node3D, def: Dictionary) -> Node3D:
	var old := parent.get_node_or_null("AssetModel")
	if old != null:
		if str(old.get_meta("piece", "")) == str(def.id):
			return old
		old.free()
	var size: Vector3 = def.size
	var foot := Vector3(0, -size.y * 0.5, 0)
	var holder := Node3D.new()
	holder.name = "AssetModel"
	holder.set_meta("piece", str(def.id))
	parent.add_child(holder)
	if def.has("structure"):
		load("res://scenes/structures/structure_exterior.gd").make_art(holder, str(def.structure))
		return holder
	var model := str(def.model)
	if model.begins_with("make:"):
		_make(holder, model.trim_prefix("make:"), def)
		holder.position = foot
		return holder
	var node := Art.place(holder, model)
	var Models = load("res://game/world_models.gd")
	var box: AABB = Models.parent_aabb(node)
	if not ResourceLoader.exists(model) or bool(def.get("fit", false)):
		Models.fit(node, size)
		box = Models.parent_aabb(node)
	node.position -= Vector3(box.get_center().x, box.position.y, box.get_center().z)
	holder.position = foot
	return holder


static func add_light(parent: Node3D, def: Dictionary) -> void:
	var spec: Array = def.get("light", [])
	if spec.is_empty() or parent.has_node("Light"):
		return
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = spec[0]
	light.light_energy = spec[1]
	light.omni_range = spec[2]
	light.distance_fade_enabled = true
	light.distance_fade_begin = 28.0
	light.distance_fade_length = 8.0
	match str(def.get("mount", "floor")):
		"ceiling":
			light.position = Vector3(0, -0.5, 0)
		"wall":
			light.position = Vector3(0, 0, 0.5)
		_:
			light.position = Vector3(0, (def.size as Vector3).y * 0.5 + 0.3, 0)
	parent.add_child(light)


## Repaints a model. Glass, lights and holograms keep their own look.
static func paint(model: Node3D, finish_index: int) -> void:
	if model == null or int(model.get_meta("finish", 0)) == finish_index:
		return
	model.set_meta("finish", finish_index)
	var look := Furnishings.finish(finish_index)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.has_meta("keep"):
			continue
		for i in mesh.mesh.get_surface_count():
			if not mesh.has_meta("base_%d" % i):
				mesh.set_meta("base_%d" % i, mesh.get_active_material(i))
			var base := mesh.get_meta("base_%d" % i) as BaseMaterial3D
			if base == null or base.emission_enabled or base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			mesh.set_surface_override_material(i, base if finish_index == 0 else _paint(base, finish_index, look))


static func _paint(base: BaseMaterial3D, index: int, look: Dictionary) -> Material:
	var key := "%d:%d" % [base.get_instance_id(), index]
	if not _painted.has(key):
		var made := base.duplicate() as BaseMaterial3D
		var color: Color = look.color
		# Dark materials take some of the colour too, or a finish would hardly show on them.
		made.albedo_color = Color(base.albedo_color.lerp(Color(0.8, 0.8, 0.8), 0.35) * color, base.albedo_color.a)
		if look.has("metallic"):
			made.metallic = float(look.metallic)
			made.metallic_texture = null
			made.roughness = float(look.roughness)
			made.roughness_texture = null
		if look.has("glow"):
			made.emission_enabled = true
			made.emission = color
			made.emission_energy_multiplier = float(look.glow)
		_painted[key] = made
	return _painted[key]


# --- made pieces -------------------------------------------------------------------------------

static func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	return _finish_part(parent, mesh, at, color, glow)


static func _tube(parent: Node3D, at: Vector3, radius: float, tall: float, color: Color, glow := 0.0) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = CylinderMesh.new()
	mesh.mesh.top_radius = radius
	mesh.mesh.bottom_radius = radius
	mesh.mesh.height = tall
	mesh.mesh.radial_segments = 24
	return _finish_part(parent, mesh, at, color, glow)


static func _finish_part(parent: Node3D, mesh: MeshInstance3D, at: Vector3, color: Color, glow: float) -> MeshInstance3D:
	var material := Art.tint(color, glow)
	if glow <= 0.0:
		material.roughness = 0.55
		material.metallic = 0.25
	mesh.set_surface_override_material(0, material)
	mesh.position = at
	parent.add_child(mesh)
	return mesh


static func _make(root: Node3D, what: String, def: Dictionary) -> void:
	var size: Vector3 = def.size
	var pale := Color(0.72, 0.76, 0.8)
	var dark := Color(0.16, 0.18, 0.22)
	var cloth := Color(0.3, 0.4, 0.55)
	var lamp: Array = def.get("light", [])
	var glow: Color = lamp[0] if not lamp.is_empty() else Color(0.4, 0.85, 1.0)
	match what:
		"bunk":
			_box(root, Vector3(0, 0.14, 0), Vector3(1.1, 0.28, 2.2), pale)
			_box(root, Vector3(0, 0.37, 0.03), Vector3(0.98, 0.2, 2.0), cloth)
			_box(root, Vector3(0, 0.5, -0.8), Vector3(0.7, 0.12, 0.36), Color(0.9, 0.92, 0.95))
			_box(root, Vector3(0, 0.46, -1.07), Vector3(1.1, 0.6, 0.07), pale)
			_box(root, Vector3(0, 0.04, 1.11), Vector3(0.9, 0.03, 0.01), glow, 2.0)
		"sofa":
			_box(root, Vector3(0, 0.1, 0), Vector3(2.0, 0.2, 0.8), dark)
			_box(root, Vector3(0, 0.33, 0.05), Vector3(1.9, 0.26, 0.8), cloth)
			_box(root, Vector3(0, 0.6, -0.38), Vector3(1.9, 0.5, 0.2), cloth)
			for x in [-1.02, 1.02]:
				_box(root, Vector3(x, 0.32, 0), Vector3(0.16, 0.64, 0.95), pale)
		"stool":
			_tube(root, Vector3(0, 0.03, 0), 0.22, 0.06, dark)
			_tube(root, Vector3(0, 0.25, 0), 0.05, 0.4, pale)
			_tube(root, Vector3(0, 0.49, 0), 0.25, 0.12, cloth)
		"rug":
			_box(root, Vector3(0, 0.012, 0), Vector3(3.0, 0.024, 2.0), Color(0.2, 0.3, 0.42))
			_box(root, Vector3(0, 0.02, 0), Vector3(2.7, 0.026, 1.7), Color(0.55, 0.6, 0.68))
			_box(root, Vector3(0, 0.026, 0), Vector3(2.5, 0.028, 1.5), Color(0.24, 0.34, 0.48))
		"stove":
			_box(root, Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 0.6), dark)
			_box(root, Vector3(0, 0.82, 0), Vector3(1.0, 0.04, 0.6), pale)
			_box(root, Vector3(0, 0.38, 0.305), Vector3(0.7, 0.4, 0.02), Color(1.0, 0.45, 0.15), 1.6)
			for x in [-0.26, 0.26]:
				_box(root, Vector3(x, 0.85, 0), Vector3(0.3, 0.02, 0.3), Color(1.0, 0.4, 0.12), 1.8)
			_box(root, Vector3(-0.26, 0.91, 0), Vector3(0.24, 0.1, 0.24), Color(0.62, 0.66, 0.7))
		"planter":
			_box(root, Vector3(0, 0.2, 0), Vector3(1.6, 0.4, 0.6), pale)
			_box(root, Vector3(0, 0.41, 0), Vector3(1.48, 0.04, 0.48), Color(0.16, 0.11, 0.08))
			for x in [-0.76, 0.76]:
				_box(root, Vector3(x, 0.95, 0), Vector3(0.05, 1.1, 0.05), dark)
			_box(root, Vector3(0, 1.47, 0), Vector3(1.6, 0.06, 0.4), dark)
			_box(root, Vector3(0, 1.43, 0), Vector3(1.4, 0.02, 0.3), Color(0.85, 0.5, 1.0), 2.5)
			for i in 9:
				var leaf := MeshInstance3D.new()
				leaf.mesh = SphereMesh.new()
				leaf.mesh.radius = 0.11 + 0.04 * (i % 3)
				leaf.mesh.height = leaf.mesh.radius * (2.6 + i % 2)
				leaf.mesh.radial_segments = 8
				leaf.mesh.rings = 4
				leaf.set_meta("keep", true)
				_finish_part(root, leaf, Vector3(-0.62 + i * 0.155, 0.58 + 0.05 * (i % 2), 0.08 * (i % 3 - 1)), Color(0.2 + 0.05 * (i % 3), 0.55 + 0.08 * (i % 2), 0.25), 0.0)
		"neon":
			_box(root, Vector3(0, 0.04, -0.02), Vector3(size.x, 0.08, 0.02), dark)
			_box(root, Vector3(0, 0.04, 0.01), Vector3(size.x - 0.06, 0.045, 0.03), glow, 4.0)
		"pillar":
			_tube(root, Vector3(0, 0.06, 0), 0.18, 0.12, dark)
			_tube(root, Vector3(0, 0.95, 0), 0.09, 1.7, glow, 2.6)
			_tube(root, Vector3(0, 1.84, 0), 0.14, 0.12, dark)
		"teleporter":
			_tube(root, Vector3(0, 0.02, 0), 0.85, 0.04, dark)
			_tube(root, Vector3(0, 0.035, 0), 0.76, 0.04, glow, 2.2)
			_tube(root, Vector3(0, 0.04, 0), 0.68, 0.045, pale)
			_tube(root, Vector3(0, 0.045, 0), 0.3, 0.045, glow, 1.6)
			_tube(root, Vector3(0, 0.05, 0), 0.24, 0.045, dark)
		"drill":
			for i in 3:
				var leg := _tube(root, Vector3(0, 1.0, 0) + Vector3(0.45, 0, 0).rotated(Vector3.UP, TAU * i / 3.0), 0.05, 2.1, dark)
				leg.rotation = Vector3(0, TAU * i / 3.0, 0) 
				leg.rotate_object_local(Vector3.BACK, 0.36)
			_tube(root, Vector3(0, 0.06, 0), 0.5, 0.12, dark)
			_tube(root, Vector3(0, 0.75, 0), 0.09, 1.4, pale)
			_box(root, Vector3(0, 1.75, 0), Vector3(0.62, 0.7, 0.62), pale)
			_tube(root, Vector3(0, 2.3, 0), 0.2, 0.4, dark)
			_tube(root, Vector3(0, 2.54, 0), 0.08, 0.1, Color(1.0, 0.62, 0.2), 2.4)
			_box(root, Vector3(0.62, 0.32, 0), Vector3(0.5, 0.5, 0.6), dark)
		"poster":
			_box(root, Vector3(0, size.y * 0.5, -0.01), Vector3(size.x, size.y, 0.03), dark)
			var sheet := MeshInstance3D.new()
			sheet.mesh = QuadMesh.new()
			sheet.mesh.size = Vector2(size.x - 0.1, size.y - 0.1)
			sheet.position = Vector3(0, size.y * 0.5, 0.012)
			sheet.set_meta("keep", true)
			sheet.material_override = _print(str(def.id))
			root.add_child(sheet)
		"bench":
			_box(root, Vector3(0, 0.86, 0), Vector3(2.0, 0.09, 0.9), pale)
			_box(root, Vector3(-0.7, 0.41, 0), Vector3(0.5, 0.82, 0.8), dark)
			_box(root, Vector3(0.86, 0.41, 0), Vector3(0.12, 0.82, 0.8), dark)
			_box(root, Vector3(0, 1.03, -0.4), Vector3(1.9, 0.26, 0.06), dark)
			_box(root, Vector3(0.45, 1.03, -0.365), Vector3(0.7, 0.18, 0.02), Color(0.35, 0.85, 1.0), 1.8)
			_box(root, Vector3(-0.5, 0.98, 0.05), Vector3(0.34, 0.16, 0.3), Color(0.8, 0.5, 0.18))
			_tube(root, Vector3(0.2, 0.95, 0.12), 0.05, 0.1, pale)
		"furnace":
			_box(root, Vector3(0, 0.9, 0), Vector3(1.2, 1.8, 0.9), dark)
			_box(root, Vector3(0, 0.95, 0.46), Vector3(0.8, 0.6, 0.06), pale)
			_box(root, Vector3(0, 0.95, 0.495), Vector3(0.6, 0.4, 0.02), glow, 4.0)
			for y in [0.25, 0.35, 0.45, 1.55, 1.65]:
				_box(root, Vector3(0, y, 0.46), Vector3(0.9, 0.04, 0.03), pale)
		"fabricator":
			_box(root, Vector3(0, 0.35, 0), Vector3(1.8, 0.7, 1.1), pale)
			_box(root, Vector3(0, 1.78, 0), Vector3(1.8, 0.24, 1.1), pale)
			_box(root, Vector3(0, 1.2, -0.48), Vector3(1.8, 1.0, 0.12), dark)
			for x in [-0.84, 0.84]:
				_box(root, Vector3(x, 1.2, 0.4), Vector3(0.1, 1.0, 0.1), dark)
			_box(root, Vector3(0, 0.72, 0), Vector3(1.3, 0.03, 0.7), glow, 2.2)
			_box(root, Vector3(0, 1.5, 0), Vector3(0.24, 0.34, 0.24), dark)
			_tube(root, Vector3(0, 1.28, 0), 0.04, 0.16, glow, 4.0)


static func _print(id: String) -> StandardMaterial3D:
	var key := "print " + id
	if not _painted.has(key):
		var noise := FastNoiseLite.new()
		noise.seed = hash(id)
		noise.frequency = 0.006
		noise.fractal_octaves = 6
		noise.domain_warp_enabled = true
		noise.domain_warp_amplitude = 60.0
		var ramp := Gradient.new()
		var colors := [Color(0.02, 0.02, 0.08), Color(0.2, 0.08, 0.4), Color(0.9, 0.35, 0.4), Color(1.0, 0.85, 0.6)] if id.contains("nebula") else [Color(0.03, 0.1, 0.25), Color(0.08, 0.4, 0.55), Color(0.3, 0.55, 0.3), Color(0.95, 0.95, 0.9)]
		ramp.offsets = PackedFloat32Array([0.0, 0.42, 0.62, 0.85])
		ramp.colors = PackedColorArray(colors)
		var texture := NoiseTexture2D.new()
		load("res://game/late_noise.gd").fill(texture, noise)
		texture.color_ramp = ramp
		var made := StandardMaterial3D.new()
		made.albedo_texture = texture
		made.emission_enabled = true
		made.emission_texture = texture
		made.emission_energy_multiplier = 0.35
		_painted[key] = made
	return _painted[key]
