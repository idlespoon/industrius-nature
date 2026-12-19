extends Node

const WORLD := "res://scenes/world/test_range.tscn"

var _status: Label
var _address: LineEdit
var _port: LineEdit
var _name: LineEdit
var _model: OptionButton
var _skin: OptionButton
var _connect: Button
var _waiting := false


func _ready() -> void:
	var parsed := Session.parse_args(Session.command_args())
	Session.apply(parsed)
	_place_window(parsed)
	var headless := DisplayServer.get_name() == "headless"
	Session.mode = Session.launch_mode(parsed, headless)
	if Session.mode == "server":
		get_tree().call_deferred("change_scene_to_file", WORLD)
		return
	if Session.mode == "menu":
		Session.load_client_settings()
	elif Session.mode == "client":
		_prepare_client_identity(parsed)
	_build_ui(Session.mode == "menu")
	Session.client_connected.connect(_on_connected)
	Session.client_failed.connect(_on_failed)
	Session.join_rejected.connect(_on_failed)
	if Session.mode == "menu" and not Session.last_fail_reason.is_empty():
		_status.text = "Connection failed: %s" % Session.last_fail_reason
		Session.last_fail_reason = ""
	if Session.mode == "client":
		_connect_once()


func _process(_delta: float) -> void:
	if not _waiting:
		return
	if Session.connection_timed_out():
		_waiting = false
		Session.cancel_connection()
		_on_failed("Connection timed out. Check the address, port, and that the server is running.")


func _place_window(parsed: Dictionary) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.max_fps = 60
	get_window().content_scale_factor = Session.ui_scale
	if int(parsed.window_x) < 0 or int(parsed.window_y) < 0:
		return
	DisplayServer.window_set_position(Vector2i(int(parsed.window_x), int(parsed.window_y)))


func _build_ui(show_form: bool) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(24, 24)
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 6)
	layer.add_child(box)
	var title := Label.new()
	title.text = "Industrius Nature"
	box.add_child(title)
	var version := Label.new()
	version.text = "Build %s" % BuildInfo.VERSION
	box.add_child(version)
	if show_form:
		var hint := Label.new()
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(420, 0)
		hint.text = "Enter the server address, port, and a character name. The saved character credential stays on this computer."
		box.add_child(hint)
		box.add_child(_label("Server address"))
		_address = LineEdit.new()
		_address.placeholder_text = "hostname or IP"
		var cfg := ConfigFile.new()
		if cfg.load(Session.settings_path()) == OK:
			_address.text = str(cfg.get_value("client", "address", ""))
		box.add_child(_address)
		box.add_child(_label("Server port"))
		_port = LineEdit.new()
		_port.text = str(Session.port)
		box.add_child(_port)
		box.add_child(_label("Character name"))
		_name = LineEdit.new()
		_name.text = Session.display_name
		box.add_child(_name)
		box.add_child(_label("Character model"))
		_model = OptionButton.new()
		var catalog := load("res://game/character_catalog.gd")
		for model_id in catalog.model_ids():
			_model.add_item(str(catalog.MODEL_LABELS[model_id]))
			_model.set_item_metadata(_model.item_count - 1, model_id)
			if str(model_id) == Session.model_id:
				_model.select(_model.item_count - 1)
		box.add_child(_model)
		box.add_child(_label("Character skin"))
		_skin = OptionButton.new()
		for skin_id in catalog.PLAYER_SKINS:
			_skin.add_item(str(catalog.SKIN_LABELS[skin_id]))
			_skin.set_item_metadata(_skin.item_count - 1, skin_id)
			if str(skin_id) == Session.skin_id:
				_skin.select(_skin.item_count - 1)
		box.add_child(_skin)
		_connect = Button.new()
		_connect.text = "Connect"
		_connect.pressed.connect(_on_connect_pressed)
		_connect.disabled = false
		box.add_child(_connect)
		var fresh := Button.new()
		fresh.text = "New character"
		fresh.pressed.connect(_on_new_character)
		box.add_child(fresh)
		var quit := Button.new()
		quit.text = "Quit"
		quit.pressed.connect(func() -> void: get_tree().quit())
		box.add_child(quit)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(420, 0)
	_status.text = "Not connected." if show_form else "Connecting to %s:%d" % [Session.address, Session.port]
	box.add_child(_status)


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _on_new_character() -> void:
	Session.clear_local_identity()
	_status.text = "Local character credential cleared. The next connect creates a new character."


func _prepare_client_identity(parsed: Dictionary) -> void:
	var wants_dev := not Session.character_id.is_empty() or not Session.dev_token.is_empty() or Session.drive or Session.watch or Session.prod_watch
	var cli_name := str(parsed.get("display_name", "")).strip_edges()
	if wants_dev or (Session.allow_dev_auth and cli_name.is_empty()):
		Session.playtest_join = false
		return
	Session.playtest_join = true
	Session.load_client_settings()
	if not cli_name.is_empty():
		Session.display_name = cli_name
	var name_problem := Session.validate_display_name(Session.display_name)
	if not name_problem.is_empty():
		Session.last_fail_reason = name_problem


func _on_connect_pressed() -> void:
	var address_problem := Session.validate_address(_address.text)
	if not address_problem.is_empty():
		_status.text = address_problem
		return
	var port_problem := Session.validate_port_text(_port.text)
	if not port_problem.is_empty():
		_status.text = port_problem
		return
	var name_problem := Session.validate_display_name(_name.text)
	if not name_problem.is_empty():
		_status.text = name_problem
		return
	Session.address = _address.text.strip_edges()
	Session.port = int(_port.text.strip_edges())
	Session.display_name = _name.text.strip_edges()
	if _model:
		Session.model_id = str(_model.get_item_metadata(_model.selected))
	if _skin:
		Session.skin_id = str(_skin.get_item_metadata(_skin.selected))
	Session.playtest_join = true
	Session.save_client_settings()
	_status.text = "Connecting..."
	if _connect:
		_connect.disabled = true
	_connect_once()


func _connect_once() -> void:
	if Session.playtest_join:
		var name_problem := Session.validate_display_name(Session.display_name)
		if not name_problem.is_empty():
			_on_failed(name_problem)
			return
		var credential_problem := Session.validate_credential(Session.credential)
		if not credential_problem.is_empty():
			_on_failed(credential_problem)
			return
	_waiting = true
	var err := Session.start_client()
	if err != OK:
		_waiting = false
		var reason := Session.validate_address(Session.address)
		if reason.is_empty():
			reason = error_string(err)
		_on_failed(reason)


func _on_connected() -> void:
	_waiting = false
	if _status:
		_status.text = "Connected. Joining..."
	get_tree().call_deferred("change_scene_to_file", WORLD)


func _on_failed(reason: String) -> void:
	_waiting = false
	Session.last_fail_reason = reason
	if _connect:
		_connect.disabled = false
	if _status:
		_status.text = "Connection failed: %s" % reason
	if not Session.report_path.is_empty():
		Session.write_report("FAIL connect %s" % reason)
		get_tree().quit(1)
