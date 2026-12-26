extends Node3D

## Everything one vehicle sounds like: an engine for its kind of drive that follows speed and load, wind, tires
## or wash on top of it, and single sounds for what happens to it. Loops only run while somebody drives.
## art/vehicles/sounds has made sounds for all of it. A recording of the same name replaces one where the
## private art is installed (tools/cut_vehicle_sounds.sh).

const Catalog = preload("res://game/vehicle_catalog.gd")
const MADE := "res://art/vehicles/sounds/"
const RECORDED := "res://assets/scifi_runtime/vehicles/sounds/"
## Loud enough to hear past the music, quiet enough to drive for an hour.
const ENGINE_DB := -15.0
const FAR := 170.0
const SILENT := -60.0

var _vehicle: Node3D
var _drive := ""
var _size := 1.0
var _loops := {} # name -> player
var _levels := {} # name -> how loud it should be, in dB
var _once: Array[AudioStreamPlayer3D] = []
var _next := 0
var _was_driven := false
var _was_boosting := false
var _was_down := true
var _was_moving := Vector3.ZERO
var _aboard := 0
var _hull := 0.0
var _wrecked := false
var _crash_wait := 0.0
var _repair_wait := 0.0
var _warn_wait := 0.0
var _fell := 0.0
## What was played last, for tests.
var played: Array[String] = []

static var _streams := {}


func build(vehicle: Node3D) -> void:
	_vehicle = vehicle
	_drive = {"wheels": "wheels", "hover": "hover", "flyer": "flyer", "boat": "boat", "sub": "sub", "legs": "legs"}.get(str(vehicle.def.drive), "hover")
	# A small vehicle runs higher than a big one.
	_size = clampf(1.32 - float(vehicle.def.length) * 0.045, 0.72, 1.25)
	_hull = float(vehicle.hull)
	_wrecked = vehicle.is_wrecked()
	_aboard = _count()
	for i in 4:
		var voice := _voice(9.0)
		_once.append(voice)
	for title: String in ["engine_" + _drive, "wind"] + {"wheels": ["tires", "skid"], "boat": ["wash"], "legs": ["jump_jet"], "hover": ["wash"]}.get(_drive, []):
		var voice := _voice(8.0)
		voice.stream = stream(title, true)
		_loops[title] = voice
		_levels[title] = SILENT


func _voice(size: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.unit_size = size
	voice.max_distance = FAR
	voice.max_db = 0.0
	voice.volume_db = SILENT
	# Far away only the low part is left.
	voice.attenuation_filter_cutoff_hz = 9000.0
	add_child(voice)
	return voice


static func stream(title: String, looping: bool = false) -> AudioStream:
	var key := title + ("*" if looping else "")
	if not _streams.has(key):
		var found: AudioStream = null
		for folder: String in [RECORDED, MADE]:
			if ResourceLoader.exists(folder + title + ".wav"):
				found = load(folder + title + ".wav")
				break
		if looping and found is AudioStreamWAV:
			found = found.duplicate()
			found.loop_mode = AudioStreamWAV.LOOP_FORWARD
			found.loop_begin = 0
			found.loop_end = roundi(found.get_length() * found.mix_rate)
		_streams[key] = found
	return _streams[key]


func _level() -> float:
	return linear_to_db(maxf(0.0001, Session.sfx_volume))


func play(title: String, gain: float = -6.0, pitch: float = 1.0) -> void:
	var voice := _once[_next]
	_next = (_next + 1) % _once.size()
	voice.stream = stream(title)
	voice.volume_db = gain + _level()
	voice.pitch_scale = pitch * randf_range(0.96, 1.04)
	voice.play()
	played.append(title)
	if played.size() > 40:
		played.pop_front()


func _count() -> int:
	return _vehicle.seats.size() - _vehicle.seats.count(0)


## Called after seats, hull or wreck state changed.
func state_changed(hurt: bool) -> void:
	var aboard := _count()
	if _vehicle.is_wrecked():
		if not _wrecked:
			play("crash_heavy", 0.0, 0.85)
			play("boom", -1.0)
	elif aboard != _aboard:
		var closed := bool(_vehicle.def.get("closed", false)) and _drive == "wheels"
		play("door" if closed and stream("door") else ("get_in" if aboard > _aboard else "get_out"), -9.0)
	elif hurt and _crash_wait <= 0.0:
		play("crash_light", -10.0, 1.25)
	elif float(_vehicle.hull) > _hull + 0.5 and _repair_wait <= 0.0 and not _wrecked:
		play("repair", -9.0)
		_repair_wait = 4.0
	_wrecked = _vehicle.is_wrecked()
	_hull = float(_vehicle.hull)
	_aboard = aboard


func _process(delta: float) -> void:
	if _vehicle == null:
		return
	_crash_wait = maxf(0.0, _crash_wait - delta)
	_repair_wait = maxf(0.0, _repair_wait - delta)
	_warn_wait = maxf(0.0, _warn_wait - delta)
	var driven: bool = _vehicle.driver() != 0 and not _vehicle.is_wrecked()
	if driven != _was_driven:
		if not _vehicle.is_wrecked():
			play(("start_" if driven else "stop_") + _drive, -9.0, _size)
		_was_driven = driven
	# On the ground the height only follows the bumps, which is no speed.
	var moving: Vector3 = _vehicle.planar
	if _drive in ["flyer", "sub"]:
		moving.y = _vehicle.vertical
	if not driven and _aboard == 0 and moving.length() < 0.3 and _was_moving.length() < 0.3 and _silent():
		return
	_listen_for_knocks(moving)
	_was_moving = moving
	var top := float(_vehicle.def.top)
	var flat := Vector2(moving.x, moving.z).length()
	var pace := clampf(moving.length() / top, 0.0, 1.5)
	var work := clampf(maxf(absf(float(_vehicle.input.y)), absf(float(_vehicle.input.z)) * 0.8), 0.0, 1.0) if driven else 0.0
	var boosting: bool = driven and _vehicle.boost and float(_vehicle.input.y) > 0.0
	if boosting and not _was_boosting:
		play("boost", -7.0, _size)
	_was_boosting = boosting
	var down: bool = _vehicle.grounded
	var pitches := {"engine_" + _drive: _size * (0.78 + 0.62 * pace + 0.12 * work + (0.1 if boosting else 0.0)),
		"wind": 0.75 + 0.5 * pace, "tires": 0.7 + 0.6 * pace, "wash": 0.8 + 0.4 * pace, "skid": 0.95 + 0.15 * pace, "jump_jet": 1.0}
	for title: String in _levels:
		_levels[title] = SILENT
	if driven:
		_levels["engine_" + _drive] = ENGINE_DB + 3.5 * minf(pace, 1.0) + 3.0 * work + (1.5 if boosting else 0.0)
		# Wind belongs to speed itself, not to the share of what a slow vehicle can reach.
		if _drive != "sub":
			_levels["wind"] = _rise(flat + absf(moving.y), 9.0, 48.0, -34.0, -13.0)
	if _levels.has("tires") and down:
		_levels["tires"] = _rise(flat, 1.5, 28.0, -30.0, -15.0)
		_levels["skid"] = _rise(_slip(moving, driven), 3.5, 11.0, -26.0, -11.0)
	if _levels.has("wash") and down and (_drive == "boat" or _over_water()):
		_levels["wash"] = _rise(flat, 2.0, 24.0, -28.0, -12.0)
	if _levels.has("jump_jet") and driven and not down and float(_vehicle.input.z) > 0.0 and float(_vehicle.fuel) > 0.0:
		_levels["jump_jet"] = -9.0
	for title: String in _loops:
		_run(_loops[title], float(_levels[title]), float(pitches[title]), delta)
	if driven and _vehicle.seat_of(multiplayer.get_unique_id()) >= 0 and _warn_wait <= 0.0 and float(_vehicle.hull) < float(_vehicle.def.hull) * 0.3:
		play("warning", -15.0)
		_warn_wait = 3.5


func _silent() -> bool:
	for title: String in _loops:
		if _loops[title].playing:
			return false
	return true


## Nothing below low, then up from quiet to loud at high.
static func _rise(value: float, low: float, high: float, quiet: float, loud: float) -> float:
	return SILENT if value < low else lerpf(quiet, loud, sqrt(clampf((value - low) / (high - low), 0.0, 1.0)))


func _run(voice: AudioStreamPlayer3D, wanted: float, pitch: float, delta: float) -> void:
	if voice.stream == null:
		return
	if wanted <= SILENT and voice.volume_db <= -50.0:
		voice.stop()
		return
	if not voice.playing:
		voice.volume_db = -45.0
		voice.pitch_scale = pitch
		voice.play(randf() * voice.stream.get_length() * 0.9)
	voice.pitch_scale = lerpf(voice.pitch_scale, pitch, 1.0 - exp(-6.0 * delta))
	voice.volume_db = lerpf(voice.volume_db, wanted + _level(), 1.0 - exp(-(9.0 if wanted > voice.volume_db else 5.0) * delta))


## How fast the wheels slide: sideways in a turn, or along the road under hard braking.
func _slip(moving: Vector3, driven: bool) -> float:
	var ahead: Vector3 = _vehicle.heading()
	var along := moving.dot(ahead)
	var sideways := absf(moving.dot(ahead.cross(Vector3.UP)))
	var braking := driven and float(_vehicle.input.y) * along < 0.0 and absf(along) > 8.0
	return maxf(sideways, absf(along) * 0.5 if braking else 0.0)


func _over_water() -> bool:
	var level: float = preload("res://game/water.gd").surface(get_tree(), global_position + Vector3.UP * 2.0)
	return not is_nan(level) and absf(global_position.y - level) < 2.5


func _listen_for_knocks(moving: Vector3) -> void:
	var down: bool = _vehicle.grounded
	# Only a sudden stop along the way it was going is a crash. Brakes take many frames.
	var lost := 0.0
	if _was_moving.length() > 4.0:
		lost = (_was_moving - moving).dot(_was_moving.normalized())
	if lost > 5.0 and _crash_wait <= 0.0 and _drive != "legs":
		play("crash_heavy" if lost > 13.0 else "crash_light", -7.0 + 6.0 * clampf(lost / 25.0, 0.0, 1.0))
		_crash_wait = 0.6
	if down and not _was_down and _drive != "legs" and _fell > 3.0:
		play("bump", -13.0 + 8.0 * clampf(_fell / 14.0, 0.0, 1.0))
	_fell = 0.0 if down else maxf(_fell, -float(_vehicle.vertical))
	_was_down = down
