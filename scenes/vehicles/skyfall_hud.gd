extends CanvasLayer

## One line about what fell from the sky and the crates on board. It shows when something is new, and
## afterwards to people in a vehicle, near the wreck, or carrying crates.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const JobTracker = preload("res://scenes/vehicles/job_tracker.gd")
const COLOR := Color(1.0, 0.62, 0.3)
const NEWS_MSEC := 16000
const SAME_WORLD := 520.0

var _known := {} # terminal key -> {fall, lands_msec, news_until}
var _crates := 0
var _room := 0
var _paid_until := 0
var _title := Label.new()
var _line := Label.new()


func _ready() -> void:
	layer = 15
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 130 # below a job
	add_child(box)
	UiTheme.apply_label(_title, 16, COLOR)
	UiTheme.apply_label(_line, 14)
	for label: Label in [_title, _line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		label.add_theme_constant_override("outline_size", 5)
		box.add_child(label)


func news(key: String, fall: Dictionary, fresh: bool) -> void:
	var known: Dictionary = _known.get_or_add(key, {"news_until": 0})
	var landed: bool = float(fall.lands) <= 0.0 and float(known.get("fall", {}).get("lands", 0.0)) > 0.0
	known.fall = fall
	known.lands_msec = Time.get_ticks_msec() + roundi(float(fall.lands) * 1000.0)
	if fresh or landed:
		known.news_until = Time.get_ticks_msec() + NEWS_MSEC


func carry(crates: int, room: int) -> void:
	_crates = crates
	_room = room


func paid(crates: int, text: String) -> void:
	_crates = 0
	_title.text = "%d crate%s delivered" % [crates, "" if crates == 1 else "s"]
	_line.text = text
	_paid_until = Time.get_ticks_msec() + 7000


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _paid_until:
		visible = true
		return
	visible = false
	var me := Vehicles.player_of(multiplayer.get_unique_id())
	var camera := get_viewport().get_camera_3d()
	if me == null or camera == null:
		return
	var vehicle: Node3D = Vehicles.vehicle_of(multiplayer.get_unique_id())
	if vehicle != null and vehicle.is_wrecked():
		_crates = 0
	if _crates > 0 and (vehicle != null or _room == 1):
		visible = true
		_title.text = "Salvage: %d of %d crate%s" % [_crates, _room, "" if _room == 1 else "s"]
		var goal := _nearest_terminal(me.global_position)
		_line.text = _way(camera, goal, "Bring it to a vehicle terminal") if goal.is_finite() else "Bring it to a vehicle terminal"
	for key: String in _known:
		if not Vehicles.falls.falls.has(key):
			continue
		var fall: Dictionary = _known[key].fall
		var away := me.global_position.distance_to(fall.at)
		if away > SAME_WORLD or (_crates > 0 and (_crates >= _room or away > 40.0)):
			continue
		var coming := (int(_known[key].lands_msec) - now) / 1000.0
		if not (vehicle != null or away < 90.0 or now < int(_known[key].news_until)):
			continue
		visible = true
		var label := str(Vehicles.falls.KINDS[fall.kind].label)
		if coming > 0.0:
			_title.text = "%s coming down in %s" % [label, JobTracker.clock(coming)]
			_line.text = _way(camera, fall.at, "Take a vehicle with room for crates")
		else:
			_title.text = "%s wreck: %d crate%s left" % [label, int(fall.left), "" if int(fall.left) == 1 else "s"]
			var near := away < 22.0
			_line.text = "Stand still beside it to load%s" % ("   %d of %d aboard" % [_crates, _room] if _crates > 0 else "") if near else _way(camera, fall.at, "Salvage it before the raiders do")
		return


func _nearest_terminal(from: Vector3) -> Vector3:
	var best := Vector3.INF
	for terminal: Node3D in get_tree().get_nodes_in_group("vehicle_terminal"):
		if not best.is_finite() or from.distance_to(terminal.bay) < from.distance_to(best):
			best = terminal.bay
	return best


func _way(camera: Camera3D, goal: Vector3, what: String) -> String:
	var local := camera.global_transform.affine_inverse() * goal
	var turn := atan2(local.x, -local.z)
	var arrow := "<<  " if turn < -0.6 else ("<  " if turn < -0.2 else "")
	var tail := "  >>" if turn > 0.6 else ("  >" if turn > 0.2 else "")
	return "%s%s   %d m%s" % [arrow, what, roundi(camera.global_position.distance_to(goal)), tail]
