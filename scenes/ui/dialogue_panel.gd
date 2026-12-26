extends CanvasLayer

## A low, wide plate at the bottom edge: who speaks and what they say on the left, the answers on the right.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")

signal choice_picked(choice_id: String)
signal closed
signal bank_requested

const WIDE := 760.0
## Margins and the line between the two halves.
const FRAME := 28.0 + 37.0
const ANSWERS := 380.0
const ROW := 22.0
## More answers than fit in this height are scrolled, so that the face stays free.
const TALLEST := 240.0
## Answers of the journal that belong to a quest or a contract.
const QUEST_VERBS := ["end", "give", "ask", "job"]

var _panel: PanelContainer
var _name: Label
var _style: Label
var _body: Label
var _scroll: ScrollContainer
var _choices: VBoxContainer
var _hover: StyleBoxFlat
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
	_panel.offset_left = -WIDE * 0.5
	_panel.offset_right = WIDE * 0.5
	_panel.offset_top = -150
	_panel.custom_minimum_size.x = WIDE
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_bottom = -16
	var plate := UiTheme.glass_panel_style(0.9)
	plate.content_margin_left = 14
	plate.content_margin_right = 14
	_panel.add_theme_stylebox_override("panel", plate)
	_panel.minimum_size_changed.connect(_fit, CONNECT_DEFERRED)
	root.add_child(_panel)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 18)
	_panel.add_child(halves)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 1)
	halves.add_child(words)
	_name = Label.new()
	UiTheme.apply_title(_name, 17, UiTheme.ACCENT)
	words.add_child(_name)
	_style = Label.new()
	UiTheme.apply_label(_style, 11, UiTheme.MUTED)
	words.add_child(_style)
	var gap := Control.new()
	gap.custom_minimum_size.y = 4
	words.add_child(gap)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_body, 14)
	words.add_child(_body)
	var line := ColorRect.new()
	line.color = Color(UiTheme.BORDER, 0.45)
	line.custom_minimum_size.x = 1
	halves.add_child(line)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UiTheme.apply_scroll(_scroll)
	halves.add_child(_scroll)
	_choices = VBoxContainer.new()
	_choices.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_choices.add_theme_constant_override("separation", 0)
	_scroll.add_child(_choices)
	_hover = StyleBoxFlat.new()
	_hover.bg_color = Color(UiTheme.CYAN, 0.18)
	_hover.border_color = UiTheme.CYAN
	_hover.border_width_left = 3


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
	var choices := _visible_choices()
	# A long speech with a short answer gets the larger half.
	var total := minf(WIDE, get_viewport().get_visible_rect().size.x - 16.0)
	_panel.custom_minimum_size.x = total
	_panel.offset_left = -total * 0.5
	_panel.offset_right = total * 0.5
	var inner := total - FRAME
	var wide := 250.0 if choices.size() <= 3 and _body.text.length() > 200 else minf(ANSWERS, inner * 0.55)
	_body.custom_minimum_size.x = inner - wide
	_body.size.x = inner - wide
	_scroll.custom_minimum_size.x = wide
	var marked := choices.any(_is_quest)
	# Many answers may need the scroll bar.
	var room := wide - (14.0 if choices.size() >= 8 else 0.0)
	var tall := 0.0
	for i in choices.size():
		if i > 0 and str(choices[i].get("id", "")) == "bye":
			tall += _add_line()
		tall += _add_answer(choices[i], i + 1, room, 46.0 if marked else 34.0)
	_scroll.custom_minimum_size.y = minf(tall, TALLEST)
	_scroll.scroll_vertical = 0
	_fit.call_deferred()


func _is_quest(choice: Dictionary) -> bool:
	var id := str(choice.get("id", ""))
	return id.begins_with("jn|") and id.get_slice("|", 2) in QUEST_VERBS


## Sets the goodbye apart from the rest. Returns its height.
func _add_line() -> float:
	var space := MarginContainer.new()
	space.custom_minimum_size.y = 7
	space.add_theme_constant_override("margin_top", 3)
	space.add_theme_constant_override("margin_bottom", 3)
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = Color(UiTheme.BORDER, 0.35)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.add_child(line)
	_choices.add_child(space)
	return 7.0


## One answer: its key, a mark if it belongs to a quest, the words, and what it pays or costs on the right.
## Returns its height.
func _add_answer(choice: Dictionary, index: int, wide: float, inset: float) -> float:
	var id := str(choice.get("id", ""))
	var words := str(choice.get("label", "Continue"))
	var quest := _is_quest(choice)
	var button := Button.new()
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", _hover)
	button.add_theme_stylebox_override("pressed", _hover)
	button.pressed.connect(_on_choice.bind(id))
	_choices.add_child(button)
	# The amount stands at the end of the label, after two spaces: "Survey: 5 readings  (115 credits)".
	var amount := ""
	var cut := words.rfind("  (")
	var end := words.find(")", cut)
	if cut > 0 and end > 0:
		amount = words.substr(cut + 3, end - cut - 3)
		words = words.left(cut) + words.substr(end + 1).replace("  ", ", ")
	var right := 8.0
	for part: Array in [[amount, 13, UiTheme.TEXT], [str(choice.get("tag", "")), 11, UiTheme.MUTED]]:
		if not (part[0] as String).is_empty():
			right += _side_note(button, part[0], part[1], part[2], right, wide * 0.4) + 8.0
	var text := Label.new()
	text.text = words
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_label(text, 14, UiTheme.MUTED if id == "bye" else (UiTheme.ACCENT if quest and id.get_slice("|", 2) != "job" else UiTheme.TEXT))
	button.add_child(text)
	var room := wide - inset - right
	var tall := maxf(ROW, ceilf(text.get_theme_font("font").get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, room - 4.0, 14).y) + 4.0)
	text.position = Vector2(inset, 0)
	text.size = Vector2(room, tall)
	button.custom_minimum_size.y = tall
	if index <= 9:
		var cap := UiTheme.key_cap(button, str(index))
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.position = Vector2(8, roundf((ROW - cap.get_combined_minimum_size().y) * 0.5))
	if quest:
		var mark := Label.new()
		mark.text = "◆"
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiTheme.apply_label(mark, 10, UiTheme.ACCENT)
		button.add_child(mark)
		mark.position = Vector2(32, 0)
		mark.size.y = ROW
	return tall


## A short text at the right end of an answer. Returns how wide it is.
func _side_note(button: Button, words: String, size_px: int, color: Color, right: float, most: float) -> float:
	var note := Label.new()
	note.text = words
	note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_label(note, size_px, color)
	button.add_child(note)
	var wide := minf(ceilf(note.get_theme_font("font").get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x) + 2.0, most)
	note.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	note.offset_left = -right - wide
	note.offset_right = -right
	return wide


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
		_body.text = "Press {craft_menu} to craft from what is in your bag. Storage crates and workbenches are made of planks and fasteners."
	elif choice_id == "place":
		_body.text = "Place the kit on a foundation. Focus the object and press {pickup_object} to pick it back up."
	elif choice_id == "quest":
		_body.text = "Press {quests}. The outpost needs foundations, walls, a door, a roof, storage, stations, and chest supplies: wood planks, fasteners, stone bricks, iron plates, and a machine frame."
