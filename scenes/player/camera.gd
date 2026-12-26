extends Node3D

@export var sensitivity := 0.0025
@export var min_pitch := -0.6
@export var max_pitch := 0.4
## Moves the view past the shoulder so the crosshair is not on the player's back.
@export var shoulder_offset := 0.55
@export var shoulder_rise := 0.25

const CombatRays = preload("res://game/combat_rays.gd")
const AIM_DISTANCE := 100.0
## The camera stays this far from everything solid.
const BALL := 0.2
const SIDE_FRAME := 2.9
const EASE_OUT := 7.0

var pitch := -0.2
var _side_frame := false
## Slows the view while a scope is up.
var look_scale := 1.0
## True while the camera is so close that the player's own body must not be drawn.
var too_close := false
## While the view stays on an enemy, the mouse only collects a push to the side.
var locked := false
var lock_drag := 0.0
var _ball := SphereShape3D.new()
var _side := 0.0
var _rise := 0.0
var _back := 0.0

@onready var _arm: SpringArm3D = $SpringArm3D


func _ready() -> void:
	_arm.rotation.x = pitch
	# The arm only tells the length that is wanted; place_view does the rest.
	_arm.set_physics_process_internal(false)
	var player := get_parent()
	if not player.is_local_owner():
		set_process(false)
		set_process_unhandled_input(false)
		return
	if DisplayServer.get_name() == "headless" and not OS.has_environment("PLAY_WITHOUT_WINDOW"):
		set_process_unhandled_input(false)
		return
	$SpringArm3D/Camera3D.current = true
	if Session.ui_capture_dir.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var player := get_parent()
		if player != null and player.has_method("handle_cancel") and player.handle_cancel():
			get_viewport().set_input_as_handled()
			return
	# Recapture on RMB so LMB stays free for attack once looking.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if locked:
			lock_drag += event.relative.x
			return
		var look := sensitivity * Session.mouse_sensitivity * look_scale * (Session.aim_sensitivity if look_scale < 0.999 else 1.0)
		rotate_y(-event.relative.x * look)
		pitch = clampf(pitch - event.relative.y * look * (-1.0 if Session.invert_look else 1.0), min_pitch, max_pitch)
		_arm.rotation.x = pitch


## Where the view starts. The camera shows the world from beside its own place.
func eye() -> Vector3:
	var camera := $SpringArm3D/Camera3D as Camera3D
	return camera.global_position + camera.global_basis.x * camera.h_offset + camera.global_basis.y * camera.v_offset


## Turns the view so that a place comes to the middle of the screen.
func look_towards(at: Vector3, delta: float) -> void:
	var from := eye()
	var flat := Vector2(at.x - from.x, at.z - from.z)
	var near := Vector2(at.x - global_position.x, at.z - global_position.z)
	if near.length() < 1.6:
		# So close that the view past the shoulder would swing around.
		flat = near
	if flat.length() < 0.2:
		return
	var ease := 1.0 - exp(-9.0 * delta)
	rotation.y = lerp_angle(rotation.y, atan2(-flat.x, -flat.y), ease)
	# Seen a little from above, so that the ground between both stays in view.
	pitch = clampf(lerpf(pitch, atan2(at.y - from.y, flat.length()), ease), min_pitch, max_pitch)
	_arm.rotation.x = pitch


func yaw() -> float:
	return rotation.y


func set_side_frame(enabled: bool) -> void:
	_side_frame = enabled


func _process(delta: float) -> void:
	place_view(delta)


## Puts the camera where nothing solid is between it and the player, and a little away from everything. A ball
## goes from the player to the shoulder, up, and then back, so what is shown can never be inside the ground.
func place_view(delta: float) -> void:
	var camera := $SpringArm3D/Camera3D as Camera3D
	var turn := _arm.global_basis.orthonormalized()
	var from := global_position
	var ease_out := 1.0 - exp(-EASE_OUT * delta)
	var room := _reach(from, turn.x * (SIDE_FRAME if _side_frame else shoulder_offset))
	_side = minf(room, lerpf(_side, room, ease_out))
	var at := from + turn.x * _side
	_rise = _reach(at, turn.y * shoulder_rise)
	at += turn.y * _rise
	room = _reach(at, turn.z * _arm.spring_length)
	_back = minf(room, lerpf(_back, room, ease_out))
	# The way round the shoulder can be free while a sharp edge still stands in the straight line.
	for _i in 3:
		if not _blocked(from, at + turn.z * _back):
			break
		_back *= 0.6
	camera.position = Vector3(0, 0, _back)
	camera.h_offset = _side
	camera.v_offset = _rise
	# Right behind the head there is nothing to see but the head.
	at += turn.z * _back
	var body := (get_parent() as Node3D).global_position
	var axis := Vector3(body.x, clampf(at.y, body.y + 0.3, body.y + 1.7), body.z)
	too_close = at.distance_to(axis) < (0.75 if too_close else 0.65)


func _blocked(from: Vector3, to: Vector3) -> bool:
	var player := get_parent() as CollisionObject3D
	var skip: Array[RID] = [player.get_rid()]
	var ride: Variant = player.get("riding")
	if is_instance_valid(ride) and ride is CollisionObject3D:
		skip.append(ride.get_rid())
	return not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, CombatRays.WORLD_MASK, skip)).is_empty()


## How far a ball gets along a line before it touches something.
func _reach(from: Vector3, along: Vector3) -> float:
	var length := along.length()
	if length < 0.001:
		return 0.0
	var player := get_parent() as CollisionObject3D
	var skip: Array[RID] = [player.get_rid()]
	var ride: Variant = player.get("riding")
	if is_instance_valid(ride) and ride is CollisionObject3D:
		skip.append(ride.get_rid())
	var space := get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(from, from + along * (1.0 + BALL / length), CombatRays.WORLD_MASK, skip)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty() and (hit.position as Vector3).is_finite():
		length = clampf(from.distance_to(hit.position) - BALL, 0.0, length)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = CombatRays.WORLD_MASK
	query.exclude = skip
	query.shape = _ball
	query.motion = along
	# Low against a slope there may be no room for the whole ball.
	for size: float in [BALL, BALL * 0.5]:
		_ball.radius = size
		query.transform = Transform3D(Basis.IDENTITY, from)
		var safe := space.cast_motion(query)
		if safe.is_empty() or safe[0] > 0.0 or size < BALL:
			return minf(length, along.length() * (safe[0] if not safe.is_empty() else 1.0))
	return 0.0


## First thing under the screen centre that lies beyond the muzzle.
func aim_point(muzzle: Vector3, player: CollisionObject3D) -> Vector3:
	var camera := $SpringArm3D/Camera3D as Camera3D
	var center := camera.get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(center)
	var dir := camera.project_ray_normal(center)
	var start := origin + dir * maxf(0.0, (muzzle - origin).dot(dir))
	var end := start + dir * AIM_DISTANCE
	var query := PhysicsRayQueryParameters3D.create(start, end, CombatRays.WORLD_MASK | CombatRays.BODY_MASK)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# Where the ground has holes, the terrain can answer with a point that is not a number.
	return end if hit.is_empty() or not (hit.position as Vector3).is_finite() else hit.position
