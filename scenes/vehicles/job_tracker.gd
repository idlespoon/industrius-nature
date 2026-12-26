extends CanvasLayer

## The current vehicle job on screen, and a light column in the world at the next stop.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const RaceHud = preload("res://scenes/world/race_hud.gd")
const COLOR := Color(1.0, 0.72, 0.25)

var _job := {}
var _next := 0
var _ends := 0
var _over := false
var _title := Label.new()
var _line := Label.new()
var _beacon: Node3D
var _sign: Label3D


func _ready() -> void:
	layer = 15
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 82 # below the line about the next stop of a ship
	add_child(box)
	UiTheme.apply_label(_title, 16, COLOR)
	UiTheme.apply_label(_line, 14)
	for label: Label in [_title, _line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override("outline_size", 5)
		box.add_child(label)


func follow(job: Dictionary, next: int, seconds_left: float) -> void:
	_job = job
	_next = next
	_over = false
	_ends = Time.get_ticks_msec() + roundi(seconds_left * 1000.0)
	_title.text = str(job.title)
	_place_beacon((job.stops as Array)[next])


func finish(title: String, text: String) -> void:
	_over = true
	_title.text = title
	_line.text = text
	if is_instance_valid(_beacon):
		_beacon.queue_free()
	get_tree().create_timer(7.0).timeout.connect(func() -> void:
		if _over:
			queue_free()
	)


func _exit_tree() -> void:
	if is_instance_valid(_beacon):
		_beacon.queue_free()


## A job is under way, not just the way to a race.
func busy() -> bool:
	return not _over and not _job.is_empty() and str(_job.kind) != "race"


## What to do at a stop, by the kind of job.
func _task() -> String:
	var last: bool = _next == (_job.stops as Array).size() - 1
	match str(_job.kind):
		"freight", "airdrop":
			return "Load at the bay" if _next == 0 else "Deliver"
		"passenger":
			return "Drop off" if last else "Pick up"
		"buoys":
			return "Service the buoy"
		"race":
			return "Drive through the first gate"
	return "Take a sample"


func _place_beacon(at: Vector3) -> void:
	if is_instance_valid(_beacon):
		_beacon.queue_free()
	var scene := get_tree().current_scene
	if scene == null:
		return
	_beacon = Node3D.new()
	scene.add_child(_beacon)
	_beacon.global_position = at
	for size: Array in [[0.5, 90.0, 0.4], [11.0, 0.5, 0.22]]:
		var mesh := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = size[0]
		tube.bottom_radius = size[0]
		tube.height = size[1]
		tube.cap_top = false
		tube.cap_bottom = false
		mesh.mesh = tube
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.albedo_color = Color(COLOR, size[2])
		mesh.material_override = paint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.position.y = float(size[1]) * 0.5 - 0.3
		_beacon.add_child(mesh)
	_sign = Label3D.new()
	_sign.text = _task()
	_sign.font_size = 48
	_sign.pixel_size = 0.02
	_sign.outline_size = 12
	_sign.modulate = COLOR
	_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sign.position.y = 6.0
	_beacon.add_child(_sign)


func _process(_delta: float) -> void:
	if _over or _job.is_empty():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var goal: Vector3 = (_job.stops as Array)[_next]
	var local := camera.global_transform.affine_inverse() * goal
	var turn := atan2(local.x, -local.z)
	var arrow := "<<  " if turn < -0.6 else ("<  " if turn < -0.2 else "")
	var tail := "  >>" if turn > 0.6 else ("  >" if turn > 0.2 else "")
	var left := (_ends - Time.get_ticks_msec()) / 1000.0
	# The clock starts at the first stop.
	var clock := "" if _next == 0 else ("   %s for the bonus" % RaceHud.clock(left) if left > 0.0 else "   Late, no bonus")
	if str(_job.kind) == "race":
		_line.text = "%s%s   %d m%s" % [arrow, _task(), roundi(camera.global_position.distance_to(goal)), tail]
		return
	_line.text = "%s%s   %d of %d   %d m%s%s" % [arrow, _task(), _next + 1, (_job.stops as Array).size(), roundi(camera.global_position.distance_to(goal)), clock, tail]
