extends SceneTree

## A real server and two real players on Tidewater: one drives, one rides along, and all must agree.
## Run: godot --headless --path . --script res://tests/run_vehicle_net_probe.gd -- <kind> <udp port>

var _pids: Array[int] = []
var _failures := 0
var _dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var kind := args[0] if args.size() > 0 else "scout_rover"
	var port := args[1] if args.size() > 1 else "7901"
	_dir = OS.get_cache_dir().path_join("industrius_vehicle_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_dir)
	var world := "res://scenes/world/tidewater/tidewater.tscn"
	var listening := _dir.path_join("server.txt")
	OS.set_environment("VEHICLE_KIND", kind)
	_start(["--script", "res://tests/vehicle_server.gd"], ["--server", "--port", port, "--world", world, "--persist-dir", _dir.path_join("save"), "--result", listening])
	for _i in 300:
		if _read(listening).begins_with("LISTENING"):
			break
		await create_timer(0.1).timeout
	_check(_read(listening).begins_with("LISTENING"), "server is up")
	OS.set_environment("VEHICLE_KIND", kind)
	var reports := {}
	for role: String in ["drive", "ride"]:
		reports[role] = _dir.path_join(role + ".json")
		OS.set_environment("VEHICLE_ROLE", role)
		OS.set_environment("VEHICLE_REPORT", reports[role])
		_start(["--script", "res://tests/vehicle_client.gd"], ["--client", "--port", port, "--world", world, "--character", "veh_" + role, "--dev-token", "dev-" + role, "--stay"])
	for _i in 550:
		if FileAccess.file_exists(reports.drive) and FileAccess.file_exists(reports.ride):
			break
		await create_timer(0.1).timeout
	var drive := _json(reports.drive)
	var ride := _json(reports.ride)
	print("driver ", drive)
	print("rider  ", ride)
	var seats: int = preload("res://game/vehicle_catalog.gd").def(kind).seats.size()
	var riders := [["driver", drive], ["rider", ride]]
	if seats == 1:
		_check(bool(drive.get("seated", false)) != bool(ride.get("seated", false)), "one seat holds one player")
		riders = [["driver", drive if bool(drive.get("seated", false)) else ride]]
	for pair: Array in riders:
		var seen: Dictionary = pair[1]
		_check(bool(seen.get("seated", false)), "%s gets in" % pair[0])
		_check(float(seen.get("moved", 0.0)) > 20.0, "%s travels" % pair[0])
		_check(float(seen.get("worst_ride", INF)) < 1.2, "%s stays in the seat" % pair[0])
		_check(float(seen.get("worst_step", INF)) < 0.9, "%s sees no jumps" % pair[0])
		_check(bool(seen.get("out", false)) and float(seen.get("beside", INF)) < 14.0, "%s gets out beside it" % pair[0])
	_check(seats == 1 or int(drive.get("seat", -1)) == 0 and int(ride.get("seat", -1)) == 1, "one drives and one rides")
	var a: Array = drive.get("at", [0, 0, 0])
	var b: Array = ride.get("at", [99, 99, 99])
	var apart := Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2]))
	_check(apart < 1.0, "both see it in the same place (%.2f m apart)" % apart)
	for pid in _pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	print("%s Vehicle net probe %s" % ["OK" if _failures == 0 else "FAIL", kind])
	quit(0 if _failures == 0 else 1)


func _start(engine: Array, game: Array) -> void:
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", _dir.path_join("log_%d.txt" % _pids.size())])
	args.append_array(PackedStringArray(engine + ["--"] + game))
	_pids.append(OS.create_process(OS.get_executable_path(), args))


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(_read(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}


func _check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_failures += 1
