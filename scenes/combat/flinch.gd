extends SkeletonModifier3D

## The body gives way for a moment when a blow or a shot lands, on top of whatever it is doing. The chest and the head turn
## away from where it came from and swing back. A blow that breaks the balance has a movement of its own as well.

const SEC := 0.38
const BONES := {"spine_01": 0.25, "spine_02": 0.35, "spine_03": 0.4, "neck_01": -0.3, "Head": 0.45}

var _left := 0.0
var _axis := Vector3.RIGHT # in the world
var _power := 0.0
var _bones := {}


static func hit(who: Node3D, from: Vector3, power: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_instance_valid(who) or not who.is_inside_tree():
		return
	var skeleton := who.find_child("Skeleton3D", true, false) as Skeleton3D
	var away := who.global_position - from
	away.y = 0.0
	if skeleton == null or away.length() < 0.05:
		return
	var made := skeleton.get_node_or_null("Flinch")
	if made == null:
		made = load("res://scenes/combat/flinch.gd").new()
		made.name = "Flinch"
		skeleton.add_child(made)
	made.start(Vector3.UP.cross(away.normalized()), power)


func start(axis: Vector3, power: float) -> void:
	# Many small hits at once do not add up to a big one.
	if _left > SEC * 0.6 and power <= _power:
		return
	_axis = axis
	_power = power
	_left = SEC
	active = true


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	_left -= delta
	if skeleton == null or _left <= 0.0:
		_left = 0.0
		active = false
		return
	if _bones.is_empty():
		for bone: String in BONES:
			if skeleton.find_bone(bone) >= 0:
				_bones[skeleton.find_bone(bone)] = BONES[bone]
	var t := 1.0 - _left / SEC
	# Quickly away, slowly back, and a little too far.
	var amount := _power * (smoothstep(0.0, 0.14, t) if t < 0.14 else cos((t - 0.14) / 0.86 * PI * 0.75) * (1.0 - (t - 0.14) / 0.86))
	var axis := (skeleton.global_transform.basis.orthonormalized().inverse() * _axis).normalized()
	for bone: int in _bones:
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = Basis(axis, amount * float(_bones[bone])) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)
