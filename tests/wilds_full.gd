extends SceneTree

## What the server needs with every place for uncharted worlds taken: time to open, memory, and the work per frame.
## Usage: godot --headless --path . -s tests/wilds_full.gd -- --server --port 7979 --world galaxy --persist-dir <somewhere>

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	var fleet := root.get_node("Fleet")
	while fleet.world == null:
		await process_frame
	await create_timer(6.0).timeout
	var world: Node3D = fleet.world
	await _say("none open")
	for site: String in ["vesper_w0", "far_1_w1", "kestrel_w0", "far_9_w0", "far_2_w0", "far_3_w0", "far_5_w0", "far_7_w0"]:
		var began := Time.get_ticks_msec()
		if not fleet.wilds.open(site):
			print("FULL no place for ", site)
			continue
		while not (world.sites.has(site) and world.sites[site].built) and Time.get_ticks_msec() - began < 20000:
			await process_frame
		await _say("%s after %d ms" % [site, Time.get_ticks_msec() - began])
	print("FULL one more can open: ", fleet.wilds.open("far_12_w0"), " open now: ", fleet.wilds.open_worlds.values())
	quit()


func _say(what: String) -> void:
	for i in 20:
		await process_frame
	var work := 0.0
	var most := 0.0
	print("CPU ", Time.get_datetime_string_from_system(), " start ", what)
	await create_timer(4.0).timeout
	print("CPU ", Time.get_datetime_string_from_system(), " end")
	for i in 20:
		await process_frame
		var now := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
		work += now / 20.0
		most = maxf(most, now)
	print("FULL %s: %.0f MB, %.1f ms of work a frame, %.1f at most, %d nodes" % [what, OS.get_static_memory_usage() / 1048576.0, work, most, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
