extends CanvasLayer

const CharacterCatalog = preload("res://game/character_catalog.gd")
const CharacterPreviewScript = preload("res://scenes/player/character_preview.gd")
const KeysPage = preload("res://scenes/ui/keys_page.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")

signal closed
signal appearance_chosen(model_id: String, skin_id: String, hair_id: String)

var open := false
var _model: OptionButton
var _skin: OptionButton
var _hair: OptionButton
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
	var done := Button.new()
	done.text = "Back"
	UiTheme.apply_button(done)
	done.pressed.connect(back)
	_settings.add_child(done)
	_show_tab("Graphics" if settings_only else "Character")
	_show_front(not settings_only)
	_fit_panel()
	get_viewport().size_changed.connect(_fit_panel)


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


func show_menu(model_id: String, skin_id: String, hair_id: String = "none") -> void:
	_select(_model, CharacterCatalog.sanitize_model(model_id))
	_select(_skin, CharacterCatalog.sanitize_skin(skin_id))
	_refresh_hair()
	_select(_hair, CharacterCatalog.sanitize_hair(model_id, hair_id))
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
	if _preview:
		var preview_height := 96.0 if view.y < 640.0 else 150.0
		_preview.custom_minimum_size = Vector2(140.0, preview_height)


func _build_character_page() -> VBoxContainer:
	var box := _page()
	box.add_child(_label("Character model"))
	_model = OptionButton.new()
	_model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_dropdown(_model)
	for model_id in CharacterCatalog.model_ids():
		_model.add_item(str(CharacterCatalog.MODEL_LABELS[model_id]))
		_model.set_item_metadata(_model.item_count - 1, model_id)
	_model.item_selected.connect(func(_index: int) -> void: _refresh_hair())
	box.add_child(_model)
	box.add_child(_label("Skin tone"))
	_skin = OptionButton.new()
	_skin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_dropdown(_skin)
	for tone_id in CharacterCatalog.TONES:
		_skin.add_item(str(CharacterCatalog.TONES[tone_id]))
		_skin.set_item_metadata(_skin.item_count - 1, tone_id)
	_skin.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	box.add_child(_skin)
	box.add_child(_label("Hair"))
	_hair = OptionButton.new()
	_hair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_dropdown(_hair)
	_hair.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	box.add_child(_hair)
	_preview = CharacterPreviewScript.new()
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_preview)
	var apply := Button.new()
	apply.text = "Apply appearance"
	UiTheme.apply_button(apply)
	apply.pressed.connect(_apply)
	box.add_child(apply)
	return box


func _build_graphics_page() -> VBoxContainer:
	var box := _page()
	var fullscreen := CheckButton.new()
	fullscreen.name = "Fullscreen"
	fullscreen.text = "Fullscreen"
	fullscreen.toggled.connect(func(on: bool) -> void:
		var session := _session()
		if session == null:
			return
		session.fullscreen = on
		session.apply_display_settings()
		session.save_client_settings()
	)
	box.add_child(fullscreen)
	var vsync := CheckButton.new()
	vsync.name = "Vsync"
	vsync.text = "VSync"
	vsync.toggled.connect(func(on: bool) -> void:
		var session := _session()
		if session == null:
			return
		session.vsync = on
		session.apply_display_settings()
		session.save_client_settings()
	)
	box.add_child(vsync)
	var percent := func(value: float) -> String: return "%d%%" % roundi(value * 100.0)
	box.add_child(_slider("Interface scale", "UiScale", 0.75, 1.5, 0.05, percent, "ui_scale"))
	box.add_child(_slider("3D resolution", "RenderScale", 0.5, 1.0, 0.05, percent, "render_scale"))
	box.add_child(_slider("Field of view", "Fov", 60.0, 100.0, 1.0, func(value: float) -> String: return "%d°" % roundi(value), "field_of_view"))
	box.add_child(_slider("Frame limit", "FrameLimit", 0.0, 240.0, 30.0, func(value: float) -> String: return "off" if value < 1.0 else "%d" % roundi(value), "frame_limit"))
	return box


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
	row.add_child(slider)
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
	box.add_child(_volume_slider("Everything", "Master", func(value: float) -> void:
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
	var motion := CheckButton.new()
	motion.name = "CameraMotion"
	motion.text = "Camera shake and movement"
	motion.toggled.connect(func(on: bool) -> void:
		var session := _session()
		if session == null:
			return
		session.camera_motion = on
		session.save_client_settings()
	)
	box.add_child(motion)
	var tap := CheckButton.new()
	tap.name = "TapDodge"
	tap.text = "A short tap on the sprint key dodges"
	tap.toggled.connect(func(on: bool) -> void:
		var session := _session()
		if session != null:
			session.tap_dodge = on
			session.save_client_settings()
	)
	box.add_child(tap)
	return box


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


func _session() -> Node:
	return get_node_or_null("/root/Session")


func _sync_settings_controls() -> void:
	var session := _session()
	if session == null:
		return
	_set_check("Graphics", "Fullscreen", bool(session.fullscreen))
	_set_check("Graphics", "Vsync", bool(session.vsync))
	_set_slider("Graphics", "UiScale", float(session.ui_scale))
	_set_slider("Graphics", "RenderScale", float(session.render_scale))
	_set_slider("Graphics", "Fov", float(session.field_of_view))
	_set_slider("Graphics", "FrameLimit", float(session.frame_limit))
	_set_slider("Audio", "Master", float(session.master_volume))
	_set_slider("Audio", "Sfx", float(session.sfx_volume))
	_set_slider("Audio", "Music", float(session.music_volume))
	_set_slider("Audio", "Ambience", float(session.ambience_volume))
	_set_slider("Gameplay", "Sensitivity", float(session.mouse_sensitivity))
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
	var hair_id := str(_hair.get_item_metadata(_hair.selected))
	appearance_chosen.emit(model_id, skin_id, hair_id)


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
		str(_hair.get_item_metadata(_hair.selected))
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
