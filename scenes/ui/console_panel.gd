extends CanvasLayer

## The window of the admin console: what was said, a line to type in, and what Tab would complete.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Keys = preload("res://game/keys.gd")
const Password = preload("res://net/admin_password.gd")
const COLORS := {"ok": UiTheme.TEXT, "error": UiTheme.DANGER, "info": UiTheme.MUTED, "typed": UiTheme.CYAN}
const KEEP := 60
## A dead key left of 1 joins with the letter typed after it.
const PLAIN := {"â": "a", "ê": "e", "î": "i", "ô": "o", "û": "u", "à": "a", "è": "e", "ì": "i", "ò": "o", "ù": "u", "ã": "a", "õ": "o", "ñ": "n", "ĉ": "c", "ĝ": "g", "ĥ": "h", "ŝ": "s", "ŵ": "w"}

var _back: PanelContainer
var _log: RichTextLabel
var _entry: LineEdit
var _hint: Label
var _history: Array[String] = []
var _at := 0
var _draft := ""
var _mouse_was := Input.MOUSE_MODE_CAPTURED
var _asking := "" # "", "wait" for the server's word, "choose", "again" or "ask"
var _waits := 0
var _first := ""
var _salt := PackedByteArray()
var _question := PackedByteArray()
var _found: Array[String] = [] # what Tab goes through
var _pick := -1
var _head := ""


func _ready() -> void:
	layer = 110
	visible = false
	_back = PanelContainer.new()
	_back.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_back.add_theme_stylebox_override("panel", UiTheme.panel_style())
	add_child(_back)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	_back.add_child(rows)
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.selection_enabled = true
	_log.focus_mode = Control.FOCUS_NONE
	_log.add_theme_font_size_override("normal_font_size", 14)
	rows.add_child(_log)
	_hint = Label.new()
	_hint.clip_text = true
	UiTheme.apply_label(_hint, 12, UiTheme.MUTED)
	rows.add_child(_hint)
	_entry = LineEdit.new()
	_entry.max_length = 200
	_entry.keep_editing_on_text_submit = true
	_entry.context_menu_enabled = false
	UiTheme.apply_line_edit(_entry)
	_entry.text_submitted.connect(_submit)
	_entry.text_changed.connect(_typed)
	rows.add_child(_entry)
	DevConsole.said.connect(write)
	get_viewport().size_changed.connect(_fit)
	_fit()
	write(Keys.say("Admin console. Type admin to switch the test tools on, help for a list, Tab to complete a name, Up for earlier lines. {admin_console} or Esc closes it."), "info")


func _fit() -> void:
	_back.offset_bottom = clampf(get_viewport().get_visible_rect().size.y * 0.5, 220.0, 520.0)


func open() -> void:
	_mouse_was = Input.mouse_mode
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_entry.clear()
	_entry.grab_focus()
	_entry.edit()
	_ask_nothing()


func close() -> void:
	if not visible:
		return
	visible = false
	_ask_nothing()
	_entry.clear()
	_entry.release_focus()
	# Back in a menu, the mouse stays free.
	Input.mouse_mode = _mouse_was if DevConsole._me() != null else Input.MOUSE_MODE_VISIBLE


func write(text: String, kind := "ok") -> void:
	_log.push_color(COLORS.get(kind, UiTheme.TEXT))
	_log.add_text(text + "\n")
	_log.pop()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or DevConsole.is_console_key(event):
		return
	match event.keycode:
		KEY_ESCAPE:
			if _asking.is_empty():
				close()
			else:
				write("Cancelled.", "info")
				_ask_nothing()
		KEY_TAB:
			_complete(-1 if event.shift_pressed else 1)
		KEY_UP:
			_older(-1)
		KEY_DOWN:
			_older(1)
		KEY_PAGEUP, KEY_PAGEDOWN:
			var bar := _log.get_v_scroll_bar()
			bar.value += bar.page * (-0.8 if event.keycode == KEY_PAGEUP else 0.8)
		_:
			# A click on the text above takes the cursor out of the line.
			if not _entry.is_editing():
				_entry.grab_focus()
				_entry.edit()
			return
	get_viewport().set_input_as_handled()


func _submit(line: String) -> void:
	if _asking == "wait":
		return # it stays, hidden, until the server has said what it asks for
	_entry.clear()
	_forget_found()
	if not _asking.is_empty():
		_password(line)
		return
	line = line.strip_edges()
	if line.is_empty():
		return
	var word := line.get_slice(" ", 0).to_lower()
	if word == "admin" and line.length() > 5:
		# It would stay on the screen and in the history.
		write("Type only: admin. The password is asked for on the next line, where nobody can read it.", "error")
		return
	if _history.is_empty() or _history[-1] != line:
		_history.append(line)
		if _history.size() > KEEP:
			_history.pop_front()
	_at = _history.size()
	write("> " + line, "typed")
	match word:
		"admin":
			DevConsole.request_login.rpc_id(1)
			_wait()
		"password":
			DevConsole.request_login.rpc_id(1, true)
			_wait()
		"clear":
			_log.clear()
		"close", "exit", "quit":
			close()
		"help", "?":
			write(DevConsole.commands.help(line.substr(word.length()).strip_edges()))
		"report":
			var text := line.substr(word.length()).strip_edges()
			if text == "open":
				DirAccess.make_dir_recursive_absolute(DevConsole.reports.FOLDER)
				OS.shell_open(ProjectSettings.globalize_path(DevConsole.reports.FOLDER))
			else:
				write(await DevConsole.reports.write(text, self))
		_:
			DevConsole.send(line)


func _typed(text: String) -> void:
	_forget_found()
	if _asking.is_empty() and not text.is_empty():
		var first := text.left(1)
		if PLAIN.has(first) or first in ["^", "`", "´", "~", "°"]:
			_entry.text = str(PLAIN.get(first, "")) + text.substr(1)
			_entry.caret_column = _entry.text.length()
	_show_hint()


# --- password ----------------------------------------------------------------------------------

## Whatever is typed from now on may be a password already, so nobody can read it.
func _wait() -> void:
	_asking = "wait"
	_entry.secret = true
	_show_hint()
	_waits += 1
	var mine := _waits
	await get_tree().create_timer(20.0, true, false, true).timeout
	if _asking == "wait" and _waits == mine:
		_ask_nothing()
		write("The server did not answer. Try again.", "error")


func login(state: String, text: String, salt: PackedByteArray, question: PackedByteArray) -> void:
	_salt = salt
	_question = question
	if state in ["choose", "ask"]:
		if not visible or _asking.is_empty():
			return # cancelled meanwhile
		if _asking != "wait":
			_entry.clear()
		_asking = state
		_entry.secret = true
		if state == "choose":
			write("Choose an admin password for the games you host on this computer. It is not shown, and only a hash of it is saved here.", "info")
		_show_hint()
		return
	_ask_nothing()
	write(text, "ok" if state == "in" else "error")


func _password(typed: String) -> void:
	match _asking:
		"choose":
			var problem := Password.problem(typed)
			if not problem.is_empty():
				write(problem, "error")
				return
			_first = typed
			_asking = "again"
			_show_hint()
		"again":
			var same := typed == _first
			_ask_nothing()
			if not same:
				write("The two were not the same. Type admin to try again.", "error")
				return
			var salt := Password.fresh_bytes(16)
			DevConsole.choose_password.rpc_id(1, salt, Password.stored_key(typed, salt))
		"ask":
			var proof := Password.proof(typed, _salt, _question)
			_ask_nothing()
			DevConsole.answer_login.rpc_id(1, proof)


func _ask_nothing() -> void:
	_asking = ""
	_first = ""
	_entry.secret = false
	_entry.clear()
	_show_hint()


# --- history and Tab ---------------------------------------------------------------------------

func _older(step: int) -> void:
	if not _asking.is_empty() or _history.is_empty():
		return
	if _at >= _history.size():
		_draft = _entry.text
	_at = clampi(_at + step, 0, _history.size())
	_put(_draft if _at == _history.size() else _history[_at])


func _put(text: String) -> void:
	_entry.text = text
	_entry.caret_column = text.length()
	_show_hint()


func _forget_found() -> void:
	_found.clear()
	_pick = -1


func _complete(step: int) -> void:
	if not _asking.is_empty():
		return
	if _found.is_empty():
		var out: Dictionary = DevConsole.commands.complete(_entry.text)
		_found.assign(out.names)
		_head = str(out.head)
		if _found.is_empty():
			return
		if _found.size() == 1:
			var only := _found[0]
			_put(_head + only + " ")
			_forget_found()
			return
		var common := _found[0]
		for one in _found:
			while not one.begins_with(common):
				common = common.left(-1)
		if common.length() > str(out.word).length() and common.begins_with(str(out.word).to_lower()):
			# As far as all of them agree. The next Tab goes through them.
			_put(_head + common)
			_forget_found()
			return
	_pick = wrapi(_pick + step, 0, _found.size()) if _pick >= 0 or step > 0 else _found.size() - 1
	_put(_head + _found[_pick])


func _show_hint() -> void:
	match _asking:
		"wait":
			_hint.text = "One moment. What you type is hidden. Esc cancels."
		"choose":
			_hint.text = "New admin password, at least %d characters. Esc cancels." % Password.MIN_LENGTH
		"again":
			_hint.text = "The same password once more."
		"ask":
			_hint.text = "Admin password. Esc cancels."
		_:
			_hint.text = DevConsole.commands.hint(_entry.text)
	_entry.placeholder_text = "Password" if not _asking.is_empty() else ("" if DevConsole.admin else "Type admin")
