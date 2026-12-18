extends Node

const WORLD := "res://scenes/world/test_range.tscn"

var _status: Label
var _address: LineEdit
var _port: LineEdit


func _ready() -> void:
	var parsed := Session.parse_args(OS.get_cmdline_user_args())
	Session.apply(parsed)
	_place_window(parsed)
	var headless := DisplayServer.get_name() == "headless"
	Session.mode = Session.launch_mode(parsed, headless)
	if Session.mode == "server":
		get_tree().call_deferred("change_scene_to_file", WORLD)
		return
	_build_ui(Session.mode == "menu")
	Session.client_connected.connect(_on_connected)
	Session.client_failed.connect(_on_failed)
	if Session.mode == "client":
		_connect_once()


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
	box.custom_minimum_size = Vector2(340, 0)
	layer.add_child(box)
	var title := Label.new()
	title.text = "industrius nature"
	box.add_child(title)
	if show_form:
		var hint := Label.new()
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(340, 0)
		hint.text = "Start the dedicated server, then connect. Default is 127.0.0.1:7777."
		box.add_child(hint)
		_address = LineEdit.new()
		_address.text = Session.address
		box.add_child(_address)
		_port = LineEdit.new()
		_port.text = str(Session.port)
		box.add_child(_port)
		var button := Button.new()
		button.text = "Connect"
		button.pressed.connect(_on_connect_pressed)
		box.add_child(button)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(340, 0)
	_status.text = "Not connected." if show_form else "Connecting to %s:%d" % [Session.address, Session.port]
	box.add_child(_status)


func _on_connect_pressed() -> void:
	Session.address = _address.text.strip_edges()
	Session.port = clampi(int(_port.text), 1, 65535)
	_port.text = str(Session.port)
	if Session.address.is_empty():
		_status.text = "Enter an address."
		return
	_status.text = "Connecting..."
	_connect_once()


func _connect_once() -> void:
	var err := Session.start_client()
	if err != OK:
		_on_failed(error_string(err))


func _on_connected() -> void:
	if _status:
		_status.text = "Connected."
	get_tree().call_deferred("change_scene_to_file", WORLD)


func _on_failed(reason: String) -> void:
	if _status:
		_status.text = "Connection failed: %s" % reason
	if not Session.report_path.is_empty():
		Session.write_report("FAIL connect %s" % reason)
		get_tree().quit(1)
