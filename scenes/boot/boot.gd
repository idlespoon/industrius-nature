extends Node

const WORLD := "res://scenes/world/industrial_frontier.tscn"

var _status: Label
var _address: LineEdit
var _port: LineEdit
var _name: LineEdit
var _tag: LineEdit
var _model: OptionButton
var _skin: OptionButton
var _hair: OptionButton
var _preview: SubViewportContainer
var _connect: Button
var _waiting := false


func _world_path() -> String:
	if not Session.world_scene.is_empty():
		return Session.world_scene
	return WORLD


func _ready() -> void:
	var parsed := Session.parse_args(Session.command_args())
	Session.apply(parsed)
	_place_window(parsed)
	var headless := DisplayServer.get_name() == "headless"
	Session.mode = Session.launch_mode(parsed, headless)
	if Session.mode == "server":
		get_tree().call_deferred("change_scene_to_file", _world_path())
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
	Session.restore_window()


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
	Session.apply_display_settings()
	get_window().content_scale_factor = Session.ui_scale
	if int(parsed.window_x) < 0 or int(parsed.window_y) < 0:
		return
	DisplayServer.window_set_position(Vector2i(int(parsed.window_x), int(parsed.window_y)))


func _build_ui(show_form: bool) -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.name = "LoginRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.16, 0.16, 0.17, 1)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var scroll := ScrollContainer.new()
	scroll.name = "LoginScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	center.add_child(scroll)
	_fit_login_scroll(scroll)
	call_deferred("_fit_login_scroll", scroll)
	get_viewport().size_changed.connect(_fit_login_scroll.bind(scroll))
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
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
		hint.text = "Enter the server address, port, username, and optional 4-digit number. The saved credential stays on this computer."
		box.add_child(hint)
		box.add_child(_label("Server address"))
		_address = LineEdit.new()
		_address.placeholder_text = "hostname or IP"
		var cfg := ConfigFile.new()
		if cfg.load(Session.settings_path()) == OK:
			_address.text = str(cfg.get_value("client", "address", ""))
		box.add_child(_address)
		var port_name := HBoxContainer.new()
		port_name.add_theme_constant_override("separation", 8)
		box.add_child(port_name)
		var port_col := VBoxContainer.new()
		port_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		port_col.add_theme_constant_override("separation", 4)
		port_name.add_child(port_col)
		port_col.add_child(_label("Server port"))
		_port = LineEdit.new()
		_port.text = str(Session.port)
		port_col.add_child(_port)
		var name_col := VBoxContainer.new()
		name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_col.add_theme_constant_override("separation", 4)
		port_name.add_child(name_col)
		name_col.add_child(_label("Username"))
		_name = LineEdit.new()
		var saved_identity := Session.split_public_name(Session.display_name)
		_name.text = str(saved_identity.get("username", Session.display_name))
		name_col.add_child(_name)
		var tag_col := VBoxContainer.new()
		tag_col.custom_minimum_size = Vector2(92, 0)
		tag_col.add_theme_constant_override("separation", 4)
		port_name.add_child(tag_col)
		tag_col.add_child(_label("Number"))
		_tag = LineEdit.new()
		_tag.placeholder_text = "7447"
		_tag.max_length = 4
		_tag.text = Session.discriminator
		if _tag.text.is_empty() and str(saved_identity.get("discriminator", "")).length() == 4:
			_tag.text = str(saved_identity.get("discriminator", ""))
		tag_col.add_child(_tag)
		var look := HBoxContainer.new()
		look.add_theme_constant_override("separation", 8)
		box.add_child(look)
		var model_col := VBoxContainer.new()
		model_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		model_col.add_theme_constant_override("separation", 4)
		look.add_child(model_col)
		model_col.add_child(_label("Character model"))
		_model = OptionButton.new()
		var catalog := load("res://game/character_catalog.gd")
		for model_id in catalog.model_ids():
			_model.add_item(str(catalog.MODEL_LABELS[model_id]))
			_model.set_item_metadata(_model.item_count - 1, model_id)
			if str(model_id) == catalog.sanitize_model(Session.model_id):
				_model.select(_model.item_count - 1)
		model_col.add_child(_model)
		var skin_col := VBoxContainer.new()
		skin_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skin_col.add_theme_constant_override("separation", 4)
		look.add_child(skin_col)
		skin_col.add_child(_label("Skin tone"))
		_skin = OptionButton.new()
		for tone_id in catalog.TONES:
			_skin.add_item(str(catalog.TONES[tone_id]))
			_skin.set_item_metadata(_skin.item_count - 1, tone_id)
			if str(tone_id) == catalog.sanitize_skin(Session.skin_id):
				_skin.select(_skin.item_count - 1)
		skin_col.add_child(_skin)
		var hair_col := VBoxContainer.new()
		hair_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hair_col.add_theme_constant_override("separation", 4)
		look.add_child(hair_col)
		hair_col.add_child(_label("Hair"))
		_hair = OptionButton.new()
		hair_col.add_child(_hair)
		_model.item_selected.connect(func(_index: int) -> void: _refresh_hair_and_preview())
		_skin.item_selected.connect(func(_index: int) -> void: _refresh_preview())
		_hair.item_selected.connect(func(_index: int) -> void: _refresh_preview())
		_refresh_hair_and_preview()
		var preview_script := load("res://scenes/player/character_preview.gd")
		_preview = preview_script.new()
		box.add_child(_preview)
		call_deferred("_refresh_preview")
		_connect = Button.new()
		_connect.text = "Connect"
		_connect.pressed.connect(_on_connect_pressed)
		_connect.disabled = false
		box.add_child(_connect)
		var actions := HBoxContainer.new()
		actions.add_theme_constant_override("separation", 8)
		box.add_child(actions)
		var fresh := Button.new()
		fresh.text = "New character"
		fresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fresh.pressed.connect(_on_new_character)
		actions.add_child(fresh)
		var quit := Button.new()
		quit.text = "Quit"
		quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quit.pressed.connect(func() -> void: get_tree().quit())
		actions.add_child(quit)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(420, 0)
	_status.text = "Not connected." if show_form else "Connecting to %s:%d" % [Session.address, Session.port]
	box.add_child(_status)


func _fit_login_scroll(scroll: ScrollContainer) -> void:
	if scroll == null or not is_instance_valid(scroll):
		return
	var view := get_viewport().get_visible_rect().size
	if view.x < 64.0 or view.y < 64.0:
		return
	var width := minf(460.0, maxf(320.0, view.x - 32.0))
	var height := minf(view.y - 24.0, maxf(240.0, view.y - 24.0))
	scroll.custom_minimum_size = Vector2(width, height)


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
		var split := Session.split_public_name(cli_name)
		Session.display_name = str(split.get("username", cli_name))
		if str(split.get("discriminator", "")).length() == 4:
			Session.discriminator = str(split.get("discriminator", ""))
	var cli_tag := str(parsed.get("discriminator", "")).strip_edges()
	if not cli_tag.is_empty():
		Session.discriminator = cli_tag
	var name_problem := Session.validate_display_name(Session.display_name)
	if not name_problem.is_empty():
		Session.last_fail_reason = name_problem
	var tag_problem := Session.validate_discriminator(Session.discriminator, true)
	if Session.last_fail_reason.is_empty() and not tag_problem.is_empty():
		Session.last_fail_reason = tag_problem


func _on_connect_pressed() -> void:
	var address_problem := Session.validate_address(_address.text)
	if not address_problem.is_empty():
		_status.text = address_problem
		return
	var port_problem := Session.validate_port_text(_port.text)
	if not port_problem.is_empty():
		_status.text = port_problem
		return
	var typed := Session.split_public_name(_name.text)
	var username := str(typed.get("username", _name.text)).strip_edges()
	var tag := _tag.text.strip_edges() if _tag else ""
	if tag.is_empty() and str(typed.get("discriminator", "")).length() == 4:
		tag = str(typed.get("discriminator", ""))
	_name.text = username
	if _tag:
		_tag.text = tag
	var name_problem := Session.validate_display_name(username)
	if not name_problem.is_empty():
		_status.text = name_problem
		return
	var tag_problem := Session.validate_discriminator(tag, true)
	if not tag_problem.is_empty():
		_status.text = tag_problem
		return
	Session.address = _address.text.strip_edges()
	Session.port = int(_port.text.strip_edges())
	Session.display_name = username
	Session.discriminator = tag
	if _model:
		Session.model_id = str(_model.get_item_metadata(_model.selected))
	if _skin:
		Session.skin_id = str(_skin.get_item_metadata(_skin.selected))
	if _hair and _hair.selected >= 0:
		Session.hair_id = str(_hair.get_item_metadata(_hair.selected))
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
		var tag_problem := Session.validate_discriminator(Session.discriminator, true)
		if not tag_problem.is_empty():
			_on_failed(tag_problem)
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
	get_tree().call_deferred("change_scene_to_file", _world_path())


func _refresh_hair_and_preview() -> void:
	if _model == null or _hair == null:
		return
	var catalog := load("res://game/character_catalog.gd")
	var model_id := str(_model.get_item_metadata(_model.selected))
	var previous := Session.hair_id
	if _hair.selected >= 0:
		previous = str(_hair.get_item_metadata(_hair.selected))
	_hair.clear()
	for hair_id in catalog.hair_ids_for(model_id):
		_hair.add_item(str(catalog.HAIR_LABELS[hair_id]))
		_hair.set_item_metadata(_hair.item_count - 1, hair_id)
		if str(hair_id) == previous:
			_hair.select(_hair.item_count - 1)
	if _hair.selected < 0 and _hair.item_count > 0:
		_hair.select(0)
	_refresh_preview()


func _refresh_preview() -> void:
	if _preview == null or not _preview.has_method("show_appearance"):
		return
	if _model == null or _skin == null or _hair == null or _hair.selected < 0:
		return
	_preview.show_appearance(
		str(_model.get_item_metadata(_model.selected)),
		str(_skin.get_item_metadata(_skin.selected)),
		str(_hair.get_item_metadata(_hair.selected))
	)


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
