extends SceneTree

const Movement = preload("res://net/movement.gd")
const SessionScript = preload("res://net/session.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_movement()
	_test_launch()
	_test_player_scene()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("unit.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_movement() -> void:
	var step := Movement.ACCEL * Movement.MAX_DELTA
	var forward: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA)
	_check(is_equal_approx(forward.velocity.z, -step), "forward acceleration uses one step")
	_check(is_equal_approx(forward.velocity.y, -1.0), "grounded motion sticks to the floor")
	_check(int(forward.locomotion) == 1, "walking sets locomotion")
	var sprinting: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, true, true, Movement.MAX_DELTA)
	_check(int(sprinting.locomotion) == 3, "sprinting sets the run state")

	var turned: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), PI, false, false, true, Movement.MAX_DELTA)
	_check(turned.velocity.z > 0.0, "yaw reverses forward movement")

	var huge: Dictionary = Movement.step(Vector3(40, 0, 0), Vector2.ZERO, 0.0, false, false, true, 0.05)
	_check(Vector2(huge.velocity.x, huge.velocity.z).length() <= Movement.WALK_SPEED + 0.001, "walk speed is capped")
	var sprint: Dictionary = Movement.step(Vector3(40, 0, 0), Vector2.ZERO, 0.0, false, true, true, 0.05)
	_check(is_equal_approx(Vector2(sprint.velocity.x, sprint.velocity.z).length(), Movement.SPRINT_SPEED), "sprint speed is capped")

	var jumped: Dictionary = Movement.step(Vector3.ZERO, Vector2.ZERO, 0.0, true, false, true, 0.05)
	_check(is_equal_approx(jumped.velocity.y, Movement.JUMP_SPEED), "grounded jump applies once")
	var airborne: Dictionary = Movement.step(Vector3(0, 2, 0), Vector2.ZERO, 0.0, true, false, false, 0.05)
	_check(is_equal_approx(airborne.velocity.y, 2.0 - Movement.GRAVITY * 0.05), "airborne jump does not add speed")
	_check(int(airborne.locomotion) == 2, "airborne locomotion")

	var slow: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, 10.0)
	var capped: Dictionary = Movement.step(Vector3.ZERO, Vector2(0, -1), 0.0, false, false, true, Movement.MAX_DELTA)
	_check(slow.velocity.is_equal_approx(capped.velocity), "large delta is clamped")

	var wild: Dictionary = Movement.step(Vector3.ZERO, Vector2(10, 0), 0.0, false, false, true, Movement.MAX_DELTA)
	var unit: Dictionary = Movement.step(Vector3.ZERO, Vector2(1, 0), 0.0, false, false, true, Movement.MAX_DELTA)
	_check(wild.velocity.is_equal_approx(unit.velocity), "wish longer than 1 is normalized")
	_check(Movement.clamp_wish(NAN, 1.0) == Vector2.ZERO, "non-finite wish is dropped")

	var nan_yaw: Dictionary = Movement.step(Vector3.ZERO, Vector2.ZERO, NAN, false, false, true, 0.05)
	_check(is_equal_approx(float(nan_yaw.yaw), 0.0), "non-finite yaw becomes 0")

	_check(Movement.allows_sender(4, 4), "owner input is accepted")
	_check(not Movement.allows_sender(4, 9), "foreign input is rejected")
	_check(not Movement.allows_sender(1, 1), "server peer is not a player sender")


func _test_launch() -> void:
	var menu := SessionScript.parse_args(PackedStringArray())
	_check(SessionScript.launch_mode(menu, false) == "menu", "window with no args opens the menu")
	_check(SessionScript.launch_mode(menu, true) == "server", "headless with no args is the server")
	var server := SessionScript.parse_args(PackedStringArray(["--server", "--port", "7788"]))
	_check(bool(server.server) and int(server.port) == 7788, "server port is parsed")
	_check(SessionScript.launch_mode(server, false) == "server", "explicit server flag")
	var client := SessionScript.parse_args(PackedStringArray(["--client", "--address", "localhost", "--port", "99999"]))
	_check(str(client.address) == "localhost", "address is parsed")
	_check(int(client.port) == 65535, "port is clamped")
	_check(SessionScript.launch_mode(client, true) == "client", "client flag wins over headless")
	var drive := SessionScript.parse_args(PackedStringArray(["--drive", "--server"]))
	_check(SessionScript.launch_mode(drive, false) == "client", "drive probe is a client")
	var watch := SessionScript.parse_args(PackedStringArray(["--watch"]))
	_check(bool(watch.watch) and SessionScript.launch_mode(watch, false) == "client", "watch probe is a client")


func _test_player_scene() -> void:
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	_check(player.get_node_or_null("CameraRig/SpringArm3D") is SpringArm3D, "player has a spring arm")
	_check(player.get_node_or_null("CameraRig/SpringArm3D/Camera3D") is Camera3D, "spring arm holds a camera")
	_check(player.get_node_or_null("MultiplayerSynchronizer") != null, "player has a synchronizer")
	var model := player.get_node_or_null("Visual/Model") as Node3D
	_check(model != null and is_equal_approx(model.rotation.y, PI), "character model is turned 180 degrees")
	var animation: Node = player.get_node_or_null("Visual/Model/AnimationPlayer")
	_check(animation is AnimationPlayer, "body creates an animation player")
	if animation is AnimationPlayer:
		var clips := animation as AnimationPlayer
		_check(
			clips.has_animation("idle") and clips.has_animation("walk") and clips.has_animation("run") and clips.has_animation("jump"),
			"idle, walk, run, and jump clips exist"
		)
		var skeleton := player.find_child("Skeleton3D", true, false) as Skeleton3D
		var foot := skeleton.find_bone("LeftFoot")
		clips.play("walk")
		clips.seek(0.0, true)
		var pose_start := skeleton.get_bone_pose_rotation(foot)
		clips.seek(0.3, true)
		var pose_mid := skeleton.get_bone_pose_rotation(foot)
		_check(pose_start.angle_to(pose_mid) > 0.01, "walk clip moves the skeleton")
	player.free()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
