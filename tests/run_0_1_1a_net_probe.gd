extends SceneTree

## Dedicated-server + two-client smoke for the 0.1.1a worldbuilding prototype.
## Uses UDP 7831 and a space-free persist path. Does not touch 7777/7820.

const PORT := "7831"
const WORLD := "worldbuilding"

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
	var persist := results.path_join("persist_0_1_1a_wb")
	DirAccess.make_dir_recursive_absolute(persist)
	var server_path := results.path_join("wb_server.txt")
	var a_path := results.path_join("wb_client_a.txt")
	var b_path := results.path_join("wb_client_b.txt")
	for path in [server_path, a_path, b_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

	var server_pid := _start([
		"--server", "--port", PORT, "--world", WORLD,
		"--persist-dir", persist, "--dev-cheats", "--result", server_path,
	])
	var listening := await _wait_prefix(server_path, "LISTENING", 20.0)
	if not listening.begins_with("LISTENING"):
		_finish("FAIL server did not listen: %s" % listening, [server_pid])
		return

	var a_pid := _start([
		"--client", "--port", PORT, "--world", WORLD,
		"--character", "wb_alpha", "--dev-token", "dev-wb-alpha",
		"--result", a_path, "--stay",
	])
	var b_pid := _start([
		"--client", "--port", PORT, "--world", WORLD,
		"--character", "wb_bravo", "--dev-token", "dev-wb-bravo",
		"--result", b_path, "--stay",
	])

	await create_timer(8.0).timeout

	var errors: PackedStringArray = []
	var a_text := _read(a_path)
	var b_text := _read(b_path)
	if a_text.begins_with("FAIL"):
		errors.append("client A: %s" % a_text)
	if b_text.begins_with("FAIL"):
		errors.append("client B: %s" % b_text)
	if not OS.is_process_running(server_pid):
		errors.append("server exited early")
	if not OS.is_process_running(a_pid):
		errors.append("client A exited early")
	if not OS.is_process_running(b_pid):
		errors.append("client B exited early")
	# Re-read server report; it should still be LISTENING while clients stay connected.
	var server_text := _read(server_path)
	if server_text.begins_with("FAIL"):
		errors.append("server: %s" % server_text)

	var summary := "OK worldbuilding multiplayer smoke port=%s" % PORT if errors.is_empty() else "FAIL " + " | ".join(errors)
	_finish(summary, [a_pid, b_pid, server_pid])


func _start(args: Array) -> int:
	var command := PackedStringArray(["--headless", "--path", _project, "--"])
	for arg in args:
		command.append(str(arg))
	var pid := OS.create_process(_exe, command)
	print("started ", pid, " ", " ".join(command))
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
		if int(pid) > 0 and OS.is_process_running(int(pid)):
			OS.kill(int(pid))
	print(summary)
	var results := _project.path_join("tests/results")
	var file := FileAccess.open(results.path_join("run_0_1_1a_net.txt"), FileAccess.WRITE)
	if file:
		file.store_string(summary)
	quit(0 if summary.begins_with("OK") else 1)
