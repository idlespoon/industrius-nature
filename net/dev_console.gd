extends Node

## The admin console (autoload: DevConsole), opened with the key left of 1. For debugging and quick testing.
## A client only sends what was typed. The server checks who sent it, runs it and writes it in its log.
## Session.cheat_sender_allowed says who may use test tools; the password makes somebody an admin on top of that.

const Password = preload("res://net/admin_password.gd")
const Commands = preload("res://net/dev_commands.gd")
const ConsolePanel = preload("res://scenes/ui/console_panel.gd")
const Foes = preload("res://net/dev_foes.gd")
const BugReport = preload("res://net/bug_report.gd")
const Keys = preload("res://game/keys.gd")
const DevSky = preload("res://scenes/ui/dev_sky.gd")
const LONGEST_LINE := 200
const LINES_PER_SEC := 20

## An answer for the console window: kind is "ok", "error" or "info".
signal said(text: String, kind: String)

var password := Password.new()
var commands: Node
var foes: Node3D
var sky: Node
var reports: Node
var panel: CanvasLayer
var admin := false # this client, as far as the server told it
var _admins := {} # server: peer id -> true
var _gods := {} # server: peer id -> true
var _tireless := {} # server: peer id -> true
var _asked := {} # server: peer id -> the one-time question it was sent
var _pace := {} # server: peer id -> [second, lines in it]
var _scene: Node


func _ready() -> void:
	commands = Commands.new()
	commands.name = "Commands"
	add_child(commands)
	sky = DevSky.new()
	sky.name = "Sky"
	add_child(sky)
	reports = BugReport.new()
	reports.name = "Reports"
	add_child(reports)
	multiplayer.peer_disconnected.connect(_forget)
	multiplayer.server_disconnected.connect(_left)
	# The main menu of a later build says when a player really leaves.
	if Session.has_signal("left_game"):
		Session.connect("left_game", _to_menu)
	multiplayer.connected_to_server.connect(_left)
	multiplayer.peer_connected.connect(_somebody_came)


func _process(_delta: float) -> void:
	if is_open() and _me() == null:
		close()
	var scene := get_tree().current_scene
	if scene == _scene:
		return
	_scene = scene
	close()
	foes = null
	# The same node on every computer, so that enemies made here can be told about like those of a camp.
	if scene != null and scene.has_node("Spawner"):
		foes = Foes.new()
		foes.name = "ConsoleFoes"
		scene.add_child(foes)


## The game opens a second connection once a world is loaded, and the server knows nobody on it yet.
func _left() -> void:
	admin = false
	Engine.time_scale = 1.0


## Nothing of the console may stay over the main menu, and the next game asks for the password again.
func _to_menu() -> void:
	close()
	_left()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _forget(peer_id: int) -> void:
	for table: Dictionary in [_admins, _gods, _tireless, _asked, _pace]:
		table.erase(peer_id)


# --- the window --------------------------------------------------------------------------------

func is_open() -> bool:
	return is_instance_valid(panel) and panel.visible


func close() -> void:
	if is_open():
		panel.close()


## The key left of 1 on every keyboard, whatever is printed on it, or any key that types a tilde.
## Or the key that the player chose instead in Settings, Controls.
static func is_console_key(event: InputEvent) -> bool:
	if Keys.chosen.has("admin_console"):
		return event.is_action("admin_console")
	return event is InputEventKey and (event.physical_keycode == KEY_QUOTELEFT or event.keycode == KEY_ASCIITILDE or event.unicode == 126)


func _input(event: InputEvent) -> void:
	if not is_console_key(event):
		return
	if is_open():
		if Keys.chosen.has("admin_console") and event is InputEventKey and (event.unicode > 31 or not event.pressed):
			return # a chosen letter has to be typed in here, and Esc closes
		get_viewport().set_input_as_handled()
		if event.pressed and not event.is_echo():
			close()
		return
	if event.pressed and not event.is_echo() and open():
		get_viewport().set_input_as_handled()


## False when there is no character to use it with, or somebody is typing elsewhere.
func open() -> bool:
	var me := _me()
	var typing := get_viewport().gui_get_focus_owner()
	if is_open() or me == null or not me.is_local_owner() or (typing is LineEdit and typing.is_editing()) or typing is TextEdit:
		return false
	_close_others(me)
	if not is_instance_valid(panel):
		panel = ConsolePanel.new()
		panel.name = "ConsolePanel"
		add_child(panel)
	panel.open()
	return true


## Other windows listen to letters too, such as Q for dropping an item, so they are closed first.
func _close_others(me: Node) -> void:
	for i in 8:
		var fight: Node = me.get_node_or_null("LoadoutPanel")
		if fight != null and fight.visible:
			fight.close_panel()
		elif me.ui_blocks_driving() or Fleet.blocks_input() or Vehicles.blocks_input():
			me.handle_cancel()
		else:
			return


## This player's character, or nothing.
func my_id() -> String:
	var me := _me()
	return str(me.character_id) if me != null else ""


func _me() -> Node3D:
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED or multiplayer.is_server():
		return null
	return Fleet.player_of(multiplayer.get_unique_id())


## Sends a typed line. The window itself handles help, clear and the password.
func send(line: String) -> void:
	if _me() != null:
		run_line.rpc_id(1, line)


# --- who may -----------------------------------------------------------------------------------

func is_admin(peer_id: int) -> bool:
	return _admins.has(peer_id)


func is_god(peer_id: int) -> bool:
	return _gods.has(peer_id) and Session.dev_cheats


func set_god(peer_id: int, on: bool) -> void:
	if on:
		_gods[peer_id] = true
	else:
		_gods.erase(peer_id)


func is_tireless(peer_id: int) -> bool:
	return _tireless.has(peer_id) and Session.dev_cheats


func set_tireless(peer_id: int, on: bool) -> void:
	if on:
		_tireless[peer_id] = true
	else:
		_tireless.erase(peer_id)


## What keeps a player's stamina, or nothing where nobody gets tired.
static func body_of(player: Node) -> Node:
	var body: Node = player.get_node_or_null("Motion") if player != null else null
	return body if body != null and body.get("stamina") != null and body.get("MAX_STAMINA") != null else null


func _physics_process(_delta: float) -> void:
	for peer_id: int in _tireless:
		var body := body_of(Fleet.player_of(peer_id))
		if body != null:
			body.stamina = body.get("MAX_STAMINA")


## Slow motion is for somebody alone in a game: it slows the whole world.
func set_pace(speed: float) -> void:
	Engine.time_scale = speed
	show_pace.rpc(speed)


func _somebody_came(_peer_id: int) -> void:
	if multiplayer.is_server() and Engine.time_scale != 1.0:
		set_pace(1.0)


@rpc("authority", "reliable", "call_remote")
func show_pace(speed: float) -> void:
	Engine.time_scale = clampf(speed, 0.05, 1.0)


## A player's game only builds a world beyond the map when its player is there. This builds it before, so that
## nobody falls through ground that is still missing.
@rpc("authority", "reliable", "call_remote")
func build_world(site: String) -> void:
	var wilds: Node = Fleet.get("wilds")
	var end := Time.get_ticks_msec() + 20000
	while wilds != null and is_instance_valid(Fleet.world) and Time.get_ticks_msec() < end:
		if wilds.open_worlds.values().has(site):
			if not Fleet.world.sites.has(site):
				wilds._build(site)
			return
		await get_tree().process_frame


## A later word about a command that takes a while.
func tell(player: Node3D, text: String, ok := true) -> void:
	if is_instance_valid(player) and multiplayer.get_peers().has(int(player.owner_peer_id)):
		answer.rpc_id(int(player.owner_peer_id), text, "ok" if ok else "error", {})


func _address(peer_id: int) -> String:
	var net := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	return net.get_peer(peer_id).get_remote_address() if net != null and net.get_peer(peer_id) != null else ""


## Why this player can never become admin here, or nothing.
func _refusal(peer_id: int) -> String:
	if not Session.dev_cheats:
		return "This game was started without test tools. Start it with Play_Galaxy.bat, or add --dev-cheats to the server's start line."
	if not Session.admin_may_ask(peer_id):
		return "Test tools only work on the computer that hosts this game."
	if not password.is_set() and not Session.is_loopback(_address(peer_id)):
		return "No admin password has been chosen yet. The person who hosts has to do that, on the computer that runs the game."
	return ""


@rpc("any_peer", "reliable", "call_remote")
func request_login(change := false) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if Fleet.player_of(peer_id) == null or not _in_pace(peer_id):
		return
	var no := _refusal(peer_id)
	if not no.is_empty():
		_login.rpc_id(peer_id, "no", no, PackedByteArray(), PackedByteArray())
		return
	if change and not (is_admin(peer_id) and Session.is_loopback(_address(peer_id))):
		_login.rpc_id(peer_id, "no", "Only an admin on the computer that hosts can change the password.", PackedByteArray(), PackedByteArray())
		return
	if change or not password.is_set():
		_login.rpc_id(peer_id, "choose", "", PackedByteArray(), PackedByteArray())
		return
	if is_admin(peer_id):
		_login.rpc_id(peer_id, "in", "You are already admin.", PackedByteArray(), PackedByteArray())
		return
	var wait := password.wait_left(_address(peer_id))
	if wait > 0:
		_login.rpc_id(peer_id, "no", "Too many wrong passwords. Try again in %d seconds." % wait, PackedByteArray(), PackedByteArray())
		return
	_asked[peer_id] = Password.fresh_bytes(32)
	_login.rpc_id(peer_id, "ask", "", password.salt(), _asked[peer_id])


## The first password, or a new one. Only from the computer the server runs on.
@rpc("any_peer", "reliable", "call_remote")
func choose_password(salt: PackedByteArray, key: PackedByteArray) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if Fleet.player_of(peer_id) == null or not _refusal(peer_id).is_empty() or not Session.is_loopback(_address(peer_id)) or (password.is_set() and not is_admin(peer_id)):
		return
	if not password.keep(salt, key):
		_login.rpc_id(peer_id, "no", "The password could not be saved in %s" % password.place(), PackedByteArray(), PackedByteArray())
		return
	# Whoever knew only the old one has to ask again.
	_admins.clear()
	_let_in(peer_id, "Password saved. You are admin now.")


@rpc("any_peer", "reliable", "call_remote")
func answer_login(answer: PackedByteArray) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var question: PackedByteArray = _asked.get(peer_id, PackedByteArray())
	_asked.erase(peer_id)
	if question.is_empty() or not _refusal(peer_id).is_empty():
		return
	var address := _address(peer_id)
	if password.check(address, question, answer):
		_let_in(peer_id, "You are admin.")
		return
	print("Admin console: wrong password from %s (%s)" % [_who(peer_id), address])
	var wait := password.wait_left(address)
	var text := "Wrong password. Type admin to try again." if wait == 0 else "Wrong password. Wait %d seconds before the next try." % wait
	if Session.is_loopback(address):
		text += " Forgotten? Delete %s and type admin again." % password.place()
	_login.rpc_id(peer_id, "no", text, PackedByteArray(), PackedByteArray())


func _let_in(peer_id: int, text: String) -> void:
	_admins[peer_id] = true
	print("Admin console: %s is admin" % _who(peer_id))
	_login.rpc_id(peer_id, "in", text + " Type help to see what you can do.", PackedByteArray(), PackedByteArray())


## state: "choose" a password, "ask" for it, "in" or "no".
@rpc("authority", "reliable", "call_remote")
func _login(state: String, text: String, salt: PackedByteArray, question: PackedByteArray) -> void:
	if state == "in":
		admin = true
	if is_instance_valid(panel):
		panel.login(state, text, salt, question)


# --- running -----------------------------------------------------------------------------------

func _who(peer_id: int) -> String:
	var player: Node = Fleet.player_of(peer_id)
	return "%s (%s)" % [player.display_name, player.character_id] if player != null else "peer %d" % peer_id


func _in_pace(peer_id: int) -> bool:
	var now := int(Time.get_ticks_msec() / 1000.0)
	var row: Array = _pace.get(peer_id, [now, 0])
	_pace[peer_id] = [now, int(row[1]) + 1 if int(row[0]) == now else 1]
	return int(_pace[peer_id][1]) <= LINES_PER_SEC


@rpc("any_peer", "reliable", "call_remote")
func run_line(line: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player: Node3D = Fleet.player_of(peer_id)
	if player == null or line.length() > LONGEST_LINE or not _in_pace(peer_id):
		return
	if not is_admin(peer_id) or not Session.cheat_sender_allowed(peer_id):
		var no := _refusal(peer_id)
		answer.rpc_id(peer_id, no if not no.is_empty() else "Type admin first.", "error", {})
		return
	var out: Dictionary = commands.run(player, line)
	print("Admin console: %s: %s -> %s" % [_who(peer_id), line.c_escape(), str(out.text).get_slice("\n", 0)])
	answer.rpc_id(peer_id, str(out.text), "ok" if bool(out.ok) else "error", out.get("client", {}))


## more: something for the asking computer to do, such as opening another test window.
@rpc("authority", "reliable", "call_remote")
func answer(text: String, kind: String, more: Dictionary) -> void:
	said.emit(text, kind)
	if str(more.get("open", "")) == "buildings" and Fleet.get("structures") != null:
		close()
		Fleet.structures.request_test_menu.rpc_id(1)
