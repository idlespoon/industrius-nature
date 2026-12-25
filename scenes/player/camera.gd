extends Node3D

@export var sensitivity := 0.0025
@export var min_pitch := -0.6
@export var max_pitch := 0.4
## Moves the view past the shoulder so the crosshair is not on the player's back.
@export var shoulder_offset := 0.55
@export var shoulder_rise := 0.25

const CombatRays = preload("res://game/combat_rays.gd")
const AIM_DISTANCE := 100.0
const WALL_MARGIN := 0.15

var pitch := -0.2
var _side_frame := false
## Slows the view while a scope is up.
var look_scale := 1.0

@onready var _arm: SpringArm3D = $SpringArm3D


func _ready() -> void:
	_arm.rotation.x = pitch
	var player := get_parent()
	if not player.is_local_owner():
		set_process_unhandled_input(false)
		return
	_arm.add_excluded_object(player.get_rid())
	if DisplayServer.get_name() == "headless":
		set_process_unhandled_input(false)
		return
	$SpringArm3D/Camera3D.current = true
	$SpringArm3D/Camera3D.v_offset = shoulder_rise
	if Session.ui_capture_dir.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		var player := get_parent()
		if player != null and player.has_method("handle_cancel") and player.handle_cancel():
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("free_cursor"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
		return
	# Recapture on RMB so LMB stays free for attack once looking.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var look := sensitivity * Session.mouse_sensitivity * look_scale
		rotate_y(-event.relative.x * look)
		pitch = clampf(pitch - event.relative.y * look, min_pitch, max_pitch)
		_arm.rotation.x = pitch


func yaw() -> float:
	return rotation.y


func set_side_frame(enabled: bool) -> void:
	_side_frame = enabled


func _physics_process(_delta: float) -> void:
	var camera := get_node_or_null("SpringArm3D/Camera3D") as Camera3D
	if camera == null or not camera.current:
		return
	camera.h_offset = 2.9 if _side_frame else _clear_shoulder(camera)


## The spring arm only protects the centre line, so shorten the offset beside a wall.
func _clear_shoulder(camera: Camera3D) -> float:
	var from := camera.global_position
	var side := camera.global_basis.x
	var query := PhysicsRayQueryParameters3D.create(
		from, from + side * (shoulder_offset + WALL_MARGIN), CombatRays.WORLD_MASK
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return shoulder_offset
	return maxf(0.0, from.distance_to(hit.position) - WALL_MARGIN)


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
	return end if hit.is_empty() else hit.position
