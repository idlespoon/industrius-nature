extends RefCounted

const BG := Color(0.06, 0.07, 0.09, 0.96)
const BORDER := Color(0.42, 0.46, 0.50, 1)
const TEXT := Color(0.92, 0.93, 0.90, 1)
const MUTED := Color(0.66, 0.70, 0.72, 1)
const ACCENT := Color(0.86, 0.68, 0.28, 1)
const CYAN := Color(0.36, 0.78, 0.82, 1)
const BUTTON := Color(0.12, 0.14, 0.16, 1)
const BUTTON_HOVER := Color(0.18, 0.22, 0.24, 1)
const SELECT := Color(0.86, 0.68, 0.28, 1)
const HOVER := Color(0.36, 0.78, 0.82, 0.9)
const DANGER := Color(0.86, 0.32, 0.28, 1)
const OK := Color(0.42, 0.74, 0.46, 1)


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
	button.add_theme_stylebox_override("disabled", button_style(false))
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_disabled_color", MUTED)
	button.add_theme_font_size_override("font_size", 12)


static func apply_header(label: Label) -> void:
	apply_label(label, 16, ACCENT)


static func slot_style(selected: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.10, 0.12, 0.94)
	style.border_color = SELECT if selected else BORDER
	style.set_border_width_all(2 if selected else 1)
	style.set_content_margin_all(4)
	return style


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


static func apply_bar(bar: ProgressBar, fill_color: Color = ACCENT) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.10, 0.11, 0.13, 1)
	bg.border_color = BORDER
	bg.set_border_width_all(1)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	bar.show_percentage = false


static func transparent_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.set_content_margin_all(8)
	return style


static func glass_panel_style(alpha: float = 0.42) -> StyleBoxFlat:
	var style := panel_style()
	style.bg_color = Color(0.05, 0.06, 0.08, clampf(alpha, 0.12, 0.92))
	style.border_color = Color(0.55, 0.62, 0.66, 0.55)
	style.set_border_width_all(1)
	return style


static func tooltip_style() -> StyleBoxFlat:
	var style := panel_style()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.98)
	style.border_color = CYAN
	style.set_content_margin_all(6)
	return style


static func notification_style() -> StyleBoxFlat:
	var style := panel_style()
	style.border_color = ACCENT
	style.set_content_margin_all(8)
	return style


static func scrollbar_style(grabbed: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.18, 0.20, 1) if grabbed else Color(0.11, 0.12, 0.14, 1)
	style.border_color = CYAN if grabbed else BORDER
	style.set_border_width_all(1)
	style.set_content_margin_all(2)
	return style


static func apply_dropdown(button: OptionButton) -> void:
	apply_button(button)
	button.add_theme_stylebox_override("hover", button_style(true))
	button.add_theme_color_override("font_hover_color", TEXT)
	button.add_theme_color_override("font_pressed_color", TEXT)


static func apply_line_edit(edit: LineEdit) -> void:
	var style := button_style(false)
	style.bg_color = Color(0.08, 0.09, 0.11, 1)
	edit.add_theme_stylebox_override("normal", style)
	edit.add_theme_stylebox_override("focus", button_style(true))
	edit.add_theme_color_override("font_color", TEXT)
	edit.add_theme_color_override("font_placeholder_color", MUTED)
	edit.add_theme_font_size_override("font_size", 13)


static func apply_scroll(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	if bar:
		bar.add_theme_stylebox_override("scroll", scrollbar_style(false))
		bar.add_theme_stylebox_override("grabber", scrollbar_style(false))
		bar.add_theme_stylebox_override("grabber_highlight", scrollbar_style(true))
		bar.add_theme_stylebox_override("grabber_pressed", scrollbar_style(true))


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.set_stylebox("panel", "PanelContainer", panel_style())
	theme.set_stylebox("normal", "Button", button_style(false))
	theme.set_stylebox("hover", "Button", button_style(true))
	theme.set_stylebox("pressed", "Button", button_style(true))
	theme.set_stylebox("disabled", "Button", button_style(false))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_font_size("font_size", "Button", 12)
	theme.set_stylebox("panel", "TooltipPanel", tooltip_style())
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_font_size("font_size", "TooltipLabel", 12)
	theme.set_stylebox("background", "ProgressBar", scrollbar_style(false))
	theme.set_stylebox("fill", "ProgressBar", button_style(true))
	theme.set_stylebox("scroll", "VScrollBar", scrollbar_style(false))
	theme.set_stylebox("grabber", "VScrollBar", scrollbar_style(false))
	theme.set_stylebox("grabber_highlight", "VScrollBar", scrollbar_style(true))
	theme.set_stylebox("grabber_pressed", "VScrollBar", scrollbar_style(true))
	theme.set_stylebox("normal", "LineEdit", button_style(false))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_font_size("font_size", "LineEdit", 13)
	theme.set_color("font_color", "Label", TEXT)
	return theme


static func apply_to(node: Control) -> void:
	if node == null:
		return
	node.theme = make_theme()
