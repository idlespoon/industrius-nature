extends SceneTree

## A client crashes, its player rejoins at once, and the server still closes after everyone has left.

const PORT := "7862"

var _failures := 0
var _dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_dir = OS.get_user_data_dir().path_join("crash_rejoin_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_dir)
	var server := _start(["--server", "--exit-when-empty", "--persist-dir", _dir.path_join("persist"), "--result", _dir.path_join("server.txt")])
	await _wait(func() -> bool: return _read("server").begins_with("LISTENING"), 30.0)
	var first := _join("first")
	await create_timer(12.0).timeout
	_check(_saved() == 1 and OS.is_process_running(first), "the first client joined %s" % _read("first"))
	OS.kill(first)
	await create_timer(1.0).timeout
	var second := _join("second")
	await create_timer(12.0).timeout
	_check(OS.is_process_running(second) and not _read("second").begins_with("FAIL"), "the player rejoined after a crash %s" % _read("second"))
	OS.kill(second)
	await _wait(func() -> bool: return not OS.is_process_running(server), 120.0)
	_check(not OS.is_process_running(server), "the server closed after everyone left")
	if OS.is_process_running(server):
		OS.kill(server)
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


## Accounts the server has created, which happens only when a client joins.
func _saved() -> int:
	return DirAccess.get_files_at(_dir.path_join("persist/accounts")).size()


func _join(label: String) -> int:
	return _start(["--client", "--character", "crash_alpha", "--dev-token", "dev-crash-alpha", "--stay", "--result", _dir.path_join(label + ".txt")])


func _start(args: Array) -> int:
	var command := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--", "--port", PORT, "--world", "outpost"])
	command.append_array(PackedStringArray(args))
	return OS.create_process(OS.get_executable_path(), command)


func _read(label: String) -> String:
	var path := _dir.path_join(label + ".txt")
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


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
