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
	var persist := results.path_join("build_persist")
	_wipe(persist)
	DirAccess.make_dir_recursive_absolute(persist)
	var server_path := results.path_join("build_server.txt")
	var client_a := results.path_join("build_a.txt")
	var client_b := results.path_join("build_b.txt")
	for path in [server_path, client_a, client_b]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	var server_pid := _start(["--build-probe", "--port", "7797", "--persist-dir", persist, "--result", server_path])
	var listening := await _wait_prefix(server_path, "LISTENING", 15.0)
	if not listening.begins_with("LISTENING"):
		_finish("FAIL server did not listen: %s" % listening, [server_pid])
		return
	var a := _start(["--build-watch", "--port", "7797", "--character", "alpha", "--dev-token", "dev-alpha", "--result", client_a])
	var b := _start(["--build-watch", "--port", "7797", "--character", "bravo", "--dev-token", "dev-bravo", "--result", client_b])
	var server_text := await _wait_done(server_path, 24.0)
	var a_text := await _wait_done(client_a, 8.0)
	var b_text := await _wait_done(client_b, 8.0)
	var errors: PackedStringArray = []
	if not server_text.begins_with("OK"):
		errors.append("server: %s" % server_text)
	if not a_text.begins_with("OK"):
		errors.append("client A: %s" % a_text)
	if not b_text.begins_with("OK"):
		errors.append("client B: %s" % b_text)
	_kill_all()

	var restart_path := results.path_join("build_restart.txt")
	var late_path := results.path_join("build_late.txt")
	for path in [restart_path, late_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	var restart_pid := _start(["--server", "--port", "7798", "--persist-dir", persist, "--result", restart_path])
	var restart_listen := await _wait_prefix(restart_path, "LISTENING", 15.0)
	if not restart_listen.begins_with("LISTENING"):
		errors.append("restart listen: %s" % restart_listen)
	else:
		var late := _start(["--build-watch", "--port", "7798", "--character", "alpha", "--dev-token", "dev-alpha", "--result", late_path])
		var late_text := await _wait_done(late_path, 16.0)
		if not late_text.begins_with("OK"):
			errors.append("late join: %s" % late_text)
		if late > 0:
			OS.kill(late)
		var state_path := persist.path_join("world/state.json")
		var raw := FileAccess.get_file_as_string(state_path) if FileAccess.file_exists(state_path) else ""
		var parsed = JSON.parse_string(raw)
		var complete := false
		var building_count := 0
		if typeof(parsed) == TYPE_DICTIONARY:
			var settlement: Dictionary = parsed.get("settlement", {})
			complete = bool(settlement.get("completed", false))
			building_count = (parsed.get("buildings", []) as Array).size()
		if not complete or building_count < 12:
			errors.append("restart lost outpost complete=%s buildings=%d" % [str(complete), building_count])
	if restart_pid > 0:
		OS.kill(restart_pid)

	var summary := "OK" if errors.is_empty() else "FAIL " + " | ".join(errors)
	var file := FileAccess.open(results.path_join("construction_net.txt"), FileAccess.WRITE)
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
