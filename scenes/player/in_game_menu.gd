extends CanvasLayer

const CharacterCatalog = preload("res://game/character_catalog.gd")
const CharacterPreviewScript = preload("res://scenes/player/character_preview.gd")

signal closed
signal appearance_chosen(model_id: String, skin_id: String, hair_id: String)

var open := false
var _model: OptionButton
var _skin: OptionButton
var _hair: OptionButton
var _preview: SubViewportContainer
var _panel: PanelContainer
var _scroll: ScrollContainer
var _root: Control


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
	dim.color = Color(0.02, 0.03, 0.04, 0.45)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(320, 240)
	_panel.clip_contents = true
	center.add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size = Vector2(0, 0)
	margin.add_child(_scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	_scroll.add_child(box)
	var title := Label.new()
	title.text = "In-game menu"
	box.add_child(title)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.text = "Esc closes this menu. Alt frees the cursor. Nameplates show the character name."
	box.add_child(hint)
	box.add_child(_label("Character model"))
	_model = OptionButton.new()
	_model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for model_id in CharacterCatalog.model_ids():
		_model.add_item(str(CharacterCatalog.MODEL_LABELS[model_id]))
		_model.set_item_metadata(_model.item_count - 1, model_id)
	_model.item_selected.connect(func(_index: int) -> void: _refresh_hair())
	box.add_child(_model)
	box.add_child(_label("Skin tone"))
	_skin = OptionButton.new()
	_skin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for tone_id in CharacterCatalog.TONES:
		_skin.add_item(str(CharacterCatalog.TONES[tone_id]))
		_skin.set_item_metadata(_skin.item_count - 1, tone_id)
	_skin.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	box.add_child(_skin)
	box.add_child(_label("Hair"))
	_hair = OptionButton.new()
	_hair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hair.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	box.add_child(_hair)
	_preview = CharacterPreviewScript.new()
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_preview)
	var apply := Button.new()
	apply.text = "Apply appearance"
	apply.pressed.connect(_apply)
	box.add_child(apply)
	var resume := Button.new()
	resume.text = "Resume"
	resume.pressed.connect(close)
	box.add_child(resume)
	var quit := Button.new()
	quit.text = "Quit"
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	_fit_panel()
	get_viewport().size_changed.connect(_fit_panel)


func show_menu(model_id: String, skin_id: String, hair_id: String = "none") -> void:
	_select(_model, CharacterCatalog.sanitize_model(model_id))
	_select(_skin, CharacterCatalog.sanitize_skin(skin_id))
	_refresh_hair()
	_select(_hair, CharacterCatalog.sanitize_hair(model_id, hair_id))
	_refresh_preview()
	_fit_panel()
	open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	open = false
	visible = false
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
	var width := clampf(view.x - 32.0, 240.0, minf(520.0, maxf(240.0, view.x - 16.0)))
	var height := clampf(view.y - 32.0, 180.0, minf(560.0, maxf(180.0, view.y - 16.0)))
	_panel.custom_minimum_size = Vector2(width, height)
	_panel.custom_maximum_size = Vector2(width, height)
	_panel.size = Vector2(width, height)
	if _preview:
		var preview_height := 96.0 if view.y < 640.0 else 160.0
		_preview.custom_minimum_size = Vector2(120.0, preview_height)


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
	return label
