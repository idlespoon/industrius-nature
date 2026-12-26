extends Node

## "report TEXT" in the console: writes down on this computer what is wrong, with a picture, the place, the build
## and the last log lines. Nothing is sent anywhere. Everybody may use it, admin or not.

const FOLDER := "user://reports"
const LINES := 150

var _log := LastLines.new()
var _facts := {}
var _busy := false


## Keeps what this computer printed last. Messages can come from any thread.
class LastLines extends Logger:
	var lines := PackedStringArray()
	var _lock := Mutex.new()

	func _log_message(message: String, _error: bool) -> void:
		_add(message.strip_edges(false, true))

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		_add("%s: %s (%s, %s:%d)" % ["WARNING" if type == Logger.ERROR_TYPE_WARNING else "ERROR", rationale if not rationale.is_empty() else code, function, file, line])

	func _add(text: String) -> void:
		_lock.lock()
		lines.append(text)
		if lines.size() > LINES * 2:
			lines = lines.slice(lines.size() - LINES)
		_lock.unlock()

	func last(count: int) -> PackedStringArray:
		_lock.lock()
		var out := lines.slice(maxi(0, lines.size() - count))
		_lock.unlock()
		return out


func _init() -> void:
	OS.add_logger(_log)


func _exit_tree() -> void:
	OS.remove_logger(_log)


## Returns what to tell the player.
func write(text: String, panel: CanvasLayer) -> String:
	if _busy:
		return "The last report is still being written."
	_busy = true
	var picture := await _picture(panel)
	_facts = {}
	ask_facts.rpc_id(1)
	var end := Time.get_ticks_msec() + 3000
	while _facts.is_empty() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	_busy = false
	var folder := FOLDER.path_join(Time.get_datetime_string_from_system().replace(":", "").replace("T", "_"))
	while DirAccess.dir_exists_absolute(folder):
		folder += "b"
	if DirAccess.make_dir_recursive_absolute(folder) != OK:
		return "The report could not be saved in %s" % ProjectSettings.globalize_path(folder)
	if picture != null:
		picture.save_png(folder.path_join("picture.png"))
	var file := FileAccess.open(folder.path_join("report.txt"), FileAccess.WRITE)
	if file == null:
		return "The report could not be saved in %s" % ProjectSettings.globalize_path(folder)
	file.store_line(text if not text.is_empty() else "(no text)")
	file.store_line("")
	file.store_line("When: %s" % Time.get_datetime_string_from_system(false, true))
	file.store_line("Build: %s, protocol %d" % [BuildInfo.VERSION, BuildInfo.PROTOCOL])
	file.store_line("Screen: %s, %d frames per second, %s" % [get_viewport().get_visible_rect().size, Engine.get_frames_per_second(), RenderingServer.get_video_adapter_name()])
	file.store_line(str(_facts.get("text", "The server did not answer.")))
	file.store_line("\n--- this game's last lines ---")
	file.store_line("\n".join(_log.last(LINES)))
	if not (_facts.get("lines", PackedStringArray()) as PackedStringArray).is_empty():
		file.store_line("\n--- the server's last lines ---")
		file.store_line("\n".join(_facts.lines))
	file.close()
	return "Saved in %s" % ProjectSettings.globalize_path(folder)


## The game as it is without the console in front.
func _picture(panel: CanvasLayer) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var back: Control = panel._back
	back.modulate.a = 0.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out := get_viewport().get_texture().get_image()
	back.modulate.a = 1.0
	return out


@rpc("any_peer", "reliable", "call_remote")
func ask_facts() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player: Node3D = Fleet.player_of(peer_id)
	if player == null or not DevConsole._in_pace(peer_id):
		return
	# The server's own lines name other players, so they only go to the computer it runs on.
	take_facts.rpc_id(peer_id, DevConsole.commands.facts(player), _log.last(60) if Session._is_here(peer_id) else PackedStringArray())


@rpc("authority", "reliable", "call_remote")
func take_facts(text: String, lines: PackedStringArray) -> void:
	_facts = {"text": text, "lines": lines}
