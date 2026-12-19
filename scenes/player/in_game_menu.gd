extends CanvasLayer

const CharacterCatalog = preload("res://game/character_catalog.gd")

signal closed
signal appearance_chosen(model_id: String, skin_id: String)

var open := false
var _model: OptionButton
var _skin: OptionButton


func _ready() -> void:
	layer = 30
	visible = false
	var panel := Panel.new()
	panel.position = Vector2(280, 80)
	panel.size = Vector2(400, 360)
	add_child(panel)
	var box := VBoxContainer.new()
	box.position = Vector2(300, 100)
	box.custom_minimum_size = Vector2(360, 0)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	var title := Label.new()
	title.text = "In-game menu"
	box.add_child(title)
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(360, 0)
	hint.text = "Esc closes this menu. Alt frees the cursor. Nameplates stay on peer numbers."
	box.add_child(hint)
	box.add_child(_label("Character model"))
	_model = OptionButton.new()
	for model_id in CharacterCatalog.model_ids():
		_model.add_item(str(CharacterCatalog.MODEL_LABELS[model_id]))
		_model.set_item_metadata(_model.item_count - 1, model_id)
	box.add_child(_model)
	box.add_child(_label("Skin"))
	_skin = OptionButton.new()
	for skin_id in CharacterCatalog.PLAYER_SKINS:
		_skin.add_item(str(CharacterCatalog.SKIN_LABELS[skin_id]))
		_skin.set_item_metadata(_skin.item_count - 1, skin_id)
	box.add_child(_skin)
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


func show_menu(model_id: String, skin_id: String) -> void:
	_select(_model, model_id)
	_select(_skin, skin_id)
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
	appearance_chosen.emit(model_id, skin_id)


func _select(button: OptionButton, value: String) -> void:
	for i in button.item_count:
		if str(button.get_item_metadata(i)) == value:
			button.select(i)
			return


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label
