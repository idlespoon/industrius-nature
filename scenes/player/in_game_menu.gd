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


func _ready() -> void:
	layer = 30
	visible = false
	var panel := Panel.new()
	panel.position = Vector2(220, 40)
	panel.size = Vector2(520, 500)
	add_child(panel)
	var box := VBoxContainer.new()
	box.position = Vector2(240, 56)
	box.custom_minimum_size = Vector2(480, 0)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := Label.new()
	title.text = "In-game menu"
	box.add_child(title)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(480, 0)
	hint.text = "Esc closes this menu. Alt frees the cursor. Nameplates show the character name."
	box.add_child(hint)
	box.add_child(_label("Character model"))
	_model = OptionButton.new()
	for model_id in CharacterCatalog.model_ids():
		_model.add_item(str(CharacterCatalog.MODEL_LABELS[model_id]))
		_model.set_item_metadata(_model.item_count - 1, model_id)
	_model.item_selected.connect(func(_index: int) -> void: _refresh_hair())
	box.add_child(_model)
	box.add_child(_label("Skin tone"))
	_skin = OptionButton.new()
	for tone_id in CharacterCatalog.TONES:
		_skin.add_item(str(CharacterCatalog.TONES[tone_id]))
		_skin.set_item_metadata(_skin.item_count - 1, tone_id)
	_skin.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	box.add_child(_skin)
	box.add_child(_label("Hair"))
	_hair = OptionButton.new()
	_hair.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	box.add_child(_hair)
	_preview = CharacterPreviewScript.new()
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


func show_menu(model_id: String, skin_id: String, hair_id: String = "none") -> void:
	_select(_model, CharacterCatalog.sanitize_model(model_id))
	_select(_skin, CharacterCatalog.sanitize_skin(skin_id))
	_refresh_hair()
	_select(_hair, CharacterCatalog.sanitize_hair(model_id, hair_id))
	_refresh_preview()
	open = true
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	open = false
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()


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
