extends SceneTree

## The main menu without a window: its pages, at several window sizes, and what a start file changes.

var _failures := 0
var session: Node


func _initialize() -> void:
	OS.set_environment("MENU_WITHOUT_WINDOW", "1")
	call_deferred("_run")


func _run() -> void:
	session = root.get_node("Session")
	var parsed: Dictionary = session.parse_args(PackedStringArray(["--menu", "--character", "alpha", "--dev-token", "dev-alpha", "--port", "7999"]))
	_check(session.launch_mode(parsed, false) == "menu", "--menu opens the menu")
	parsed = session.parse_args(PackedStringArray(["--menu", "--client", "--character", "alpha"]))
	_check(session.launch_mode(parsed, false) == "menu", "--menu counts more than --client")
	_check(session.launch_mode(session.parse_args(PackedStringArray(["--client"])), false) == "client", "--client alone still joins at once")
	session.display_name = ""
	var menu := await _open()
	_check(menu != null, "the menu opens")
	if menu == null:
		_end()
		return
	var names: Array = menu._nav.get_children().filter(func(node: Node) -> bool: return node is Button).map(func(node: Button) -> String: return node.text)
	_check(names == ["CREATE YOUR CHARACTER", "Host a game", "Join a friend", "Character", "Settings", "What's new", "Credits", "Quit"], "the menu offers %s" % [names])
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(960, 540), Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		root.size = size
		for i in 3:
			await process_frame
		var view := root.get_visible_rect()
		_check(view.encloses(menu._nav_scroll.get_global_rect()), "%s: the menu is inside the window" % size)
		for button: Button in menu._nav.get_children().filter(func(node: Node) -> bool: return node is Button):
			if not menu._nav_scroll.get_global_rect().grow(1.0).encloses(button.get_global_rect()):
				_check(false, "%s: %s needs scrolling" % [size, button.text])
		for page: String in menu._pages:
			menu._show_page(page)
			await process_frame
			await process_frame
			var rect: Rect2 = menu._page.get_global_rect()
			_check(view.encloses(rect) and not rect.intersects(menu._nav_scroll.get_global_rect()) and rect.size.x >= 380.0, "%s: %s fits beside the menu, %s" % [size, page, rect])
			_check(menu._page_scroll.get_child(0).size.x <= menu._page_scroll.size.x + 1.0, "%s: %s is not cut off at the side" % [size, page])
	var words := PackedStringArray()
	for label: Label in menu._pages["What's new"].find_children("*", "Label", true, false):
		words.append(label.text)
	var builds := 0
	for word in words:
		builds += 1 if word.begins_with("Build ") and word.substr(6, 1).is_valid_int() else 0
	var history: Array = load("res://game/updates.gd").history()
	_check(builds == history.size() and words[1] == "Build %s" % history[0].build, "What's new shows %d builds and days, newest first" % builds)
	menu._show_page("")
	menu._on_play_pressed()
	_check(menu._open_page == "Character" and not menu._status.text.is_empty(), "PLAY without a name asks for one: '%s'" % menu._status.text)
	menu._on_tab("Settings")
	await process_frame
	_check(menu._settings.open and menu._settings.visible and not menu._settings._pages.has("Character"), "the settings open without a character page")
	_escape()
	await process_frame
	_check(not menu._settings.open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Escape closes them and leaves the mouse free")
	menu._show_page("Credits")
	_escape()
	await process_frame
	_check(menu._open_page.is_empty(), "Escape closes a page")
	# As after a game that a start file opened.
	session.seat = {"address": "127.0.0.1", "port": 7999, "character": "alpha", "token": "dev-alpha", "by_name": false, "name": "alpha", "number": ""}
	menu = await _open()
	_check(session.mode == "menu" and not session.fullscreen, "coming back opens the menu, not the game")
	_check(menu._continue.text == "Continue as alpha" and menu._port.text == str(session.DEFAULT_PORT), "PLAY goes back to the start file's game, hosting has a port of its own")
	session.credential = ""
	menu._on_play_pressed()
	_check(session.port == 7999 and session.character_id == "alpha" and not session.playtest_join and menu._host.disabled, "and joins as the start file's character")
	menu._loading_then_connect = false
	menu._on_failed("test")
	_check(not menu._host.disabled and menu._status.text.contains("test"), "a failed join says why and lets you try again")
	_end()


func _open() -> Node:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await process_frame
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.get("_continue") != null:
			break
	return current_scene if current_scene != null and current_scene.get("_continue") != null else null


func _escape() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_ESCAPE
	press.physical_keycode = KEY_ESCAPE
	press.pressed = true
	root.push_input(press)


func _end() -> void:
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(good: bool, what: String) -> void:
	if good:
		print("PASS ", what)
		return
	printerr("FAIL ", what)
	_failures += 1
