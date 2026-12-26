extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")

signal choice_picked(choice_id: String)
signal closed
signal bank_requested

var _panel: PanelContainer
var _name: Label
var _style: Label
var _body: Label
var _choices: VBoxContainer
var _payload := {}
var _page := 0


func _ready() -> void:
	layer = 26
	visible = false
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -280
	_panel.offset_right = 280
	_panel.offset_top = -150
	_panel.custom_minimum_size.x = 560
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -24
	_panel.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.72))
	root.add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_panel.add_child(box)
	_name = Label.new()
	UiTheme.apply_label(_name, 16, UiTheme.ACCENT)
	box.add_child(_name)
	_style = Label.new()
	UiTheme.apply_label(_style, 11, UiTheme.MUTED)
	box.add_child(_style)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_body, 13)
	box.add_child(_body)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 4)
	box.add_child(_choices)


func open_dialogue(payload: Dictionary) -> void:
	_payload = payload
	_page = 0
	visible = true
	_name.text = str(payload.get("name", "NPC"))
	_style.text = str(payload.get("role", ""))
	_style.visible = not _style.text.is_empty()
	_refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## npc_id of the character on the page.
func partner() -> String:
	return str(_payload.get("npc_id", ""))


func close() -> void:
	visible = false
	closed.emit()


func _refresh() -> void:
	var lines: Array = _payload.get("lines", [])
	var style := str(_payload.get("style", "choices"))
	if style == "pages" and not lines.is_empty():
		_body.text = str(lines[clampi(_page, 0, lines.size() - 1)])
	elif not lines.is_empty():
		_body.text = str(lines[0])
	else:
		_body.text = ""
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	var index := 1
	for choice in _visible_choices():
		var button := Button.new()
		button.text = "%d  %s" % [index, str(choice.get("label", "Continue"))]
		if not str(choice.get("tag", "")).is_empty():
			button.text += "   (%s)" % str(choice.tag)
		UiTheme.apply_button(button)
		button.pressed.connect(_on_choice.bind(str(choice.get("id", ""))))
		_choices.add_child(button)
		index += 1
	_fit.call_deferred()


## As tall as its text, growing up from the bottom edge.
func _fit() -> void:
	var tall := _panel.get_combined_minimum_size().y
	_panel.offset_top = _panel.offset_bottom - tall


func _visible_choices() -> Array:
	var choices: Array = _payload.get("choices", [])
	var style := str(_payload.get("style", "choices"))
	var lines: Array = _payload.get("lines", [])
	if style != "pages" or lines.is_empty() or _page < lines.size() - 1:
		return choices
	var last: Array = []
	for choice in choices:
		if str(choice.get("id", "")) == "next":
			continue
		last.append(choice)
	if last.is_empty():
		last.append({"id": "bye", "label": "Close"})
	return last


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := (event as InputEventKey).keycode
		if key >= KEY_1 and key <= KEY_9:
			var choices := _visible_choices()
			var index := int(key - KEY_1)
			if index < choices.size():
				_on_choice(str(choices[index].get("id", "")))
				get_viewport().set_input_as_handled()


func _on_choice(choice_id: String) -> void:
	choice_picked.emit(choice_id)
	if choice_id == "bye":
		close()
		return
	if choice_id == "next":
		var lines: Array = _payload.get("lines", [])
		_page = mini(_page + 1, maxi(0, lines.size() - 1))
		_refresh()
		return
	if choice_id == "bank":
		bank_requested.emit()
		close()
		return
	if choice_id == "kits" or choice_id == "craft":
		_body.text = "Open inventory crafting with I. Storage crates and workbenches can be crafted from planks and fasteners."
	elif choice_id == "place":
		_body.text = "Place the kit on a foundation. Focus the object and press {pickup_object} to pick it back up."
	elif choice_id == "quest":
		_body.text = "Press {quests}. The outpost needs foundations, walls, a door, a roof, storage, stations, and chest supplies: wood planks, fasteners, stone bricks, iron plates, and a machine frame."
