extends SceneTree

var _exe := ""
var _project := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_exe = OS.get_executable_path()
	if _exe.ends_with("_console.exe"):
		_exe = _exe.replace("_console.exe", ".exe")
	_project = ProjectSettings.globalize_path("res://")
	var results := _project.path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var server_path := results.path_join("stance_server.txt")
	var drive_path := results.path_join("stance_drive.txt")
	var watch_path := results.path_join("stance_watch.txt")
	for path in [server_path, drive_path, watch_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var server_pid := _start(["--server", "--port", "7801", "--result", server_path])
	var listening := await _wait_prefix(server_path, "LISTENING", 15.0)
	if not listening.begins_with("LISTENING"):
		_finish("FAIL server did not listen: %s" % listening, [server_pid])
		return
	var drive_pid := _start(["--stance-drive", "--port", "7801", "--result", drive_path])
	var watch_pid := _start(["--stance-watch", "--port", "7801", "--result", watch_path])
	var watch_text := ""
	var waited := 0.0
	while waited < 20.0:
		watch_text = _read(watch_path)
		if watch_text.begins_with("OK") or watch_text.begins_with("FAIL"):
			break
		await create_timer(0.1).timeout
		waited += 0.1
	_finish(watch_text if watch_text.begins_with("OK") else "FAIL stance sync: %s" % watch_text, [server_pid, drive_pid, watch_pid])


func _start(args: Array) -> int:
	var command := PackedStringArray(["--headless", "--path", _project, "--"])
	for arg in args:
		command.append(str(arg))
	return OS.create_process(_exe, command)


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


func _finish(summary: String, pids: Array) -> void:
	for pid in pids:
		if int(pid) > 0:
			OS.kill(int(pid))
	var file := FileAccess.open(_project.path_join("tests/results/stance_net.txt"), FileAccess.WRITE)
	if file:
		file.store_string(summary)
	print(summary)
	quit(0 if summary.begins_with("OK") else 1)
