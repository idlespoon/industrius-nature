extends Node

const WarmUp = preload("res://game/warm_up.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
## What a server or client started from a command line uses when it names no world.
const WORLD := "res://scenes/world/industrial_frontier.tscn"
## The game itself: what the start menu and packaged builds play, on client and server alike.
const GAME_WORLD := "res://scenes/world/galaxy.tscn"
const FORM_WIDTH := 440.0
const LOOK_WIDTH := 330.0
const FRESH_SURE := "Give up my character"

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
var _host: Button
var _host_deadline := 0.0
var _waiting := false
var _columns: BoxContainer
var _backdrop: ColorRect
var _fresh: Button
var _loading: ProgressBar
var _credits: Control
const CREDITS: PackedStringArray = [
	"Hover car models by Papptimus, CC BY 4.0 (creativecommons.org/licenses/by/4.0), converted and recolored",
	"Characters, animations, ships, guns and sci-fi models by Quaternius",
	"Buildings, props, effects and interface sounds by Kenney (kenney.nl)",
	"Icons from the polyperfect Low Poly Icon Pack",
	"Terrain3D by Cory Petkovsek, Roope Palmroos and contributors, MIT license",
	"Made with Godot Engine, MIT license (godotengine.org/license)",
]
## World being read from disk in the background, so that joining does not freeze the window.
var _loading_path := ""
var _loading_then_connect := false


func _world_path() -> String:
	if not Session.world_scene.is_empty():
		return Session.world_scene
	return GAME_WORLD if OS.has_feature("template") or Session.mode == "menu" else WORLD


func _ready() -> void:
	var parsed := Session.parse_args(Session.command_args())
	Session.apply(parsed)
	_place_window(parsed)
	# A test can use the menu without a window.
	var headless := DisplayServer.get_name() == "headless" and not OS.has_environment("MENU_WITHOUT_WINDOW")
	Session.mode = Session.launch_mode(parsed, headless)
	if Session.mode == "server":
		get_tree().call_deferred("change_scene_to_file", _world_path())
		return
	UiTheme.install()
	# A lost game can end while it still holds the mouse.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
	AudioManager.set_scene_music("Title")


## The server describes its world to a player as soon as they connect, so the world has to be read from
## disk before that.
func _load_world() -> void:
	if _loading_path == _world_path():
		return
	_loading_path = _world_path()
	WarmUp.start(_loading_path, Session.model_id, Session.hair_id)
	# A running 3D picture makes the renderer redo its work after every file read, ten times the reading itself.
	if _preview != null:
		_preview.pause(true)
	_loading.value = 0.0
	_loading.visible = true


func _process(_delta: float) -> void:
	var read := 1.0
	if not _loading_path.is_empty():
		read = WarmUp.step()
		_loading.value = read
	if _loading_then_connect and read >= 1.0:
		_loading_then_connect = false
		_status.text = "Boarding your ship..."
		# Let the message reach the screen, because building the world takes a moment.
		await get_tree().process_frame
		await get_tree().process_frame
		_connect_now()
		return
	if _host_deadline > 0.0:
		_wait_for_host()
		return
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
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.01, 0.02, 0.04, 1)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if DisplayServer.get_name() != "headless":
		var space := ShaderMaterial.new()
		space.shader = load("res://scenes/boot/space_backdrop.gdshader")
		_backdrop.material = space
	root.add_child(_backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var scroll := ScrollContainer.new()
	scroll.name = "LoginScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	center.add_child(scroll)
	_columns = BoxContainer.new()
	_columns.add_theme_constant_override("separation", 20)
	_columns.alignment = BoxContainer.ALIGNMENT_CENTER
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_columns)
	_fit_login_scroll(scroll)
	call_deferred("_fit_login_scroll", scroll)
	get_viewport().size_changed.connect(_fit_login_scroll.bind(scroll))
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(FORM_WIDTH, 0)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_theme_constant_override("separation", 6)
	_columns.add_child(box)
	var title := Label.new()
	title.text = "INDUSTRIUS NATURE"
	UiTheme.apply_title(title, 32, Color.WHITE)
	box.add_child(title)
	var tagline := Label.new()
	tagline.text = "Your ship.  Your trade.  Five star systems."
	UiTheme.apply_label(tagline, 14, UiTheme.CYAN)
	box.add_child(tagline)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(FORM_WIDTH, 0)
	_status.text = "Choose a name and press Play." if show_form else "Connecting to %s:%d" % [Session.address, Session.port]
	UiTheme.apply_label(_status, 14, UiTheme.ACCENT)
	box.add_child(_status)
	_loading = ProgressBar.new()
	_loading.custom_minimum_size = Vector2(FORM_WIDTH - 10.0, 8)
	_loading.max_value = 1.0
	_loading.visible = false
	UiTheme.apply_bar(_loading, UiTheme.CYAN)
	box.add_child(_loading)
	if not show_form:
		return
	var saved_identity := Session.split_public_name(Session.display_name)
	var you := _section(box, "PILOT")
	var name_row := _row(you)
	_name = _field(name_row, "Username", str(saved_identity.get("username", Session.display_name)), "2 to 24 letters")
	_name.max_length = 24
	_tag = _field(name_row, "Number (optional)", Session.discriminator, "7447", 128)
	_tag.max_length = 4
	if _tag.text.is_empty() and str(saved_identity.get("discriminator", "")).length() == 4:
		_tag.text = str(saved_identity.get("discriminator", ""))
	_host = Button.new()
	_host.text = "PLAY"
	_host.custom_minimum_size.y = 42
	_host.tooltip_text = "Starts a game on this PC and joins it. Friends can join at your address while you play."
	_host.pressed.connect(_on_host_pressed)
	UiTheme.apply_primary(_host)
	you.add_child(_host)
	var friend := _section(box, "JOIN A FRIEND")
	var where := _row(friend)
	var cfg := ConfigFile.new()
	var saved_address := str(cfg.get_value("client", "address", "")) if cfg.load(Session.settings_path()) == OK else ""
	_address = _field(where, "Their address", saved_address, "hostname or IP")
	_port = _field(where, "Port", str(Session.port), "7777", 84)
	_connect = Button.new()
	_connect.text = "Connect"
	_connect.pressed.connect(_on_connect_pressed)
	friend.add_child(_connect)
	var actions := _row(box)
	_fresh = Button.new()
	_fresh.text = "New character"
	_fresh.tooltip_text = "Your next game starts from the beginning. The old character can not be brought back."
	_fresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fresh.pressed.connect(_on_new_character)
	actions.add_child(_fresh)
	var credits := Button.new()
	credits.text = "Credits"
	credits.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	credits.pressed.connect(func() -> void: _credits.visible = true)
	actions.add_child(credits)
	var quit := Button.new()
	quit.text = "Quit"
	quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit.pressed.connect(func() -> void: get_tree().quit())
	actions.add_child(quit)
	var version := Label.new()
	version.text = "Build %s" % BuildInfo.VERSION
	UiTheme.apply_label(version, 11, UiTheme.MUTED)
	box.add_child(version)
	_columns.add_child(_appearance_panel())
	_credits = _credits_panel()
	root.add_child(_credits)
	call_deferred("_refresh_preview")


## Who made what the game is built from. The licences of some of it ask for this.
func _credits_panel() -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.01, 0.02, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.visible = false
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var holder := VBoxContainer.new()
	holder.custom_minimum_size = Vector2(560, 0)
	center.add_child(holder)
	var box := _section(holder, "CREDITS")
	for line: String in CREDITS:
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(530, 0)
		UiTheme.apply_label(label, 14, UiTheme.TEXT)
		box.add_child(label)
	var close := Button.new()
	close.text = "Close"
	close.pressed.connect(func() -> void: shade.visible = false)
	box.add_child(close)
	return shade


func _unhandled_key_input(event: InputEvent) -> void:
	if _credits != null and _credits.visible and event.is_action_pressed("ui_cancel"):
		_credits.visible = false
		get_viewport().set_input_as_handled()


func _appearance_panel() -> Control:
	var holder := VBoxContainer.new()
	holder.custom_minimum_size = Vector2(LOOK_WIDTH, 0)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var side := _section(holder, "APPEARANCE")
	var catalog := load("res://game/character_catalog.gd")
	var preview_script := load("res://scenes/player/character_preview.gd")
	_preview = preview_script.new()
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview.custom_minimum_size.y = 250
	side.add_child(_preview)
	var look := _row(side)
	_model = _choice(look, "Body")
	for model_id in catalog.model_ids():
		_model.add_item(str(catalog.MODEL_LABELS[model_id]))
		_model.set_item_metadata(_model.item_count - 1, model_id)
		if str(model_id) == catalog.sanitize_model(Session.model_id):
			_model.select(_model.item_count - 1)
	var tone := _row(side)
	_skin = _choice(tone, "Skin tone")
	for tone_id in catalog.TONES:
		_skin.add_item(str(catalog.TONES[tone_id]))
		_skin.set_item_metadata(_skin.item_count - 1, tone_id)
		if str(tone_id) == catalog.sanitize_skin(Session.skin_id):
			_skin.select(_skin.item_count - 1)
	_hair = _choice(tone, "Hair")
	_model.item_selected.connect(func(_index: int) -> void: _refresh_hair_and_preview())
	_skin.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_hair.item_selected.connect(func(_index: int) -> void: _refresh_preview())
	_refresh_hair_and_preview()
	return holder


## A titled plate. Returns the box to put things in.
func _section(parent: Node, caption: String) -> VBoxContainer:
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.66))
	parent.add_child(plate)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 6)
	plate.add_child(inside)
	var label := Label.new()
	label.text = caption
	UiTheme.apply_title(label, 12, UiTheme.CYAN)
	inside.add_child(label)
	return inside


func _row(parent: Node) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row


## Room under a caption. A width of 0 takes the space that is left.
func _cell(parent: Node, caption: String, width := 0.0) -> VBoxContainer:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 2)
	if width > 0.0:
		cell.custom_minimum_size.x = width
	else:
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(cell)
	var label := Label.new()
	label.text = caption
	UiTheme.apply_label(label, 12, UiTheme.MUTED)
	cell.add_child(label)
	return cell


func _field(parent: Node, caption: String, value: String, hint: String, width := 0.0) -> LineEdit:
	var edit := LineEdit.new()
	edit.text = value
	edit.placeholder_text = hint
	UiTheme.apply_line_edit(edit)
	_cell(parent, caption, width).add_child(edit)
	return edit


func _choice(parent: Node, caption: String) -> OptionButton:
	var button := OptionButton.new()
	button.clip_text = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_dropdown(button)
	_cell(parent, caption).add_child(button)
	return button


func _fit_login_scroll(scroll: ScrollContainer) -> void:
	if scroll == null or not is_instance_valid(scroll):
		return
	var view := get_viewport().get_visible_rect().size
	if view.x < 64.0 or view.y < 64.0:
		return
	if _backdrop != null and _backdrop.material is ShaderMaterial:
		(_backdrop.material as ShaderMaterial).set_shader_parameter("aspect", view.x / view.y)
	var wide := FORM_WIDTH + LOOK_WIDTH + 48.0
	_columns.vertical = view.x < wide
	var width := minf(FORM_WIDTH + 24.0 if _columns.get_child_count() < 2 or _columns.vertical else wide, maxf(320.0, view.x - 32.0))
	_columns.custom_minimum_size.y = view.y - 28.0
	scroll.custom_minimum_size = Vector2(width, maxf(240.0, view.y - 24.0))


## Starting over can not be undone, so it takes two presses.
func _on_new_character() -> void:
	if _fresh.text != FRESH_SURE:
		_fresh.text = FRESH_SURE
		_status.text = "This gives up your saved character for good. Press again if you are sure."
		await get_tree().create_timer(6.0).timeout
		_fresh.text = "New character"
		return
	_fresh.text = "New character"
	var address := _address.text.strip_edges()
	Session.address = address if not address.is_empty() else Session.DEFAULT_ADDRESS
	if Session.validate_port_text(_port.text).is_empty():
		Session.port = int(_port.text.strip_edges())
	Session.clear_local_identity()
	_status.text = "Your next game starts with a new character."


func _on_host_pressed() -> void:
	_address.text = Session.DEFAULT_ADDRESS
	if not _read_form():
		return
	_set_busy(true)
	if not Session.udp_port_free(Session.port):
		# A game is already running here, so join that one.
		_status.text = "Joining the game already running on this PC..."
		_connect_once()
		return
	_status.text = "Starting the game..."
	if Session.start_hosted_server(_world_path()) != OK:
		_on_failed("The game could not start its server.")
		return
	_load_world()
	_host_deadline = Time.get_ticks_msec() / 1000.0 + Session.HOST_START_TIMEOUT_SEC


func _wait_for_host() -> void:
	var report := Session.hosted_report_path()
	var line := FileAccess.get_file_as_string(report) if FileAccess.file_exists(report) else ""
	if line.begins_with("LISTENING"):
		_host_deadline = 0.0
		_connect_once()
	elif line.begins_with("FAIL") or Time.get_ticks_msec() / 1000.0 >= _host_deadline:
		_host_deadline = 0.0
		_on_failed("The game could not start its server. %s" % line)


func _set_busy(busy: bool) -> void:
	for button: Button in [_host, _connect]:
		if button:
			button.disabled = busy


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
	if not _read_form():
		return
	_status.text = "Connecting..."
	_set_busy(true)
	_connect_once()


## Copies the form into Session. Returns false, with the reason shown, when something is not valid.
func _read_form() -> bool:
	var address_problem := Session.validate_address(_address.text)
	if not address_problem.is_empty():
		_status.text = address_problem
		return false
	var port_problem := Session.validate_port_text(_port.text)
	if not port_problem.is_empty():
		_status.text = port_problem
		return false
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
		return false
	var tag_problem := Session.validate_discriminator(tag, true)
	if not tag_problem.is_empty():
		_status.text = tag_problem
		return false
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
	return true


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
	_load_world()
	_status.text = "Loading the galaxy..."
	_loading_then_connect = true


func _connect_now() -> void:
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
	var world := WarmUp.world(_world_path())
	if world != null:
		get_tree().change_scene_to_packed.call_deferred(world)
	else:
		get_tree().change_scene_to_file.call_deferred(_world_path())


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
	_loading_then_connect = false
	_loading_path = ""
	if _preview != null:
		_preview.pause(false)
	if _loading:
		_loading.visible = false
	Session.last_fail_reason = reason
	_set_busy(false)
	if _status:
		_status.text = "Connection failed: %s" % reason
	if not Session.report_path.is_empty():
		Session.write_report("FAIL connect %s" % reason)
		get_tree().quit(1)
