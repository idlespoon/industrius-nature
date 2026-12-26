extends Control

## The name of the game, drawn: the O is a ring in the dark with a lit house in it, a homestead in the void.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const RING := Color(0.45, 0.86, 1.0)
## The house with its open door, in a field of 100 by 100 that the ring touches on all sides.
const HOUSE := "<path d='M50 23 L77 47 H69 V71 H58 V54 H42 V71 H31 V47 H23 Z' fill='#ffb852' stroke='#ffb852' stroke-width='3' stroke-linejoin='round'/>"

var size_px := 50
var color := Color.WHITE
var gap := 5.0
var _house: Texture2D


static func make(height: int, tone := Color.WHITE) -> Control:
	var mark: Control = load("res://scenes/ui/title_mark.gd").new()
	mark.size_px = height
	mark.color = tone
	mark.gap = height * 0.1
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.tooltip_text = BuildInfo.PRODUCT
	mark.custom_minimum_size = Vector2(mark._run(false), height * 1.05)
	return mark


func _draw() -> void:
	_run(true)


## Goes through the letters, draws them if asked, and returns how wide they are together.
func _run(paint: bool) -> float:
	var font := UiTheme.title_font()
	var tall := size_px * 0.72
	var base := size_px * 0.9
	var at := 0.0
	for letter in BuildInfo.PRODUCT.to_upper():
		if letter == "O":
			if paint:
				_home(Vector2(at + tall * 0.5, base - tall * 0.5), tall * 0.5)
			at += tall + gap
			continue
		if paint:
			draw_string(font, Vector2(at, base), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
		at += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + gap
	return at - gap


func _home(middle: Vector2, radius: float) -> void:
	var line := maxf(1.5, size_px * 0.075)
	draw_circle(middle, radius - line * 0.5, Color(RING, 0.07), true, -1.0, true)
	draw_arc(middle, radius - line * 0.5, 0.0, TAU, 64, RING, line, true)
	# Drawn from its shape at the size it is shown, so its slanted roof stays smooth.
	var wide := ceili(radius * 2.0)
	if _house == null:
		_house = DPITexture.create_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 100 100'>%s</svg>" % [wide, wide, HOUSE])
	draw_texture_rect(_house, Rect2(middle - Vector2.ONE * wide * 0.5, Vector2.ONE * wide), false)
