extends SceneTree

## The player's own keys: changing, saving, clashes, hints on screen and the settings page.

const Keys = preload("res://game/keys.gd")

var _checks := 0
var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("FAIL ", what)


func _key(code: Key, down := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	return event


func _press(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _run() -> void:
	await process_frame
	var session := root.get_node("Session")
	Keys.reset()
	for id in ["scan", "accept_invite", "hide_guide", "aim", "move_forward", "interact"]:
		_check(Keys.standard.has(id), "action %s can be changed" % id)
	_check(Keys.say("Press {scan} or {interact}, not {nothing} {") == "Press U or E, not {nothing} {", "keys in a text")
	for id: String in Keys.standard:
		_check(Keys.clashes(id).is_empty(), "standard key of %s does not clash" % id)

	# Hints on screen change with the key.
	var label := Label.new()
	label.text = "[{interact}] Open"
	root.add_child(label)
	await process_frame
	var narrow := label.get_minimum_size().x
	_check(label.atr(label.text) == "[E] Open", "a label shows the key: " + label.atr(label.text))
	var side := InputEventMouseButton.new()
	side.button_index = MOUSE_BUTTON_XBUTTON1
	side.pressed = true
	Keys.set_key("interact", side)
	await process_frame
	_check(label.atr(label.text) == "[Mouse 4] Open", "a label shows the new key: " + label.atr(label.text))
	_check(label.get_minimum_size().x > narrow, "the label on screen was drawn anew")
	await _press(side)
	_check(Input.is_action_pressed("interact"), "the mouse button works")
	side = side.duplicate()
	side.pressed = false
	await _press(side)
	await _press(_key(KEY_E))
	_check(not Input.is_action_pressed("interact"), "the old key does nothing")
	await _press(_key(KEY_E, false))

	# Saved and read again.
	var cfg := ConfigFile.new()
	Keys.save_to(cfg)
	Keys.reset()
	_check(Keys.name_of("interact") == "E", "back to standard")
	Keys.load_from(cfg)
	_check(Keys.name_of("interact") == "Mouse 4", "read from the settings")
	cfg.set_value("keys", "jump", "nonsense")
	cfg.set_value("keys", "gone_action", "key:65")
	Keys.load_from(cfg)
	_check(Keys.name_of("jump") == "Space", "a broken line is ignored")

	# An action added later gets the player's key and a place on the page.
	Keys.reset()
	cfg.set_value("keys", "roll_away", "key:%d" % KEY_9)
	Keys.load_from(cfg)
	InputMap.add_action("roll_away")
	InputMap.action_add_event("roll_away", _key(KEY_X))
	Keys.take_in()
	_check(Keys.name_of("roll_away") == "9", "a new action gets the saved key")
	var words := {}
	for group: Array in Keys.pages():
		for row: Array in group[1]:
			_check(not words.has(row[0]), "%s is listed once" % row[0])
			words[row[0]] = row[1]
	_check(words.get("roll_away", "") == "Roll Away", "a new action appears by itself")
	_check(words.size() == Keys.standard.size(), "every action is listed")

	# Clashes only where both keys count.
	Keys.reset()
	Keys.set_key("scan", _key(KEY_E))
	_check(Keys.clashes("scan").has("interact") and Keys.clashes("interact").has("scan"), "the same key twice is noticed")
	Keys.set_key("scan", _key(KEY_X))
	_check(not Keys.clashes("scan").has("inventory_split"), "a key of the bag is free in the world")
	Keys.reset()

	# The page itself.
	var menu: CanvasLayer = load("res://scenes/player/in_game_menu.gd").new()
	menu.settings_only = true
	root.add_child(menu)
	await process_frame
	menu.show_settings()
	menu._show_tab("Controls")
	await process_frame
	var page: Control = menu._pages["Controls"]
	(page.buttons.scan as Button).pressed.emit()
	_check(page.status.text.contains("Scanner"), "the page asks for a key")
	await _press(_key(KEY_F7))
	_check(Keys.name_of("scan") == "F7" and page.buttons.scan.text == "F7", "the pressed key is taken")
	await _press(_key(KEY_F7, false))
	var disk := ConfigFile.new()
	disk.load(session.settings_path())
	_check(str(disk.get_value("keys", "scan", "")) == "key:%d" % KEY_F7, "and saved")
	(page.buttons.scan as Button).pressed.emit()
	await _press(_key(KEY_ESCAPE))
	await _press(_key(KEY_ESCAPE, false))
	_check(Keys.name_of("scan") == "F7" and menu.visible, "Esc keeps the key and the page")
	(page.buttons.scan as Button).pressed.emit()
	await _press(_key(KEY_E))
	_check(page.status.text.contains("also used"), "a warning for a key used twice")
	_check(page.notes.scan.visible and page.notes.interact.visible, "both rows are marked")
	(menu.find_child("StandardKeys", true, false) as Button).pressed.emit()
	_check(Keys.name_of("scan") == "U" and not page.notes.scan.visible, "standard keys")
	disk = ConfigFile.new()
	disk.load(session.settings_path())
	_check(not disk.has_section("keys"), "standard keys leave nothing in the settings")
	var motion: CheckButton = menu.find_child("CameraMotion", true, false)
	motion.button_pressed = false
	_check(not session.camera_motion, "camera movement can be turned off")
	motion.button_pressed = true

	# No text on screen names a key by hand: it would be wrong for whoever changed that key.
	var by_hand := RegEx.create_from_string("\"[^\"]*(\\[(LMB|Space|Tab|Ctrl|F[0-9]+|[A-Z])\\]|\\([A-Z]\\)|\\b([Pp]ress|[Hh]old|[Tt]ap|[Hh]it) (Space|Tab|Shift|Ctrl|Alt|F[0-9]+|[A-Z])\\b(?!')|\\b(Space|Shift|Ctrl|Tab|E) (gets|climbs|sinks|dives|rises|boosts|opens))[^\"]*\"")
	for sample in ['"[E] Open"', '"Then press B to build"', '"Scan it (U)"', '"[LMB] Place"']:
		_check(by_hand.search(sample) != null, "the check sees " + sample)
	for folder in ["res://scenes", "res://net", "res://game"]:
		_read_texts(folder, by_hand)
	menu.queue_free()
	print("run_keys_tests checks=%d failed=%d" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _read_texts(folder: String, by_hand: RegEx) -> void:
	for next in DirAccess.get_directories_at(folder):
		_read_texts(folder.path_join(next), by_hand)
	for file in DirAccess.get_files_at(folder):
		if not file.ends_with(".gd") or file.begins_with("ui_capture"):
			continue
		var number := 0
		for line in FileAccess.get_file_as_string(folder.path_join(file)).split("\n"):
			number += 1
			if line.strip_edges().begins_with("#"):
				continue
			var hit := by_hand.search(line)
			if hit != null:
				_check(false, "%s:%d names a key by hand, write {action} instead (see game/keys.gd): %s" % [folder.path_join(file), number, hit.get_string().left(90)])
