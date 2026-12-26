extends RefCounted

## The look of every menu and the on-screen display: dark glass plates with cut corners, cyan lines,
## and amber for whatever is selected or needs attention.

const BG := Color(0.027, 0.047, 0.071, 0.95)
const BORDER := Color(0.20, 0.44, 0.52, 0.85)
const TEXT := Color(0.88, 0.95, 0.97, 1)
const MUTED := Color(0.56, 0.69, 0.75, 1)
const ACCENT := Color(1.0, 0.72, 0.30, 1)
const CYAN := Color(0.36, 0.86, 0.96, 1)
const BUTTON := Color(0.055, 0.115, 0.155, 0.96)
const BUTTON_HOVER := Color(0.08, 0.235, 0.29, 1)
const SELECT := Color(1.0, 0.72, 0.30, 1)
const HOVER := Color(0.36, 0.86, 0.96, 0.9)
const DANGER := Color(0.95, 0.33, 0.30, 1)
const OK := Color(0.42, 0.90, 0.62, 1)
const WELL := Color(0.03, 0.06, 0.085, 0.92)
## Condensed technical faces that come with the system, so no font file has to be shipped.
const FONT_NAMES := ["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Segoe UI", "Noto Sans", "sans-serif"]

static var _font: Font
static var _wide: Font


static func font() -> Font:
	if _font == null:
		var made := SystemFont.new()
		made.font_names = PackedStringArray(FONT_NAMES)
		made.font_weight = 500
		_font = made
	return _font


## Letter-spaced, for titles.
static func title_font() -> Font:
	if _wide == null:
		var made := FontVariation.new()
		made.base_font = font()
		made.spacing_glyph = 2
		made.variation_embolden = 0.3
		_wide = made
	return _wide


## Gives every control this look, including plain ones that no panel styled. Call once at startup.
static func install() -> void:
	if DisplayServer.get_name() == "headless":
		return
	ThemeDB.fallback_font = font()
	var base := ThemeDB.get_default_theme()
	base.default_font = font()
	base.merge_with(make_theme())


static func _flat(bg: Color, border: Color, margin: float, cut: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_content_margin_all(margin)
	# Two opposite corners are cut off, like a machined plate.
	style.corner_detail = 1
	style.corner_radius_top_left = cut
	style.corner_radius_bottom_right = cut
	return style


static func panel_style() -> StyleBoxFlat:
	return _flat(BG, BORDER, 8, 10)


static func button_style(hover: bool = false) -> StyleBoxFlat:
	var style := _flat(BUTTON_HOVER if hover else BUTTON, CYAN if hover else BORDER, 4, 6)
	style.border_width_left = 3
	style.content_margin_left = 9
	style.content_margin_right = 9
	return style


static func pressed_style() -> StyleBoxFlat:
	var style := button_style(true)
	style.bg_color = Color(0.10, 0.36, 0.43, 1)
	return style


static func disabled_style() -> StyleBoxFlat:
	var style := button_style(false)
	style.bg_color = Color(0.04, 0.06, 0.08, 0.7)
	style.border_color = Color(BORDER, 0.35)
	return style


static func primary_style(hover: bool = false) -> StyleBoxFlat:
	var style := button_style(true)
	style.bg_color = Color(0.13, 0.50, 0.60, 1) if hover else Color(0.07, 0.34, 0.42, 1)
	return style


static func apply_label(label: Label, size: int, color: Color = TEXT) -> void:
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)


static func apply_title(label: Label, size: int, color: Color = CYAN) -> void:
	apply_label(label, size, color)
	label.add_theme_font_override("font", title_font())


static func apply_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", button_style(false))
	button.add_theme_stylebox_override("hover", button_style(true))
	button.add_theme_stylebox_override("pressed", pressed_style())
	button.add_theme_stylebox_override("disabled", disabled_style())
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_color_override("font_disabled_color", Color(MUTED, 0.6))
	button.add_theme_font_size_override("font_size", 13)


## For the one button on a screen that should be pressed first.
static func apply_primary(button: Button) -> void:
	apply_button(button)
	button.add_theme_stylebox_override("normal", primary_style(false))
	button.add_theme_stylebox_override("hover", primary_style(true))
	button.add_theme_font_override("font", title_font())
	button.add_theme_font_size_override("font_size", 16)


## A line in a long menu: only text until the mouse is on it or its page is open.
static func apply_plain(button: Button, selected := false) -> void:
	apply_button(button)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color.WHITE if selected else Color(TEXT, 0.86))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var rest := StyleBoxFlat.new()
	rest.bg_color = Color(CYAN, 0.13 if selected else 0.0)
	rest.border_color = CYAN if selected else Color(CYAN, 0.22)
	rest.border_width_left = 3 if selected else 1
	rest.set_content_margin_all(4)
	rest.content_margin_left = 14
	var hover := rest.duplicate()
	hover.bg_color = Color(CYAN, 0.18)
	hover.border_color = CYAN
	hover.border_width_left = 3
	hover.content_margin_left = 18
	button.add_theme_stylebox_override("normal", rest)
	button.add_theme_stylebox_override("hover", hover)


## Shows which of a row of tabs is open.
static func mark_tab(button: Button, selected: bool) -> void:
	button.add_theme_stylebox_override("normal", primary_style(false) if selected else button_style(false))
	button.add_theme_color_override("font_color", TEXT if selected else MUTED)


static func apply_header(label: Label) -> void:
	apply_title(label, 16, ACCENT)


static func slot_style(selected: bool = false) -> StyleBoxFlat:
	var style := _flat(Color(0.17, 0.13, 0.06, 0.92) if selected else Color(0.035, 0.065, 0.09, 0.82), SELECT if selected else BORDER, 4, 7)
	style.set_border_width_all(2 if selected else 1)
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
	bar.add_theme_stylebox_override("background", _bar_style(WELL, BORDER))
	bar.add_theme_stylebox_override("fill", _bar_style(ACCENT, ACCENT))


static func apply_bar(bar: ProgressBar, fill_color: Color = ACCENT) -> void:
	bar.add_theme_stylebox_override("background", _bar_style(WELL, Color(fill_color, 0.45)))
	bar.add_theme_stylebox_override("fill", _bar_style(fill_color, fill_color.lightened(0.25)))
	bar.show_percentage = false


## Slanted ends.
static func _bar_style(color: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = edge
	style.set_border_width_all(1)
	style.skew = Vector2(0.35, 0)
	return style


## Wrapped text asks for too much height until it knows its width, and a panel keeps that height.
static func shrink(panel: Control) -> void:
	if panel.size.y > panel.get_combined_minimum_size().y + 1.0:
		panel.reset_size()


static func transparent_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.set_content_margin_all(8)
	return style


static func glass_panel_style(alpha: float = 0.42) -> StyleBoxFlat:
	return _flat(Color(0.02, 0.045, 0.07, clampf(alpha, 0.12, 0.92)), Color(CYAN, 0.42), 9, 10)


static func tooltip_style() -> StyleBoxFlat:
	return _flat(Color(0.03, 0.06, 0.09, 0.98), CYAN, 6, 6)


static func notification_style() -> StyleBoxFlat:
	var style := _flat(Color(BG, 0.88), ACCENT, 8, 9)
	style.border_width_left = 3
	return style


## A slim bar. The clear left border keeps it away from what it scrolls.
static func scrollbar_style(grabbed: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(CYAN, 0.75) if grabbed else Color(0.11, 0.20, 0.25, 0.9)
	style.border_color = Color(0, 0, 0, 0)
	style.border_width_left = 7
	style.content_margin_left = 7
	style.content_margin_right = 3
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


## A row of keys with what they do: [["{interact}", "open"], ["Wheel", "piece"]]. The one way to show a key.
static func key_row(parent: Node, pairs: Array, gap := 5) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	for pair: Array in pairs:
		for key: String in (pair[0] as String).split(" + "):
			key_cap(row, key)
		var word := Label.new()
		word.text = pair[1]
		apply_label(word, 12)
		row.add_child(word)
		word.custom_minimum_size.x = word.get_minimum_size().x + 8.0
	return row


static func key_cap(parent: Node, key: String, size := 11) -> Label:
	var cap := Label.new()
	cap.text = key
	apply_label(cap, size, CYAN)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.custom_minimum_size.x = size * 1.7
	var plate := button_style()
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(3)
	plate.set_content_margin_all(1)
	plate.content_margin_left = 5
	plate.content_margin_right = 5
	cap.add_theme_stylebox_override("normal", plate)
	parent.add_child(cap)
	return cap


static func _slider_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	return style


## Drawn at twice the size of the interface, so that they stay round on a large screen.
static func _svg(body: String, wide: int, tall: int) -> Texture2D:
	var picture := DPITexture.create_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d'>%s</svg>" % [wide, tall, body])
	return picture


static func _switch(on: bool, strong: float) -> Texture2D:
	return _svg("<g opacity='%.1f'><rect x='1' y='2' width='34' height='16' rx='8' fill='%s' stroke='%s'/><circle cx='%d' cy='10' r='5.5' fill='%s'/></g>" % [strong, "#2a8aa3" if on else "#1b2f38", "#5cdbf5" if on else "#4d6f7c", 27 if on else 9, "#ffffff" if on else "#8fa6b0"], 36, 20)


static func _knob(lit: bool) -> Texture2D:
	return _svg("<rect x='4' y='1' width='8' height='14' rx='2' fill='%s'/>" % ("#ffffff" if lit else "#5cdbf5"), 16, 16)


static func _entry_style(focus: bool) -> StyleBoxFlat:
	return _flat(Color(0.02, 0.045, 0.065, 1), CYAN if focus else BORDER, 5, 5)


static func apply_dropdown(button: OptionButton) -> void:
	apply_button(button)
	button.add_theme_color_override("font_hover_color", TEXT)
	button.add_theme_color_override("font_pressed_color", TEXT)


static func apply_line_edit(edit: LineEdit) -> void:
	edit.add_theme_stylebox_override("normal", _entry_style(false))
	edit.add_theme_stylebox_override("focus", _entry_style(true))
	edit.add_theme_color_override("font_color", TEXT)
	edit.add_theme_color_override("font_placeholder_color", MUTED)
	edit.add_theme_font_size_override("font_size", 14)


static func apply_scroll(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	if bar:
		bar.add_theme_stylebox_override("scroll", scrollbar_style(false))
		bar.add_theme_stylebox_override("grabber", scrollbar_style(true))
		bar.add_theme_stylebox_override("grabber_highlight", scrollbar_style(true))
		bar.add_theme_stylebox_override("grabber_pressed", scrollbar_style(true))


static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.set_stylebox("panel", "PanelContainer", panel_style())
	for type: String in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, button_style(false))
		theme.set_stylebox("hover", type, button_style(true))
		theme.set_stylebox("pressed", type, pressed_style())
		theme.set_stylebox("disabled", type, disabled_style())
		theme.set_stylebox("focus", type, StyleBoxEmpty.new())
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_hover_color", type, Color.WHITE)
		theme.set_color("font_disabled_color", type, Color(MUTED, 0.6))
		theme.set_font_size("font_size", type, 13)
	theme.set_stylebox("panel", "PopupMenu", tooltip_style())
	theme.set_stylebox("hover", "PopupMenu", pressed_style())
	theme.set_color("font_color", "PopupMenu", TEXT)
	theme.set_color("font_color", "CheckButton", TEXT)
	for state: Array in [["checked", true, 1.0], ["unchecked", false, 1.0], ["checked_disabled", true, 0.4], ["unchecked_disabled", false, 0.4]]:
		theme.set_icon(state[0], "CheckButton", _switch(state[1], state[2]))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var room := StyleBoxEmpty.new()
		room.content_margin_top = 4
		room.content_margin_bottom = 4
		theme.set_stylebox(state, "CheckButton", room)
	theme.set_color("font_hover_color", "CheckButton", Color.WHITE)
	theme.set_color("font_pressed_color", "CheckButton", TEXT)
	theme.set_color("font_hover_pressed_color", "CheckButton", Color.WHITE)
	theme.set_font_size("font_size", "CheckButton", 14)
	for state: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(state, "HSlider", _knob(state == "grabber_highlight"))
	theme.set_stylebox("slider", "HSlider", _slider_style(Color(0.14, 0.25, 0.30, 1)))
	theme.set_stylebox("grabber_area", "HSlider", _slider_style(Color(0.16, 0.52, 0.62, 1)))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _slider_style(CYAN))
	theme.set_stylebox("panel", "TooltipPanel", tooltip_style())
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_font_size("font_size", "TooltipLabel", 13)
	theme.set_stylebox("background", "ProgressBar", _bar_style(WELL, BORDER))
	theme.set_stylebox("fill", "ProgressBar", _bar_style(CYAN, CYAN))
	theme.set_stylebox("scroll", "VScrollBar", scrollbar_style(false))
	theme.set_stylebox("grabber", "VScrollBar", scrollbar_style(true))
	theme.set_stylebox("grabber_highlight", "VScrollBar", scrollbar_style(true))
	theme.set_stylebox("grabber_pressed", "VScrollBar", scrollbar_style(true))
	theme.set_stylebox("normal", "LineEdit", _entry_style(false))
	theme.set_stylebox("focus", "LineEdit", _entry_style(true))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_font_size("font_size", "LineEdit", 14)
	theme.set_color("font_color", "Label", TEXT)
	return theme


static func apply_to(node: Control) -> void:
	if node == null:
		return
	node.theme = make_theme()
