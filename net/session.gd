extends Node

const DEFAULT_PORT := 7777
const DEFAULT_ADDRESS := "127.0.0.1"

signal client_connected
signal client_failed(reason: String)

var mode := "menu"
var address := DEFAULT_ADDRESS
var port := DEFAULT_PORT
var drive := false
var watch := false
var inv_probe := false
var prod_probe := false
var prod_watch := false
var report_path := ""
## Dev-only identity (0.0.5). Not production authentication.
var character_id := ""
var dev_token := ""
var persist_dir := ""
var autosave_sec := 30.0
var ui_scale := 1.0
var ui_capture_dir := ""
var last_claim_ok := false
var last_claim_reason := ""
var last_claim_character := ""

var _peer: ENetMultiplayerPeer
var _report_closed := false


static func parse_args(args: PackedStringArray) -> Dictionary:
	var parsed := {
		"server": false,
		"client": false,
		"drive": false,
		"watch": false,
		"inv_probe": false,
		"prod_probe": false,
		"prod_watch": false,
		"address": DEFAULT_ADDRESS,
		"port": DEFAULT_PORT,
		"result": "",
		"window_x": -1,
		"window_y": -1,
		"character": "",
		"dev_token": "",
		"persist_dir": "",
		"autosave_sec": 30.0,
		"ui_scale": 1.0,
		"ui_capture": "",
	}
	var index := 0
	while index < args.size():
		var token := str(args[index])
		match token:
			"--server":
				parsed.server = true
			"--client":
				parsed.client = true
			"--drive":
				parsed.drive = true
			"--watch":
				parsed.watch = true
			"--inv-probe":
				parsed.inv_probe = true
			"--prod-probe":
				parsed.prod_probe = true
			"--prod-watch":
				parsed.prod_watch = true
			"--ui-scale":
				index += 1
				if index >= args.size():
					break
				parsed.ui_scale = clampf(float(str(args[index])), 0.75, 1.5)
			"--ui-capture":
				index += 1
				if index >= args.size():
					break
				parsed.ui_capture = str(args[index]).strip_edges()
			"--address", "--port", "--result", "--window-x", "--window-y", "--character", "--dev-token", "--persist-dir", "--autosave-sec":
				index += 1
				if index >= args.size():
					break
				var value := str(args[index])
				match token:
					"--address":
						if not value.strip_edges().is_empty():
							parsed.address = value.strip_edges()
					"--port":
						parsed.port = clampi(int(value), 1, 65535)
					"--result":
						parsed.result = value
					"--window-x":
						parsed.window_x = int(value)
					"--window-y":
						parsed.window_y = int(value)
					"--character":
						parsed.character = value.strip_edges()
					"--dev-token":
						parsed.dev_token = value.strip_edges()
					"--persist-dir":
						parsed.persist_dir = value.strip_edges()
					"--autosave-sec":
						parsed.autosave_sec = maxf(5.0, float(value))
		index += 1
	return parsed


static func launch_mode(parsed: Dictionary, headless: bool) -> String:
	if bool(parsed.drive) or bool(parsed.watch) or bool(parsed.prod_watch) or bool(parsed.client):
		return "client"
	if bool(parsed.inv_probe) or bool(parsed.prod_probe) or bool(parsed.server) or headless:
		return "server"
	return "menu"


func apply(parsed: Dictionary) -> void:
	address = str(parsed.address)
	port = int(parsed.port)
	drive = bool(parsed.drive)
	watch = bool(parsed.watch)
	inv_probe = bool(parsed.inv_probe)
	prod_probe = bool(parsed.prod_probe)
	prod_watch = bool(parsed.prod_watch)
	report_path = str(parsed.result)
	character_id = str(parsed.get("character", ""))
	dev_token = str(parsed.get("dev_token", ""))
	persist_dir = str(parsed.get("persist_dir", ""))
	autosave_sec = float(parsed.get("autosave_sec", 30.0))
	ui_scale = clampf(float(parsed.get("ui_scale", 1.0)), 0.75, 1.5)
	ui_capture_dir = str(parsed.get("ui_capture", ""))


func _ready() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("interact", KEY_E)
	_bind_key("inventory", KEY_TAB)
	_bind_key("inventory_rotate", KEY_R)
	_bind_key("inventory_drop", KEY_Q)
	_bind_key("inventory_sort", KEY_Z)
	_bind_key("inventory_transfer", KEY_F)
	_bind_key("inventory_split", KEY_X)
	_bind_key("trade", KEY_T)
	_bind_key("hotbar_1", KEY_1)
	_bind_key("hotbar_2", KEY_2)
	_bind_key("hotbar_3", KEY_3)
	_bind_key("hotbar_4", KEY_4)
	_bind_key("hotbar_5", KEY_5)
	# Combat: LMB attack, R reload (inventory rotate still uses R while bag is open).
	_bind_mouse("attack", MOUSE_BUTTON_LEFT)
	_bind_key("attack", KEY_V) # fallback
	_bind_key("reload", KEY_R)
	_bind_key("reload", KEY_B) # fallback
	_bind_key("equip", KEY_G)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func start_server() -> Error:
	_clear_peer()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, 8)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	print("Server listening on port %d" % port)
	return OK


func start_client() -> Error:
	_clear_peer()
	if address.strip_edges().is_empty():
		return ERR_INVALID_PARAMETER
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(address, port)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	return OK


func write_report(line: String) -> void:
	var closes := line.begins_with("OK") or line.begins_with("FAIL")
	if _report_closed:
		return
	if closes:
		_report_closed = true
	print(line)
	if report_path.is_empty():
		return
	var file := FileAccess.open(report_path, FileAccess.WRITE)
	if file == null:
		push_error("Could not write %s" % report_path)
		return
	file.store_string(line)


func _clear_peer() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null


func _on_connected_to_server() -> void:
	client_connected.emit()


func _on_connection_failed() -> void:
	client_failed.emit("connection failed")


func _on_server_disconnected() -> void:
	if mode != "client":
		return
	write_report("FAIL server disconnected")
	client_failed.emit("server disconnected")
	if not report_path.is_empty():
		get_tree().quit(1)


func _bind_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	InputMap.action_add_event(action, key)


func _bind_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and event.button_index == button:
			return
	var mouse := InputEventMouseButton.new()
	mouse.button_index = button
	InputMap.action_add_event(action, mouse)
