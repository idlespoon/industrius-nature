extends RefCounted

## A board on a post with the same words on both sides, for desks and doors that would otherwise have words in the air.

const Art = preload("res://game/art.gd")
const HIGH := 2.55 # middle of the board above the ground


## foot is on the ground, measured from the parent. yaw 0 shows the front to +Z.
static func add(parent: Node3D, words: String, foot: Vector3, color: Color, yaw := 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Sign"
	root.position = foot
	root.rotation_degrees.y = yaw
	parent.add_child(root)
	var wide := maxf(1.1, words.length() * 0.155 + 0.4)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.11, 0.13, 0.16)
	dark.metallic = 0.3
	dark.roughness = 0.6
	_box(root, Vector3(0, HIGH * 0.5, 0), Vector3(0.09, HIGH, 0.09), dark)
	_box(root, Vector3(0, 0.04, 0), Vector3(0.4, 0.08, 0.4), dark)
	_box(root, Vector3(0, HIGH, 0), Vector3(wide, 0.46, 0.12), dark)
	for y: float in [-0.25, 0.25]:
		_box(root, Vector3(0, HIGH + y, 0), Vector3(wide, 0.03, 0.14), Art.tint(color, 1.6))
	for side: float in [-1.0, 1.0]:
		var text := Label3D.new()
		text.text = words
		text.font_size = 64
		text.outline_size = 0
		text.pixel_size = 0.0042
		text.modulate = color.lightened(0.35)
		text.position = Vector3(0, HIGH, side * 0.065)
		text.rotation_degrees.y = 0.0 if side > 0.0 else 180.0
		text.double_sided = false
		text.visibility_range_end = 45.0
		root.add_child(text)
	return root


static func _box(root: Node3D, at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	mesh.material_override = material
	mesh.position = at
	root.add_child(mesh)
