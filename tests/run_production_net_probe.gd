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
	var persist := results.path_join("prod_persist")
	_wipe(persist)
	DirAccess.make_dir_recursive_absolute(persist)
	var server_path := results.path_join("prod_server.txt")
	var client_a := results.path_join("prod_a.txt")
	var client_b := results.path_join("prod_b.txt")
	for path in [server_path, client_a, client_b]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	var server_pid := _start(["--prod-probe", "--port", "7792", "--persist-dir", persist, "--result", server_path])
	var listening := await _wait_prefix(server_path, "LISTENING", 15.0)
	if not listening.begins_with("LISTENING"):
		_finish("FAIL server did not listen: %s" % listening, [server_pid])
		return
	var a := _start(["--prod-watch", "--port", "7792", "--character", "alpha", "--dev-token", "dev-alpha", "--result", client_a])
	var b := _start(["--prod-watch", "--port", "7792", "--character", "bravo", "--dev-token", "dev-bravo", "--result", client_b])
	var server_text := await _wait_done(server_path, 22.0)
	var a_text := await _wait_done(client_a, 6.0)
	var b_text := await _wait_done(client_b, 6.0)
	var errors: PackedStringArray = []
	if not server_text.begins_with("OK"):
		errors.append("server: %s" % server_text)
	if not a_text.begins_with("OK"):
		errors.append("client A: %s" % a_text)
	if not b_text.begins_with("OK"):
		errors.append("client B: %s" % b_text)
	_kill_all()

	# Restart the dedicated server on the same store and confirm the generator stayed complete.
	var restart_path := results.path_join("prod_restart.txt")
	if FileAccess.file_exists(restart_path):
		DirAccess.remove_absolute(restart_path)
	var restart_pid := _start(["--server", "--port", "7793", "--persist-dir", persist, "--result", restart_path])
	var restart_listen := await _wait_prefix(restart_path, "LISTENING", 15.0)
	if not restart_listen.begins_with("LISTENING"):
		errors.append("restart listen: %s" % restart_listen)
	else:
		await create_timer(0.6).timeout
		var state_path := persist.path_join("world/state.json")
		var raw := FileAccess.get_file_as_string(state_path) if FileAccess.file_exists(state_path) else ""
		var parsed = JSON.parse_string(raw)
		var complete := false
		if typeof(parsed) == TYPE_DICTIONARY:
			var projects: Dictionary = parsed.get("projects", {})
			var project: Dictionary = projects.get("generator_project", {})
			complete = bool(project.get("completed", false))
		if not complete:
			errors.append("restart lost generator completion")
	if restart_pid > 0:
		OS.kill(restart_pid)

	var summary := "OK" if errors.is_empty() else "FAIL " + " | ".join(errors)
	var file := FileAccess.open(results.path_join("production_net.txt"), FileAccess.WRITE)
	if file:
		file.store_string(summary)
	print(summary)
	quit(0 if errors.is_empty() else 1)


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
		if text.begins_with(prefix) or text.begins_with("FAIL") or text.begins_with("OK"):
			return text
		await create_timer(0.1).timeout
		waited += 0.1
	return _read(path)


func _wait_done(path: String, seconds: float) -> String:
	var waited := 0.0
	while waited < seconds:
		var text := _read(path)
		if text.begins_with("OK") or text.begins_with("FAIL"):
			return text
		await create_timer(0.1).timeout
		waited += 0.1
	return _read(path)


func _read(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path).strip_edges()


func _kill_all() -> void:
	for pid in _pids:
		if pid > 0:
			OS.kill(pid)
	_pids.clear()


func _finish(summary: String, pids: Array) -> void:
	for pid in pids:
		if int(pid) > 0:
			OS.kill(int(pid))
	print(summary)
	quit(1)


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var child := path.path_join(name)
		if dir.current_is_dir():
			_wipe(child)
			DirAccess.remove_absolute(child)
		else:
			DirAccess.remove_absolute(child)
		name = dir.get_next()
	dir.list_dir_end()
