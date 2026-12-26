extends SkeletonModifier3D

## Runs after the animation and fits the body to the ground and to what it is doing: the feet stand on slopes, steps
## and rocks and stay where they were put down, the hips follow, and the back leans, bends or limps.
## Only drawn and heard. Nothing here moves the character itself.

## How far the back straightens in a steady run, in radians.
const RUN_UPRIGHT := 0.26
## In a guard the chest stays up and the eyes on the opponent.
const GUARD_UPRIGHT := 0.52
const Movement = preload("res://net/movement.gd")
const Motion = preload("res://scenes/player/motion.gd")

const WORLD_MASK := 1
## Beyond this from the camera nobody sees where a foot stands.
const NEAR := 26.0
const HEARD := 20.0
const LEGS := [["thigh_l", "calf_l", "foot_l", "ball_l"], ["thigh_r", "calf_r", "foot_r", "ball_r"]]
const ARMS := [["upperarm_l", "lowerarm_l", "hand_l"], ["upperarm_r", "lowerarm_r", "hand_r"]]
## How far below the edge's height the shoulders begin when both hands pull the body up, in metres.
const HANG := 0.34
const SPINE := ["spine_01", "spine_02", "spine_03"]
## A sole this close to the ground carries weight, and one this far up no longer does.
const TOUCH := 0.03
const LIFTED := 0.055
## How far a planted foot may lag behind the animation before it lets go.
const HOLD_STANDING := 0.17
const HOLD_RUNNING := 0.24
const HOLD_TURN := 0.55
const STEP_SEC := 0.26
const STEP_HIGH := 0.08
const REACH_UP := 0.55
const REACH_DOWN := 0.55
const MOST_DROP := 0.42
const SKIM_HIPS := 0.84 # share of the height when standing straight
const SKIM_LOW := 0.72 # how much of the leap is taken away
const MOST_TILT := 0.6

## Tests set this, so that everything runs without a camera.
static var force := false

## What the legs do, set by character_visual.gd every frame.
var grounded := false
var speed := 0.0
var velocity := Vector3.ZERO
## How far the legs are turned away from the chest.
var hip := 0.0
## Another animation has the whole body.
var busy := false
var flags := 0
var crouched := false
var phase := 0.0
## The clip already stands ready for a fight.
var stanced := 0.0
## How far a gun is held ready. The chest then stays as steady as in the clip that holds the gun, whatever the hips do.
var aimed := 0.0
var aim_hips := Quaternion.IDENTITY

var host: Node3D
var visual: Node3D
## Emitted when a foot comes down: 0 left, 1 right, where, on what, and how hard from 0 to 1.
signal stepped(side: int, at: Vector3, ground: Object, force_share: float, lands: bool)

var hooks: Node
var _quiet := 0.0
var _wind := 0.0
var _bones := [] # [thigh, calf, foot, ball] for each leg
var _spine: Array[int] = []
var _pelvis := -1
var _ankle_rest := 0.1
var _ball_rest := 0.015
var _feet := [{}, {}]
var _on := 0.0
var _drop := 0.0
var _brake := 0.0
var _ride := 0.0
var _last_y := NAN
var _last_yaw := 0.0
var _last_velocity := Vector3.ZERO
var _fell := -1.0 # how fast it fell, or -1 on the ground
var _sinking := 0.0 # metres per second, measured, because the speed of other players is not known here
var _lean := Vector2.ZERO # forward and to the right
var _stand := 0.0 # how much of the guarded posture
var _tired := 0.0
var _loaded := 0.0
var _hurt := 0.0
var _breath := 0.0
var _knees := 0.0 # how far a landing bends them, in metres
var _knees_speed := 0.0
## The edge that is being climbed (see climbing.gd), and how much of the climb is over.
var climb := {}
var climb_share := 0.0
## 0 to 1: how tightly the legs are drawn in, in the middle of a roll.
var tuck := 0.0
## A quick step aside. The recorded one is a big leap into a deep squat; here the feet skim and the hips stay up.
var skims := false
var _skim := 0.0
var _arms := []
var _query := PhysicsRayQueryParameters3D.new()
var _slip := 0.0 # for tests: how far the planted feet slid in the last frame


static func ensure(skeleton: Skeleton3D, character: Node3D, body: Node3D) -> SkeletonModifier3D:
	var made: SkeletonModifier3D = skeleton.get_node_or_null("BodyMotion")
	if made == null:
		made = load("res://scenes/player/body_motion.gd").new()
		made.name = "BodyMotion"
		made.host = character
		made.visual = body
		skeleton.add_child(made)
		skeleton.move_child(made, 0)
		var hooks := character.get_node_or_null("/root/AudioHooks") if character.is_inside_tree() else null
		if hooks != null:
			made.stepped.connect(hooks.play_step)
			made.hooks = hooks
	return made


func _setup(skeleton: Skeleton3D) -> bool:
	if not _bones.is_empty():
		return true
	_pelvis = skeleton.find_bone("pelvis")
	for names: Array in LEGS:
		var leg := []
		for bone: String in names:
			leg.append(skeleton.find_bone(bone))
		if -1 in leg or _pelvis < 0:
			active = false
			return false
		_bones.append(leg)
	for names: Array in ARMS:
		_arms.append(names.map(func(bone: String) -> int: return skeleton.find_bone(bone)))
	for bone: String in SPINE:
		if skeleton.find_bone(bone) >= 0:
			_spine.append(skeleton.find_bone(bone))
	_ankle_rest = skeleton.get_bone_global_rest(_bones[0][2]).origin.y
	_ball_rest = skeleton.get_bone_global_rest(_bones[0][3]).origin.y
	_query.collision_mask = WORLD_MASK
	if host is CollisionObject3D:
		_query.exclude = [(host as CollisionObject3D).get_rid()]
	_last_yaw = visual.rotation.y
	return true


func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	if skeleton == null or delta <= 0.0 or not is_instance_valid(host) or not is_instance_valid(visual) or not _setup(skeleton):
		return
	delta = minf(delta, 0.1)
	var camera := get_viewport().get_camera_3d()
	var far := INF if camera == null else camera.global_position.distance_to(host.global_position)
	if (far > NEAR and not force) or not visual.is_visible_in_tree():
		_on = 0.0
		_last_y = NAN
		return
	_on = move_toward(_on, 1.0 if grounded else 0.0, delta * ((25.0 if _on < 1.0 and _knees > 0.0 or _fell > 2.0 else 7.0) if grounded else 9.0))
	_feel(delta)
	var world := skeleton.global_transform
	var body := visual.global_basis.orthonormalized()
	var floor_y := host.global_position.y
	# The feet of the animation, before the hips move them.
	var ankles: Array[Transform3D] = []
	var balls: Array[Vector3] = []
	for leg: Array in _bones:
		ankles.append(world * skeleton.get_bone_global_pose(leg[2]))
		balls.append(world * skeleton.get_bone_global_pose(leg[3]).origin)
	_bend(skeleton, world, body)
	if tuck > 0.001:
		_tuck_in(skeleton, world, body.x)
		for side in 2:
			ankles[side] = world * skeleton.get_bone_global_pose(_bones[side][2])
			balls[side] = world * skeleton.get_bone_global_pose(_bones[side][3]).origin
	_skim = move_toward(_skim, 1.0 if skims and grounded else 0.0, delta * (14.0 if skims else 6.0))
	if _skim > 0.001:
		_skim_over(skeleton, world, ankles, balls, floor_y)
	if not climb.is_empty():
		_climb_body(skeleton, world, balls)
	if _on <= 0.001:
		_feet[0].erase("lock")
		_feet[1].erase("lock")
		_drop = 0.0
		_ride = 0.0
		return
	var goals: Array[Transform3D] = []
	var low := 0.0
	var middle := 0.0
	var reach := INF
	for side in 2:
		var goal := _place(side, ankles[side], balls[side], floor_y, delta)
		goals.append(goal)
		var rise := goal.origin.y - ankles[side].origin.y
		low = minf(low, rise) if side > 0 else rise
		middle += rise * 0.5
		if bool(_feet[side].get("down", false)):
			reach = minf(reach, _reach(skeleton, world, side, goal.origin))
	# The hips ride between both feet, and only as low as the straightest leg that carries weight needs them.
	low = clampf(minf(middle, reach), low, middle)
	# In a run both feet leave the ground, and the hips keep their own line.
	var share := lerpf(1.0, 0.55, clampf((speed - 3.0) / 4.0, 0.0, 1.0))
	_drop = lerpf(_drop, clampf(low * share, -MOST_DROP, 0.12), 1.0 - exp(-12.0 * delta))
	var sink := (_drop + _ride) * _on - (_stand * 0.055 + _knees + _brake * 0.13) * _on
	var into := world.affine_inverse()
	var pelvis := skeleton.get_bone_global_pose(_pelvis)
	pelvis.origin += into.basis * Vector3(0.0, sink, 0.0)
	skeleton.set_bone_global_pose(_pelvis, pelvis)
	for side in 2:
		var goal := goals[side]
		goal.origin = ankles[side].origin.lerp(goal.origin, _on)
		goal.basis = Basis(ankles[side].basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), _on)).scaled(ankles[side].basis.get_scale())
		_solve_leg(skeleton, _bones[side], into * goal, into.basis * (-body.z))
	if force:
		set_meta("final", [world * skeleton.get_bone_global_pose(_bones[0][3]).origin, world * skeleton.get_bone_global_pose(_bones[1][3]).origin])


## How far the hips can go up (or must come down) before this leg is straight.
func _reach(skeleton: Skeleton3D, world: Transform3D, side: int, goal: Vector3) -> float:
	var hip := world * skeleton.get_bone_global_pose(_bones[side][0]).origin
	var knee := world * skeleton.get_bone_global_pose(_bones[side][1]).origin
	var ankle := world * skeleton.get_bone_global_pose(_bones[side][2]).origin
	var long := (hip.distance_to(knee) + knee.distance_to(ankle)) * 0.985
	var away := Vector2(goal.x - hip.x, goal.z - hip.z).length()
	return goal.y - hip.y + sqrt(maxf(0.0, long * long - away * away))


## Follows speed, turning and tiredness, each at its own pace.
func _feel(delta: float) -> void:
	var y := host.global_position.y
	if is_nan(_last_y):
		_last_y = y
		_last_velocity = velocity
	# The capsule climbs a step in one go. The body takes a moment longer.
	var down := (_last_y - y) / delta
	_sinking = lerpf(_sinking, down if absf(down) < 60.0 else 0.0, 1.0 - exp(-30.0 * delta))
	var jump := y - _last_y - velocity.y * delta
	_last_y = y
	if grounded and absf(jump) > 0.07 and absf(jump) < 0.8 and absf(jump) > speed * delta * 1.3:
		_ride -= jump
		for foot: Dictionary in _feet:
			foot.rise = float(foot.get("rise", 0.0)) - jump
	_land()
	_ride = clampf(_ride * exp(-11.0 * delta), -0.45, 0.45)
	var yaw := visual.global_rotation.y
	var turning := clampf(wrapf(yaw - _last_yaw, -PI, PI) / delta, -8.0, 8.0)
	_last_yaw = yaw
	var body := visual.global_basis.orthonormalized()
	var push := (velocity - _last_velocity) / delta
	_last_velocity = velocity
	push = push.limit_length(26.0)
	var wanted := Vector2.ZERO
	if grounded:
		var ahead := velocity.dot(-body.z)
		wanted.x = push.dot(-body.z) * 0.011
		# The recorded runs lean like somebody off the blocks. At a steady pace the back is nearly upright.
		if not OS.has_environment("OLD_RING"):
			# They lean where the hips point, and in a fight that is not where the chest looks.
			var guarded := (flags & Motion.STEADY) != 0
			var along := velocity.dot(-body.z * cos(hip) - body.x * sin(hip))
			var straight := (GUARD_UPRIGHT if guarded else RUN_UPRIGHT) * smoothstep(2.6, 4.6, along) * (1.0 - 0.35 * smoothstep(6.0, 8.5, along))
			wanted.x -= straight * cos(hip)
			wanted.y += straight * sin(hip)
		wanted.y = push.dot(body.x) * 0.008 - turning * clampf(ahead, 0.0, 8.0) * 0.007
		var normal := Vector3.UP
		if host is CharacterBody3D and (host as CharacterBody3D).is_on_floor():
			normal = (host as CharacterBody3D).get_floor_normal()
		else:
			normal = _feet[0].get("normal", Vector3.UP)
		if speed > 0.4 and normal.y > 0.5:
			# Into the hill going up, back on the heels going down.
			var rise := -normal.dot(-body.z) / normal.y
			wanted.x += clampf(rise * 0.3, -0.12, 0.26)
	# Braking and turning on the spot, the hips go down between the feet.
	var braking := 0.0
	if grounded and speed > 0.6:
		braking = clampf(-push.dot(velocity.normalized()) / 16.0, 0.0, 1.0)
	if grounded:
		braking = maxf(braking, clampf((absf(turning) - 4.0) / 8.0, 0.0, 0.8))
	_brake = lerpf(_brake, braking, 1.0 - exp(-(16.0 if braking > _brake else 5.0) * delta))
	wanted = wanted.clamp(Vector2(-0.5, -0.3), Vector2(0.36, 0.3))
	_lean = _lean.lerp(wanted, 1.0 - exp(-7.0 * delta))
	_stand = move_toward(_stand, 1.0 - stanced if (flags & Motion.STEADY) != 0 and grounded and not crouched and speed < 6.5 else 0.0, delta * 4.0)
	_tired = move_toward(_tired, 1.0 if (flags & Motion.TIRED) != 0 else 0.0, delta * 0.9)
	_loaded = move_toward(_loaded, 1.0 if (flags & Motion.LOADED) != 0 else 0.0, delta * 1.5)
	_hurt = move_toward(_hurt, 1.0 if (flags & Motion.WOUNDED) != 0 else 0.0, delta * 1.5)
	_breath = fmod(_breath + delta * lerpf(1.6, 5.5, _tired), TAU)
	_quiet = maxf(0.0, _quiet - delta)
	# A spring that gives way quickly and comes back slower, without swinging over.
	var part := delta * 0.5
	for i in 2:
		_knees_speed += (-150.0 * _knees - (12.0 if _knees_speed > 0.0 else 21.0) * _knees_speed) * part
		_knees = clampf(_knees + _knees_speed * part, 0.0, 0.34)
	_wind -= delta * _tired
	if _wind <= 0.0 and _tired > 0.5:
		_wind = 2.6
		speak("gasp", 5.0)


## The voice that belongs to this character, not too often.
func speak(kind: String, quieter: float = 0.0) -> void:
	if hooks == null or _quiet > 0.0:
		return
	_quiet = 0.7
	var id := str(host.get("character_id")) if host.get("character_id") != null else str(host.name)
	var who := ("f" if "female" in str(host.get("model_id")) or "feminine" in str(host.get("model_id")) else "m") + str(1 + absi(id.hash()) % 2)
	hooks.play_voice(who, kind, host.global_position + Vector3.UP * 1.5, quieter)


## Both feet come down after a fall or a jump.
func _land() -> void:
	if not grounded:
		_fell = maxf(_fell, maxf(0.0, maxf(_sinking, -(host as CharacterBody3D).velocity.y if host is CharacterBody3D else 0.0)))
		return
	if _fell > 2.0:
		for side in 2:
			var foot: Dictionary = _feet[side]
			var at := host.global_position + visual.global_basis.orthonormalized().x * (side * 0.24 - 0.12)
			foot.ground = _ground(at, at.y).get("collider")
			stepped.emit(side, at, foot.ground, clampf(_fell / 12.0, 0.3, 1.0), true)
		if not busy:
			_knees_speed = minf(_fell * 0.3, 3.2)
		if _fell > 9.0:
			speak("land")
	_fell = -1.0


## Leans and bends the back and the hips.
func _bend(skeleton: Skeleton3D, world: Transform3D, body: Basis) -> void:
	var share := 0.0 if busy or not grounded else 1.0
	var forward := (_lean.x + _knees * 0.9 + _stand * 0.07 + _loaded * 0.15 + _tired * (0.13 + 0.035 * sin(_breath)) + _hurt * 0.11) * share
	var side := _lean.y * share
	# With a bad leg the body falls towards it each time it carries the weight.
	var limp := _hurt * share * clampf(speed, 0.0, 1.0) * maxf(0.0, sin(phase * TAU))
	side -= limp * 0.07 + _hurt * 0.03 * share
	if crouched:
		forward *= 0.4
	var into := world.basis.orthonormalized().inverse()
	var right := into * body.x
	var ahead := into * (-body.z)
	var up := into * Vector3.UP
	if absf(forward) + absf(side) + limp + absf(hip) < 0.002 and aimed < 0.01:
		return
	# Forwards is a turn around the right side that takes the head to the front.
	var pelvis := skeleton.get_bone_global_pose(_pelvis)
	pelvis.basis = Basis(right, -forward * 0.3) * Basis(ahead, side * 0.45) * pelvis.basis
	pelvis.origin += (body.x * side * 0.35 - Vector3.UP * limp * 0.05) * world.basis
	skeleton.set_bone_global_pose(_pelvis, pelvis)
	var parts := maxi(_spine.size(), 1)
	var level := Quaternion.IDENTITY
	if aimed > 0.01:
		level = Quaternion.IDENTITY.slerp(aim_hips * pelvis.basis.get_rotation_quaternion().inverse(), aimed)
		forward = lerpf(forward, 0.0, aimed)
		side = lerpf(side, 0.0, aimed)
	var part := Basis(Quaternion.IDENTITY.slerp(level, 1.0 / parts))
	for bone in _spine:
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = part * Basis(up, -hip / parts) * Basis(right, -forward * 0.7 / parts) * Basis(ahead, side * 0.55 / parts) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)


## Decides where one foot goes in the world.
func _place(side: int, ankle: Transform3D, ball: Vector3, floor_y: float, delta: float) -> Transform3D:
	var foot: Dictionary = _feet[side]
	var lift := minf(ankle.origin.y - floor_y - _ankle_rest, ball.y - floor_y - _ball_rest)
	var moving := speed > 0.25 or busy
	var shift := Vector3.ZERO
	var spot := ball
	var arc := 0.0
	var down: bool = foot.get("down", false)
	if moving:
		foot.erase("step")
		# How fast the animation carries this foot over the ground. In a low shuffle that tells a step from a standing foot.
		var gone: Vector3 = ball - (foot.get("ball", ball) as Vector3)
		gone.y = 0.0
		foot.pace = lerpf(float(foot.get("pace", 0.0)), minf(gone.length() / maxf(delta, 0.001), 20.0), 1.0 - exp(-30.0 * delta))
		var swings := float(foot.pace) > speed * 0.8 + 0.3
		if not down and lift < TOUCH and not swings:
			down = true
			foot.lock = ball
			foot.hold = 1.0
			if float(foot.get("air", 0.0)) > 0.07:
				foot.sound = true
		elif down and (lift > LIFTED or bool(foot.get("late", false)) and swings):
			down = false
		foot.air = 0.0 if down else float(foot.get("air", 0.0)) + delta
		foot.late = false
		if foot.has("lock"):
			if not foot.has("hold"):
				foot.hold = 1.0
			var gap: Vector3 = foot.lock - ball
			gap.y = 0.0
			if force and down:
				set_meta("pull", gap.length())
			var most := lerpf(HOLD_STANDING, HOLD_RUNNING, clampf(speed / 6.0, 0.0, 1.0))
			if gap.length() > most:
				# Dragged along rather than let go, so that nothing jumps.
				gap = gap.limit_length(most)
				_slip = (foot.lock - ball - gap).length()
				foot.lock = ball + gap
				foot.late = true
			foot.hold = move_toward(float(foot.hold), 1.0 if down else 0.0, delta * (30.0 if down else 9.0))
			shift = gap * float(foot.hold)
			if not down and float(foot.hold) <= 0.0:
				foot.erase("lock")
	else:
		# Standing. A foot stays until the body has moved or turned too far away from it, then it steps after it.
		var other: Dictionary = _feet[1 - side]
		var turn := ankle.basis.get_euler().y
		if not foot.has("lock"):
			foot.lock = ball
		if not foot.has("yaw") or not foot.has("still"):
			foot.yaw = turn
			foot.still = true
		var away: Vector3 = foot.lock - ball
		away.y = 0.0
		if away.length() > 1.0:
			foot.lock = ball
			away = Vector3.ZERO
		if not foot.has("step") and not other.has("step") and (away.length() > HOLD_STANDING * 0.6 or absf(wrapf(turn - float(foot.yaw), -PI, PI)) > HOLD_TURN * 0.6):
			foot.step = 0.0
		if foot.has("step"):
			foot.step = float(foot.step) + delta / STEP_SEC
			var t := smoothstep(0.0, 1.0, minf(float(foot.step), 1.0))
			shift = away * (1.0 - t)
			arc = sin(minf(float(foot.step), 1.0) * PI) * STEP_HIGH
			ankle.basis = Basis(Vector3.UP, wrapf(float(foot.yaw) - turn, -PI, PI) * (1.0 - t)) * ankle.basis
			if foot.step >= 1.0:
				foot.erase("step")
				foot.lock = ball
				foot.yaw = turn
				foot.sound = true
		else:
			shift = away
			ankle.basis = Basis(Vector3.UP, wrapf(float(foot.yaw) - turn, -PI, PI)) * ankle.basis
		down = arc <= 0.0
		foot.hold = 1.0
		foot.air = 0.0
	if moving:
		foot.erase("still")
	foot.ball = ball
	foot.down = down
	spot += shift
	var hit := _ground(spot, floor_y)
	var normal: Vector3 = foot.get("normal", Vector3.UP)
	var under := 0.0
	if not hit.is_empty():
		under = clampf((hit.position as Vector3).y - floor_y, -REACH_DOWN, REACH_UP)
		normal = normal.lerp(hit.normal, 1.0 - exp(-16.0 * delta)).normalized() if normal.dot(hit.normal) > -0.9 else hit.normal
		foot.ground = hit.collider
	# A foot in the air already looks for where it will land. It rises quickly and sinks slowly.
	var was := float(foot.get("rise", under))
	var rate := 26.0 if under > was else (18.0 if down else 11.0)
	foot.rise = lerpf(was, under, 1.0 - exp(-rate * delta))
	foot.normal = normal
	if foot.get("sound", false):
		foot.sound = false
		stepped.emit(side, Vector3(spot.x, floor_y + under, spot.z), foot.get("ground"), clampf(speed / Movement.SPRINT_SPEED, 0.1, 1.0) * (0.35 if crouched else 1.0), false)
	var out := ankle
	# Where a movement pushes a boot into the ground, the knee bends instead.
	out.origin += shift + Vector3.UP * (float(foot.rise) + arc + clampf(-lift - 0.012, 0.0, 0.2))
	# The sole lies on the ground as far as the foot carries weight.
	var flat := 1.0 - clampf((lift + arc) / 0.16, 0.0, 1.0)
	var axis := Vector3.UP.cross(normal)
	if flat > 0.0 and axis.length() > 0.01:
		var tilt := minf(Vector3.UP.angle_to(normal), MOST_TILT) * flat
		out.basis = Basis(axis.normalized(), tilt) * out.basis
		# The ankle is above the sole, so tilting moves it, and the ball must stay where it was.
		var arm := ankle.origin - ball
		out.origin += Basis(axis.normalized(), tilt) * arm - arm
	return out


func _ground(at: Vector3, floor_y: float) -> Dictionary:
	_query.from = Vector3(at.x, floor_y + REACH_UP, at.z)
	_query.to = Vector3(at.x, floor_y - REACH_DOWN, at.z)
	var hit := host.get_world_3d().direct_space_state.intersect_ray(_query)
	if hit.is_empty() or not (hit.position as Vector3).is_finite() or (hit.normal as Vector3).y < 0.35:
		return {}
	return hit


## Bends the hip and the knee so that the ankle arrives at its goal. The knee keeps pointing the way it did.
## Draws the heels towards the seat and the knees towards the chest.
func _tuck_in(skeleton: Skeleton3D, world: Transform3D, right: Vector3) -> void:
	if _spine.is_empty():
		return
	var into := world.affine_inverse()
	var hips := (world * skeleton.get_bone_global_pose(_pelvis)).origin
	var back := ((world * skeleton.get_bone_global_pose(_spine[-1])).origin - hips).normalized()
	var front := back.cross(right).normalized()
	for side in 2:
		var foot := world * skeleton.get_bone_global_pose(_bones[side][2])
		var spot := hips + front * 0.3 - back * 0.26 + right * (side * 0.22 - 0.11)
		foot.origin = foot.origin.lerp(spot, tuck * 0.85)
		_solve_leg(skeleton, _bones[side], into * foot, into.basis * (front + back * 0.6))


func _skim_over(skeleton: Skeleton3D, world: Transform3D, ankles: Array[Transform3D], balls: Array[Vector3], floor_y: float) -> void:
	var share := smoothstep(0.0, 1.0, _skim)
	var pelvis := skeleton.get_bone_global_pose(_pelvis)
	var high := (world * pelvis.origin).y - floor_y
	var ready := (world.basis * skeleton.get_bone_global_rest(_pelvis).origin).y * SKIM_HIPS
	pelvis.origin += world.affine_inverse().basis * Vector3.UP * ((ready - high) * share * 0.85)
	skeleton.set_bone_global_pose(_pelvis, pelvis)
	for side in 2:
		var down := maxf(0.0, minf(ankles[side].origin.y - floor_y - _ankle_rest, balls[side].y - floor_y - _ball_rest)) * share * SKIM_LOW
		ankles[side].origin.y -= down
		balls[side].y -= down


## Going over an edge, the lower foot rises from the ground to the top, and the hands hold on to the edge.
func _climb_body(skeleton: Skeleton3D, world: Transform3D, balls: Array[Vector3]) -> void:
	var vault: bool = climb.kind == "vault"
	var share := climb_share
	var ease := smoothstep(0.0, 0.12, share) * (1.0 - smoothstep(0.86, 1.0, share))
	var low := minf(balls[0].y, balls[1].y) - _ball_rest
	var up := smoothstep(0.02, 0.34, share) if vault else smoothstep(0.14, 0.72, share)
	var wanted := lerpf((climb.from as Vector3).y, float(climb.top) + (0.08 if vault else 0.02), up)
	# A high edge takes both hands. On a low one only the left hand leans, and in a vault the right one.
	var hands := [1] if vault else ([0, 1] if float(climb.high) > 1.45 else [0])
	var hold := smoothstep(0.08, 0.22, share) * (1.0 - smoothstep(0.55, 0.75, share)) if vault else smoothstep(0.2, 0.32, share) * (1.0 - smoothstep(0.6, 0.76, share))
	var shift := wanted - low
	if not vault and hold > 0.0:
		# While the arms carry the body, the hands of the movement lie on the edge, and everything hangs from them.
		var grips := 0.0
		for side: int in hands:
			grips += (world * skeleton.get_bone_global_pose(_arms[side][2])).origin.y / hands.size()
		shift = lerpf(shift, float(climb.top) + 0.05 - grips, hold)
		if hands.size() == 2:
			# First it hangs from stretched arms, then the elbows bend and pull it up. The feet stay above the ground.
			var hang := HANG * hold * (1.0 - smoothstep(0.3, 0.56, share))
			shift = maxf(shift - hang, minf(shift, (climb.from as Vector3).y - low))
	var into := world.affine_inverse()
	var pelvis := skeleton.get_bone_global_pose(_pelvis)
	pelvis.origin += into.basis * Vector3(0.0, clampf(shift, -1.6, 1.6) * ease, 0.0)
	skeleton.set_bone_global_pose(_pelvis, pelvis)
	var inward: Vector3 = climb.inward
	var right := inward.cross(Vector3.UP)
	for side in 2:
		if hold <= 0.001 or -1 in _arms[side] or not side in hands:
			continue
		var hand := world * skeleton.get_bone_global_pose(_arms[side][2])
		var spot := (climb.edge as Vector3) + right * (side * 0.46 - 0.23) + inward * 0.02 + Vector3.UP * 0.03
		if (hand.origin - spot).length() > 1.2:
			continue
		hand.origin = hand.origin.lerp(spot, hold)
		# The palm lies flat on the edge, fingers forward.
		var fingers := (inward * 0.96 + Vector3.DOWN * 0.12).normalized()
		var now := hand.basis.y.normalized()
		if now.cross(fingers).length() > 0.01:
			hand.basis = Basis(Quaternion.IDENTITY.slerp(Quaternion(now, fingers), hold)) * hand.basis
		_solve_leg(skeleton, _arms[side], into * hand, into.basis * (Vector3.DOWN - inward * 0.5))
	# One boot pushes against the wall meanwhile, the knee out to the side.
	var push := 0.0 if vault or hands.size() < 2 else smoothstep(0.22, 0.36, share) * (1.0 - smoothstep(0.5, 0.64, share))
	if push > 0.001 and not -1 in _bones[1]:
		var foot := world * skeleton.get_bone_global_pose(_bones[1][2])
		var hips := (world * skeleton.get_bone_global_pose(_pelvis)).origin
		var step := (climb.edge as Vector3) + right * 0.14 - inward * 0.16
		step.y = minf(hips.y - 0.5, float(climb.top) - 0.25)
		foot.origin = foot.origin.lerp(step, push)
		_solve_leg(skeleton, _bones[1], into * foot, into.basis * (inward * 0.6 + right * 0.6 + Vector3.UP * 0.4))


func _solve_leg(skeleton: Skeleton3D, leg: Array, goal: Transform3D, ahead: Vector3) -> void:
	var hip_pose := skeleton.get_bone_global_pose(leg[0])
	var knee := skeleton.get_bone_global_pose(leg[1])
	var ankle := skeleton.get_bone_global_pose(leg[2])
	var a := hip_pose.origin.distance_to(knee.origin)
	var b := knee.origin.distance_to(ankle.origin)
	var way := goal.origin - hip_pose.origin
	var reach := clampf(way.length(), absf(a - b) + 0.02, (a + b) * 0.998)
	if way.length() < 0.001:
		return
	way = way.normalized()
	var bend := knee.origin - (hip_pose.origin + ankle.origin) * 0.5
	# A straight leg has no side of its own.
	bend = bend + ahead * 0.03
	bend -= way * bend.dot(way)
	if bend.length() < 0.0001:
		return
	var along := (a * a - b * b + reach * reach) / (2.0 * reach)
	var bent := hip_pose.origin + way * along + bend.normalized() * sqrt(maxf(0.0, a * a - along * along))
	var end := hip_pose.origin + way * reach
	var upper := Quaternion((knee.origin - hip_pose.origin).normalized(), (bent - hip_pose.origin).normalized())
	var lower := Quaternion((ankle.origin - knee.origin).normalized(), (end - bent).normalized())
	skeleton.set_bone_global_pose(leg[0], Transform3D(Basis(upper) * hip_pose.basis, hip_pose.origin))
	skeleton.set_bone_global_pose(leg[1], Transform3D(Basis(lower) * knee.basis, bent))
	skeleton.set_bone_global_pose(leg[2], Transform3D(goal.basis, end))
