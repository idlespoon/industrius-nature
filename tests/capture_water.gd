extends SceneTree

## Saves pictures of the water on Tidewater, with a swimmer. Run without --headless:
## godot --path . --script res://tests/capture_water.gd -- <folder>
## With "fps" after the folder it only measures frames, on any version of the water.

const PEER := 7
var _out := ""
var _camera: Camera3D
var _player: CharacterBody3D
var _world: Node3D


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	call_deferred("_run")


func _run() -> void:
	_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_world = load("res://scenes/world/tidewater/tidewater.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	_camera = Camera3D.new()
	_camera.far = 1500.0
	_world.add_child(_camera)
	_camera.make_current()
	await _wait(3.0)
	if OS.get_cmdline_user_args().has("fps"):
		for view: Array in [["shore", Vector3(-60, 6, 80), Vector3(-90, 0, 40)], ["open sea", Vector3(0, 12, 200), Vector3(0, 0, 400)], ["harbour", Vector3(26, 9, 128), Vector3(0, 1, 92)], ["below", Vector3(-150, -4, 60), Vector3(-150, -6, 90)]]:
			_camera.look_at_from_position(view[1], view[2])
			await _wait(1.0)
			var frames := Engine.get_frames_drawn()
			var began := Time.get_ticks_usec()
			await _wait(3.0)
			var count := Engine.get_frames_drawn() - frames
			print("fps %s %.1f, %.2f ms a frame" % [view[0], count * 1000000.0 / (Time.get_ticks_usec() - began), (Time.get_ticks_usec() - began) / 1000.0 / count])
		quit()
		return
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.name = str(PEER)
	_player.owner_peer_id = PEER
	_player.character_id = "swimmer"
	_world.get_node("Players").add_child(_player)
	_player.held_def = "iron_blade"
	await _shot("shore", Vector3(-62, 4, 78), Vector3(-92, 0, 40))
	# Wading, treading, swimming.
	var deep := Vector3(-150, -1.15, 60)
	_player.global_position = deep
	await _wait(2.0)
	await _shot("tread", deep + Vector3(2.6, 2.4, 2.6), deep + Vector3(0, 1.0, 0))
	await _shot("tread_from_below", deep + Vector3(2.4, 0.2, 2.4), deep + Vector3(0, 0.9, 0))
	_player._wish = Vector2(0, -1)
	await _wait(1.6)
	await _shot("swim", _at(Vector3(2.8, 2.6, 0.6)), _at(Vector3(0, 1.0, -0.6)))
	await _shot("swim_from_above", _at(Vector3(0.2, 6.0, 2.0)), _at(Vector3(0, 0.6, 0)))
	_player._stance = 1
	await _wait(1.0)
	await _shot("dive", _at(Vector3(3.2, 0.9, 0.4)), _at(Vector3(0, 0.8, 0)))
	await _wait(2.0)
	_player._stance = 0
	await _wait(0.8)
	await _shot("under", _at(Vector3(1.6, 1.8, 3.2)), _at(Vector3(0, 0.6, -2)))
	await _shot("ceiling", _at(Vector3(0, 0.5, 3.0)), _at(Vector3(0, 5.0, -3.0)))
	_player._wish = Vector2.ZERO
	# Falling in and leaping out.
	_player.global_position = deep + Vector3(0, 9, 0)
	_camera.look_at_from_position(deep + Vector3(4, 3, 4), deep + Vector3(0, 1.2, 0))
	while _player.global_position.y > -0.8:
		await process_frame
	await _wait(0.12)
	await _shot("plunge", deep + Vector3(4, 3, 4), deep + Vector3(0, 1.2, 0))
	await _wait(3.0)
	_player._jump = true
	_player._jump_held = true
	await _wait(0.3)
	await _shot("leap", _at(Vector3(4, 1.6, 4)), _at(Vector3(0, 0.8, 0)))
	_player._jump_held = false
	await _wait(1.0)
	var Fx: GDScript = load("res://scenes/combat/combat_fx.gd")
	for i in 4:
		Fx.bolt(_world, deep + Vector3(0, 6, 4), deep + Vector3(-2 + i, -1, -3), Color(1, 0.5, 0.2))
	await _wait(0.12)
	await _shot("shots", deep + Vector3(3, 3, 4), deep + Vector3(0, 1, -1.5))
	# A boat, a hover bike and a jet low over the sea.
	var made := {}
	for kind: String in ["wave_runner", "hover_bike", "hover_jet"]:
		var start := Vector3(60, 1.5 if kind != "hover_jet" else 4.0, 190)
		var ride: Node3D = root.get_node("Vehicles").spawn_vehicle(kind, start, 0.0)
		made[kind] = ride
		await _wait(0.5)
		var until := Time.get_ticks_msec() + 3500
		while Time.get_ticks_msec() < until:
			ride.server_input(0, Vector3(0, 1, 0), false)
			await physics_frame
			var back := ride.global_basis.z
			_camera.look_at_from_position(ride.global_position + back * 9.0 + Vector3(2.5, 4.0, 0), ride.global_position - back * 2.0)
		await _save(kind)
		ride.queue_free()
	var pool: Node3D = load("res://scenes/world/water_pool.gd").make(3.0, Color(0.1, 0.62, 0.66, 0.8), 0.4)
	_world.add_child(pool)
	_player.global_position = Vector3(0, 4.3, 0)
	await _wait(0.8)
	pool.global_position = _player.global_position + Vector3(0, 0.12, 0)
	_player._wish = Vector2(0, -1)
	await _wait(0.5)
	await _shot("pool", pool.global_position + Vector3(3, 3.5, 4), pool.global_position)
	print("captured")
	quit()


func _at(offset: Vector3) -> Vector3:
	return _player.global_position + offset


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _shot(label: String, from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	for _i in 6:
		await process_frame
	await _save(label)


func _save(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out.path_join(label + ".png"))
