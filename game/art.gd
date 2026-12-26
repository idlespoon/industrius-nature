extends RefCounted

## Loads the sci-fi packs, which are kept off GitHub. Anything missing becomes a plain box, so the game
## still runs without them.

const KIT := "res://assets/scifi_runtime/kit/"
const ESSENTIALS := "res://assets/scifi_runtime/essentials/"
const NATURE := "res://assets/scifi_runtime/spacekit/env/"
const ITEMS := "res://assets/scifi_runtime/spacekit/items/"
const VEHICLES := "res://assets/scifi_runtime/spacekit/vehicles/"
const SHIPS := "res://assets/scifi_runtime/ships/"
const SOUNDS := "res://assets/scifi_runtime/sounds/"
const MUSIC := "res://assets/scifi_runtime/music/"

static var _materials := {}


## Adds a model as a child of parent. Its own collision is removed: callers add simple shapes instead.
## The camera that looks at a landing site for somebody who is aboard a ship there, or null.
static var outlook: Camera3D


## Where this player looks at the world from. Whoever draws things only near the player should ask this.
static func eye(node: Node) -> Camera3D:
	return outlook if is_instance_valid(outlook) else node.get_viewport().get_camera_3d()


static func place(parent: Node3D, path: String, at := Transform3D.IDENTITY) -> Node3D:
	var node: Node3D
	if ResourceLoader.exists(path):
		node = (load(path) as PackedScene).instantiate() as Node3D
		for body in node.find_children("*", "CollisionObject3D", true, false):
			body.free()
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			_dress(mesh)
	else:
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		box.position.y = 0.5
		node = Node3D.new()
		node.add_child(box)
	node.transform = at * node.transform
	parent.add_child(node)
	return node


static func at(position: Vector3, yaw := 0.0, scale := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * scale), position)


## Places a model, scaled so its longest side is this many metres, standing on the given point.
static func place_sized(parent: Node3D, path: String, longest: float, position := Vector3.ZERO, yaw := 0.0) -> Node3D:
	var holder := Node3D.new()
	parent.add_child(holder)
	var model := place(holder, path)
	var box: AABB = load("res://game/world_models.gd").parent_aabb(model)
	var span := maxf(box.size.x, maxf(box.size.y, box.size.z))
	if span > 0.001:
		model.scale *= longest / span
		var middle := box.get_center() * (longest / span)
		model.position -= Vector3(middle.x, box.position.y * longest / span, middle.z)
	holder.transform = at(position, yaw)
	return holder


static func sound(name: String) -> AudioStream:
	for path in [SOUNDS + name + ".ogg", MUSIC + name + ".mp3"]:
		if ResourceLoader.exists(path):
			return load(path)
	return null


## Glass, lights and holograms come without usable materials, because the packs do those with engine shaders.
static func _dress(mesh: MeshInstance3D) -> void:
	if mesh.mesh == null:
		return
	for i in mesh.mesh.get_surface_count():
		var material := mesh.mesh.surface_get_material(i)
		if material == null:
			continue
		var swap := glow(material.resource_name)
		if swap == null and material.resource_path.begins_with(KIT):
			swap = _paint(material as BaseMaterial3D)
		if swap != null:
			mesh.set_surface_override_material(i, swap)


## The kit is almost pure metal, which turns black wherever there is nothing bright to mirror.
static func _paint(material: BaseMaterial3D) -> Material:
	if material == null:
		return null
	var key := "paint %d" % material.get_instance_id()
	if not _materials.has(key):
		var made := material.duplicate() as BaseMaterial3D
		made.metallic = material.metallic * 0.35
		_materials[key] = made
	return _materials[key]


static func glow(label: String) -> Material:
	if _materials.has(label):
		return _materials[label]
	var material: StandardMaterial3D = null
	match label:
		"M_Glass":
			material = tint(Color(0.55, 0.8, 0.95, 0.1), 0.0)
			material.metallic = 0.4
			material.roughness = 0.05
			material.metallic_specular = 0.15
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		"M_Light":
			material = tint(Color(0.86, 0.95, 1.0), 3.0)
		"M_LightFade":
			material = tint(Color(0.3, 0.85, 1.0, 0.45), 2.2)
		"M_LightFade_Red":
			material = tint(Color(1.0, 0.45, 0.2), 1.6)
		"MI_Hologram", "MI_HologramDesk", "MI_HologramPlanet":
			material = tint(Color(0.2, 0.8, 1.0, 0.35), 1.3)
			material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_materials[label] = material
	return material


static func tint(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = Color(color, 1.0)
		material.emission_energy_multiplier = energy
	return material
