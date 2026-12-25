extends RefCounted

## What things to gather look like: rock with the ore showing, crystals, or a heap of wreckage.
## The same node always looks the same, and no two next to each other do.

const Art = preload("res://game/art.gd")
const METAL := {
	"iron_deposit": [Color(0.46, 0.24, 0.16), Color(0.3, 0.27, 0.26), 0.75, 0.0], "copper_deposit": [Color(0.82, 0.42, 0.16), Color(0.33, 0.31, 0.29), 0.85, 0.05],
	"lunite_deposit": [Color(0.8, 0.86, 1.0), Color(0.27, 0.28, 0.32), 0.8, 0.55], "cobalt_deposit": [Color(0.1, 0.28, 0.95), Color(0.3, 0.22, 0.2), 0.6, 0.6],
}
static var _made := {}


## Adds a child called Model. Returns false when the art for it is not installed.
static func build(node: Node3D, kind: String) -> bool:
	if not (METAL.has(kind) or kind in ["rock", "cryo_deposit", "scrap_pile"]) or not ResourceLoader.exists(Art.NATURE + "Rock_1.gltf"):
		return false
	var model := Node3D.new()
	model.name = "Model"
	node.add_child(model)
	if DisplayServer.get_name() == "headless":
		return true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(node.get("entity_id")))
	match kind:
		"rock":
			_stone(model, Color(0.42, 0.41, 0.4), rng, 1.15)
		"cryo_deposit":
			_stone(model, Color(0.3, 0.38, 0.45), rng, 0.45)
			var ice := _paint("cryo", Color(0.45, 0.88, 1.0), 0.0, 0.08, 0.55)
			for i in 7:
				_shard(model, ice, Vector3(rng.randf_range(-0.45, 0.45), 0.1, rng.randf_range(-0.45, 0.45)), rng.randf_range(0.6, 1.5), rng)
		"scrap_pile":
			_scrap(model, rng)
		_:
			var look: Array = METAL[kind]
			_stone(model, look[1], rng, 0.95)
			var ore := _paint(kind, look[0], look[2], 0.32, look[3])
			for i in 9:
				var way := rng.randf_range(0, TAU)
				var up := rng.randf_range(0.12, 0.8)
				var out := 0.66 * sqrt(1.0 - up * up * 0.75)
				var lump := MeshInstance3D.new()
				lump.mesh = _lump()
				lump.material_override = ore
				lump.position = Vector3(cos(way) * out, up, sin(way) * out)
				lump.scale = Vector3.ONE * rng.randf_range(0.12, 0.27)
				lump.rotation = Vector3(rng.randf() * TAU, rng.randf() * TAU, 0)
				model.add_child(lump)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 170.0
	return true


static func _stone(model: Node3D, color: Color, rng: RandomNumberGenerator, tall: float) -> void:
	var rock := Art.place(model, Art.NATURE + "Rock_%d.gltf" % rng.randi_range(1, 3))
	var size: AABB = load("res://game/world_models.gd").parent_aabb(rock)
	var scale := tall * 1.25 / maxf(size.size.y, 0.01)
	rock.scale = Vector3(scale * 1.35, scale, scale * 1.35)
	rock.rotation.y = rng.randf() * TAU
	rock.position.y = -tall * 0.2 - size.position.y * scale
	var skin := _paint("stone " + color.to_html(), color, 0.0, 0.92, 0.0)
	for mesh: MeshInstance3D in rock.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin


static func _shard(model: Node3D, material: Material, at: Vector3, tall: float, rng: RandomNumberGenerator) -> void:
	var turn := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
	for part in 2:
		var mesh := MeshInstance3D.new()
		var shape := CylinderMesh.new()
		shape.radial_segments = 6
		shape.rings = 1
		shape.bottom_radius = tall * (0.1 if part == 0 else 0.12)
		shape.top_radius = tall * 0.12 if part == 0 else 0.0
		shape.height = tall * (0.75 if part == 0 else 0.25)
		mesh.mesh = shape
		mesh.material_override = material
		mesh.transform = Transform3D(turn, at + turn * Vector3(0, tall * (0.375 if part == 0 else 0.875), 0))
		model.add_child(mesh)


static func _scrap(model: Node3D, rng: RandomNumberGenerator) -> void:
	for spec in [["kit/Prop_WallBand_BrokenPlate", 0.4, 0.12], ["kit/Prop_WallBand_BrokenPlate", 0.32, 0.35], ["kit/Prop_Pipe_Medium_Straight", 0.38, 0.4], ["essentials/Prop_Barrel2_Closed", 0.95, 0.0],
			["kit/Prop_Vent_Big", 0.6, 0.3], ["kit/Prop_Crate3", 0.42, 0.22]]:
		var way := rng.randf() * TAU
		var tilt := Vector3(rng.randf_range(-0.5, 0.5), way, rng.randf_range(-0.5, 0.5)) if spec[2] > 0.0 else Vector3(1.45, way, 0)
		var piece := Art.place(model, "res://assets/scifi_runtime/%s.gltf" % spec[0], Transform3D(Basis.from_euler(tilt).scaled(Vector3.ONE * float(spec[1])), Vector3(cos(way) * 0.35, spec[2] + 0.2, sin(way) * 0.35)))
		if rng.randf() < 0.5:
			for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
				mesh.material_overlay = _paint("rust", Color(0.45, 0.2, 0.08, 0.45), 0.0, 0.9, 0.0)


static func _lump() -> Mesh:
	if not _made.has("lump"):
		var mesh := SphereMesh.new()
		mesh.radial_segments = 6
		mesh.rings = 3
		_made["lump"] = mesh
	return _made["lump"]


static func _paint(label: String, color: Color, metal: float, rough: float, glow: float) -> StandardMaterial3D:
	if not _made.has(label):
		var made := Art.tint(color, 0.0)
		made.metallic = metal
		made.roughness = rough
		if glow > 0.0:
			made.emission_enabled = true
			made.emission = color
			made.emission_energy_multiplier = glow
		_made[label] = made
	return _made[label]
