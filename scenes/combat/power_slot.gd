extends Control

## One class power on the HUD, with its key and a cooldown sweep.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Glyphs = preload("res://scenes/combat/power_glyphs.gd")
const Keys = preload("res://game/keys.gd")
const SIZE := 58.0

var action := "power_1"
var _power := {}
var _left := 0.0
var _ready_now := true
var _color := Color.WHITE
var _seen := []


func _ready() -> void:
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_power(power: Dictionary, left: float, affordable: bool, color: Color) -> void:
	var now := [power.get("id", ""), snappedf(left, 0.05), affordable]
	if now == _seen:
		return
	_seen = now
	_power = power
	_left = left
	_ready_now = affordable and left <= 0.0
	_color = color
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		queue_redraw()


func _draw() -> void:
	if _power.is_empty():
		return
	var center := Vector2.ONE * SIZE * 0.5
	var tint := _color if _ready_now else Color(0.45, 0.48, 0.52)
	draw_circle(center, SIZE * 0.48, Color(0.03, 0.045, 0.06, 0.78))
	draw_arc(center, SIZE * 0.47, 0.0, TAU, 48, Color(tint, 0.9 if _ready_now else 0.4), 2.0, true)
	Glyphs.paint(self, str(_power.id), center, SIZE * 0.27, tint)
	if _left > 0.0:
		var share := clampf(_left / float(_power.cool), 0.0, 1.0)
		var points := PackedVector2Array([center])
		for i in 33:
			var a := -PI * 0.5 + TAU * share * i / 32.0
			points.append(center + Vector2(cos(a), sin(a)) * SIZE * 0.46)
		if share > 0.01:
			draw_colored_polygon(points, Color(0, 0, 0, 0.6))
		var font := get_theme_default_font()
		draw_string(font, center + Vector2(-20, 7), str(ceili(_left)), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, UiTheme.TEXT)
	var small := get_theme_default_font()
	var key := Keys.name_of(action)
	var wide := maxf(19.0, small.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10.0)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.05, 0.07, 0.09, 0.95)
	plate.set_corner_radius_all(9)
	# A long name such as Right mouse stays in the middle under its power.
	var left := SIZE + 1.5 - wide if wide < SIZE else (SIZE - wide) * 0.5
	draw_style_box(plate, Rect2(left, SIZE - 17.5, wide, 19))
	draw_string(small, Vector2(left, SIZE - 3), key, HORIZONTAL_ALIGNMENT_CENTER, wide, 12, UiTheme.TEXT)
