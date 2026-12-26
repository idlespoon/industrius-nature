extends SceneTree

## The player of tools/play_saffra.sh, in a window and with the real keys: walks, sprints and fires a rifle 1.2 km from
## the pads, walks round a house, then drives. Keeps pictures in FAR_SHOTS and tells how evenly the picture moves.

var me: Node3D
var _site: Node3D
var _count := 0
var _part := ""
var _steps: Array[float] = []
var _frames: Array[float] = []
var _last := Vector3.INF
var _camera_last := Vector3.INF
var _speeds: Array[float] = []
var _then := 0
var _keep := false
var _next_shot := 0
var _taped := 0
var _step := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	call_deferred("_run")


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _until(check: Callable, seconds: float) -> bool:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < stop:
		if check.call():
			return true
		await process_frame
	return false


func _look(yaw: float, pitch := -0.12) -> void:
	var rig := me.get_node("CameraRig")
	rig.rotation.y = yaw
	rig.pitch = pitch
	rig.get_node("SpringArm3D").rotation.x = pitch


## Counts every frame: how long it took, and how unevenly the camera moved.
func _watch() -> void:
	var now := Time.get_ticks_usec()
	var camera := root.get_camera_3d()
	if camera == null or _part.is_empty():
		_then = 0
		return
	if _then > 0 and Engine.get_physics_frames() != _step:
		var took := (now - _then) / 1000.0
		_frames.append(took)
		if _camera_last.is_finite() and took > 1.0:
			_speeds.append(camera.global_position.distance_to(_camera_last) / took * 1000.0)
	if _then == 0 or Engine.get_physics_frames() != _step:
		_step = Engine.get_physics_frames()
		_camera_last = camera.global_position
		_then = now
	if _keep and now > _next_shot:
		_next_shot = now + 125000
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		var file := "%s/%s_%03d.jpg" % [OS.get_environment("FAR_SHOTS"), _part, _count]
		_count += 1
		WorkerThreadPool.add_task(func() -> void: picture.save_jpg(file, 0.9))


func _begin(part: String, keep := true) -> void:
	_part = part
	print("FAR %s starts at %.1f s of the recording" % [part, (Time.get_ticks_msec() - _taped) / 1000.0])
	_keep = keep
	_count = 0
	_frames.clear()
	_speeds.clear()
	_camera_last = Vector3.INF
	_then = 0


func _end() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var jumps: Array[float] = []
	for i in range(1, _speeds.size()):
		jumps.append(absf(_speeds[i] - _speeds[i - 1]))
	jumps.sort()
	if sorted.size() > 20 and jumps.size() > 20:
		print("FAR %s: %d frames, middle %.1f ms, 1%% worst %.0f ms, longest %.0f ms; camera speed changes %.2f m/s between frames in the middle, %.2f at the 95th; late tiles %d; corrections %d" % [_part, sorted.size(), sorted[sorted.size() / 2], sorted[int(sorted.size() * 0.99)], sorted[-1], jumps[jumps.size() / 2], jumps[int(jumps.size() * 0.95)], _site.waits.size(), me._diag_corr_count])
	_part = ""


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	while me == null:
		await create_timer(0.3).timeout
		if root.multiplayer.multiplayer_peer != null and root.multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			me = vehicles.player_of(root.multiplayer.get_unique_id())
	_site = current_scene.sites.saffra
	load("res://tests/far_play_server.gd").add_camp(_site)
	process_frame.connect(_watch)
	# Everything the player would hear goes to a file, and nothing to the loudspeakers.
	var tape := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, tape)
	var hush := AudioEffectAmplify.new()
	hush.volume_db = -80.0
	AudioServer.add_bus_effect(0, hush)
	tape.set_recording_active(true)
	_taped = Time.get_ticks_msec()
	var far := await _until(func() -> bool: return me.global_position.distance_to(_site.position) > 1000.0 and me.global_position.distance_to(_site.position) < 1700.0, 60.0)
	print("FAR carried out: ", far)
	for node in me.find_children("*", "", true, false):
		if "_asked_class" in node:
			node._asked_class = true
			if node.panel:
				node.panel.visible = false
	if not far:
		quit(1)
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _wait(4.0)
	_begin("stand")
	_look(0.6)
	await _wait(2.0)
	_end()
	_begin("walk")
	_look(PI * 0.5)
	Input.action_press("move_forward")
	await _wait(4.0)
	Input.action_press("sprint")
	await _wait(3.0)
	_look(-PI * 0.5)
	await _wait(5.0)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	_end()
	await _fight()
	await _house()
	await _ride(vehicles)
	await _wait(1.0)
	var heard := tape.get_recording()
	if heard != null:
		heard.save_to_wav("%s/play.wav" % OS.get_environment("FAR_SHOTS"))
	quit()


func _fight() -> void:
	_begin("fight")
	var began := Time.get_ticks_msec()
	var fired := 0
	var near := 0
	while Time.get_ticks_msec() - began < 20000:
		var best: Node3D = null
		for enemy: Node3D in get_nodes_in_group("enemy"):
			if enemy.health.alive and enemy.global_position.distance_to(me.global_position) < 70.0 and (best == null or enemy.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position)):
				best = enemy
		if best == null:
			break
		near += 1
		var camera := root.get_camera_3d()
		var body: Dictionary = best.combat_body()
		var goal: Vector3 = (body.low + body.high) * 0.5
		var way := goal - camera.global_position
		_look(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		Input.action_press("aim")
		if way.length() > 30.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
			Input.action_press("attack")
			fired += 1
			await _wait(0.12)
			Input.action_release("attack")
		await process_frame
	for action: String in ["aim", "attack", "move_forward"]:
		Input.action_release(action)
	print("FAR fight: %.0f s, pressed fire %d times, saw enemies in %d looks" % [(Time.get_ticks_msec() - began) / 1000.0, fired, near])
	_end()


func _house() -> void:
	var homes: Node = root.get_node("Fleet").structures
	if homes.structures.is_empty():
		print("FAR sees no house")
		return
	var data: Dictionary = homes.structures.values()[0]
	var door: Vector3 = homes.door_point(data)
	_begin("house")
	var there := await _until(func() -> bool:
		var away := door - me.global_position
		away.y = 0
		_look(atan2(-away.x, -away.z))
		Input.action_press("move_forward")
		return away.length() < 1.5, 25.0)
	Input.action_release("move_forward")
	var middle: Vector3 = homes.at(data)
	var toward := middle - me.global_position
	_look(atan2(-toward.x, -toward.z), 0.05)
	await _wait(1.5)
	print("FAR at the door of the house: ", there)
	_end()


func _ride(vehicles: Node) -> void:
	var craft: Node3D = null
	for one: Node3D in vehicles.all():
		if one.kind == "scout_rover" and (craft == null or one.global_position.distance_to(me.global_position) < craft.global_position.distance_to(me.global_position)):
			craft = one
	if craft == null:
		print("FAR no rover")
		return
	await _until(func() -> bool:
		var away := craft.global_position - me.global_position
		away.y = 0
		_look(atan2(-away.x, -away.z))
		Input.action_press("move_forward")
		return away.length() < 3.0, 30.0)
	Input.action_release("move_forward")
	var tries := 0
	while me.riding != craft and tries < 40:
		craft.request_interact.rpc_id(1)
		tries += 1
		await _wait(0.15)
	print("FAR in the rover: ", me.riding == craft)
	if me.riding != craft:
		return
	_begin("ride")
	Input.action_press("move_forward")
	var from := craft.global_position
	for i in 20:
		if i == 6:
			Input.action_press("move_left")
		if i == 8:
			Input.action_release("move_left")
		await _wait(1.0)
		if i % 4 == 1:
			var on := []
			for voice: Node in craft.find_children("*", "AudioStreamPlayer3D", true, false):
				if voice.playing and voice.stream != null:
					on.append("%s %.0f dB x%.2f" % [voice.stream.resource_path.get_file().get_basename(), voice.volume_db, voice.pitch_scale])
			print("FAR sounds at %.0f m/s: %s" % [craft.velocity.length(), ", ".join(on)])
	Input.action_release("move_forward")
	print("FAR the rover went %.0f m" % from.distance_to(craft.global_position))
	_end()
