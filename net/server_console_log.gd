extends Node

## Buffers dedicated-server stdout/stderr (print, push_error, push_warning) and
## flushes regularly to tests/results/server_playtest.log for post-playtest review.

const DEFAULT_REL_PATH := "tests/results/server_playtest.log"
const FLUSH_INTERVAL_SEC := 3.0
const MAX_BUFFER_LINES := 5000

var enabled := false
var log_path := ""

var _mutex := Mutex.new()
var _buffer: Array[String] = []
var _error_count := 0
var _warning_count := 0
var _message_count := 0
var _flush_timer := 0.0
var _started_at := ""
var _logger: PlaytestFileLogger


class PlaytestFileLogger extends Logger:
	var owner_node: Node = null

	func _log_message(message: String, error: bool) -> void:
		if owner_node == null:
			return
		owner_node._record_log_message(message, error)

	func _log_error(
			function: String,
			file: String,
			line: int,
			code: String,
			rationale: String,
			editor_notify: bool,
			error_type: int,
			script_backtraces: Array[ScriptBacktrace]
	) -> void:
		if owner_node == null:
			return
		owner_node._record_log_error(
			function, file, line, code, rationale, error_type, script_backtraces
		)


func _init() -> void:
	if Engine.is_editor_hint():
		return
	if not _should_enable_for_launch():
		return
	enabled = true
	_logger = PlaytestFileLogger.new()
	_logger.owner_node = self
	OS.add_logger(_logger)


func _ready() -> void:
	if not enabled:
		return
	var root := ProjectSettings.globalize_path("res://")
	if FileAccess.file_exists(root.path_join("project.godot")):
		log_path = root.path_join(DEFAULT_REL_PATH)
	else:
		log_path = OS.get_user_data_dir().path_join("industrius_nature/logs/server.log")
	DirAccess.make_dir_recursive_absolute(log_path.get_base_dir())
	_started_at = Time.get_datetime_string_from_system(true, true)
	_mutex.lock()
	_buffer.clear()
	_buffer.append("=== industrius nature — dedicated server console ===")
	_buffer.append("session_started: %s" % _started_at)
	_buffer.append("log_path: %s" % log_path)
	_buffer.append("---")
	_mutex.unlock()
	_flush_to_disk(true)


func _process(delta: float) -> void:
	if not enabled:
		return
	_flush_timer += delta
	if _flush_timer >= FLUSH_INTERVAL_SEC:
		_flush_timer = 0.0
		_flush_to_disk(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if enabled:
			_flush_to_disk(true)


func _should_enable_for_launch() -> bool:
	var parsed := Session.parse_args(Session.command_args())
	var headless := "--headless" in OS.get_cmdline_args() or OS.has_feature("dedicated_server")
	return Session.launch_mode(parsed, headless) == "server"


func _record_log_message(message: String, error: bool) -> void:
	var tag := "ERR" if error else "OUT"
	_mutex.lock()
	_message_count += 1
	if error:
		_error_count += 1
	_append_line("[%s] <%s> %s" % [_time_tag(), tag, message])
	_mutex.unlock()


func _record_log_error(
		function: String,
		file: String,
		line: int,
		code: String,
		rationale: String,
		error_type: int,
		_script_backtraces: Array[ScriptBacktrace]
) -> void:
	var tag := "ERR"
	match error_type:
		Logger.ERROR_TYPE_WARNING:
			tag = "WARN"
			_warning_count += 1
		Logger.ERROR_TYPE_ERROR, Logger.ERROR_TYPE_SCRIPT, Logger.ERROR_TYPE_SHADER:
			tag = "ERR"
			_error_count += 1
		_:
			_error_count += 1
	var detail := rationale
	if detail.is_empty():
		detail = code
	if detail.is_empty():
		detail = "(no message)"
	var where := ""
	if not file.is_empty():
		where = " @ %s:%d" % [file, line]
	if not function.is_empty():
		where += " in %s()" % function
	_mutex.lock()
	_append_line("[%s] <%s>%s %s" % [_time_tag(), tag, where, detail])
	_mutex.unlock()


func _append_line(line: String) -> void:
	_buffer.append(line)
	if _buffer.size() > MAX_BUFFER_LINES:
		var drop := _buffer.size() - MAX_BUFFER_LINES
		_buffer = _buffer.slice(drop)


func _time_tag() -> String:
	return Time.get_datetime_string_from_system(true, true)


func _flush_to_disk(final_snapshot: bool) -> void:
	if log_path.is_empty():
		return
	_mutex.lock()
	var snapshot := _buffer.duplicate()
	var stats := (
		"errors=%d warnings=%d messages=%d snapshot=%s"
		% [_error_count, _warning_count, _message_count, "final" if final_snapshot else "periodic"]
	)
	_mutex.unlock()

	var file := FileAccess.open(log_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_line("=== industrius nature — dedicated server console ===")
	file.store_line("session_started: %s" % _started_at)
	file.store_line("last_updated: %s" % _time_tag())
	file.store_line(stats)
	file.store_line("---")
	for line in snapshot:
		file.store_line(line)
	if final_snapshot:
		file.store_line("---")
		file.store_line("session_end: %s" % _time_tag())