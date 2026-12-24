extends SceneTree

## Starts a dedicated server and two clients on the Terrain3D hill, walks one of them up the trail
## to the summit and checks both clients agree on where the walker and the ground are.
## Uses UDP 7841 and a throwaway save folder.
## Run: godot --headless --path . --script res://tests/run_terrain_hill_walk.gd

var port := "7841"
var world_name := "hill"
var scene_path := "res://scenes/development/terrain_hill.tscn"
## Scene parts that stand on the ground and are left out while the ground itself is checked.
var standing: Array[String] = ["Trees", "Rocks", "Summit"]
## Ground covered by the grid of rays.
var checked := Rect2i(-58, -58, 118, 118)
var end_height := 8.0
## Seconds the walk may take.
var patience := 80

var _pids: Array[int] = []
var _failures := 0
var _dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await _check_solid_ground()
	_dir = OS.get_cache_dir().path_join("industrius_terrain_hill_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_dir)
	var server_report := _dir.path_join("server.txt")
	_start(["--"], ["--server", "--port", port, "--world", world_name, "--persist-dir", _dir.path_join("save"), "--dev-cheats", "--result", server_report])
	var listening := false
	for _i in 250:
		listening = _read(server_report).begins_with("LISTENING")
		if listening:
			break
		await create_timer(0.1).timeout
	_check(listening, "server listens on the hill: %s" % _read(server_report))
	if listening:
		var watch := _client("watch", "hill_watcher")
		await create_timer(1.0).timeout
		var walk := _client("walk", "hill_walker")
		for _i in patience:
			await create_timer(1.0).timeout
			var now := _json(walk)
			if bool(now.get("arrived", false)) or now.has("timeout"):
				break
		await create_timer(1.5).timeout
		_judge(_json(walk), _json(watch))
	for pid in _pids:
		if OS.is_process_running(pid):
			OS.kill(pid)
	print("%s walk: %s" % [world_name.capitalize(), "PASS" if _failures == 0 else "%d FAILED" % _failures])
	quit(0 if _failures == 0 else 1)


## Casts rays down over the whole area: each must hit, on the drawn surface.
func _check_solid_ground() -> void:
	var world: Node = load(scene_path).instantiate()
	world.set_script(null)
	for prop in standing:
		world.get_node(prop).free()
	root.add_child(world)
	for _i in 3:
		await physics_frame
	var data: Object = world.get_node("Terrain3D").data
	var holes := 0
	var worst := 0.0
	for x in range(checked.position.x, checked.end.x, 2):
		for z in range(checked.position.y, checked.end.y, 2):
			# Just off the grid point, because a ray exactly on a mesh edge can slip through.
			var from := Vector3(x + 0.004, 50, z + 0.003)
			var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 80.0, 1))
			if hit.is_empty():
				holes += 1
			else:
				worst = maxf(worst, absf(hit.position.y - data.get_height(Vector3(x, 0, z))))
	_check(holes == 0, "no holes in the ground (%d found)" % holes)
	_check(worst < 0.06, "solid ground matches the drawn ground (worst %.3f m)" % worst)
	world.free()


func _judge(walk: Dictionary, watch: Dictionary) -> void:
	print("walker  ", walk)
	print("watcher ", watch)
	_check(bool(walk.get("arrived", false)), "walker reaches the end of the route")
	_check(float(walk.get("y", -INF)) > end_height, "walker ends at the right height")
	_check(int(watch.get("peers", 0)) == 2, "both players are in the world")
	for pair in [["walker", walk], ["watcher's view", watch]]:
		var seen: Dictionary = pair[1]
		_check(float(seen.get("min_gap", -INF)) > -0.1, "%s never sinks into the ground" % pair[0])
		_check(float(seen.get("max_gap", INF)) < 0.25, "%s never floats above the ground" % pair[0])
	_check(float(walk.get("max_step", INF)) < 0.5, "walker is never snapped by a correction")
	var a := Vector3(walk.get("x", 0.0), walk.get("y", 0.0), walk.get("z", 0.0))
	var b := Vector3(watch.get("x", INF), watch.get("y", INF), watch.get("z", INF))
	_check(a.distance_to(b) < 0.5, "both clients agree where the walker stopped (%.2f m apart)" % a.distance_to(b))


func _client(role: String, character: String) -> String:
	var report := _dir.path_join(role + ".json")
	OS.set_environment("TERRAIN_HILL_ROLE", role)
	OS.set_environment("TERRAIN_HILL_REPORT", report)
	OS.set_environment("TERRAIN_HILL_WORLD", world_name)
	_start(["--script", "res://tests/terrain_hill_walker.gd", "--"], [
		"--client", "--port", port, "--world", world_name, "--character", character,
		"--dev-token", "dev-" + character, "--result", _dir.path_join(role + ".txt"), "--stay",
	])
	return report


func _start(engine_args: Array, game_args: Array) -> void:
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", _dir.path_join("log_%d.txt" % _pids.size())])
	args.append_array(PackedStringArray(engine_args + game_args))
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
