extends SkeletonModifier3D

## How a lowered weapon travels. The walking and running clips swing both arms, which waves a heavy weapon about like a stick.
## Here the right arm carries it: big ones lie on the shoulder, staffs hang level at the side, blades trail behind the hip.

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const Movement = preload("res://net/movement.gd")

## From the shoulder joint: right, up, ahead. "point" is where the weapon points. "still" is the share of the swing taken away.
const WAYS := {
	"2H": {"hand": Vector3(0.13, -0.05, 0.22), "elbow": Vector3(0.45, -1.0, 0.1), "point": Vector3(0.22, 0.6, -0.8), "still": 0.9, "idle": true},
	"Polearm": {"hand": Vector3(0.12, -0.47, 0.03), "elbow": Vector3(0.4, -0.2, -1.0), "point": Vector3(0.05, 0.3, 0.95), "still": 0.85, "idle": false},
	"1H": {"hand": Vector3(0.14, -0.46, -0.1), "elbow": Vector3(0.4, -0.1, -1.0), "point": Vector3(0.42, -0.3, -0.85), "still": 0.75, "idle": false},
}
const MOVING := [Movement.LOCO_WALK, Movement.LOCO_JOG, Movement.LOCO_SPRINT, Movement.LOCO_AIR]

var host: Node3D
var _visual: Node3D
var weight := 0.0 # 1 while the weapon is only carried
var _way := {}
var _kind := ""
var _arm: Array[int] = []


static func ensure(skeleton: Skeleton3D, character: Node3D) -> void:
	if skeleton.get_node_or_null("CarryPose") != null or character.get("held_def") == null:
		return
	var made: SkeletonModifier3D = load("res://scenes/combat/carry_pose.gd").new()
	made.name = "CarryPose"
	made.host = character
	skeleton.add_child(made)


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or not is_instance_valid(host):
		return
	if _arm.is_empty():
		for bone: String in ["upperarm_r", "lowerarm_r", "hand_r"]:
			_arm.append(skeleton.find_bone(bone))
		_visual = host.get_node_or_null("Visual")
	if -1 in _arm or _visual == null:
		active = false
		return
	var wanted := _wanted(skeleton)
	weight = move_toward(weight, wanted, delta * (4.0 if wanted > 0.0 else 9.0))
	if weight <= 0.001 or _way.is_empty():
		return
	var share := smoothstep(0.0, 1.0, weight)
	var before: Array[Quaternion] = []
	for bone in _arm:
		before.append(skeleton.get_bone_pose_rotation(bone))
	var into := skeleton.global_transform.affine_inverse().basis.orthonormalized() * _visual.global_basis.orthonormalized()
	var shoulder := skeleton.get_bone_global_pose(_arm[0]).origin
	var scale_by := skeleton.global_transform.basis.get_scale().y
	var goal := shoulder + into * _ahead(_way.hand) / maxf(scale_by, 0.01)
	goal = skeleton.get_bone_global_pose(_arm[2]).origin.lerp(goal, float(_way.still))
	_reach(skeleton, shoulder, goal, into * _ahead(_way.elbow))
	var hand := skeleton.get_bone_global_pose(_arm[2])
	var points := (hand.basis * CharacterVisual.FIST_AXIS).normalized()
	hand.basis = Basis(Quaternion(points, (into * _ahead(_way.point)).normalized())) * hand.basis
	skeleton.set_bone_global_pose(_arm[2], hand)
	for i in 3:
		skeleton.set_bone_pose_rotation(_arm[i], before[i].slerp(skeleton.get_bone_pose_rotation(_arm[i]), share))


## Right, up and ahead as the engine counts them.
static func _ahead(way: Vector3) -> Vector3:
	return Vector3(way.x, way.y, -way.z)


func _wanted(skeleton: Skeleton3D) -> float:
	var held := str(host.get("held_def"))
	var kind := CharacterVisual.stance_of(held)
	if kind != _kind:
		# The old weapon is gone, so the arm starts from its own swing.
		_kind = kind
		weight = 0.0
		_way = WAYS.get(kind, {})
	if _way.is_empty() or skeleton.get_node_or_null("AttachRight/HeldItem") == null or not str(host.get("_action_clip")).is_empty():
		return 0.0
	var way := int(host.get("locomotion"))
	if not (way in MOVING or way == Movement.LOCO_IDLE and _way.idle):
		return 0.0
	var layer := skeleton.get_node_or_null("BodyMotion")
	if layer != null and not (layer.climb as Dictionary).is_empty() or host.get("riding") != null:
		return 0.0
	var tree := host.find_child("LocomotionTree", true, false)
	return 1.0 - float(tree.get_meta("stance", 0.0)) if tree != null else 1.0


func _reach(skeleton: Skeleton3D, shoulder: Vector3, goal: Vector3, side: Vector3) -> void:
	var elbow := skeleton.get_bone_global_pose(_arm[1]).origin
	var wrist := skeleton.get_bone_global_pose(_arm[2]).origin
	var a := shoulder.distance_to(elbow)
	var b := elbow.distance_to(wrist)
	var way := goal - shoulder
	var long := clampf(way.length(), absf(a - b) + 0.01, (a + b) * 0.99)
	way = way.normalized()
	var along := (a * a - b * b + long * long) / (2.0 * long)
	var out := (side - way * side.dot(way)).normalized() * sqrt(maxf(0.0, a * a - along * along))
	_turn(skeleton, _arm[0], elbow - shoulder, way * along + out)
	elbow = skeleton.get_bone_global_pose(_arm[1]).origin
	_turn(skeleton, _arm[1], skeleton.get_bone_global_pose(_arm[2]).origin - elbow, shoulder + way * long - elbow)


static func _turn(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3) -> void:
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Quaternion(from.normalized(), to.normalized())) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
