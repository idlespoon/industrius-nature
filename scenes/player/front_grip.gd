extends SkeletonModifier3D

## Long guns are held with the pistol pose, which puts both hands on the rear grip. While they are together
## this moves the left hand forward onto the front grip, bending the elbow to fit.

const NEAR := 0.24
const FAR := 0.36

var _weight := 0.0


static func ensure(skeleton: Skeleton3D) -> void:
	if skeleton.get_node_or_null("FrontGrip") == null:
		var grip: SkeletonModifier3D = load("res://scenes/player/front_grip.gd").new()
		grip.name = "FrontGrip"
		skeleton.add_child(grip)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null:
		return
	var hold := skeleton.get_node_or_null("AttachRight/HeldItem") as Node3D
	if hold != null and not hold.has_meta("fore"):
		hold = null
	var upper := skeleton.find_bone("upperarm_l")
	var lower := skeleton.find_bone("lowerarm_l")
	var hand := skeleton.find_bone("hand_l")
	var right := skeleton.find_bone("hand_r")
	if hold == null or mini(mini(upper, lower), mini(hand, right)) < 0:
		_weight = 0.0
		return
	var gun := skeleton.get_bone_global_pose(right) * hold.transform
	var rear := gun * (hold.get_meta("grip", Vector3.ZERO) as Vector3)
	var fore := gun * (hold.get_meta("fore") as Vector3)
	var wrist := skeleton.get_bone_global_pose(hand)
	# The other hand only reaches out from a two-handed pose. Reloading, waving and running keep theirs.
	var wanted := 1.0 - smoothstep(NEAR, FAR, wrist.origin.distance_to(rear))
	_weight = move_toward(_weight, wanted, delta * 7.0)
	if _weight <= 0.001:
		return
	solve(skeleton, upper, lower, hand, wrist.origin + (fore - rear) * _weight)


## Turns the upper and lower arm so that the hand arrives at the target. The hand keeps its own direction.
static func solve(skeleton: Skeleton3D, upper: int, lower: int, hand: int, target: Vector3) -> void:
	var shoulder := skeleton.get_bone_global_pose(upper)
	var elbow := skeleton.get_bone_global_pose(lower)
	var wrist := skeleton.get_bone_global_pose(hand)
	var a := shoulder.origin.distance_to(elbow.origin)
	var b := elbow.origin.distance_to(wrist.origin)
	var way := target - shoulder.origin
	var reach := clampf(way.length(), absf(a - b) + 0.01, (a + b) * 0.995)
	if way.length() < 0.001 or a < 0.001 or b < 0.001:
		return
	way = way.normalized()
	var goal := shoulder.origin + way * reach
	# The elbow stays on the side it was on.
	var bend := elbow.origin - shoulder.origin
	bend -= way * bend.dot(way)
	if bend.length() < 0.001:
		bend = Vector3.DOWN - way * Vector3.DOWN.dot(way)
	var along := (a * a - b * b + reach * reach) / (2.0 * reach)
	var bent := shoulder.origin + way * along + bend.normalized() * sqrt(maxf(0.0, a * a - along * along))
	var first := Quaternion((elbow.origin - shoulder.origin).normalized(), (bent - shoulder.origin).normalized())
	var second := Quaternion((wrist.origin - elbow.origin).normalized(), (goal - bent).normalized())
	skeleton.set_bone_global_pose(upper, Transform3D(Basis(first) * shoulder.basis, shoulder.origin))
	skeleton.set_bone_global_pose(lower, Transform3D(Basis(second) * elbow.basis, bent))
	skeleton.set_bone_global_pose(hand, Transform3D(wrist.basis, goal))
