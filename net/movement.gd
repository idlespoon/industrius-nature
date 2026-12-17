extends RefCounted

const WALK_SPEED := 5.0
const SPRINT_SPEED := 8.0
const ACCEL := 24.0
const JUMP_SPEED := 4.8
const GRAVITY := 19.6
const MAX_DELTA := 0.05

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
	delta: float
) -> Dictionary:
	var dt := 0.0 if not is_finite(delta) else clampf(delta, 0.0, MAX_DELTA)
	var safe_yaw := 0.0 if not is_finite(yaw) else wrapf(yaw, -PI, PI)
	var clamped := clamp_wish(wish.x, wish.y)
	var direction := Basis(Vector3.UP, safe_yaw) * Vector3(clamped.x, 0.0, clamped.y)
	var max_speed := SPRINT_SPEED if sprint else WALK_SPEED
	var desired := direction * max_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	if not horizontal.is_finite():
		horizontal = Vector3.ZERO
	horizontal = horizontal.move_toward(desired, ACCEL * dt)
	var horizontal_length := Vector2(horizontal.x, horizontal.z).length()
	if horizontal_length > max_speed:
		horizontal *= max_speed / horizontal_length
	var vertical := velocity.y
	if not is_finite(vertical):
		vertical = 0.0
	if grounded:
		vertical = JUMP_SPEED if jump else -1.0
	else:
		vertical = maxf(vertical - GRAVITY * dt, -40.0)
	var speed := Vector2(horizontal.x, horizontal.z).length()
	var locomotion := 0
	if not grounded:
		locomotion = 2
	elif speed > 0.3 and sprint:
		locomotion = 3
	elif speed > 0.3:
		locomotion = 1
	return {
		"velocity": Vector3(horizontal.x, vertical, horizontal.z),
		"yaw": safe_yaw,
		"locomotion": locomotion,
	}
