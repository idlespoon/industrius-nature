extends Node

const Keys = preload("res://game/keys.gd")
const DEFAULT_PORT := 7777
const DEFAULT_ADDRESS := "127.0.0.1"
const SETTINGS_PATH := "user://industrius_client.cfg"
const CONNECT_TIMEOUT_SEC := 10.0
## A computer that builds a world answers nothing for up to minutes. Neither end may take that for a lost connection. Once a
## player is in and answers steadily, the spawner sets the short limit.
const LOADING_MSEC := 180000
const HOST_START_TIMEOUT_SEC := 120.0
## A server started from the menu closes this long after its last player leaves, or if nobody joins.
## Longer than it takes to load the world: somebody who comes back at once connects only after that.
const EMPTY_GRACE_SEC := 90.0
const EMPTY_START_SEC := 120.0
## Medium is what Godot does by itself.
const QUALITIES := {
	"low": {"scale": 0.7, "edges": Viewport.MSAA_DISABLED, "shadow_size": 2048, "shadows": RenderingServer.SHADOW_QUALITY_HARD, "fine_glow": false},
	"medium": {"scale": 1.0, "edges": Viewport.MSAA_DISABLED, "shadow_size": 4096, "shadows": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "fine_glow": true},
	"high": {"scale": 1.0, "edges": Viewport.MSAA_4X, "shadow_size": 4096, "shadows": RenderingServer.SHADOW_QUALITY_SOFT_HIGH, "fine_glow": true},
}

signal client_connected
signal client_failed(reason: String)
signal join_accepted(character_id: String)
signal join_rejected(reason: String)
## The player is out of a game, by choice or not. Whatever outlives the world goes quiet.
signal left_game
## Why the server refused the last join. It closes the connection right after saying so.
var refused_reason := ""

var mode := "menu"
## The command line counts once. Back at the main menu the player decides.
var begun := false
## The game and character a start file chose. PLAY goes there. Empty: the player's own game on this PC.
var seat := {}
var address := DEFAULT_ADDRESS
var port := DEFAULT_PORT
var drive := false
var watch := false
var stance_drive := false
var stance_watch := false
var inv_probe := false
var prod_probe := false
var prod_watch := false
var build_probe := false
var build_watch := false
var report_path := ""
## Dev-only identity (0.0.5). Not production authentication.
var character_id := ""
var dev_token := ""
var display_name := ""
var discriminator := ""
var model_id := "regular_male"
var skin_id := "dark"
var hair_id := "none"
var credential := ""
var playtest_join := false
var connect_deadline := 0.0
var _connected_msec := 0
var allow_dev_auth := false
var dev_cheats := false
## Only players on the server's own computer may use them, not friends who join.
var cheats_here_only := false
var last_fail_reason := ""
var client_profile := ""
var protocol := BuildInfo.PROTOCOL
var stay_connected := false
var exit_when_empty := false
var address_explicit := false
var port_explicit := false
var name_explicit := false
var persist_dir := ""
## Optional world scene override (e.g. worldbuilding prototype). Empty keeps boot default.
var world_scene := ""
var autosave_sec := 30.0
var ui_scale := 1.0
## Of the camera on foot, in degrees from top to bottom.
var field_of_view := 75.0
## Frames per second at most. 0 sets no limit.
var frame_limit := 60
## Share of the window's resolution at which the world is drawn. The interface always stays sharp.
var render_scale := 1.0
var fullscreen := false
var vsync := true
var master_volume := 1.0
var sfx_volume := 0.5
var music_volume := 0.2
var ambience_volume := 0.13
var mouse_sensitivity := 1.0
## Times mouse_sensitivity, while the view is drawn closer for aiming.
var aim_sensitivity := 1.0
## Pushing the mouse away looks down, like the stick of a plane.
var invert_look := false
## One of QUALITIES: how much work goes into shadows, edges and glow.
var quality := "medium"
var quest_autohide := false
var camera_motion := true
## A short tap on the sprint key is a dodge.
var tap_dodge := true
var _quality_shown := "medium"
var _window_remembered := false
var _window_mode := DisplayServer.WINDOW_MODE_WINDOWED
var _window_size := Vector2i(1280, 720)
var _window_position := Vector2i.ZERO
var ui_capture_dir := ""
var last_claim_ok := false
var last_claim_reason := ""
var last_claim_character := ""

var _peer: ENetMultiplayerPeer
var _report_closed := false
var _empty_left := 0.0


static func command_args() -> PackedStringArray:
	var user := OS.get_cmdline_user_args()
	if not user.is_empty():
		return user
	# Exported builds receive player arguments without a `--` separator.
	return OS.get_cmdline_args()


static func parse_args(args: PackedStringArray) -> Dictionary:
	var parsed := {
		"server": false,
		"client": false,
		"menu": false,
		"drive": false,
		"watch": false,
		"stance_drive": false,
		"stance_watch": false,
		"inv_probe": false,
		"prod_probe": false,
		"prod_watch": false,
		"build_probe": false,
		"build_watch": false,
		"address": DEFAULT_ADDRESS,
		"port": DEFAULT_PORT,
		"address_explicit": false,
		"port_explicit": false,
		"name_explicit": false,
		"result": "",
		"window_x": -1,
		"window_y": -1,
		"character": "",
		"dev_token": "",
		"persist_dir": "",
		"world": "",
		"autosave_sec": 30.0,
		"ui_scale": 1.0,
		"ui_capture": "",
		"display_name": "",
		"discriminator": "",
		"profile": "",
		"allow_dev_auth": false,
		"dev_cheats": false,
		"cheats_here_only": false,
		"no_dev_cheats": false,
		"protocol": BuildInfo.PROTOCOL,
		"stay": false,
		"exit_when_empty": false,
	}
	var index := 0
	while index < args.size():
		var token := str(args[index])
		match token:
			"--server":
				parsed.server = true
			"--allow-dev-auth":
				parsed.allow_dev_auth = true
			"--dev-cheats":
				parsed.dev_cheats = true
			"--cheats-here-only":
				parsed.cheats_here_only = true
			"--no-dev-cheats":
				parsed.no_dev_cheats = true
			"--stay":
				parsed.stay = true
			"--exit-when-empty":
				parsed.exit_when_empty = true
			"--menu":
				parsed.menu = true
			"--client":
				parsed.client = true
			"--drive":
				parsed.drive = true
			"--watch":
				parsed.watch = true
			"--stance-drive":
				parsed.stance_drive = true
			"--stance-watch":
				parsed.stance_watch = true
			"--inv-probe":
				parsed.inv_probe = true
			"--prod-probe":
				parsed.prod_probe = true
			"--prod-watch":
				parsed.prod_watch = true
			"--build-probe":
				parsed.build_probe = true
			"--build-watch":
				parsed.build_watch = true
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
			"--address", "--port", "--result", "--window-x", "--window-y", "--character", "--dev-token", "--persist-dir", "--world", "--autosave-sec", "--name", "--profile", "--protocol":
				index += 1
				if index >= args.size():
					break
				var value := str(args[index])
				match token:
					"--address":
						if not value.strip_edges().is_empty():
							parsed.address = value.strip_edges()
							parsed.address_explicit = true
					"--port":
						parsed.port = clampi(int(value), 1, 65535)
						parsed.port_explicit = true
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
					"--world":
						parsed.world = value.strip_edges()
					"--autosave-sec":
						parsed.autosave_sec = maxf(5.0, float(value))
					"--name":
						parsed.display_name = value.strip_edges()
						parsed.name_explicit = true
					"--tag":
						parsed.discriminator = value.strip_edges()
					"--profile":
						parsed.profile = _clean_profile(value)
					"--protocol":
						parsed.protocol = int(value)
		index += 1
	return parsed


static func launch_mode(parsed: Dictionary, headless: bool) -> String:
	if bool(parsed.get("menu", false)) and not headless:
		return "menu"
	if bool(parsed.drive) or bool(parsed.watch) or bool(parsed.stance_drive) or bool(parsed.stance_watch) or bool(parsed.prod_watch) or bool(parsed.build_watch) or bool(parsed.client):
		return "client"
	if bool(parsed.inv_probe) or bool(parsed.prod_probe) or bool(parsed.build_probe) or bool(parsed.server) or headless:
		return "server"
	return "menu"


func apply(parsed: Dictionary) -> void:
	address = str(parsed.address)
	port = int(parsed.port)
	drive = bool(parsed.drive)
	watch = bool(parsed.watch)
	stance_drive = bool(parsed.stance_drive)
	stance_watch = bool(parsed.stance_watch)
	inv_probe = bool(parsed.inv_probe)
	prod_probe = bool(parsed.prod_probe)
	prod_watch = bool(parsed.prod_watch)
	build_probe = bool(parsed.build_probe)
	build_watch = bool(parsed.build_watch)
	report_path = str(parsed.result)
	character_id = str(parsed.get("character", ""))
	dev_token = str(parsed.get("dev_token", ""))
	display_name = character_id
	playtest_join = false
	persist_dir = str(parsed.get("persist_dir", ""))
	world_scene = _normalize_world_scene(str(parsed.get("world", "")))
	autosave_sec = float(parsed.get("autosave_sec", 30.0))
	ui_scale = clampf(float(parsed.get("ui_scale", 1.0)), 0.75, 1.5)
	ui_capture_dir = str(parsed.get("ui_capture", ""))
	client_profile = _clean_profile(str(parsed.get("profile", "")))
	allow_dev_auth = bool(parsed.get("allow_dev_auth", false)) or not OS.has_feature("template")
	cheats_here_only = bool(parsed.cheats_here_only)
	dev_cheats = playtest_cheats_enabled(parsed, allow_dev_auth, OS.has_feature("template"), OS.has_feature("dedicated_server"))
	protocol = int(parsed.get("protocol", BuildInfo.PROTOCOL))
	stay_connected = bool(parsed.get("stay", false))
	exit_when_empty = bool(parsed.get("exit_when_empty", false))
	address_explicit = bool(parsed.get("address_explicit", false))
	port_explicit = bool(parsed.get("port_explicit", false))
	name_explicit = bool(parsed.get("name_explicit", false))
	var cli_name := str(parsed.get("display_name", "")).strip_edges()
	if not cli_name.is_empty():
		var split := split_public_name(cli_name)
		display_name = str(split.get("username", cli_name))
		if str(split.get("discriminator", "")).length() == 4:
			discriminator = str(split.get("discriminator", ""))
	var cli_tag := str(parsed.get("discriminator", "")).strip_edges()
	if not cli_tag.is_empty():
		discriminator = cli_tag


func _ready() -> void:
	set_process(false)
	multiplayer.peer_connected.connect(_keep_positions)
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("jump", KEY_SPACE)
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("walk", KEY_CTRL)
	_bind_key("crouch", KEY_C)
	_bind_key("prone", KEY_Z)
	_bind_key("interact", KEY_E)
	_bind_key("inventory", KEY_TAB)
	_bind_key("inventory_rotate", KEY_R)
	_bind_key("inventory_drop", KEY_Q)
	_bind_key("inventory_sort", KEY_Z)
	_bind_key("inventory_transfer", KEY_F)
	_bind_key("inventory_split", KEY_X)
	_bind_key("trade", KEY_Y)
	_bind_key("chat", KEY_T)
	_bind_key("voice", KEY_V)
	_bind_key("free_cursor", KEY_ALT)
	_bind_key("hotbar_1", KEY_1)
	_bind_key("hotbar_2", KEY_2)
	_bind_key("hotbar_3", KEY_3)
	_bind_key("hotbar_4", KEY_4)
	_bind_key("hotbar_5", KEY_5)
	_bind_key("hotbar_6", KEY_6)
	# Combat: LMB attack, R reload (inventory rotate still uses R while bag is open).
	_bind_mouse("attack", MOUSE_BUTTON_LEFT)
	_bind_key("reload", KEY_R)
	_bind_key("build", KEY_B)
	_bind_key("equip", KEY_G)
	_bind_key("build_repair", KEY_H)
	_bind_key("build_dismantle", KEY_X)
	_bind_key("build_permission", KEY_P)
	_bind_key("build_lock", KEY_L)
	_bind_key("debug_overlay", KEY_F3)
	_bind_key("quests", KEY_J)
	_bind_key("skills", KEY_K)
	_bind_key("class_menu", KEY_N)
	_bind_key("craft_menu", KEY_I)
	_bind_key("pickup_object", KEY_F)
	_bind_key("settlement_menu", KEY_O)
	_bind_key("star_map", KEY_M)
	_bind_key("dodge", KEY_X)
	_bind_mouse("dodge", MOUSE_BUTTON_XBUTTON1)
	_bind_mouse("lock_on", MOUSE_BUTTON_MIDDLE)
	_bind_key("lock_on", KEY_L)
	_bind_key("scan", KEY_U)
	_bind_key("call_vehicle", KEY_P)
	_bind_key("scan_choose", KEY_COMMA)
	_bind_key("admin_console", KEY_QUOTELEFT)
	_bind_key("accept_invite", KEY_F6)
	_bind_key("hide_guide", KEY_H)
	_bind_mouse("aim", MOUSE_BUTTON_RIGHT)
	Keys.take_in()
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
	if not multiplayer.get_peers().is_empty():
		_empty_left = EMPTY_GRACE_SEC
		return
	_empty_left -= delta
	if _empty_left <= 0.0:
		set_process(false)
		print("Nobody is connected. Saving and closing.")
		get_node("/root/Persist").shutdown_server()
		get_tree().quit()


func hosted_report_path() -> String:
	return OS.get_user_data_dir().path_join("hosted_game.txt")


## Starts a server for this computer in the background. It reports LISTENING in hosted_report_path().
func start_hosted_server(world: String) -> Error:
	var report := hosted_report_path()
	if FileAccess.file_exists(report):
		DirAccess.remove_absolute(report)
	var args := PackedStringArray(["--headless"])
	if not OS.has_feature("template"):
		args.append_array(["--path", ProjectSettings.globalize_path("res://")])
	args.append_array([
		"--", "--server", "--port", str(port), "--world", world, "--no-dev-cheats", "--exit-when-empty",
		"--persist-dir", OS.get_user_data_dir().path_join("hosted_worlds").path_join(world.get_file().get_basename()),
		"--result", report,
	])
	return OK if OS.create_process(OS.get_executable_path(), args) > 0 else ERR_CANT_FORK


static func udp_port_free(number: int) -> bool:
	var socket := PacketPeerUDP.new()
	var free := socket.bind(number) == OK
	socket.close()
	return free


func start_server() -> Error:
	_clear_peer()
	preload("res://game/clock.gd").reset()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, 8)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	_empty_left = EMPTY_START_SEC
	set_process(exit_when_empty)
	print("Server listening on UDP port %d (all interfaces)" % port)
	print("Build %s protocol %d" % [BuildInfo.VERSION, BuildInfo.PROTOCOL])
	print("Test tools and admin console %s" % ("enabled" if dev_cheats else "disabled"))
	return OK


func start_client() -> Error:
	_clear_peer()
	refused_reason = ""
	var problem := validate_address(address)
	if not problem.is_empty():
		return ERR_INVALID_PARAMETER
	if port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	if playtest_join:
		_load_identity()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(address.strip_edges(), port)
	if err != OK:
		_peer = null
		return err
	multiplayer.multiplayer_peer = _peer
	connect_deadline = Time.get_ticks_msec() / 1000.0 + CONNECT_TIMEOUT_SEC
	return OK


var later: Array[Callable] = [] ## While building: long pieces of work that only make a picture, done one for each step.
var building := false ## A world is being built step by step on this player's screen; see scenes/world/galaxy.gd.


## Loading a world can block this computer for many seconds. The connection takes that for a very slow
## network and then resends lost messages far too late, so a new one is opened once loading is done.
## False when the server could not be reached again.
func freshen_connection() -> bool:
	# The first pictures of a world block as well, so wait for a few quick frames in a row.
	while building:
		await get_tree().process_frame
	var began := Time.get_ticks_msec()
	var quick := 0
	while quick < 8 and Time.get_ticks_msec() - began < 15000:
		var before := Time.get_ticks_msec()
		await get_tree().process_frame
		quick = quick + 1 if Time.get_ticks_msec() - before < 200 else 0
	if _connected_msec == 0 or Time.get_ticks_msec() - _connected_msec < 2500:
		return _peer != null
	if start_client() != OK:
		lose_connection("The server could not be reached again.")
		return false
	while _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
		if connection_timed_out():
			break
		await get_tree().process_frame
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		connect_deadline = 0.0
		lose_connection("The server could not be reached again.")
		return false
	return true


static func validate_address(value: String) -> String:
	var host := value.strip_edges()
	if host.is_empty():
		return "Enter a server address."
	if host.length() > 253:
		return "Server address is too long."
	if host.contains(" ") or host.contains("/") or host.contains("\\"):
		return "Server address cannot contain spaces or paths."
	return ""


static func cheats_allowed_for(dev_flag: bool, allow_auth: bool, template_build: bool) -> bool:
	return dev_flag and (allow_auth or template_build)


static func playtest_cheats_enabled(parsed: Dictionary, allow_auth: bool, template_build: bool, dedicated_server: bool) -> bool:
	if bool(parsed.get("no_dev_cheats", false)):
		return false
	if bool(parsed.get("dev_cheats", false)):
		return cheats_allowed_for(true, allow_auth, template_build)
	return dedicated_server or bool(parsed.get("server", false))


func cheat_sender_allowed(peer_id: int) -> bool:
	if not dev_cheats or peer_id <= 1:
		return false
	if _is_here(peer_id):
		return true
	# Somebody on another computer has to know the admin password.
	var console := get_node_or_null("/root/DevConsole")
	return not cheats_here_only and console != null and console.is_admin(peer_id)


## Who may try the admin password at all.
func admin_may_ask(peer_id: int) -> bool:
	return dev_cheats and peer_id > 1 and (not cheats_here_only or _is_here(peer_id))


func _is_here(peer_id: int) -> bool:
	var net := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	return net == null or (net.get_peer(peer_id) != null and is_loopback(net.get_peer(peer_id).get_remote_address()))


static func is_loopback(address_text: String) -> bool:
	return address_text.begins_with("127.") or address_text in ["::1", "0:0:0:0:0:0:0:1"] or address_text.to_lower().begins_with("::ffff:127.")


## After a hitch the network library takes the connection for a crowded one and drops positions on purpose,
## which looks like jerky movement. The game sends little, so it never has to.
func _keep_positions(peer_id: int) -> void:
	var net := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if net != null and net.get_peer(peer_id) != null:
		net.get_peer(peer_id).throttle_configure(5000, 2, 0)
		net.get_peer(peer_id).set_timeout(32, LOADING_MSEC, LOADING_MSEC)


static func validate_display_name(value: String) -> String:
	var name := value.strip_edges()
	if name.length() < 2 or name.length() > 24:
		return "Character name must be 2 to 24 characters."
	for i in name.length():
		var ch := name.unicode_at(i)
		var ok := (ch >= 97 and ch <= 122) or (ch >= 65 and ch <= 90) or (ch >= 48 and ch <= 57) or ch == 32 or ch == 45 or ch == 95
		if not ok:
			return "Character name can use letters, numbers, spaces, hyphen, and underscore."
	return ""


static func validate_discriminator(value: String, allow_empty: bool = true) -> String:
	var tag := value.strip_edges()
	if tag.is_empty():
		return "" if allow_empty else "Enter a 4-digit player number."
	if tag.length() != 4:
		return "Player number must be 4 digits."
	for i in tag.length():
		var ch := tag.unicode_at(i)
		if ch < 48 or ch > 57:
			return "Player number must be 4 digits."
	return ""


static func split_public_name(value: String) -> Dictionary:
	var text := value.strip_edges()
	var marker := text.rfind(" #")
	if marker > 0 and text.length() - marker == 6:
		var tag := text.substr(marker + 2, 4)
		if validate_discriminator(tag, false).is_empty():
			return {"username": text.substr(0, marker).strip_edges(), "discriminator": tag}
	return {"username": text, "discriminator": ""}


static func public_name(username: String, tag: String) -> String:
	var clean := username.strip_edges()
	var number := tag.strip_edges()
	if clean.is_empty():
		return ""
	if number.length() == 4:
		return "%s #%s" % [clean, number]
	return clean


static func validate_port_text(value: String) -> String:
	var text := value.strip_edges()
	if text.is_empty() or not text.is_valid_int():
		return "Port must be a number from 1 to 65535."
	var number := int(text)
	if number < 1 or number > 65535:
		return "Port must be a number from 1 to 65535."
	return ""


## The mouse steers the view, so no panel or menu has it. Without a window there is no mouse to hold.
func steering() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or (DisplayServer.get_name() == "headless" and OS.has_environment("PLAY_WITHOUT_WINDOW"))


func settings_path() -> String:
	if client_profile.is_empty():
		return SETTINGS_PATH
	return "user://industrius_client_%s.cfg" % client_profile


static func _clean_profile(value: String) -> String:
	var out := ""
	var text := value.strip_edges().to_lower()
	for i in text.length():
		var ch := text.unicode_at(i)
		if (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch == 95:
			out += char(ch)
	return out.substr(0, 24)


static func _normalize_world_scene(value: String) -> String:
	var path := value.strip_edges()
	if path.is_empty():
		return ""
	match path:
		"worldbuilding", "worldbuilding_test", "wb":
			return "res://scenes/development/worldbuilding_test.tscn"
		"test_range", "test-range":
			return "res://scenes/world/test_range.tscn"
		"proving", "proving_grounds":
			return "res://scenes/world/proving_grounds.tscn"
		"frontier", "industrial_frontier", "industrial-frontier":
			return "res://scenes/world/industrial_frontier.tscn"
		"movement", "movement_stability":
			return "res://scenes/development/movement_stability.tscn"
		"hill", "terrain_hill", "terrain-hill":
			return "res://scenes/development/terrain_hill.tscn"
		"outpost":
			return "res://scenes/world/outpost.tscn"
		"tidewater":
			return "res://scenes/world/tidewater/tidewater.tscn"
		"galaxy", "space":
			return "res://scenes/world/galaxy.tscn"
		"valley":
			return "res://scenes/world/valley.tscn"
		"facility":
			return "res://scenes/world/facility.tscn"
	if path.begins_with("res://") and path.ends_with(".tscn"):
		return path
	if path.ends_with(".tscn"):
		return "res://%s" % path.trim_prefix("res://")
	return ""


static func validate_credential(value: String) -> String:
	var token := value.strip_edges()
	if token.is_empty():
		return ""
	if token.length() != 32:
		return "Saved character credential is not valid."
	for i in token.length():
		var ch := token.unicode_at(i)
		var hex := (ch >= 48 and ch <= 57) or (ch >= 97 and ch <= 102) or (ch >= 65 and ch <= 70)
		if not hex:
			return "Saved character credential is not valid."
	return ""


func load_client_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path()) != OK:
		return
	var saved_address := str(cfg.get_value("client", "address", ""))
	if not address_explicit and not saved_address.is_empty():
		address = saved_address
	if not port_explicit:
		port = clampi(int(cfg.get_value("client", "port", DEFAULT_PORT)), 1, 65535)
	if not name_explicit:
		display_name = str(cfg.get_value("client", "display_name", display_name))
		discriminator = str(cfg.get_value("client", "discriminator", discriminator))
		var saved := split_public_name(display_name)
		if str(saved.get("discriminator", "")).length() == 4:
			display_name = str(saved.get("username", display_name))
			if discriminator.is_empty():
				discriminator = str(saved.get("discriminator", ""))
	model_id = str(cfg.get_value("client", "model_id", model_id))
	skin_id = str(cfg.get_value("client", "skin_id", skin_id))
	hair_id = str(cfg.get_value("client", "hair_id", hair_id))
	character_id = str(cfg.get_value("identity", "character_id", ""))
	credential = str(cfg.get_value("identity", "credential", ""))
	if not credential.is_empty() and not cfg.has_section_key("client", "identity_per_server"):
		# Older builds kept one identity, for the server they joined last.
		var section := "identity %s:%d" % [saved_address.to_lower(), int(cfg.get_value("client", "port", DEFAULT_PORT))]
		cfg.set_value(section, "character_id", character_id)
		cfg.set_value(section, "credential", credential)
		cfg.set_value("client", "identity_per_server", true)
		cfg.save(settings_path())
	ui_scale = clampf(float(cfg.get_value("client", "ui_scale", ui_scale)), 0.75, 1.5)
	fullscreen = bool(cfg.get_value("client", "fullscreen", fullscreen))
	vsync = bool(cfg.get_value("client", "vsync", vsync))
	field_of_view = clampf(float(cfg.get_value("client", "field_of_view", field_of_view)), 60.0, 100.0)
	frame_limit = clampi(int(cfg.get_value("client", "frame_limit", frame_limit)), 0, 240)
	render_scale = clampf(float(cfg.get_value("client", "render_scale", render_scale)), 0.5, 1.0)
	master_volume = clampf(float(cfg.get_value("client", "master_volume", master_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("client", "sfx_volume", sfx_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("client", "music_volume", music_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(cfg.get_value("client", "ambience_volume", ambience_volume)), 0.0, 1.0)
	mouse_sensitivity = clampf(float(cfg.get_value("client", "mouse_sensitivity", mouse_sensitivity)), 0.4, 2.0)
	aim_sensitivity = clampf(float(cfg.get_value("client", "aim_sensitivity", aim_sensitivity)), 0.3, 2.0)
	invert_look = bool(cfg.get_value("client", "invert_look", invert_look))
	quality = str(cfg.get_value("client", "quality", quality))
	if not QUALITIES.has(quality):
		quality = "medium"
	quest_autohide = bool(cfg.get_value("client", "quest_autohide", quest_autohide))
	camera_motion = bool(cfg.get_value("client", "camera_motion", camera_motion))
	tap_dodge = bool(cfg.get_value("client", "tap_dodge", tap_dodge))
	Keys.load_from(cfg)
	apply_display_settings()
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null and audio.has_method("apply_volumes"):
		audio.apply_volumes(sfx_volume, music_volume, ambience_volume)


## Each server issues its own credential, so one game must not overwrite another's.
func _identity_section() -> String:
	return "identity %s:%d" % [address.strip_edges().to_lower(), port]


func save_identity() -> void:
	var cfg := ConfigFile.new()
	cfg.load(settings_path())
	cfg.set_value("client", "identity_per_server", true)
	cfg.set_value(_identity_section(), "character_id", character_id)
	cfg.set_value(_identity_section(), "credential", credential)
	cfg.save(settings_path())


func _load_identity() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path()) != OK:
		return
	var section := _identity_section()
	if cfg.has_section(section):
		character_id = str(cfg.get_value(section, "character_id", ""))
		credential = str(cfg.get_value(section, "credential", ""))
	else:
		character_id = ""
		credential = ""


func save_client_settings() -> void:
	var saved_name := split_public_name(display_name)
	if str(saved_name.get("discriminator", "")).length() == 4:
		display_name = str(saved_name.get("username", display_name))
		if discriminator.is_empty():
			discriminator = str(saved_name.get("discriminator", ""))
	var cfg := ConfigFile.new()
	cfg.load(settings_path())
	cfg.set_value("client", "address", address)
	cfg.set_value("client", "port", port)
	cfg.set_value("client", "display_name", display_name)
	cfg.set_value("client", "discriminator", discriminator)
	cfg.set_value("client", "model_id", model_id)
	cfg.set_value("client", "skin_id", skin_id)
	cfg.set_value("client", "hair_id", hair_id)
	cfg.set_value("identity", "character_id", character_id)
	cfg.set_value("identity", "credential", credential)
	cfg.set_value("client", "ui_scale", ui_scale)
	cfg.set_value("client", "fullscreen", fullscreen)
	cfg.set_value("client", "vsync", vsync)
	cfg.set_value("client", "field_of_view", field_of_view)
	cfg.set_value("client", "frame_limit", frame_limit)
	cfg.set_value("client", "render_scale", render_scale)
	cfg.set_value("client", "master_volume", master_volume)
	cfg.set_value("client", "sfx_volume", sfx_volume)
	cfg.set_value("client", "music_volume", music_volume)
	cfg.set_value("client", "ambience_volume", ambience_volume)
	cfg.set_value("client", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("client", "aim_sensitivity", aim_sensitivity)
	cfg.set_value("client", "invert_look", invert_look)
	cfg.set_value("client", "quality", quality)
	cfg.set_value("client", "quest_autohide", quest_autohide)
	cfg.set_value("client", "camera_motion", camera_motion)
	cfg.set_value("client", "tap_dodge", tap_dodge)
	Keys.save_to(cfg)
	cfg.save(settings_path())


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	var is_fullscreen := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fullscreen and not is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var wanted := DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	# Setting it again rebuilds the picture, which stutters while a slider moves.
	if DisplayServer.window_get_vsync_mode() != wanted:
		DisplayServer.window_set_vsync_mode(wanted)
	var tree := Engine.get_main_loop() as SceneTree
	if tree:
		tree.root.content_scale_factor = ui_scale
		tree.root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if render_scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		tree.root.scaling_3d_scale = render_scale
		_apply_quality(tree.root)
	Engine.max_fps = frame_limit
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, master_volume)))


## Shadows are drawn anew when their size is set, so this only does something after a change.
func _apply_quality(window: Window) -> void:
	if _quality_shown == quality:
		return
	_quality_shown = quality
	var wanted: Dictionary = QUALITIES[quality]
	window.msaa_3d = wanted.edges
	window.positional_shadow_atlas_size = wanted.shadow_size
	RenderingServer.directional_shadow_atlas_set_size(wanted.shadow_size, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(wanted.shadows)
	RenderingServer.positional_soft_shadow_filter_set_quality(wanted.shadows)
	RenderingServer.environment_glow_set_use_bicubic_upscale(wanted.fine_glow)


func remember_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_window_mode = DisplayServer.window_get_mode()
	_window_size = DisplayServer.window_get_size()
	_window_position = DisplayServer.window_get_position()
	_window_remembered = true


func restore_window() -> void:
	if DisplayServer.get_name() == "headless" or not _window_remembered:
		return
	_window_remembered = false
	DisplayServer.window_set_mode(_window_mode)
	if _window_mode == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_size(_window_size)
		DisplayServer.window_set_position(_window_position)
	elif _window_mode == DisplayServer.WINDOW_MODE_MAXIMIZED:
		DisplayServer.window_set_position(_window_position)


## Forgets the character on the server entered in address and port.
func clear_local_identity() -> void:
	character_id = ""
	credential = ""
	save_client_settings()
	save_identity()


## Out of the game for good: the server hears it at once, saves the character and takes it out of the world,
## and the main menu opens.
func leave_game() -> void:
	remember_window()
	last_fail_reason = ""
	_to_menu()


func quit_game() -> void:
	_farewell()
	get_tree().quit()


func _to_menu() -> void:
	mode = "menu"
	var world := get_tree().current_scene
	if world != null:
		# Without a connection the world would take itself for a server in the moment that is left.
		world.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().change_scene_to_file("res://scenes/boot/boot.tscn")
	connect_deadline = 0.0
	_farewell()
	# The same state as at startup. A closed peer would report an error every frame.
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	left_game.emit()


## Sends what is still waiting, then closes. Without it the server waits until the player times out.
func _farewell() -> void:
	if _peer == null:
		return
	if mode != "server" and _peer.host != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_peer.host.flush()
	_peer.close()
	_peer = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and mode != "server":
		_farewell()


func connection_timed_out() -> bool:
	return connect_deadline > 0.0 and Time.get_ticks_msec() / 1000.0 >= connect_deadline


func cancel_connection() -> void:
	connect_deadline = 0.0
	_clear_peer()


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
	connect_deadline = 0.0
	_connected_msec = Time.get_ticks_msec()
	client_connected.emit()


func _on_connection_failed() -> void:
	last_fail_reason = "Connection failed. Check the address, port, and firewall."
	client_failed.emit(last_fail_reason)


func _on_server_disconnected() -> void:
	lose_connection("The server closed the connection." if refused_reason.is_empty() else refused_reason)
	refused_reason = ""


func lose_connection(reason: String) -> void:
	if mode == "server":
		return
	write_report("FAIL server disconnected")
	last_fail_reason = reason
	client_failed.emit(last_fail_reason)
	if not report_path.is_empty():
		get_tree().quit(1)
	elif get_tree().current_scene != null and str(get_tree().current_scene.scene_file_path) != "res://scenes/boot/boot.tscn":
		remember_window()
		_to_menu()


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
