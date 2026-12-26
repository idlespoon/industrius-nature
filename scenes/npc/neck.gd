extends SkeletonModifier3D

## Turns a head after the animation has placed it.

var bone := -1
var visual: Node3D
var yaw := 0.0
var pitch := 0.0


func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or bone < 0 or not is_instance_valid(visual):
		return
	# Up and right of the character, seen from the skeleton, whichever way its bones point.
	var space := (skeleton.global_basis.inverse() * visual.global_basis).orthonormalized()
	var pose := skeleton.get_bone_global_pose(bone)
	var turn := Basis(space.y.normalized(), yaw) * Basis(space.x.normalized(), pitch)
	pose.basis = turn * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
