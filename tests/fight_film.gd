extends "res://tests/run_arms_tests.gd"

## Films close combat frame by frame on a small stage: tools/arms/film.sh. Not a check, but pictures to look at.
## Every picture says which movement plays, and turns red in the moment the server counts the hit.

const SIZE := Vector2i(640, 360)

var _out := OS.get_environment("FILM_OUT")
var _camera: Camera3D
var _words: Label
var _back: ColorRect
var _pictures: Array[Dictionary] = []
var _last_health := 0.0
var _was_hit := false


func _checks() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	_build_stage()
	var wanted := OS.get_environment("SHOTS").split(",", false)
	for id: String in ["arc_blade_azure", "mono_katana", "plasma_axe", "gravity_maul", "arc_staff", "shock_baton"]:
		if wanted.is_empty() or wanted.has(id):
			await _swings(id)
	if wanted.is_empty() or wanted.has("guard"):
		await _guards()
	if wanted.is_empty() or wanted.has("enemies"):
		for kind: String in ["raptor", "yard_breaker", "scrap_hound", "debt_collector", "watcher"]:
			await _enemy(kind)
	for one in _pictures:
		(one.image as Image).save_jpg("%s/%s_%03d.jpg" % [_out, one.shot, one.at], 0.9)


func _build_stage() -> void:
	var sky := WorldEnvironment.new()
	sky.environment = Environment.new()
	sky.environment.background_mode = Environment.BG_COLOR
	sky.environment.background_color = Color(0.32, 0.36, 0.42)
	sky.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.environment.ambient_light_color = Color(0.62, 0.66, 0.74)
	sky.environment.glow_enabled = true
	_world.add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 40, 0)
	sun.shadow_enabled = true
	_world.add_child(sun)
	var floor_look := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(40, 40)
	floor_look.mesh = sheet
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.36, 0.35, 0.34)
	floor_look.material_override = paint
	_world.add_child(floor_look)
	_camera = Camera3D.new()
	_camera.fov = 42.0
	_world.add_child(_camera)
	# CAM=behind looks over the shoulder, as in the game.
	if OS.get_environment("CAM") == "behind":
		_camera.look_at_from_position(Vector3(0.9, 2.3, 3.6), Vector3(0, 1.1, -1.2))
	else:
		_camera.look_at_from_position(Vector3(4.4, 1.9, 1.2), Vector3(0, 0.95, -0.7))
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	_back = ColorRect.new()
	_back.size = Vector2(SIZE.x, 26)
	layer.add_child(_back)
	_words = Label.new()
	_words.position = Vector2(6, 1)
	layer.add_child(_words)


## One picture for each 30th of a second of the game, however long this computer needs for it.
func _film(shot: String, seconds: float, foe: Node3D) -> void:
	for i in int(seconds * 60.0):
		await physics_frame
		_camera.make_current()
		var now: float = foe.health.current if foe != null and is_instance_valid(foe) else 0.0
		if shot.begins_with("enemy"):
			now = _player._health.current
		var hit := now < _last_health - 0.01
		var was := _last_health
		_last_health = now
		if hit:
			_back.color = Color(0.85, 0.1, 0.1)
			if shot.begins_with("enemy"):
				_kit.fx_struck(foe.global_position, was - now)
			if not (shot.begins_with("enemy") or shot.begins_with("hurt") or shot.begins_with("guard")):
				_kit.fx_contact([foe.get_path()], shot.ends_with("heavy")) # the server does not send it to itself
		elif i % 2 == 1 and not _was_hit:
			_back.color = Color(0.1, 0.1, 0.12)
		_words.text = "%s %.2f s  %s  %s%s" % [shot, i / 60.0, _player._action_clip, _kit.fight.phase, "  HIT" if hit else ""]
		_was_hit = hit # stays red for the picture that follows
		if i % 2 == 0:
			await RenderingServer.frame_post_draw
			_pictures.append({"shot": shot, "at": i / 2, "image": root.get_texture().get_image()})


func _stage(id: String, kind: String) -> Node3D:
	await _clear()
	_player._health.heal_full()
	_player._motion.stamina = 100.0
	_equip(id)
	_player.sync_equipment(_player.equipped_uid)
	var foe := _foe(Vector3(0, 0, -1.7), kind)
	_last_health = foe.health.current
	_player.sync_action("")
	await _ticks(90) # until the last movement has died away
	return foe


func _swings(id: String) -> void:
	var foe := await _stage(id, "raptor")
	for i in 3:
		if i > 0:
			_kit.fight._chain_until = Time.get_ticks_msec() + 9999 # the stage runs slower than the clock
		_kit.use(_player._equipped_def(), Vector3.INF)
		await _film("%s_%d" % [id, i + 1], 0.5 if float(Arsenal.weapon(id).cooldown) < 0.6 else 0.95, foe)
		for wait in 60:
			if _player._attack_cd <= 0.0 and _kit.fight.phase.is_empty() and not _player._motion.committed():
				break
			await _ticks(1)
	await _ticks(60)
	_player._motion.stamina = 100.0
	_kit._trigger = true
	_kit.fight.told = true
	_kit._trigger_age = -9.0
	_kit.use(_player._equipped_def(), Vector3.INF)
	await _film(id + "_heavy", 2.4, foe)
	_kit._trigger = false


func _guards() -> void:
	for id: String in ["arc_blade_azure", "gravity_maul", "arc_staff"]:
		var foe := await _stage(id, "raptor")
		_kit._set_guard(true)
		for i in 30:
			await _ticks(1)
		_kit.fight.meet(foe, 10.0)
		await _film("guard_" + id, 0.8, foe)
		_kit._set_guard(false)
	for side: Vector3 in [Vector3(0, 0, -1.7), Vector3(1.7, 0, 0), Vector3(-1.7, 0, 0)]:
		var foe := await _stage("arc_blade_azure", "raptor")
		foe.global_position = side
		_kit.fight.meet(foe, 60.0)
		_kit.fx_struck(foe.global_position, 60.0) # the server does not send it to itself
		await _film("hurt_%d" % int(side.x * 10.0), 0.8, foe)


func _enemy(kind: String) -> void:
	var foe := await _stage("arc_blade_azure", kind)
	foe._status.clear()
	foe._target = _player
	_player._health.current = 9999.0
	for i in 480: # until it draws back for a blow
		await _ticks(1)
		if foe.get("_windup") != null and float(foe._windup) >= 0.0:
			break
	foe.show_windup(maxf(float(foe._windup), 0.1)) # the server does not send it to itself
	_last_health = _player._health.current
	await _film("enemy_" + kind, 1.3, foe)
