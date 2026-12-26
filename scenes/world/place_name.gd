extends Node3D

## Shows a place's name in large letters when your character comes near it. Drawn on that player's screen only.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const QUIET_MSEC := 120000

@export var title := "Somewhere"
@export var line := ""
@export var radius := 30.0

static var _busy_until := 0
var _inside := false
var _last := -QUIET_MSEC
var _wait := 0.0


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.4
	var me := Vehicles.player_of(multiplayer.get_unique_id())
	var here := me != null and me.global_position.distance_to(global_position) < radius
	var now := Time.get_ticks_msec()
	if here and not _inside and now - _last > QUIET_MSEC and now > _busy_until:
		_last = now
		_busy_until = now + 5000
		_announce()
		preload("res://scenes/quests/journal_hud.gd").title_until = now + 4900
		_inside = true
	elif not here:
		_inside = false


func _announce() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 14
	add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.offset_top = 150
	box.modulate.a = 0.0
	layer.add_child(box)
	for part: Array in [[title.to_upper(), 34, Color.WHITE], [line, 15, UiTheme.CYAN]]:
		var label := Label.new()
		label.text = part[0]
		UiTheme.apply_label(label, part[1], part[2])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		label.add_theme_constant_override("outline_size", 6)
		box.add_child(label)
	var tween := create_tween()
	tween.tween_property(box, "modulate:a", 1.0, 0.7)
	tween.tween_interval(3.2)
	tween.tween_property(box, "modulate:a", 0.0, 1.0)
	tween.tween_callback(layer.queue_free)
