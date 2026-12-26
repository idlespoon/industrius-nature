extends SceneTree

## Movement gear on the server: earning it, wearing it, each piece's motion and its limits, and saving.

const Rigs = preload("res://game/combat/rigs.gd")

var _failures := 0
var _world: Node3D
var _player: CharacterBody3D
var _kit: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_box(Vector3(0, 10, -21), Vector3(20, 20, 1))
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.owner_peer_id = 4
	_player.position = Vector3(0, 0.05, 0)
	_world.add_child(_player)
	await _ticks(3)
	_kit = _player.get_node("Kit")
	_test_earning()
	await _test_lift()
	await _test_glide()
	await _test_dash()
	await _test_grip()
	_test_saving()
	_test_modules()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_earning() -> void:
	_check(not _kit.wear_rig("legs", "lift"), "gear that is not earned cannot be worn")
	for i in 24:
		_kit.note_deed("defeats")
	_check(not "lift" in _kit.rigs, "24 defeats are not enough for Lift Boots")
	_kit.note_deed("defeats")
	_check("lift" in _kit.rigs and _kit.rig_on.get("legs") == "lift", "25 defeats unlock Lift Boots and put them on")
	for i in 5:
		_kit.note_deed("camps", "Camp_Same")
	_check(not "grip" in _kit.rigs, "clearing one camp again and again does not count twice")
	for label: String in ["B", "C", "D"]:
		_kit.note_deed("camps", label)
	_check("grip" in _kit.rigs, "four different camps unlock Grip Plates")
	_kit.grant({"rigs": ["drift", "burst", "nonsense"]})
	_check(_kit.rigs.size() == 4 and _kit.rig_on.legs == "lift", "quests can grant gear, and it does not replace what is worn")
	_check(not _kit.wear_rig("thrust", "drift") and not _kit.wear_rig("head", "lift"), "gear only fits its own slot")


func _test_lift() -> void:
	_wear("", "")
	var plain := await _jump_twice()
	_wear("lift", "")
	var lifted := await _jump_twice()
	_check(lifted > plain + 0.9 and lifted < 7.0, "Lift Boots jump again in the air (%.1f m, %.1f m without)" % [lifted, plain])


func _test_glide() -> void:
	_wear("", "")
	var plain := await _fall_time()
	_wear("drift", "")
	var glided := await _fall_time()
	_check(glided > plain * 1.8, "Drift Wing slows a fall (%d ticks, %d without)" % [glided, plain])
	await _place(Vector3(0, 60, 0))
	_player._jump_held = true
	var left := 0
	while not _player.is_on_floor() and left < 900:
		await _ticks(1)
		left += 1
	_check(left < 60 * 11, "a glide runs out (%d ticks from 60 m)" % left)


func _test_dash() -> void:
	_wear("", "")
	var plain := await _double_tap()
	_wear("", "burst")
	var dashed := await _double_tap()
	_check(dashed > plain + 1.5 and dashed < 8.0, "Burst Thrusters dash (%.1f m, %.1f m without)" % [dashed, plain])
	var again := await _double_tap()
	_check(again < dashed - 1.0, "a second dash has to wait (%.1f m)" % again)
	await _ticks(150)
	await _place(Vector3(0, 0.05, -18.5))
	await _tap_twice()
	await _ticks(20)
	_check(_player.global_position.z > -20.6, "a dash does not go through a wall (z %.1f)" % _player.global_position.z)


func _test_grip() -> void:
	_wear("", "grip")
	await _place(Vector3(0, 0.05, -20.0))
	_player._wish = Vector2(0, -1)
	await _ticks(10)
	var top := 0.0
	var kicks := 0
	for i in 8:
		_player._jump = i == 0
		_player._jump_held = true
		for j in 14:
			_player._wish = Vector2(0, -1)
			await _ticks(1)
			if _kit.motion.event == "grip":
				kicks += 1
			top = maxf(top, _player.global_position.y)
		_player._jump_held = false
		await _ticks(2)
	_check(kicks >= 1 and kicks <= 2, "Grip Plates kick off a wall at most twice in one jump (%d)" % kicks)
	_check(top < 9.0, "wall kicks stay below 9 m (%.1f m)" % top)


func _test_saving() -> void:
	_wear("drift", "burst")
	var saved: Dictionary = _kit.to_dict()
	_kit.from_dict({})
	_check(_kit.rigs.is_empty() and _kit.rig_on.is_empty(), "an old save starts without movement gear")
	_kit.from_dict(saved)
	_check(_kit.rigs.size() == 4 and _kit.rig_on == {"legs": "drift", "thrust": "burst"} and int(_kit.deeds.defeats) == 25, "movement gear and deeds are saved")
	saved.rig_on = {"legs": "burst", "thrust": "unknown"}
	_kit.from_dict(saved)
	_check(_kit.rig_on.is_empty(), "a broken save cannot put gear in the wrong slot")


func _test_modules() -> void:
	_check(_player.hazard_guard("heat") == 0.0 and not _kit.build_module("heat") and not _kit.build_module("void"), "a module needs its materials")
	var health: float = _player._health.max_health
	for id: String in _kit.Modules.MODULES:
		for rank in _kit.Modules.TOP:
			var cost: Dictionary = _kit.Modules.cost(id, rank)
			for need: String in cost:
				_check(Items.catalog().has_def(need), "%s is a real material" % need)
				_player.inventory.add_or_stack(Items.catalog().make_instance(need, int(cost[need])))
			_check(_kit.build_module(id), "%s reaches rank %d" % [id, rank + 1])
	_check(is_equal_approx(_player.hazard_guard("heat"), 0.95) and is_equal_approx(_player.hazard_guard("cold"), 0.95), "finished modules keep out almost everything")
	_check(_player.hazard_guard("toxic") == 0.0 and not _kit.fit_module("toxic", true), "a third module does not fit yet")
	_check(is_equal_approx(_player._health.max_health, health + 24.0), "the Ember Lining adds health")
	_check(_kit.fit_module("cold", false) and _kit.fit_module("toxic", true) and _player.hazard_guard("toxic") > 0.9 and is_equal_approx(_player._health.max_health, health), "modules can be swapped")
	var saved: Dictionary = _kit.to_dict()
	_kit.from_dict({})
	_check(_player.hazard_guard("toxic") == 0.0, "an old save starts without modules")
	_kit.from_dict(saved)
	_check(_player.hazard_guard("toxic") > 0.9 and _player.hazard_guard("cold") == 0.0, "modules are saved")


func _wear(legs: String, thrust: String) -> void:
	_kit.wear_rig("legs", legs)
	_kit.wear_rig("thrust", thrust)


func _place(at: Vector3) -> void:
	_player._wish = Vector2.ZERO
	_player._jump = false
	_player._jump_held = false
	_player._sprint = false
	_player.velocity = Vector3.ZERO
	_player.global_position = at
	await _ticks(4)


func _jump_twice() -> float:
	await _place(Vector3(0, 0.05, 0))
	var top := 0.0
	for press in 2:
		_player._jump = true
		_player._jump_held = true
		for i in 16:
			await _ticks(1)
			top = maxf(top, _player.global_position.y)
		_player._jump_held = false
		await _ticks(2)
	for i in 40:
		await _ticks(1)
		top = maxf(top, _player.global_position.y)
	return top


func _fall_time() -> int:
	await _place(Vector3(0, 9, 0))
	_player._jump_held = true
	var count := 0
	while not _player.is_on_floor() and count < 600:
		await _ticks(1)
		count += 1
	return count


func _tap_twice() -> void:
	_player._wish = Vector2(0, -1)
	for down: bool in [true, false, true]:
		_player._sprint = down
		await _ticks(4)


func _double_tap() -> float:
	await _place(Vector3(0, 0.05, 0))
	await _tap_twice()
	await _ticks(12)
	return _player.global_position.length()


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.position = at
	body.add_child(shape)
	_world.add_child(body)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ") + message)
	if not condition:
		_failures += 1
