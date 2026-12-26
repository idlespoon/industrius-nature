extends Control

## The name of the game, drawn: the O is a ring in the dark with one lit doorway in it, a homestead in the void.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const RING := Color(0.45, 0.86, 1.0)
const LAMP := Color(1.0, 0.72, 0.32)

var size_px := 50
var color := Color.WHITE
var gap := 5.0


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
				_door(Vector2(at + tall * 0.5, base - tall * 0.5), tall * 0.5)
			at += tall + gap
			continue
		if paint:
			draw_string(font, Vector2(at, base), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
		at += font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x + gap
	return at - gap


func _door(middle: Vector2, radius: float) -> void:
	var line := maxf(1.5, size_px * 0.075)
	draw_circle(middle, radius * 1.02, Color(RING, 0.07), true, -1.0, true)
	draw_arc(middle, radius - line * 0.5, 0.0, TAU, 48, RING, line, true)
	var wide := radius * 0.36
	var foot := middle.y + radius * 0.5
	draw_rect(Rect2(middle.x - wide, middle.y - radius * 0.16, wide * 2.0, foot - middle.y + radius * 0.16), Color(LAMP, 0.16))
	draw_colored_polygon(PackedVector2Array([Vector2(middle.x - wide * 0.55, foot), Vector2(middle.x - wide * 0.55, middle.y - radius * 0.1),
		Vector2(middle.x, middle.y - radius * 0.46), Vector2(middle.x + wide * 0.55, middle.y - radius * 0.1), Vector2(middle.x + wide * 0.55, foot)]), LAMP)
