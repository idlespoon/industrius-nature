extends "res://tests/newcomer.gd"

## Where the game stands still: the start, joining, the first and second opening of every window, travelling.
## Run it alone on a quiet PC: tests/stalls.sh <port>. Every line names the longest frames of one step.

const LONG := 60.0


## Runs one step and tells which frames in it and shortly after it took long.
func step(label: String, what: Callable, after := 1.0) -> void:
	frames.clear()
	await what.call()
	await wait(after)
	tell(label)


func tell(label: String) -> void:
	var slow := frames.filter(func(ms: float) -> bool: return ms > LONG)
	slow.sort()
	slow.reverse()
	var sum := 0.0
	for ms: float in frames:
		sum += ms
	print("STEP %-28s %4d fps  longest %5.0f ms  %s" % [label, int(1000.0 * frames.size() / maxf(sum, 1.0)), frames.max() if not frames.is_empty() else 0.0, "slow: " + " ".join(slow.slice(0, 8).map(func(ms: float) -> String: return "%.0f" % ms)) if not slow.is_empty() else "smooth"])
	frames.clear()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	fleet = root.get_node("Fleet")
	print("STEP engine ready after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await until(func() -> bool: return current_scene != null and current_scene.get("_host") != null, 60.0)
	print("STEP menu there after %.1f s" % (Time.get_ticks_msec() / 1000.0))
	await wait(1.0)
	tell("menu, first second")
	await wait(9.0)
	tell("menu, next nine seconds")
	var began := Time.get_ticks_msec()
	keep_frames = true
	await _join("Nova")
	tell("joining")
	print("STEP playing, class chosen, %.1f s after PLAY" % ((Time.get_ticks_msec() - began) / 1000.0))
	if me == null:
		quit(1)
		return
	await step("standing aboard", func() -> void: await wait(3.0))
	if OS.has_environment("FLIGHT"):
		await flight()
		return
	for turn: String in ["first", "second"]:
		for key: String in ["inventory", "quests", "craft_menu", "class_menu", "skills", "build", "trade", "ui_cancel"]:
			await step("%s %s" % [turn, key], func() -> void: await press(key))
			await press(key if key in ["inventory", "build"] else "ui_cancel")
			await wait(0.4)
			if me._menu.open:
				await press("ui_cancel")
				await wait(0.3)
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await walk_to(lock.global_position + Vector3(0, 0, -2.0), 20.0)
	look(PI, 0.0)
	await wait(0.6)
	await step("out of the airlock", func() -> void: await press("interact"), 6.0)
	await step("turning around once", func() -> void:
		for i in 60:
			look(i * TAU / 60.0)
			await wait(0.05))
	await step("walking through the outpost", func() -> void: await follow([Vector2(2, 80), Vector2(2, 60), Vector2(0, 40)], 3.0))
	await step("first talk", func() -> void: await talk_to("surveyor"))
	await leave_talk()
	await step("flight to Meridian Station", func() -> void: await travel("kestrel", "meridian"), 6.0)
	await shot("station")
	print("DONE stalls failed=%d" % failed)
	quit()


## Only the way to Meridian Station, one step at a time.
func flight() -> void:
	var origin: Vector3 = fleet.origin(mine())
	await go(origin, 1.0)
	await go(origin + Vector3(0, 0, -10.0), 0.7)
	look(0.0, -0.1)
	await wait(0.4)
	await step("taking the helm", func() -> void: await press("interact"))
	await step("launch", func() -> void:
		await press("jump")
		await until(func() -> bool: return mine().mode == "flying", 25.0))
	await step("jump to Kestrel", func() -> void:
		fleet.request_flight.rpc_id(1, "jump", "kestrel")
		await until(func() -> bool: return str(mine().system) == "kestrel" and mine().mode == "flying", 25.0))
	await step("autopilot to Meridian", func() -> void:
		fleet.request_flight.rpc_id(1, "course", "meridian")
		await until(func() -> bool: return fleet.landable(mine()) == "meridian", 90.0))
	await step("landing", func() -> void:
		await tap(KEY_L)
		await until(func() -> bool: return mine().mode == "docked", 40.0), 3.0)
	await press("interact")
	await wait(1.0)
	await step("stepping out", func() -> void: await part_outside(), 4.0)
	await shot("station")
	print("DONE stalls failed=%d" % failed)
	quit()
