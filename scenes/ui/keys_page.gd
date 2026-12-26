extends VBoxContainer

## Settings, Controls: every action of the game with its key. Click a key, then press the new one.

const Keys = preload("res://game/keys.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")

var buttons := {}
var notes := {}
var status := Label.new()
var asking := ""


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	add_child(top)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(status, 13)
	top.add_child(status)
	var standard := Button.new()
	standard.name = "StandardKeys"
	standard.text = "Standard keys"
	UiTheme.apply_button(standard)
	standard.pressed.connect(func() -> void:
		asking = ""
		Keys.reset()
		_keep("All keys are back to standard."))
	top.add_child(standard)
	var fixed := Label.new()
	fixed.text = "These stay as they are: Esc for the menu, ~ for the admin console, the mouse wheel, 1 to 9 for answers in a talk, and in the bag Shift+click to transfer, right-click to place one and Shift+right-click to split."
	fixed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(fixed, 12, UiTheme.MUTED)
	add_child(fixed)
	visibility_changed.connect(refresh)
	refresh()


## Also adds the actions that came after this page was made, such as the powers of a class.
func refresh() -> void:
	asking = ""
	for group: Array in Keys.pages():
		var rows: Array = group[1].filter(func(row: Array) -> bool: return not buttons.has(row[0]))
		if rows.is_empty():
			continue
		var box := get_node_or_null(NodePath(str(group[0]))) as VBoxContainer
		if box == null:
			box = VBoxContainer.new()
			box.name = str(group[0])
			box.add_theme_constant_override("separation", 6)
			add_child(box)
			var title := Label.new()
			title.text = group[0]
			UiTheme.apply_title(title, 14, UiTheme.ACCENT)
			box.add_child(title)
		for row: Array in rows:
			box.add_child(_row(row[0], row[1]))
	_show_all("Click a key to change it.")


func _row(action: String, words: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	side.add_theme_constant_override("separation", 0)
	row.add_child(side)
	var label := Label.new()
	label.text = words
	UiTheme.apply_label(label, 13)
	side.add_child(label)
	var note := Label.new()
	note.visible = false
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(note, 11, UiTheme.DANGER)
	side.add_child(note)
	var button := Button.new()
	button.custom_minimum_size.x = 170
	button.focus_mode = Control.FOCUS_NONE
	UiTheme.apply_button(button)
	button.pressed.connect(func() -> void:
		asking = action
		_show_all("Press a key or a mouse button for: %s. Esc keeps the old one." % Keys.label_of(action)))
	row.add_child(button)
	buttons[action] = button
	notes[action] = note
	return row


func _show_all(said: String) -> void:
	for action: String in buttons:
		(buttons[action] as Button).text = "Press a key" if action == asking else Keys.names_of(action)
		var others := _others(action)
		var note: Label = notes[action]
		note.visible = not others.is_empty()
		note.text = "Same key as: " + others
	status.text = said


func _others(action: String) -> String:
	return "; ".join(PackedStringArray(Keys.clashes(action).map(func(other: String) -> String: return Keys.label_of(other))))


func _keep(said: String) -> void:
	get_node("/root/Session").save_client_settings()
	_show_all(said)


## While a key is asked for, the next key or mouse button is the answer and does nothing else.
func _input(event: InputEvent) -> void:
	if asking.is_empty() or not (event is InputEventKey or event is InputEventMouseButton) or not is_visible_in_tree():
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey and KEY_ESCAPE in [event.physical_keycode, event.keycode]:
		asking = ""
		_show_all("Click a key to change it.")
		return
	if Keys.code_of(event).is_empty():
		status.text = "That one cannot be used. Press another key or mouse button."
		return
	var action := asking
	asking = ""
	Keys.set_key(action, event)
	var said := "%s: %s." % [Keys.label_of(action), Keys.names_of(action)]
	if not _others(action).is_empty():
		said += " This key is also used for: %s." % _others(action)
	_keep(said)
