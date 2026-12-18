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
	var server_path := results.path_join("inv_server.txt")
	for path in [server_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	var server_pid := _start(["--inv-probe", "--port", "7791", "--result", server_path])
	var listening := await _wait_prefix(server_path, "LISTENING", 15.0)
	if not listening.begins_with("LISTENING"):
		_finish("FAIL server did not listen: %s" % listening, [server_pid])
		return

	var client_a := _start(["--client", "--port", "7791"])
	var client_b := _start(["--client", "--port", "7791"])
	var server_text := ""
	var waited := 0.0
	while waited < 20.0:
		server_text = _read(server_path)
		if server_text.begins_with("OK") or server_text.begins_with("FAIL"):
			break
		await create_timer(0.1).timeout
		waited += 0.1

	var summary := "OK" if server_text.begins_with("OK") else "FAIL %s" % server_text
	_finish(summary, [client_a, client_b, server_pid])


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


func _finish(summary: String, pids: Array) -> void:
	for pid in pids:
		if int(pid) > 0:
			OS.kill(int(pid))
	var results := _project.path_join("tests/results/inv_net.txt")
	var file := FileAccess.open(results, FileAccess.WRITE)
	if file:
		file.store_string(summary)
	print(summary)
	quit(0 if summary.begins_with("OK") else 1)
