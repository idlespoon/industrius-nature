extends Node3D

@export var sensitivity := 0.0025
@export var min_pitch := -0.6
@export var max_pitch := 0.4

var pitch := -0.2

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
		var look := sensitivity * Session.mouse_sensitivity
		rotate_y(-event.relative.x * look)
		pitch = clampf(pitch - event.relative.y * look, min_pitch, max_pitch)
		_arm.rotation.x = pitch


func yaw() -> float:
	return rotation.y


func set_side_frame(enabled: bool) -> void:
	var camera := get_node_or_null("SpringArm3D/Camera3D") as Camera3D
	if camera == null:
		return
	camera.h_offset = 2.9 if enabled else 0.0
