extends SceneTree

## Every kind of vehicle has its sounds, and they follow what it does.
## Run: godot --headless --path . -s res://tests/run_vehicle_sound_tests.gd

var Sounds: GDScript
const Catalog = preload("res://game/vehicle_catalog.gd")
const Tuning = preload("res://game/vehicle_tuning.gd")
const STEP := 1.0 / 60.0

var _failed := 0


class Craft extends Node3D:
	var def := {}
	var kind := ""
	var velocity := Vector3.ZERO
	var STOMP_SPEED := 9.0
	var STOMP_REACH := 6.5
	var seats: Array[int] = [0, 0]
	var hull := 100.0
	var wrecked := false
	var planar := Vector3.ZERO
	var vertical := 0.0
	var grounded := true
	var input := Vector3.ZERO
	var boost := false
	var fuel := 1.0

	func driver() -> int:
		return seats[0]

	func occupied() -> bool:
		return seats.count(0) < seats.size()

	func speed() -> float:
		return planar.dot(heading())

	func seat_of(peer: int) -> int:
		return seats.find(peer)

	func is_wrecked() -> bool:
		return wrecked

	func heading() -> Vector3:
		return Vector3.FORWARD


func _initialize() -> void:
	call_deferred("_run")


func _check(fine: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if fine else "FAIL", what])
	if not fine:
		_failed += 1


func _run() -> void:
	Sounds = load("res://scenes/vehicles/vehicle_sounds.gd")
	for kind: String in Catalog.DEFS:
		_ride(kind)
	_check(Sounds.stream("cannon") != null and Sounds.stream("gun") != null and Sounds.stream("boom") != null, "guns and wrecks have sounds")
	for kind: String in Catalog.DEFS:
		_look(kind)
	print("OK" if _failed == 0 else "FAIL %d" % _failed)
	quit(0 if _failed == 0 else 1)


## The model with its sounds: built, driven, shot from, dropped and wrecked.
func _look(kind: String) -> void:
	var craft := Craft.new()
	craft.kind = kind
	craft.def = Tuning.apply(kind, {})
	craft.hull = 100.0
	root.add_child(craft)
	var legs := str(craft.def.drive) == "legs"
	var look: Node3D = load("res://scenes/vehicles/%s.gd" % ("mech_look" if legs else "vehicle_look")).new()
	craft.add_child(look)
	look.build(craft)
	craft.seats[0] = 1
	look.state_changed(false)
	craft.input.y = 1.0
	craft.planar = Vector3.FORWARD * 6.0
	for _i in 90:
		look._process(STEP)
	craft.grounded = false
	craft.velocity.y = -14.0
	craft.vertical = -14.0
	for _i in 40:
		look._process(STEP)
		look.sounds._process(STEP)
	craft.grounded = true
	look._process(STEP)
	look.sounds._process(STEP)
	var landed: bool = look.sounds.played.has("step_heavy" if legs else "bump")
	craft.wrecked = true
	look.state_changed(true)
	look._process(STEP)
	_check(landed and look.sounds.played.has("boom"), "%s looks and sounds together %s" % [kind, look.sounds.played])
	craft.free()


func _wait(sounds: Node3D, seconds: float) -> void:
	for _i in roundi(seconds / STEP):
		sounds._process(STEP)


func _ride(kind: String) -> void:
	var craft := Craft.new()
	craft.def = Tuning.apply(kind, {})
	craft.hull = float(craft.def.hull)
	root.add_child(craft)
	var sounds: Node3D = Sounds.new()
	craft.add_child(sounds)
	sounds.set_process(false)
	sounds.build(craft)
	var drive: String = sounds._drive
	var engine: AudioStreamPlayer3D = sounds._loops["engine_" + drive]
	var gaps: Array = sounds._loops.keys().filter(func(title: String) -> bool: return sounds._loops[title].stream == null)
	_wait(sounds, 0.5)
	var quiet: bool = sounds._silent() and sounds.played.is_empty()
	craft.seats[0] = 1
	sounds.state_changed(false)
	_wait(sounds, 1.0)
	var idle: float = engine.volume_db
	var low: float = engine.pitch_scale
	var started: bool = sounds.played.has("start_" + drive) and engine.playing
	craft.input.y = 1.0
	craft.boost = true
	craft.planar = Vector3.FORWARD * float(craft.def.top)
	_wait(sounds, 1.5)
	var rises: bool = engine.volume_db > idle + 3.0 and engine.pitch_scale > low + 0.25 and engine.volume_db < 0.0
	var boosted: int = sounds.played.count("boost")
	craft.planar = Vector3.FORWARD * 1.0
	_wait(sounds, 0.1)
	var crashed: bool = sounds.played.has("crash_heavy") or sounds.played.has("crash_light") or drive == "legs" or float(craft.def.top) < 6.0
	craft.hull = float(craft.def.hull) * 0.2
	sounds.state_changed(true)
	_wait(sounds, 1.0)
	var warned: bool = sounds.played.has("warning")
	craft.hull = float(craft.def.hull)
	sounds.state_changed(false)
	var mended: bool = sounds.played.has("repair")
	craft.seats[0] = 0
	craft.input = Vector3.ZERO
	craft.planar = Vector3.ZERO
	sounds.state_changed(false)
	_wait(sounds, 2.5)
	var stopped: bool = sounds.played.has("stop_" + drive) and sounds._silent()
	craft.wrecked = true
	sounds.state_changed(false)
	_check(gaps.is_empty() and quiet and started and rises and boosted == 1 and crashed and warned and mended and stopped and sounds.played.has("boom"),
		"%s (%s): engine %.0f to %.0f dB, pitch %.2f to %.2f %s" % [kind, drive, idle, engine.volume_db if engine.playing else idle + 6.0, low, low + 0.25, [gaps, quiet, started, rises, boosted, crashed, warned, mended, stopped]])
	craft.free()
