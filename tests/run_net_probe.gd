extends SceneTree

var _exe := ""
var _project := ""
var _pids: Array[int] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_exe = OS.get_executable_path()
	if _exe.ends_with("_console.exe"):
		_exe = _exe.replace("_console.exe", ".exe")
	_project = ProjectSettings.globalize_path("res://")
	var results := _project.path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var server_path := results.path_join("server.txt")
	var drive_path := results.path_join("drive.txt")
	var watch_path := results.path_join("watch.txt")
	for path in [server_path, drive_path, watch_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	var server_pid := _start(["--server", "--port", "7788", "--result", server_path])
	var listening := await _wait_prefix(server_path, "LISTENING", 15.0)
	if not listening.begins_with("LISTENING"):
		_finish("FAIL server did not listen: %s" % listening, server_pid, -1, -1)
		return

	var drive_pid := _start(["--drive", "--port", "7788", "--result", drive_path])
	var watch_pid := _start(["--watch", "--port", "7788", "--result", watch_path])
	var drive_text := ""
	var watch_text := ""
	var server_text := ""
	var waited := 0.0
	while waited < 25.0:
		drive_text = _read(drive_path)
		watch_text = _read(watch_path)
		server_text = _read(server_path)
		if _settled(drive_text) and _settled(watch_text) and _settled(server_text) and not server_text.begins_with("LISTENING"):
			break
		await create_timer(0.1).timeout
		waited += 0.1

	var errors: PackedStringArray = []
	if not _has(drive_text, "seen", 2.0) or _num(drive_text, "moved") <= 0.8 or _num(drive_text, "stopped_z") < 0.95 or not drive_text.begins_with("OK"):
		errors.append("drive: %s" % drive_text)
	if (
		not watch_text.begins_with("OK")
		or not _has(watch_text, "seen", 2.0)
		or _num(watch_text, "other_moved") <= 0.8
		or not is_equal_approx(_num(watch_text, "remaining"), 1.0)
		or _num(watch_text, "self_moved") < 0.9
		or _num(watch_text, "other_stopped_z") < 0.95
	):
		errors.append("watch: %s" % watch_text)
	if (
		not server_text.begins_with("OK")
		or not _has(server_text, "seen", 2.0)
		or not _has(server_text, "max_present", 2.0)
		or _num(server_text, "disconnects") < 1.0
		or not is_equal_approx(_num(server_text, "present"), 1.0)
		or _num(server_text, "moved_gone") <= 0.8
		or _num(server_text, "moved_remaining") < 0.5
		or _num(server_text, "stopped_z") < 0.95
	):
		errors.append("server: %s" % server_text)

	var summary := "OK" if errors.is_empty() else "FAIL " + " | ".join(errors)
	_finish(summary, server_pid, drive_pid, watch_pid)


func _start(args: Array) -> int:
	var command := PackedStringArray(["--headless", "--path", _project, "--"])
	for arg in args:
		command.append(str(arg))
	var pid := OS.create_process(_exe, command)
	_pids.append(pid)
	print("started ", pid, " ", " ".join(args))
	return pid


func _wait_prefix(path: String, prefix: String, seconds: float) -> String:
	var waited := 0.0
	while waited < seconds:
		var text := _read(path)
		if text.begins_with(prefix) or text.begins_with("FAIL"):
			return text
		await create_timer(0.1).timeout
		waited += 0.1
	return _read(path)


func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path).strip_edges()


func _settled(text: String) -> bool:
	return text.begins_with("OK") or text.begins_with("FAIL")


func _num(text: String, key: String) -> float:
	var expression := RegEx.new()
	expression.compile("(^|\\s)" + key + "=(-?[0-9.]+)")
	var found := expression.search(text)
	if found == null:
		return -999.0
	return float(found.get_string(2))


func _has(text: String, key: String, minimum: float) -> bool:
	return _num(text, key) + 0.001 >= minimum


func _finish(summary: String, server_pid: int, drive_pid: int, watch_pid: int) -> void:
	for pid in [drive_pid, watch_pid, server_pid]:
		if pid > 0:
			OS.kill(pid)
	var results := _project.path_join("tests/results/net.txt")
	var file := FileAccess.open(results, FileAccess.WRITE)
	if file:
		file.store_string(summary)
	print(summary)
	quit(0 if summary == "OK" else 1)
