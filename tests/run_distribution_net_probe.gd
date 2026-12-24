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
	var errors: PackedStringArray = []

	var bad := await _client_result(["--client", "--address", "bad host", "--port", "7794", "--name", "Morgan", "--result", results.path_join("dist_bad_addr.txt")], 6.0)
	if not bad.begins_with("FAIL"):
		errors.append("invalid address: %s" % bad)

	var timeout := await _client_result(["--client", "--address", "192.0.2.1", "--port", "7794", "--name", "Morgan", "--result", results.path_join("dist_timeout.txt")], 16.0)
	if not timeout.begins_with("FAIL"):
		errors.append("timeout: %s" % timeout)

	var occupied_port := 7795
	var first_server := results.path_join("dist_listen_a.txt")
	var second_server := results.path_join("dist_listen_b.txt")
	_clear(first_server)
	_clear(second_server)
	var server_a := _start_project(["--server", "--port", str(occupied_port), "--result", first_server, "--persist-dir", results.path_join("dist_persist_listen")])
	var listening := await _wait_prefix(first_server, "LISTENING", 12.0)
	if not listening.begins_with("LISTENING"):
		errors.append("server listen: %s" % listening)
	var server_b := _start_project(["--server", "--port", str(occupied_port), "--result", second_server, "--persist-dir", results.path_join("dist_persist_listen_b")])
	var blocked := await _wait_settled(second_server, 8.0)
	if not blocked.begins_with("FAIL"):
		errors.append("occupied port: %s" % blocked)
	_kill(server_b)
	_kill(server_a)

	var persist := results.path_join("dist_persist_play")
	_wipe(persist)
	for profile in ["dist_morgan", "dist_riley", "dist_stolen", "dist_mismatch"]:
		var cfg := "user://industrius_client_%s.cfg" % profile
		if FileAccess.file_exists(cfg):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg))
	var play_port := 7796
	var server_path := results.path_join("dist_server.txt")
	_clear(server_path)
	var server_pid := _start_project(["--server", "--port", str(play_port), "--result", server_path, "--persist-dir", persist])
	listening = await _wait_prefix(server_path, "LISTENING", 12.0)
	if not listening.begins_with("LISTENING"):
		errors.append("play server: %s" % listening)
		_finish(errors)
		return

	var mismatch := await _client_result(["--client", "--address", "127.0.0.1", "--port", str(play_port), "--name", "Morgan", "--protocol", "1", "--profile", "dist_mismatch", "--result", results.path_join("dist_mismatch.txt")], 12.0)
	if not mismatch.begins_with("FAIL"):
		errors.append("version mismatch: %s" % mismatch)

	var first := await _client_result(["--client", "--address", "127.0.0.1", "--port", str(play_port), "--name", "Morgan", "--profile", "dist_morgan", "--result", results.path_join("dist_join_a.txt")], 12.0)
	if not first.begins_with("OK"):
		errors.append("first join: %s" % first)
	var character := _token(first, 1)
	var second := ""
	var reconnect_deadline := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < reconnect_deadline:
		await create_timer(1.0).timeout
		second = await _client_result(["--client", "--address", "127.0.0.1", "--port", str(play_port), "--name", "Morgan", "--profile", "dist_morgan", "--result", results.path_join("dist_join_b.txt")], 12.0)
		if second.begins_with("OK"):
			break
	if not second.begins_with("OK") or _token(second, 1) != character or not second.contains("save=true"):
		errors.append("reconnect: %s" % second)

	var other := await _client_result(["--client", "--address", "127.0.0.1", "--port", str(play_port), "--name", "Riley", "--profile", "dist_riley", "--result", results.path_join("dist_join_c.txt")], 12.0)
	if not other.begins_with("OK"):
		errors.append("second player: %s" % other)

	var stolen_profile := "dist_stolen"
	_copy_identity("dist_morgan", stolen_profile)
	# The first Morgan client was killed, so the character is offline. A copied credential can resume it.
	# Duplicate login is checked while Morgan is online.
	var online := -1
	var online_text := ""
	for attempt in 4:
		await create_timer(2.0).timeout
		_clear(results.path_join("dist_join_d.txt"))
		online = _start_project(["--client", "--stay", "--address", "127.0.0.1", "--port", str(play_port), "--name", "Morgan", "--profile", "dist_morgan", "--result", results.path_join("dist_join_d.txt")])
		online_text = await _wait_settled(results.path_join("dist_join_d.txt"), 12.0)
		if online_text.begins_with("OK"):
			break
		_kill(online)
	if not online_text.begins_with("OK"):
		errors.append("morgan online: %s" % online_text)
	var dup := await _client_result(["--client", "--address", "127.0.0.1", "--port", str(play_port), "--name", "Morgan", "--profile", stolen_profile, "--result", results.path_join("dist_dup.txt")], 12.0)
	if not dup.begins_with("FAIL"):
		errors.append("duplicate login: %s" % dup)

	_kill(online)
	await create_timer(2.0).timeout
	if not FileAccess.file_exists(server_path) or _read(server_path).begins_with("FAIL"):
		errors.append("server died after disconnect: %s" % _read(server_path))
	_kill(server_pid)

	var restart_errors := await _restart_restore(play_port, persist, results)
	for item in restart_errors:
		errors.append(item)
	_finish(errors)


func _restart_restore(play_port: int, persist: String, results: String) -> PackedStringArray:
	var errors := PackedStringArray()
	var server_path := results.path_join("dist_server_restart.txt")
	_clear(server_path)
	var server_pid := _start_project(["--server", "--port", str(play_port), "--result", server_path, "--persist-dir", persist])
	var listening := await _wait_prefix(server_path, "LISTENING", 12.0)
	if not listening.begins_with("LISTENING"):
		errors.append("restart listen: %s" % listening)
		_kill(server_pid)
		return errors
	var again := await _client_result(["--client", "--address", "127.0.0.1", "--port", str(play_port), "--name", "Morgan", "--profile", "dist_morgan", "--result", results.path_join("dist_join_restart.txt")], 12.0)
	if not again.begins_with("OK") or not again.contains("save=true"):
		errors.append("restart restore: %s" % again)
	_kill(server_pid)
	return errors


func _client_result(args: Array, timeout: float) -> String:
	var result_path := ""
	for i in args.size():
		if str(args[i]) == "--result" and i + 1 < args.size():
			result_path = str(args[i + 1])
	_clear(result_path)
	var pid := _start_project(args)
	var text := await _wait_settled(result_path, timeout)
	var waited := 0.0
	while pid > 0 and OS.is_process_running(pid) and waited < 3.0:
		await create_timer(0.1).timeout
		waited += 0.1
	_kill(pid)
	return text


func _start_project(args: Array) -> int:
	var command := PackedStringArray(["--headless", "--path", _project, "--"])
	for arg in args:
		command.append(str(arg))
	var pid := OS.create_process(_exe, command)
	_pids.append(pid)
	return pid


func _wait_prefix(path: String, prefix: String, timeout: float) -> String:
	var waited := 0.0
	while waited < timeout:
		var text := _read(path)
		if text.begins_with(prefix) or text.begins_with("FAIL") or text.begins_with("OK"):
			return text
		await create_timer(0.1).timeout
		waited += 0.1
	return _read(path)


func _wait_settled(path: String, timeout: float) -> String:
	var waited := 0.0
	while waited < timeout:
		var text := _read(path)
		if text.begins_with("OK") or text.begins_with("FAIL"):
			return text
		await create_timer(0.1).timeout
		waited += 0.1
	return _read(path)


func _copy_identity(from_profile: String, to_profile: String) -> void:
	var src := "user://industrius_client_%s.cfg" % from_profile
	var dst := "user://industrius_client_%s.cfg" % to_profile
	if not FileAccess.file_exists(src):
		return
	var text := FileAccess.get_file_as_string(src)
	var file := FileAccess.open(dst, FileAccess.WRITE)
	if file:
		file.store_string(text)


func _kill_clients_named(_label: String) -> void:
	# Client processes are tracked in _pids; the server stays alive until the caller kills it.
	for pid in _pids:
		if pid > 0 and OS.is_process_running(pid):
			# Servers are killed explicitly. This helper only stops clients that already wrote a result.
			pass
	# Explicit client cleanup happens through _kill on the pid returned by the last start.
	# Reconnect checks kill by scanning result-producing processes started after the server.
	_kill_finished_clients()


func _kill_finished_clients() -> void:
	var keep: Array[int] = []
	for pid in _pids:
		if pid <= 0:
			continue
		if OS.is_process_running(pid):
			# Leave the dedicated server running; its command line includes --server.
			# Godot does not expose argv here, so the caller kills servers by pid.
			keep.append(pid)
	_pids = keep


func _kill(pid: int) -> void:
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)


func _finish(errors: PackedStringArray) -> void:
	for pid in _pids:
		_kill(pid)
	var line := "OK" if errors.is_empty() else "FAIL " + " | ".join(errors)
	var results := _project.path_join("tests/results")
	var file := FileAccess.open(results.path_join("distribution_net.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if errors.is_empty() else 1)


func _token(text: String, index: int) -> String:
	var parts := text.strip_edges().split(" ", false)
	if index < 0 or index >= parts.size():
		return ""
	return parts[index]


func _read(path: String) -> String:
	if path.is_empty() or not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path).strip_edges()


func _clear(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name != "." and name != "..":
			var full := path.path_join(name)
			if dir.current_is_dir():
				_wipe(full)
				DirAccess.remove_absolute(full)
			else:
				DirAccess.remove_absolute(full)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)
