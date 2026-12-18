extends RefCounted

const BG := Color(0.07, 0.08, 0.10, 0.96)
const BORDER := Color(0.38, 0.34, 0.26, 1)
const TEXT := Color(0.90, 0.88, 0.82, 1)
const MUTED := Color(0.68, 0.66, 0.60, 1)
const ACCENT := Color(0.82, 0.66, 0.32, 1)
const BUTTON := Color(0.16, 0.17, 0.19, 1)
const BUTTON_HOVER := Color(0.24, 0.22, 0.18, 1)
const SELECT := Color(0.95, 0.82, 0.38, 1)
const HOVER := Color(0.55, 0.62, 0.70, 0.9)


static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BG
	style.border_color = BORDER
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	return style


static func button_style(hover: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BUTTON_HOVER if hover else BUTTON
	style.border_color = BORDER
	style.set_border_width_all(1)
	style.set_content_margin_all(4)
	return style


static func apply_label(label: Label, size: int, color: Color = TEXT) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)


static func apply_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", button_style(false))
	button.add_theme_stylebox_override("hover", button_style(true))
	button.add_theme_stylebox_override("pressed", button_style(true))
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_font_size_override("font_size", 12)


static func screen_to_canvas(view: Vector2, screen_size: Vector2) -> Vector2:
	var window := Vector2(DisplayServer.window_get_size())
	var scale := Vector2(
		window.x / maxf(1.0, view.x),
		window.y / maxf(1.0, view.y)
	)
	return Vector2(screen_size.x / maxf(0.01, scale.x), screen_size.y / maxf(0.01, scale.y))


static func fit_root(root: Control) -> Vector2:
	var rect := root.get_viewport().get_visible_rect()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return rect.size


static func place_window(window: Control, view: Vector2, screen_size: Vector2, canvas_floor: Vector2, bias_x: float) -> Vector2:
	var wanted := screen_to_canvas(view, screen_size)
	wanted.x = maxf(wanted.x, canvas_floor.x)
	wanted.y = maxf(wanted.y, canvas_floor.y)
	var size := Vector2(
		minf(wanted.x, maxf(1.0, view.x - 16.0)),
		minf(wanted.y, maxf(1.0, view.y - 16.0))
	)
	if view.x < canvas_floor.x + 24.0 or view.y < canvas_floor.y + 24.0:
		size = Vector2(maxf(1.0, view.x - 12.0), maxf(1.0, view.y - 12.0))
	window.set_anchors_preset(Control.PRESET_TOP_LEFT)
	window.custom_minimum_size = Vector2.ZERO
	window.size = size
	window.position = Vector2(
		clampf((view.x - size.x) * bias_x, 6.0, maxf(6.0, view.x - size.x - 6.0)),
		clampf((view.y - size.y) * 0.5, 6.0, maxf(6.0, view.y - size.y - 6.0))
	)
	return size


static func apply_progress(bar: ProgressBar) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.13, 0.15, 1)
	bg.set_border_width_all(1)
	bg.border_color = BORDER
	var fill := StyleBoxFlat.new()
	fill.bg_color = ACCENT
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
