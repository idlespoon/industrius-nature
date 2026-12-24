extends Control

const GAP := 4.0
const ARM := 7.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var center := size * 0.5
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(center + dir * (GAP - 1.0), center + dir * (GAP + ARM + 1.0), Color(0, 0, 0, 0.55), 4.0)
		draw_line(center + dir * GAP, center + dir * (GAP + ARM), Color(1, 1, 1, 0.9), 2.0)
	draw_circle(center, 1.5, Color(1, 1, 1, 0.9))
