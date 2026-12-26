extends RefCounted

## A calm walk. Holding the walking key and turning the mouse wheel sets it between the two limits below.
const WALK_SPEED := 2.0
const WALK_SLOWEST := 1.1
const WALK_FASTEST := 3.4
const JOG_SPEED := 5.0
const SPRINT_SPEED := 8.2
const CROUCH_SPEED := 2.5
const PRONE_SPEED := 1.3
const CLIMB_SPEED := 3.6
const GROUND_ACCEL := 32.0
const GROUND_DECEL := 42.0
const AIR_ACCEL := 12.0
const TURN_ACCEL := 48.0
## Ground acceleration from rest. Existing movement tests read this step size.
const ACCEL := GROUND_ACCEL
const JUMP_SPEED := 6.6
const JUMP_HOLD_SPEED := 10.4
const JUMP_HOLD_ACCEL := 8.0
const JUMP_CUT := 2.6
const GRAVITY := 22.0
const MAX_DELTA := 0.05
## The first metres of speed come at once, so a key answers immediately. What lies above them takes longer to build
## up and to lose. A player who aims or fights keeps the quick changes at every speed.
const EASY_SPEED := 2.6
const RUN_ACCEL := 15.0
const SPRINT_ACCEL := 7.5
const RUN_DECEL := 34.0
const SPRINT_DECEL := 21.0
const SPRINT_TURN := 26.0
## Uphill takes speed away, up to this share on the steepest ground that can be walked.
const UPHILL_COST := 0.38

## Set before a match to compare with the movement of earlier versions: OLD_MOVEMENT=1 on both sides.
static var weighty := not OS.has_environment("OLD_MOVEMENT")

const GAIT_WALK := 0
const GAIT_JOG := 1
const GAIT_SPRINT := 2

const STANCE_STAND := 0
const STANCE_CROUCH := 1
const STANCE_PRONE := 2

const LOCO_IDLE := 0
const LOCO_JOG := 1
const LOCO_AIR := 2
const LOCO_SPRINT := 3
const LOCO_WALK := 4
const LOCO_CROUCH := 5
const LOCO_PRONE := 6
const LOCO_CLIMB := 7
## Sitting in a vehicle or at a console, and swimming. Set by those systems, never by step().
const LOCO_SEAT := 8
const LOCO_SWIM := 9
## Wall climbing stays in Movement.step, but players do not request it until a full traversal is tested.
const CLIMB_ENABLED := false


static func allows_sender(sender_id: int, owner_peer_id: int) -> bool:
	return sender_id > 1 and sender_id == owner_peer_id


static func clamp_wish(x: float, y: float) -> Vector2:
	if not is_finite(x) or not is_finite(y):
		return Vector2.ZERO
	var wish := Vector2(x, y)
	if wish.length() > 1.0:
		return wish.normalized()
	return wish


static func step(
	velocity: Vector3,
	wish: Vector2,
	yaw: float,
	jump: bool,
	sprint: bool,
	grounded: bool,
	delta: float,
	gait: int = GAIT_JOG,
	stance: int = STANCE_STAND,
	jump_held: bool = false,
	climb: bool = false,
	speed_scale: float = 1.0,
	steady: bool = false
) -> Dictionary:
	var dt := 0.0 if not is_finite(delta) else clampf(delta, 0.0, MAX_DELTA)
	var safe_yaw := 0.0 if not is_finite(yaw) else wrapf(yaw, -PI, PI)
	var clamped := clamp_wish(wish.x, wish.y)
	var direction := Basis(Vector3.UP, safe_yaw) * Vector3(clamped.x, 0.0, clamped.y)
	var safe_gait := gait
	if sprint:
		safe_gait = GAIT_SPRINT
	var safe_stance := clampi(stance, STANCE_STAND, STANCE_PRONE)
	var max_speed := _speed_for(safe_gait, safe_stance) * (clampf(speed_scale, 0.1, 3.0) if is_finite(speed_scale) else 1.0)
	var desired := direction * max_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if not horizontal.is_finite():
		horizontal = Vector3.ZERO
	horizontal = horizontal.move_toward(desired, _accel_rate(horizontal, desired, grounded, steady or not weighty) * dt)
	var horizontal_length := Vector2(horizontal.x, horizontal.z).length()
	# Somebody who stops sprinting runs out of it. A faster push, such as the end of a dash, still ends at once.
	var runs_out := weighty and not steady and horizontal_length <= SPRINT_SPEED * maxf(speed_scale, 1.0) + 0.3
	if horizontal_length > max_speed and not runs_out:
		horizontal *= max_speed / horizontal_length
	var vertical := velocity.y
	if not is_finite(vertical):
		vertical = 0.0
	var climbing := climb and safe_stance == STANCE_STAND
	if climbing:
		vertical = CLIMB_SPEED if jump or jump_held or clamped.y < -0.1 else 0.0
		horizontal *= 0.35
	elif grounded:
		if jump and safe_stance == STANCE_STAND:
			vertical = JUMP_SPEED
		elif jump and safe_stance == STANCE_CROUCH:
			vertical = JUMP_SPEED * 0.55
		else:
			vertical = -1.0
	else:
		if jump_held and vertical > 0.0 and vertical < JUMP_HOLD_SPEED and safe_stance == STANCE_STAND:
			vertical = minf(JUMP_HOLD_SPEED, vertical + JUMP_HOLD_ACCEL * dt)
		elif not jump_held and vertical > JUMP_CUT:
			vertical = JUMP_CUT
		vertical = maxf(vertical - GRAVITY * dt, -40.0)
	var speed := Vector2(horizontal.x, horizontal.z).length()
	var locomotion := LOCO_IDLE
	if climbing:
		locomotion = LOCO_CLIMB
	elif not grounded:
		locomotion = LOCO_AIR
	elif safe_stance == STANCE_PRONE:
		locomotion = LOCO_PRONE
	elif safe_stance == STANCE_CROUCH:
		locomotion = LOCO_CROUCH
	elif speed > 0.3 and safe_gait == GAIT_SPRINT:
		locomotion = LOCO_SPRINT
	elif speed > 0.3 and safe_gait == GAIT_WALK:
		locomotion = LOCO_WALK
	elif speed > 0.3:
		locomotion = LOCO_JOG
	return {
		"velocity": Vector3(horizontal.x, vertical, horizontal.z),
		"yaw": safe_yaw,
		"locomotion": locomotion,
		"gait": safe_gait,
		"stance": safe_stance,
	}


static func _accel_rate(horizontal: Vector3, desired: Vector3, grounded: bool, steady: bool = true) -> float:
	if not grounded:
		return AIR_ACCEL
	var speed := horizontal.length()
	if desired.length() < 0.05:
		if steady or speed < EASY_SPEED:
			return GROUND_DECEL
		return RUN_DECEL if speed <= JOG_SPEED + 0.2 else SPRINT_DECEL
	if speed > 0.35 and horizontal.normalized().dot(desired.normalized()) < 0.55:
		return TURN_ACCEL if steady or speed <= JOG_SPEED + 0.2 else SPRINT_TURN
	if steady or speed < EASY_SPEED:
		return GROUND_ACCEL
	if desired.length() < speed:
		return RUN_ACCEL
	return RUN_ACCEL if speed < JOG_SPEED else SPRINT_ACCEL


## What walking on a slope leaves of the speed. The normal is the ground's, the direction is where the player goes.
static func slope_scale(normal: Vector3, direction: Vector3) -> float:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if not weighty or flat.length() < 0.05 or not normal.is_finite() or normal.y < 0.5:
		return 1.0
	# The rise for each metre forward.
	var rise := -normal.dot(flat.normalized()) / normal.y
	if rise > 0.12:
		return 1.0 - UPHILL_COST * clampf((rise - 0.12) / 0.88, 0.0, 1.0)
	return 1.0


static func _speed_for(gait: int, stance: int) -> float:
	if stance == STANCE_PRONE:
		return PRONE_SPEED
	if stance == STANCE_CROUCH:
		return CROUCH_SPEED
	if gait == GAIT_SPRINT:
		return SPRINT_SPEED
	if gait == GAIT_WALK:
		return WALK_FASTEST
	return JOG_SPEED
