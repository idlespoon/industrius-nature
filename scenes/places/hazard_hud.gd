extends CanvasLayer

## A small bar under the top of the screen: how much heat, cold or bad air the suit has taken.

const Hazards = preload("res://game/hazards.gd")
const COLORS := {"heat": Color(1.0, 0.5, 0.2), "cold": Color(0.5, 0.85, 1.0), "toxic": Color(0.7, 1.0, 0.3)}

var _amount := 0.0
var _shown := 0.0
var _kind := "heat"
var _outside := false
var _draw_on: Control


func _ready() -> void:
	layer = 4
	_draw_on = Control.new()
	_draw_on.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw_on.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_on.draw.connect(_paint)
	add_child(_draw_on)


func show_strain(amount: float, kind: String) -> void:
	if amount >= 0.6 and _amount < 0.6 or amount >= 1.0 and _amount < 1.0:
		AudioHooks.play("ui_error")
	_amount = amount
	_outside = not kind.is_empty()
	if _outside:
		_kind = kind


func _process(delta: float) -> void:
	_shown = lerpf(_shown, _amount, 1.0 - exp(-3.0 * delta))
	visible = _shown > 0.01
	if visible:
		_draw_on.queue_redraw()


func _paint() -> void:
	var color: Color = COLORS[_kind]
	var wide := 260.0
	var at := Vector2(_draw_on.size.x * 0.5 - wide * 0.5, _draw_on.size.y * 0.72) # messages, the next stop and names of places are at the top
	var beat := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	var text: String = Hazards.WORDS[_kind]
	if not _outside:
		text = "SUIT RECOVERING"
	elif _amount >= 1.0:
		text += "  -  YOU ARE BEING HURT. FIND SHELTER"
	elif _amount >= 0.6:
		text += "  -  SUIT FAILING. FIND SHELTER"
	var font := ThemeDB.fallback_font
	_draw_on.draw_string(font, at + Vector2(-140, -7) + Vector2.ONE, text, HORIZONTAL_ALIGNMENT_CENTER, wide + 280, 14, Color(0, 0, 0, 0.7))
	_draw_on.draw_string(font, at + Vector2(-140, -7), text, HORIZONTAL_ALIGNMENT_CENTER, wide + 280, 14, Color(color, beat if _amount >= 0.6 and _outside else 1.0))
	_draw_on.draw_rect(Rect2(at, Vector2(wide, 7)), Color(0, 0, 0, 0.55))
	_draw_on.draw_rect(Rect2(at, Vector2(wide * _shown, 7)), color)
	if _amount > 0.6 and _outside: # the edges of the screen
		var strong := (_amount - 0.6) * 0.5 * beat
		for i in 6:
			_draw_on.draw_rect(Rect2(Vector2.ONE * i * 7.0, _draw_on.size - Vector2.ONE * i * 14.0), Color(color, strong * (1.0 - i / 6.0)), false, 7.0)
