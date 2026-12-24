extends SceneTree

## Dedicated-server + two-client smoke for 0.1.1b.R1.
## UDP 7836. Does not touch 7777/7820.

const PORT := "7836"
const WORLD := "frontier"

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
	var persist := results.path_join("persist_0_1_1b_r1")
	DirAccess.make_dir_recursive_absolute(persist)
	var server_path := results.path_join("r1_server.txt")
	var a_path := results.path_join("r1_client_a.txt")
	var b_path := results.path_join("r1_client_b.txt")
	for path in [server_path, a_path, b_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	var server_pid := _start([
		"--server", "--port", PORT, "--world", WORLD,
		"--persist-dir", persist, "--dev-cheats", "--result", server_path,
	])
	var listening := await _wait_prefix(server_path, "LISTENING", 25.0)
	if not listening.begins_with("LISTENING"):
		_finish("FAIL server did not listen: %s" % listening, [server_pid])
		return

	var a_pid := _start([
		"--client", "--port", PORT, "--world", WORLD,
		"--character", "r1_alpha", "--dev-token", "dev-r1-alpha",
		"--result", a_path, "--stay",
	])
	var b_pid := _start([
		"--client", "--port", PORT, "--world", WORLD,
		"--character", "r1_bravo", "--dev-token", "dev-r1-bravo",
		"--result", b_path, "--stay",
	])
	await create_timer(10.0).timeout

	var errors: PackedStringArray = []
	if _read(a_path).begins_with("FAIL"):
		errors.append("client A: %s" % _read(a_path))
	if _read(b_path).begins_with("FAIL"):
		errors.append("client B: %s" % _read(b_path))
	if not OS.is_process_running(server_pid):
		errors.append("server exited early")
	if not OS.is_process_running(a_pid):
		errors.append("client A exited early")
	if not OS.is_process_running(b_pid):
		errors.append("client B exited early")

	# Reconnect client A on the same persist.
	if OS.is_process_running(a_pid):
		OS.kill(a_pid)
	# Allow the server to drop the peer and clear character_online.
	await create_timer(4.0).timeout
	var re_path := results.path_join("r1_client_a_re.txt")
	if FileAccess.file_exists(re_path):
		DirAccess.remove_absolute(re_path)
	var re_pid := _start([
		"--client", "--port", PORT, "--world", WORLD,
		"--character", "r1_alpha", "--dev-token", "dev-r1-alpha",
		"--result", re_path, "--stay",
	])
	await create_timer(6.0).timeout
	if not OS.is_process_running(re_pid):
		errors.append("reconnect client exited early")
	if _read(re_path).begins_with("FAIL"):
		errors.append("reconnect: %s" % _read(re_path))
	if not OS.is_process_running(server_pid):
		errors.append("server died during reconnect")

	var summary := "OK r1 multiplayer smoke port=%s" % PORT if errors.is_empty() else "FAIL " + " | ".join(errors)
	_finish(summary, [re_pid, b_pid, server_pid])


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
		if int(pid) > 0 and OS.is_process_running(int(pid)):
			OS.kill(int(pid))
	print(summary)
	var results := _project.path_join("tests/results")
	var file := FileAccess.open(results.path_join("run_0_1_1b_r1_net.txt"), FileAccess.WRITE)
	if file:
		file.store_string(summary)
	quit(0 if summary.begins_with("OK") else 1)
