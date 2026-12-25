extends CanvasLayer

## Time, gates left and the way to the next gate during a race, and the result after it.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")

var _course: Node3D
var _next := 1
var _started := 0
var _clock := Label.new()
var _line := Label.new()
var _done := false


func _ready() -> void:
	layer = 16
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 64
	add_child(box)
	UiTheme.apply_label(_clock, 28)
	UiTheme.apply_label(_line, 14, UiTheme.CYAN)
	for label: Label in [_clock, _line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override("outline_size", 5)
		box.add_child(label)


func follow(course: Node3D, next: int, seconds: float) -> void:
	_course = course
	_next = next
	_done = false
	_started = Time.get_ticks_msec() - roundi(seconds * 1000.0)


func finish(title: String, seconds: float, medal: String, best: float, record: float, holder: String, pay: Array) -> void:
	_done = true
	_clock.text = "%s   %s" % [clock(seconds), medal.to_upper() if not medal.is_empty() else "finished"]
	_line.text = "%s\nYour best %s   Record %s%s\n+%d XP   +%d credits" % [title, clock(best), clock(record), " by " + holder if not holder.is_empty() else "", int(pay[0]), int(pay[1])]
	get_tree().create_timer(7.0).timeout.connect(func() -> void:
		if _done:
			queue_free()
	)


static func clock(seconds: float) -> String:
	return "%d:%04.1f" % [int(seconds) / 60, fmod(seconds, 60.0)]


func _process(_delta: float) -> void:
	if _done or not is_instance_valid(_course):
		return
	_clock.text = clock((Time.get_ticks_msec() - _started) / 1000.0)
	var goal: Vector3 = _course.next_gate()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var local := camera.global_transform.affine_inverse() * goal
	var turn := atan2(local.x, -local.z)
	var arrow := "<<  " if turn < -0.6 else ("<  " if turn < -0.2 else "")
	var tail := "  >>" if turn > 0.6 else ("  >" if turn > 0.2 else "")
	_line.text = "%sGate %d of %d   %d m%s" % [arrow, _next, _course.gates.size() - 1, roundi(camera.global_position.distance_to(goal)), tail]
