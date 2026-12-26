extends CanvasLayer

const CharacterCatalog = preload("res://game/character_catalog.gd")
const CharacterPreviewScript = preload("res://scenes/player/character_preview.gd")
const KeysPage = preload("res://scenes/ui/keys_page.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")

signal closed
signal appearance_chosen(model_id: String, skin_id: String, hair_id: String)

## What each page changes in Session. "Standard settings" puts these back.
const STANDARD := {
	"Graphics": ["fullscreen", "quality", "render_scale", "vsync", "frame_limit", "field_of_view", "ui_scale"],
	"Audio": ["master_volume", "sfx_volume", "music_volume", "ambience_volume"],
	"Gameplay": ["mouse_sensitivity", "aim_sensitivity", "invert_look", "camera_motion", "tap_dodge"],
}
## Shown at the bottom of the page for the option under the mouse, by the name of its control.
const HELP := {
	"Fullscreen": "Fills the whole screen instead of a window.",
	"Quality": "Low draws the world at 70% resolution with plain shadows. Medium is the standard. High adds smooth edges and softer shadows.",
	"RenderScale": "How finely the world is drawn. Lower is faster and less sharp. Menus and texts stay sharp.",
	"Vsync": "Shows a picture only when the screen is ready for it, so that it does not tear. Off lets the mouse react a little faster.",
	"FrameLimit": "The most pictures per second. A lower limit keeps the PC cooler and quieter.",
	"Fov": "How much you see at once on foot. More makes everything look smaller.",
	"UiScale": "The size of menus, texts and everything else that lies over the world.",
	"Master": "Turns all sound up or down together.",
	"Sfx": "Shots, tools, machines and everything else that happens around you.",
	"Music": "The music in the menu and in the worlds.",
	"Ambience": "The background sound of each place.",
	"Sensitivity": "How far the view turns when you move the mouse.",
	"AimSensitivity": "Changes the mouse while you hold {aim} to aim. Below 1 is slower and steadier.",
	"InvertLook": "On foot, pushing the mouse away looks down and pulling it closer looks up.",
	"CameraMotion": "Hits and explosions shake the view. Turn it off if that makes you feel unwell.",
	"TapDodge": "Turn it off if you dodge by accident. {dodge} always dodges.",
}

var open := false
var _model: OptionButton
var _skin: OptionButton
var _hair: OptionButton
var _hair_color: OptionButton
var _preview: Control
var _panel: PanelContainer
var _scroll: ScrollContainer
var _root: Control
var _pages: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _active_tab := "Character"
## The main menu uses the same settings, without a character and without a game to go back to.
var settings_only := false
var _front: VBoxContainer
var _settings: VBoxContainer
var _show_tone := Callable()
var _show_hair_color := Callable()
var _quality_buttons := {}
var _help: Label
var _standard: Button


func _ready() -> void:
	layer = 30
	visible = false
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.04, 0.55)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(320, 240)
	_panel.clip_contents = true
	_panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	center.add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)
	var shell := VBoxContainer.new()
	shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shell.add_theme_constant_override("separation", 8)
	margin.add_child(shell)
	shell.add_child(load("res://scenes/ui/title_mark.gd").make(24))
	_front = _build_front()
	shell.add_child(_front)
	_settings = VBoxContainer.new()
	_settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_settings.add_theme_constant_override("separation", 8)
	shell.add_child(_settings)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	_settings.add_child(tabs)
	for tab_name: String in ["Graphics", "Audio", "Gameplay", "Controls"] if settings_only else ["Character", "Graphics", "Audio", "Gameplay", "Controls"]:
		var button := Button.new()
		button.text = tab_name
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_button(button)
		button.pressed.connect(_show_tab.bind(tab_name))
		tabs.add_child(button)
		_tab_buttons[tab_name] = button
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiTheme.apply_scroll(_scroll)
	_settings.add_child(_scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pages.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pages.add_theme_constant_override("separation", 8)
	_scroll.add_child(pages)
	if not settings_only:
		_pages["Character"] = _build_character_page()
	_pages["Graphics"] = _build_graphics_page()
	_pages["Audio"] = _build_audio_page()
	_pages["Gameplay"] = _build_gameplay_page()
	_pages["Controls"] = KeysPage.new()
	for page in _pages.values():
		pages.add_child(page)
	_help = _label("")
	UiTheme.apply_label(_help, 12, UiTheme.MUTED)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Room for two lines, so that nothing moves when the text changes.
	_help.custom_minimum_size.y = 32
	_settings.add_child(_help)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	_settings.add_child(bottom)
	_standard = Button.new()
	_standard.name = "StandardSettings"
	_standard.text = "Standard settings"
	_standard.custom_minimum_size.x = 170
	UiTheme.apply_button(_standard)
	_standard.pressed.connect(_back_to_standard)
	bottom.add_child(_standard)
	var done := Button.new()
	done.text = "Back"
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_button(done)
	done.pressed.connect(back)
	bottom.add_child(done)
	_show_tab("Graphics" if settings_only else "Character")
	_show_front(not settings_only)
	_fit_panel()
	get_viewport().size_changed.connect(_fit_panel)
	visibility_changed.connect(_rest_preview)
	_rest_preview()


## What Escape opens first.
func _build_front() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 8)
	for row: Array in [["Resume", "Resume", close], ["Settings", "Settings", _open_settings], ["Main menu", "MainMenu", _disconnect], ["Quit", "Quit", _quit]]:
		var button := Button.new()
		button.text = row[0]
		button.name = row[1]
		button.custom_minimum_size.y = 40
		if row[1] == "Resume":
			UiTheme.apply_primary(button)
		else:
			UiTheme.apply_button(button)
		button.pressed.connect(row[2])
		box.add_child(button)
	var note := Label.new()
	note.text = "The world goes on while this menu is open. Leaving saves your character."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(note, 12, UiTheme.MUTED)
	box.add_child(note)
	return box


func _show_front(yes: bool) -> void:
	_front.visible = yes
	_settings.visible = not yes
	_fit_panel()
	_rest_preview()


## The figure is only drawn while somebody looks at it.
func _rest_preview() -> void:
	if _preview != null:
		_preview.pause(not (visible and _settings.visible and _active_tab == "Character"))


func _open_settings() -> void:
	_show_front(false)


## One step back: from the settings to the first page, from there into the game.
func back() -> void:
	if _settings.visible and not settings_only:
		_show_front(true)
	else:
		close()


## The main menu's settings.
func show_settings() -> void:
	_sync_settings_controls()
	_show_tab("Graphics")
	_show_front(false)
	open = true
	visible = true


func _quit() -> void:
	var session := _session()
	if session != null:
		session.quit_game()


func show_menu(model_id: String, skin_id: String, hair_id: String = "none", wears := ",,,", who := "") -> void:
	_preview.wears = wears
	_preview.who = who
	_select(_model, CharacterCatalog.sanitize_model(model_id))
	_select(_skin, CharacterCatalog.sanitize_skin(skin_id))
	_show_tone.call()
	_refresh_hair()
	_select(_hair, CharacterCatalog.hair_style(CharacterCatalog.sanitize_hair(model_id, hair_id)))
	var color := CharacterCatalog.hair_color_id(hair_id)
	_select(_hair_color, color if CharacterCatalog.HAIR_COLORS.has(color) else CharacterCatalog.DEFAULT_HAIR_COLOR)
	_show_hair_color.call()
	_preview.whole()
	_refresh_preview()
	_sync_settings_controls()
	_show_front(true)
	open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _disconnect() -> void:
	open = false
	visible = false
	var session := _session()
	if session != null:
		session.leave_game()


func close() -> void:
	open = false
	visible = false
	if not settings_only:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


func panel_rect() -> Rect2:
	if _panel == null:
		return Rect2()
	return _panel.get_global_rect()


func _fit_panel() -> void:
	if _panel == null:
		return
	var view := get_viewport().get_visible_rect().size
	var width := clampf(view.x - 32.0, 280.0, minf(720.0, maxf(280.0, view.x - 16.0)))
	var height := clampf(view.y - 32.0, 220.0, minf(640.0, maxf(220.0, view.y - 16.0)))
	if _front != null and _front.visible:
		width = minf(width, 340.0)
		height = minf(height, 330.0)
	_panel.custom_minimum_size = Vector2(width, height)
	_panel.custom_maximum_size = Vector2(width, height)
	_panel.size = Vector2(width, height)


func _build_character_page() -> VBoxContainer:
	var box := _page()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var halves := HBoxContainer.new()
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	halves.add_theme_constant_override("separation", 16)
	box.add_child(halves)
	var left := _page()
	left.size_flags_stretch_ratio = 0.45
	halves.add_child(left)
	_model = _choice(left, "Body")
	for model_id in CharacterCatalog.model_ids():
		_model.add_item(str(CharacterCatalog.MODEL_LABELS[model_id]))
		_model.set_item_metadata(_model.item_count - 1, model_id)
	_model.item_selected.connect(func(_index: int) -> void: _refresh_hair())
	_skin = _choice(left, "Skin tone")
	for tone_id in CharacterCatalog.TONES:
		_skin.add_item(str(CharacterCatalog.TONES[tone_id]))
		_skin.set_item_metadata(_skin.item_count - 1, tone_id)
	_skin.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_show_tone = CharacterPreviewScript.add_swatches(_skin.get_parent(), _skin, _skin.get_parent().get_child(0))
	_hair = _choice(left, "Hair")
	_hair.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_hair_color = _choice(left, "Hair color")
	for color: String in CharacterCatalog.HAIR_COLORS:
		_hair_color.add_item(color.capitalize())
		_hair_color.set_item_metadata(_hair_color.item_count - 1, color)
	_hair_color.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_show_hair_color = CharacterPreviewScript.add_swatches(_hair_color.get_parent(), _hair_color, _hair_color.get_parent().get_child(0), "Hair color", func(id: String) -> Color: return CharacterCatalog.HAIR_COLORS[id])
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(gap)
	var apply := Button.new()
	apply.text = "Apply appearance"
	UiTheme.apply_primary(apply)
	apply.pressed.connect(_apply)
	left.add_child(apply)
	_preview = CharacterPreviewScript.new()
	_preview.stage = true
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.size_flags_stretch_ratio = 0.55
	halves.add_child(_preview)
	return box


## A dropdown under its caption.
func _choice(parent: Node, caption: String) -> OptionButton:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 3)
	parent.add_child(cell)
	var label := _label(caption)
	UiTheme.apply_label(label, 12, UiTheme.MUTED)
	cell.add_child(label)
	var button := OptionButton.new()
	button.clip_text = true
	UiTheme.apply_dropdown(button)
	cell.add_child(button)
	return button


func _build_graphics_page() -> VBoxContainer:
	var box := _page()
	box.add_child(_switch("Fullscreen", "Fullscreen", "fullscreen"))
	box.add_child(_quality_row())
	var percent := func(value: float) -> String: return "%d%%" % roundi(value * 100.0)
	box.add_child(_slider("3D resolution", "RenderScale", 0.5, 1.0, 0.05, percent, "render_scale"))
	box.add_child(_switch("VSync", "Vsync", "vsync"))
	box.add_child(_slider("Frame limit", "FrameLimit", 0.0, 240.0, 30.0, func(value: float) -> String: return "off" if value < 1.0 else "%d" % roundi(value), "frame_limit"))
	box.add_child(_slider("Field of view", "Fov", 60.0, 100.0, 1.0, func(value: float) -> String: return "%d°" % roundi(value), "field_of_view"))
	box.add_child(_slider("Interface scale", "UiScale", 0.75, 1.5, 0.05, percent, "ui_scale"))
	return box


## Shows the help of an option as soon as the mouse or the keyboard reaches it.
func _explain(node: Control, id: String) -> void:
	var say := func() -> void: _help.text = HELP[id]
	node.mouse_entered.connect(say)
	node.focus_entered.connect(say)


func _switch(caption: String, node_name: String, setting: String) -> CheckButton:
	var made := CheckButton.new()
	made.name = node_name
	made.text = caption
	made.toggled.connect(func(on: bool) -> void:
		var session := _session()
		if session == null:
			return
		session.set(setting, on)
		session.apply_display_settings()
		session.save_client_settings())
	_explain(made, node_name)
	return made


func _quality_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Quality"
	row.custom_minimum_size.y = 26
	row.add_theme_constant_override("separation", 6)
	_explain(row, "Quality")
	var label := _label("Quality")
	UiTheme.apply_label(label, 14, UiTheme.TEXT)
	# Ends where the captions of the sliders end.
	label.custom_minimum_size.x = 176
	row.add_child(label)
	for step: String in ["low", "medium", "high"]:
		var button := Button.new()
		button.text = step.capitalize()
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_button(button)
		_explain(button, "Quality")
		button.pressed.connect(func() -> void:
			var session := _session()
			if session == null:
				return
			session.quality = step
			session.render_scale = session.QUALITIES[step].scale
			session.apply_display_settings()
			session.save_client_settings()
			_sync_settings_controls())
		row.add_child(button)
		_quality_buttons[step] = button
	return row


## A caption, a slider and its value in one line. The setting is stored under the same name in Session.
func _slider(caption: String, node_name: String, low: float, high: float, step: float, say: Callable, setting := "", callback := Callable()) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 26
	row.add_theme_constant_override("separation", 12)
	var label := _label(caption)
	UiTheme.apply_label(label, 14, UiTheme.TEXT)
	label.custom_minimum_size.x = 170
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = node_name
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Otherwise the handle stops short of the end of its track.
	slider.add_theme_constant_override("center_grabber", 1)
	row.add_child(slider)
	_explain(row, node_name)
	_explain(slider, node_name)
	var shown := _label("")
	UiTheme.apply_label(shown, 14, UiTheme.CYAN)
	shown.custom_minimum_size.x = 48
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(shown)
	var tell := func(value: float) -> void: shown.text = str(say.call(value))
	slider.set_meta("tell", tell)
	slider.value_changed.connect(func(value: float) -> void:
		tell.call(value)
		if callback.is_valid():
			callback.call(value)
		var session := _session()
		if session == null or setting.is_empty():
			return
		session.set(setting, value)
		session.apply_display_settings()
		session.save_client_settings())
	return row


func _build_audio_page() -> VBoxContainer:
	var box := _page()
	box.add_child(_volume_slider("Master volume", "Master", func(value: float) -> void:
		var session := _session()
		if session:
			session.master_volume = value
			session.apply_display_settings()
		_apply_audio()
	))
	box.add_child(_volume_slider("Sound effects", "Sfx", func(value: float) -> void:
		var session := _session()
		if session:
			session.sfx_volume = value
		_apply_audio()
	))
	box.add_child(_volume_slider("Music", "Music", func(value: float) -> void:
		var session := _session()
		if session:
			session.music_volume = value
		_apply_audio()
	))
	box.add_child(_volume_slider("Ambience", "Ambience", func(value: float) -> void:
		var session := _session()
		if session:
			session.ambience_volume = value
		_apply_audio()
	))
	return box


func _build_gameplay_page() -> VBoxContainer:
	var box := _page()
	box.add_child(_slider("Mouse sensitivity", "Sensitivity", 0.4, 2.0, 0.05, func(value: float) -> String: return "%.2f" % value, "mouse_sensitivity"))
	box.add_child(_slider("Aim sensitivity", "AimSensitivity", 0.3, 2.0, 0.05, func(value: float) -> String: return "%.2f" % value, "aim_sensitivity"))
	box.add_child(_switch("Invert vertical look", "InvertLook", "invert_look"))
	box.add_child(_switch("Camera shake and movement", "CameraMotion", "camera_motion"))
	box.add_child(_switch("A short tap on the sprint key dodges", "TapDodge", "tap_dodge"))
	return box


## The values a new player starts with, for the page that is open.
func _back_to_standard() -> void:
	var session := _session()
	if session == null or not STANDARD.has(_active_tab):
		return
	var fresh: Node = session.get_script().new()
	for setting: String in STANDARD[_active_tab]:
		session.set(setting, fresh.get(setting))
	fresh.free()
	session.apply_display_settings()
	_apply_audio()
	_sync_settings_controls()
	_help.text = "This page is back to the standard settings."


func _page() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	return box


func _volume_slider(caption: String, node_name: String, callback: Callable) -> HBoxContainer:
	return _slider(caption, node_name, 0.0, 1.0, 0.01, func(value: float) -> String: return "%d%%" % roundi(value * 100.0), "", callback)


func _show_tab(tab_name: String) -> void:
	_active_tab = tab_name
	if _front.visible:
		_show_front(false)
	for key: String in _tab_buttons:
		UiTheme.mark_tab(_tab_buttons[key], key == tab_name)
	for key in _pages.keys():
		(_pages[key] as Control).visible = key == tab_name
	if _scroll:
		_scroll.scroll_vertical = 0
	_help.visible = STANDARD.has(tab_name)
	_help.text = "Point at an option to see what it does."
	_standard.visible = STANDARD.has(tab_name)
	_rest_preview()


func _session() -> Node:
	return get_node_or_null("/root/Session")


func _sync_settings_controls() -> void:
	var session := _session()
	if session == null:
		return
	_set_check("Graphics", "Fullscreen", bool(session.fullscreen))
	_set_check("Graphics", "Vsync", bool(session.vsync))
	for step: String in _quality_buttons:
		UiTheme.mark_tab(_quality_buttons[step], step == str(session.quality))
	_set_slider("Graphics", "UiScale", float(session.ui_scale))
	_set_slider("Graphics", "RenderScale", float(session.render_scale))
	_set_slider("Graphics", "Fov", float(session.field_of_view))
	_set_slider("Graphics", "FrameLimit", float(session.frame_limit))
	_set_slider("Audio", "Master", float(session.master_volume))
	_set_slider("Audio", "Sfx", float(session.sfx_volume))
	_set_slider("Audio", "Music", float(session.music_volume))
	_set_slider("Audio", "Ambience", float(session.ambience_volume))
	_set_slider("Gameplay", "Sensitivity", float(session.mouse_sensitivity))
	_set_slider("Gameplay", "AimSensitivity", float(session.aim_sensitivity))
	_set_check("Gameplay", "InvertLook", bool(session.invert_look))
	_set_check("Gameplay", "CameraMotion", bool(session.camera_motion))
	_set_check("Gameplay", "TapDodge", bool(session.tap_dodge))


func _set_check(page: String, node_name: String, value: bool) -> void:
	var node := (_pages[page] as Node).find_child(node_name, true, false) as CheckButton
	if node:
		node.set_pressed_no_signal(value)


func _set_slider(page: String, node_name: String, value: float) -> void:
	var node := (_pages[page] as Node).find_child(node_name, true, false) as HSlider
	if node:
		node.set_value_no_signal(value)
		if node.has_meta("tell"):
			(node.get_meta("tell") as Callable).call(node.value)


func _apply_audio() -> void:
	var session := _session()
	var audio := get_node_or_null("/root/AudioManager")
	if session != null and audio != null and audio.has_method("apply_volumes"):
		audio.apply_volumes(float(session.sfx_volume), float(session.music_volume), float(session.ambience_volume))
	if session != null:
		session.save_client_settings()


func _apply() -> void:
	var model_id := str(_model.get_item_metadata(_model.selected))
	var skin_id := str(_skin.get_item_metadata(_skin.selected))
	var hair_id := _hair_id()
	appearance_chosen.emit(model_id, skin_id, hair_id)


func _hair_id() -> String:
	return "%s:%s" % [_hair.get_item_metadata(_hair.selected), _hair_color.get_item_metadata(_hair_color.selected)]


func _refresh_hair() -> void:
	if _model == null or _hair == null:
		return
	var model_id := str(_model.get_item_metadata(_model.selected))
	var previous := ""
	if _hair.selected >= 0:
		previous = str(_hair.get_item_metadata(_hair.selected))
	_hair.clear()
	for hair_id in CharacterCatalog.hair_ids_for(model_id):
		_hair.add_item(str(CharacterCatalog.HAIR_LABELS[hair_id]))
		_hair.set_item_metadata(_hair.item_count - 1, hair_id)
		if str(hair_id) == previous:
			_hair.select(_hair.item_count - 1)
	if _hair.selected < 0 and _hair.item_count > 0:
		_hair.select(0)
	_refresh_preview()


func _refresh_preview() -> void:
	if _preview == null or _model == null or _skin == null or _hair == null or _hair.selected < 0:
		return
	_preview.show_appearance(
		str(_model.get_item_metadata(_model.selected)),
		str(_skin.get_item_metadata(_skin.selected)),
		_hair_id()
	)


func _select(button: OptionButton, value: String) -> void:
	for i in button.item_count:
		if str(button.get_item_metadata(i)) == value:
			button.select(i)
			return


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	UiTheme.apply_label(label, 13)
	return label
