extends SceneTree

## Uses the menu like a player: Play on this PC, leave, and come back as the same character.
## Without a window it needs MENU_WITHOUT_WINDOW=1. Give it an empty user data folder.

const PORT := 7861

var _failures := 0
var _session: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_session = root.get_node("Session")
	var first := await _play("first game")
	await _wait(func() -> bool: return _session.udp_port_free(PORT), 120.0)
	_check(_session.udp_port_free(PORT), "the server closes after the last player leaves")
	if first.is_empty():
		quit(1)
		return
	var second := await _play("second game")
	_check(not first.is_empty() and first == second, "the same character comes back")
	await _test_lost_host()
	_session.address = "example.invalid"
	_session._load_identity()
	_check(_session.credential.is_empty(), "another server does not get this server's credential")
	await _wait(func() -> bool: return _session.udp_port_free(PORT), 120.0)
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


## Returns the character the player was given.
func _play(label: String, leave := true) -> String:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await _wait(func() -> bool: return current_scene != null and current_scene.get("_host") != null, 10.0)
	_session.world_scene = "res://scenes/world/outpost.tscn"
	current_scene._name.text = "Probe"
	current_scene._port.text = str(PORT)
	current_scene._host.pressed.emit()
	await _wait(func() -> bool: return current_scene != null and current_scene.has_node("Players/%d" % root.multiplayer.get_unique_id()), 70.0)
	var me := str(root.multiplayer.get_unique_id())
	var player := current_scene.get_node_or_null("Players/" + me) as Node3D if current_scene else null
	_check(player != null, "%s: joined a game on this computer" % label)
	if player == null:
		return ""
	for i in 120:
		await physics_frame
	_check(player.global_position.y > -1.0, "%s: standing on the ground at %s" % [label, player.global_position])
	var character: String = _session.character_id
	if leave:
		_session.cancel_connection()
	return character


func _test_lost_host() -> void:
	await _wait(func() -> bool: return _session.udp_port_free(PORT), 120.0)
	await _play("third game", false)
	_session._peer.get_peer(1).peer_disconnect_now()
	_session._on_server_disconnected()
	await _wait(func() -> bool: return current_scene != null and current_scene.get("_status") != null, 10.0)
	var status: Label = current_scene._status
	_check(status.text.contains("closed the connection"), "a lost game explains itself")
	var view := root.get_visible_rect()
	for control: Control in [status, current_scene._host, current_scene._tabs["Join a friend"]]:
		_check(view.encloses(control.get_global_rect()), "%s is in view without scrolling" % control.get_class())
	_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the mouse pointer is free in the menu")
	await create_timer(1.0).timeout
	if OS.get_cmdline_user_args().size() > 0:
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])


func _wait(ready: Callable, seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not ready.call() and Time.get_ticks_msec() < until:
		await create_timer(0.25).timeout


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
