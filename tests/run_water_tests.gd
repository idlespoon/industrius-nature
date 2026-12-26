extends SceneTree

## Swimming, wading and what happens on the water, without a window.

const Water = preload("res://game/water.gd")
const Body = preload("res://scenes/world/water_body.gd")
const Pool = preload("res://scenes/world/water_pool.gd")
const Fx = preload("res://scenes/world/water_fx.gd")

var _bad := 0


func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _swim(depth: float, keys: Dictionary, seconds: float, before := Vector3.ZERO, ahead := 8.0) -> Dictionary:
	var y := -depth
	var speed := before
	var top := y
	var low := y
	for i in int(seconds * 60.0):
		var all := {"up": false, "leap": false, "dive": false, "sprint": false}
		all.merge(keys, true)
		if i > 0:
			all.leap = false
		speed = Water.swim(Vector3(0, 0, -ahead), speed, -y, all, 1.0 / 60.0)
		y += speed.y / 60.0
		top = maxf(top, y)
		low = minf(low, y)
		if -y < 0.9:
			break
	return {"depth": -y, "top": -top, "low": -low, "speed": speed}


func _run() -> void:
	await process_frame
	_check(absf(_swim(1.4, {}, 3.0).depth - Water.SWIM_DEPTH) < 0.1, "a swimmer floats")
	var plunge := _swim(1.1, {}, 4.0, Vector3(0, -16, 0))
	_check(plunge.low > 2.0 and plunge.low < 5.0, "a fall takes a swimmer under, but not to the ground (%.1f)" % plunge.low)
	_check(_swim(1.2, {"dive": true}, 3.0).depth > 7.0, "crouch dives")
	var hang := _swim(8.0, {}, 3.0)
	_check(absf(hang.depth - 8.0) < 0.1, "a diver who swims on keeps the depth (%.1f)" % hang.depth)
	_check(absf(_swim(5.0, {}, 6.0, Vector3.ZERO, 0.0).depth - Water.SWIM_DEPTH) < 0.2, "and one who stops comes up")
	_check(absf(_swim(8.0, {"up": true}, 5.0).depth - Water.SWIM_DEPTH) < 0.3, "jump brings a diver up, and stays in the water")
	_check(_swim(1.15, {"up": true, "leap": true}, 1.0).depth < 0.9, "jump at the surface leaps out")
	_check(absf(_swim(2.0, {"sprint": true}, 0.1).speed.z + Water.SPRINT_SWIM) < 0.01 and absf(_swim(2.0, {}, 0.1).speed.z + Water.SWIM_SPEED) < 0.01, "sprint swims faster")
	_check(Water.wade(Vector3(0, -1, -8), 1.0).length() < 4.0 and Water.wade(Vector3(0, -1, -5), 0.36).z < -4.9, "deep water slows the legs, shallow water does not")

	Fx.force = true
	var world := Node3D.new()
	root.add_child(world)
	var eye := Camera3D.new()
	world.add_child(eye)
	eye.position = Vector3(0, 3, 8)
	eye.make_current()
	var sea := Body.new()
	sea.size = Vector2(100, 100)
	world.add_child(sea)
	var pool: Node3D = Pool.make(4.0, Color(0.1, 0.4, 0.5, 0.8), 0.2)
	pool.position = Vector3(70, 5, 0)
	world.add_child(pool)
	for i in 3:
		await process_frame
	var fx: Node3D = Fx.one
	_check(is_instance_valid(fx) and fx.is_inside_tree(), "water brings its effects")
	_check(is_nan(Water.surface(self, Vector3(70, 5, 0))) and is_equal_approx(Water.seen(self, Vector3(71, 4.9, 0)), 5.0) and is_nan(Water.seen(self, Vector3(75, 5, 0))), "a pool is seen, but nobody swims in it")
	var man := Node3D.new()
	man.add_to_group("player")
	world.add_child(man)
	man.position = Vector3(0, 3, 0)
	await create_timer(0.2).timeout
	_check(fx.count.splash == 0, "nothing splashes in the air")
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() < began + 700: # nine metres a second, however busy the computer is
		man.position.y = maxf(-1.15, 3.0 - (Time.get_ticks_msec() - began) * 0.009)
		await process_frame
	_check(fx.count.splash == 1, "falling in splashes once (%d)" % fx.count.splash)
	for i in 60:
		man.position.x += 0.06
		await create_timer(0.016).timeout
	_check(fx.count.splash >= 2 and fx.count.stamp >= 5, "swimming leaves splashes and rings: %s" % fx.count)
	man.position.y = -6.0
	await create_timer(3.2).timeout
	_check(fx.count.bubble >= 1, "a diver leaves bubbles")
	var before: int = fx.count.splash
	Fx.shot(Vector3(0, 5, 0), Vector3(4, -3, 0))
	Fx.shot(Vector3(0, 5, 0), Vector3(4, 3, 0))
	Fx.blast(Vector3(0, 0.5, 0), 3.0)
	Fx.swing(man)
	_check(fx.count.splash == before + 2, "a shot into the water splashes, one over it does not (%d)" % (fx.count.splash - before))
	var effects := AudioServer.get_bus_effect_count(0)
	Fx.dip(true, 0.0)
	Fx.dip(true, 0.0)
	_check(AudioServer.get_bus_effect_count(0) == effects + 1, "the world is muffled under water")
	Fx.dip(false, 0.0)
	_check(AudioServer.get_bus_effect_count(0) == effects, "and clear above it")
	for name: String in ["big", "small", "bubble"]:
		_check(fx._sounds[name].data.size() > 5000, "there is a sound for " + name)
	_check(Fx.sheet(2000.0).get_aabb().size.x > 3900.0, "the sea reaches the horizon")
	world.free()
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit(_bad)
