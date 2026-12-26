extends SceneTree

## Saves pictures of a rift's door and of its rooms, one rift for each kind of foe. Run without --headless:
## godot --path . --script res://tests/capture_rift.gd -- <folder>

const FLOOR := 1100.0
var _out := ""
var _camera: Camera3D
var _world: Node3D


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	call_deferred("_run")


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var Rooms: GDScript = load("res://scenes/quests/rift_rooms.gd")
	var Layout: GDScript = load("res://game/quests/rift_layout.gd")
	_world = load("res://scenes/world/tidewater/tidewater.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	_camera = Camera3D.new()
	_camera.far = 1500.0
	_world.add_child(_camera)
	_camera.make_current()
	# The door, as it stands in the world after an anomaly was calmed.
	var door: Node3D = Rooms.portal(Color(0.72, 0.45, 1.0), "RIFT")
	_world.add_child(door)
	door.global_position = Vector3(0, 4.1, 12)
	await create_timer(3.0).timeout
	await _shot("rift_door", door.global_position + Vector3(2.2, 1.8, 5.5), door.global_position + Vector3(0, 1.5, 0))
	var seen := {}
	for number in range(1, 60):
		var plan: Dictionary = Layout.make(number, 1.0, 0)
		if plan.is_empty() or seen.has(plan.family):
			continue
		seen[plan.family] = true
		var rooms: Node3D = Rooms.new()
		var run := {"id": seen.size(), "site": "cinder", "turn": 0, "depth": 0, "number": number, "at": 1, "charge": 0.0, "lit": [],
			"wrong": 0, "vault": false, "done": false, "falls": 0, "clock": 0.0, "friend": false, "plan": plan}
		rooms.setup(run)
		rooms.position = Vector3(0, FLOOR + (seen.size() - 1) * 60.0, 0)
		_world.add_child(rooms)
		rooms.apply(run)
		await create_timer(1.0).timeout
		var first: Vector3 = rooms.position
		await _shot("rift_%s_first" % plan.family, first + Vector3(4.6, 2.2, 1.0), first + Vector3(0, 1.3, -8))
		for i in range(1, plan.rooms.size()):
			if str(plan.rooms[i].kind) in ["lock", "hold", "boss"]:
				run.at = i
				run.done = str(plan.rooms[i].kind) == "boss"
				rooms.apply(run)
				var at: Vector3 = first + plan.rooms[i].at
				var half := Vector2(plan.rooms[i].size) * 2.0 - Vector2.ONE
				await _shot("rift_%s_%s" % [plan.family, plan.rooms[i].kind], at + Vector3(minf(6, half.x), 3.0, minf(7, half.y)), at + Vector3(0, 1.0, 0))
		print("rift ", number, " ", plan.family, " rooms ", plan.rooms.map(func(r: Dictionary) -> String: return str(r.kind)))
		rooms.queue_free()
		if seen.size() == 3:
			break
	print("captured")
	quit()


func _shot(label: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for _i in 8:
		await process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
