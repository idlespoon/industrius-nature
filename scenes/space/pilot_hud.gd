extends Control

## The helm display: speed, hull, targets and messages, drawn over the view from the cockpit.

const Keys = preload("res://game/keys.gd")
const Galaxy = preload("res://game/galaxy.gd")
const FlightPath = preload("res://game/flight_path.gd")
const CYAN := Color(0.45, 0.9, 1.0)
const DIM := Color(0.45, 0.9, 1.0, 0.35)
const WARN := Color(1.0, 0.55, 0.25)
const BAD := Color(1.0, 0.3, 0.25)
const GOOD := Color(0.4, 1.0, 0.7)
const AIMED := 90.0 ## How near the middle of the picture something is steered at.
const KEYS_SEC := 25.0 ## Then only the three keys that nobody guesses stay.

var view: Node3D
var _message := ""
var _message_left := 0.0
var _message_bad := false
var _flash := 0.0
var _log := {}
var _log_left := 0.0
var _work_id := ""
var _work_from := 0
var _font: Font
var _taken: Array[Rect2] = [] ## Where this picture already has a name.
var _keys_for := "" ## The keys last shown, and since when.
var _keys_from := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func say(text: String, bad := false) -> void:
	_message = text
	_message_bad = bad
	_message_left = 4.0


func show_log(system: String, count: int) -> void:
	_log = {"name": Fleet.signals.LOST[system].name, "text": Fleet.signals.LOST[system].log, "count": count}
	_log_left = 26.0


func flash() -> void:
	_flash = 1.0


func _process(delta: float) -> void:
	_message_left = maxf(0.0, _message_left - delta)
	_flash = maxf(0.0, _flash - delta * 3.0)
	_log_left = maxf(0.0, _log_left - delta)
	if visible:
		queue_redraw()


func _text(at: Vector2, text: String, color: Color, size := 13, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	text = Keys.say(text)
	draw_string_outline(_font, at, text, align, width, size, 4, Color(0, 0.04, 0.08, 0.75 * color.a))
	draw_string(_font, at, text, align, width, size, color)


func _center(at: Vector2, text: String, color: Color, size := 13) -> void:
	_text(at - Vector2(480, 0), text, color, size, HORIZONTAL_ALIGNMENT_CENTER, 960)


func _bar(at: Vector2, wide: float, part: float, color: Color, label: String, value: String) -> void:
	_text(at - Vector2(0, 5), label, Color(color, 0.85), 11)
	_text(at - Vector2(0, 5), value, color, 11, HORIZONTAL_ALIGNMENT_RIGHT, wide)
	draw_rect(Rect2(at, Vector2(wide, 7)), Color(0, 0.05, 0.1, 0.6))
	var ticks := 20
	for i in ticks:
		if float(i) / ticks < part:
			draw_rect(Rect2(at + Vector2(i * wide / ticks, 1), Vector2(wide / ticks - 2.0, 5)), color)


func _draw() -> void:
	var data: Dictionary = view.ship()
	if data.is_empty():
		return
	var area := size
	var mid := area * 0.5
	var mode := str(data.mode)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, area), Color(1.0, 0.25, 0.1, _flash * 0.16))
	# Left: engines. Right: ship condition.
	var low := area.y - 34.0
	for x in ([10.0, area.x - 228.0] if view.chase else []):
		draw_rect(Rect2(x, low - 96, 218, 118), Color(0.0, 0.03, 0.06, 0.72))
		draw_line(Vector2(x, low - 96), Vector2(x + 218, low - 96), DIM, 1.5)
	var throttle := float(data.throttle)
	var speed := float(data.speed)
	if mode in [Fleet.LAUNCHING, Fleet.LANDING]:
		var since := (FlightPath.LAUNCH_SEC if mode == Fleet.LAUNCHING else FlightPath.LAND_SEC) - float(data.timer)
		throttle = clampf(float(FlightPath.pose(mode, since).power) / 1.5, 0.0, 1.0)
		speed = FlightPath.speed(mode, since)
	if view.chase: # in the cockpit the dashboard shows all this
		_numbers(data, mode, speed, throttle, area, low)
	if _message_left > 0.0:
		_center(Vector2(mid.x, 74), _message, Color(BAD if _message_bad else CYAN, minf(1.0, _message_left)), 18)
	# Low over the hood of the dashboard, or at the bottom of the picture from outside.
	var line := area.y - 92.0 if view.chase else area.y * 0.635
	match mode:
		Fleet.DOCKED:
			if view.chase:
				_center(Vector2(mid.x, line), "DOCKED AT %s" % str(Galaxy.SITES[str(data.site)].name).to_upper(), CYAN, 16)
			_keys([["{jump}", "Launch"], ["{star_map}", "Star map"], ["{crouch}", "Outside view"], ["{interact}", "Leave seat"]])
			return
		Fleet.ORBIT:
			_center(Vector2(mid.x, line), "IN ORBIT ABOVE %s" % str(Galaxy.SITES[str(data.site)].name).to_upper(), CYAN, 16)
			_keys([["{jump}", "Leave orbit"], ["{star_map}", "Star map"], ["{crouch}", "Outside view"], ["{interact}", "Leave seat"]])
			return
		Fleet.LAUNCHING, Fleet.LANDING, Fleet.WARPING:
			if view.chase:
				_center(Vector2(mid.x, line), {"launching": "LAUNCH SEQUENCE", "landing": "LANDING SEQUENCE", "warping": "JUMP DRIVE ENGAGED"}[mode] + "   %.1f" % maxf(0.0, float(data.timer)), CYAN, 16)
			if mode != Fleet.WARPING:
				_keys(([["{jump}", "Skip"]] if bool(data.get("flown", false)) else []) + [["{crouch}", "Outside view"], ["{interact}", "Leave seat"]])
			return
	_draw_targets(data, area)
	# Steering: ring, and a line showing how hard the ship is turning.
	draw_arc(mid, 34.0, 0, TAU, 48, DIM, 1.2, true)
	draw_arc(mid, 3.0, 0, TAU, 16, CYAN, 1.6, true)
	var stick: Vector2 = view.stick() * 90.0
	if stick.length() > 4.0:
		draw_line(mid + stick.normalized() * 6.0, mid + stick, DIM, 1.4, true)
		draw_circle(mid + stick, 4.0, CYAN)
	var near: String = Fleet.landable(data)
	var target: String = Fleet.signals.nearest(data)
	if data.has("work"):
		_draw_work(data, mid, area)
	elif not target.is_empty() and str(Fleet.signals.found[target].kind) != "":
		_center(Vector2(mid.x, line), "[{pickup_object}]  %s" % str(Fleet.signals.KINDS[str(Fleet.signals.found[target].kind)].verb).to_upper(), GOOD, 17)
	elif not near.is_empty():
		var there := str(Galaxy.body(str(data.system), near).site)
		if Galaxy.is_wild(there):
			_center(Vector2(mid.x, line), "[{build_lock}]  CHOOSE A LANDING SITE ON %s" % str(Galaxy.SITES[there].name).to_upper(), GOOD, 17)
		else:
			_center(Vector2(mid.x, line), (("[{build_lock}]  HOLD AT %s" if str(Galaxy.body(str(data.system), near).kind) == "station" else "[{build_lock}]  HOLD ABOVE %s") if Fleet.waits_above(there) else "[{build_lock}]  LAND AT %s") % str(Galaxy.SITES[there].name).to_upper(), GOOD, 17)
	elif not str(data.course).is_empty():
		_center(Vector2(mid.x, line), "AUTOPILOT   %s   %s" % [str(Galaxy.body(str(data.system), str(data.course)).name).to_upper(), _left(data)], CYAN, 15)
	_keys([["Mouse", "Steer"], ["{move_forward} {move_back}", "Throttle"], ["{move_left} {move_right}", "Roll"], ["{sprint}", "Boost"], ["{attack}", "Fire"], ["{jump}", "Stop"], ["{star_map}", "Star map"], ["{crouch}", "Outside view"], ["{interact}", "Leave seat"]])
	if _log_left > 0.0:
		_draw_log(area)


func _numbers(data: Dictionary, mode: String, speed: float, throttle: float, area: Vector2, low: float) -> void:
	_bar(Vector2(24, low - 34), 190, throttle, CYAN, "THROTTLE", "%d%%" % int(throttle * 100))
	_bar(Vector2(24, low), 190, float(data.fuel) / Galaxy.MAX_FUEL, WARN if float(data.fuel) < 25.0 else CYAN, "JUMP FUEL", "%d" % int(data.fuel))
	_text(Vector2(24, low - 62), "%d" % int(speed), CYAN, 30)
	_text(Vector2(96, low - 62), "M/S" + (("   CRUISE" if speed > Fleet.top_speed(data) * Fleet.BOOST * 1.05 else "   BOOST") if mode == Fleet.FLYING and speed > Fleet.top_speed(data) * 1.15 else ""), DIM, 12)
	var hull: float = float(data.hp) / Fleet.max_hp(data)
	var right := area.x - 214.0
	_bar(Vector2(right, low - 34), 190, float(data.shield) / maxf(1.0, Fleet.max_shield(data)), Color(0.45, 0.7, 1.0), "SHIELD", "%d" % int(data.shield))
	_bar(Vector2(right, low), 190, hull, BAD if hull < 0.35 else GOOD, "HULL", "%d%%" % int(hull * 100))
	_text(Vector2(right, low - 62), "%s   %s" % [str(data.name), str(Galaxy.SYSTEMS[str(data.system)].name).to_upper()], CYAN, 12, HORIZONTAL_ALIGNMENT_RIGHT, 190)


func _draw_work(data: Dictionary, mid: Vector2, area: Vector2) -> void:
	var id := str(data.work.id)
	if id != _work_id:
		_work_id = id
		_work_from = Time.get_ticks_msec()
	if not Fleet.signals.found.has(id):
		return
	var sec: float = Fleet.signals.KINDS[str(Fleet.signals.found[id].kind)].sec
	var part := clampf((Time.get_ticks_msec() - _work_from) / 1000.0 / sec, 0.0, 1.0)
	_center(Vector2(mid.x, area.y * 0.66), "DRONE AT WORK   HOLD POSITION", CYAN, 15)
	draw_rect(Rect2(mid.x - 120, area.y * 0.66 + 10, 240, 6), Color(0, 0.05, 0.1, 0.7))
	draw_rect(Rect2(mid.x - 120, area.y * 0.66 + 10, 240 * part, 6), CYAN)


func _draw_log(area: Vector2) -> void:
	var see := minf(1.0, _log_left)
	var box := Rect2(area.x * 0.5 - 250, 96, 500, 150)
	draw_rect(box, Color(0.03, 0.02, 0.08, 0.86 * see))
	draw_rect(box, Color(0.8, 0.6, 1.0, 0.6 * see), false, 1.5)
	_text(box.position + Vector2(18, 26), "%s   log %d of %d" % [_log.name, int(_log.count), Fleet.signals.LOST.size()], Color(0.85, 0.7, 1.0, see), 15)
	draw_multiline_string(_font, box.position + Vector2(18, 50), _log.text, HORIZONTAL_ALIGNMENT_LEFT, 464, 13, -1, Color(0.9, 0.92, 1.0, see))


func _keys(list: Array) -> void:
	if str(list) != _keys_for:
		_keys_for = str(list)
		_keys_from = Time.get_ticks_msec()
	if list.size() > 4 and Time.get_ticks_msec() - _keys_from > KEYS_SEC * 1000.0:
		list = list.slice(-3)
	# In as many lines as it takes to stay between the panels of the outside view.
	var room := size.x - (480.0 if view.chase else 60.0)
	var lines := [""]
	for pair: Array in list:
		var more: String = "[%s] %s" % pair
		var longer: String = more if lines[-1].is_empty() else lines[-1] + "   " + more
		if _long(longer) > room and not lines[-1].is_empty():
			lines.append(more)
		else:
			lines[-1] = longer
	var wide: float = lines.map(_long).max() + 28.0
	var tall := 6.0 + 18.0 * lines.size()
	draw_rect(Rect2((size.x - wide) * 0.5, size.y - 6.0 - tall, wide, tall), Color(0, 0.03, 0.06, 0.78))
	for i in lines.size():
		_center(Vector2(size.x * 0.5, size.y - 14.0 - 18.0 * (lines.size() - 1 - i)), lines[i], Color(CYAN, 0.85), 12)


func _long(text: String) -> float:
	return _font.get_string_size(Keys.say(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x


func _draw_targets(data: Dictionary, area: Vector2) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var system := str(data.system)
	var bodies: Dictionary = Galaxy.SYSTEMS[system].bodies
	_taken.clear()
	_taken.append(Rect2(area * 0.5 - Vector2(40, 40), Vector2(80, 80))) # the steering ring
	var marks := []
	for id: String in bodies:
		var belt := str(bodies[id].kind) == "belt"
		var spot := _spot(camera, bodies[id].at, 0.0 if belt else float(bodies[id].radius))
		if not spot.seen or not Rect2(Vector2.ZERO, area).grow(20.0).has_point(spot.at):
			continue
		spot.body = bodies[id]
		spot.aim = (spot.at as Vector2).distance_to(area * 0.5) if str(data.course).is_empty() else (0.0 if id == str(data.course) else INF)
		marks.append(spot)
		var half := Vector2.ONE * (maxf(7.0, float(spot.wide)) if float(spot.wide) < area.y * 0.3 else 0.0)
		_taken.append(Rect2(spot.at - half, half * 2.0))
	marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.aim) < float(b.aim) if minf(a.aim, b.aim) < AIMED else float(a.far) < float(b.far))
	for spot: Dictionary in marks:
		var at: Vector2 = spot.at
		var body: Dictionary = spot.body
		var gap := maxf(0.0, float(spot.far) - float(body.radius))
		var lands := not str(body.get("site", "")).is_empty()
		var color := GOOD if lands else Color(0.75, 0.85, 0.95, 0.8)
		var r := 7.0
		var wide := float(spot.wide)
		if wide < 12.0: # too small to find by eye
			r = maxf(7.0, wide + 5.0)
			draw_polyline([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0), at + Vector2(0, -r)], color, 1.5, true)
		elif wide < area.y * 0.3:
			r = wide + 5.0
			for i in 4:
				draw_arc(at, r, PI * 0.5 * i + PI * 0.25 - 0.22, PI * 0.5 * i + PI * 0.25 + 0.22, 10, Color(color, 0.8), 1.5, true)
		if wide >= area.y * 0.3: # it fills the picture; the line below names it
			continue
		var aimed: bool = float(spot.aim) < AIMED and is_same(spot, marks[0])
		_label(at, r + 3.0, str(body.name), _far(gap) + ("  asteroids" if str(body.kind) == "belt" else ("  landing site" if lands and aimed else "")), color, aimed)
	for id: String in Fleet.signals.open_to(data):
		var entry: Dictionary = Fleet.signals.found[id]
		var spot := _spot(camera, entry.pos)
		var lost := str(entry.kind) == "lost"
		if not spot.seen or float(spot.far) > Fleet.signals.SIGNAL_RANGE:
			continue
		var tone := Color(0.8, 0.6, 1.0) if lost else Color(1.0, 0.85, 0.4)
		var at: Vector2 = spot.at
		var named: bool = float(spot.far) < Fleet.signals.NAME_RANGE
		var pulse := 6.0 + 4.0 * absf(sin(Time.get_ticks_msec() * 0.003))
		draw_arc(at, pulse, 0, TAU, 24, tone, 1.4, true)
		draw_circle(at, 2.0, tone)
		_label(at, 13.0, Fleet.signals.title(entry) if named else ("Faint signal" if lost else "Unknown signal"), _far(float(spot.far)), tone)
	for id: int in Fleet.combat.raiders:
		var raider: Dictionary = Fleet.combat.raiders[id]
		if str(raider.system) != system:
			continue
		var spot := _spot(camera, raider.pos)
		if not spot.seen or float(spot.far) > 3500.0:
			continue
		var at: Vector2 = spot.at
		var r := clampf(9000.0 / maxf(1.0, float(spot.far)), 10.0, 40.0)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			draw_line(at + corner * r, at + corner * r - Vector2(corner.x * 7, 0), BAD, 1.6)
			draw_line(at + corner * r, at + corner * r - Vector2(0, corner.y * 7), BAD, 1.6)
		_center(at + Vector2(0, -r - 6), "RAIDER  %s" % _far(float(spot.far)), BAD, 11)
		draw_rect(Rect2(at + Vector2(-16, r + 5), Vector2(32.0 * clampf(float(raider.hp) / float(raider.max_hp), 0.0, 1.0), 3)), BAD)
	for other: int in Fleet.ships:
		var mate: Dictionary = Fleet.ships[other]
		if other == int(data.slot) or str(mate.system) != system or not str(mate.mode) in [Fleet.FLYING, Fleet.ORBIT]:
			continue
		var spot := _spot(camera, mate.pos)
		if spot.seen:
			draw_arc(spot.at, 12.0, 0, TAU, 24, CYAN, 1.4, true)
			_center(spot.at + Vector2(0, -18), "%s  %s" % [mate.name, _far(float(spot.far))], CYAN, 12)


## How long the autopilot still needs, as a pilot would say it.
func _left(data: Dictionary) -> String:
	var way := Galaxy.orbit_point(str(data.system), str(data.course), int(data.slot)).distance_to(data.pos)
	var fast := Fleet.LONG_CRUISE * Fleet.top_speed(data) / Fleet.CRUISE
	var brake := fast / Fleet.CRUISE_NEAR
	var sec := maxf(0.0, way - brake) / fast + 4.0 + 9.0 * minf(1.0, way / brake)
	return "%d MIN %02d" % [int(sec) / 60, int(sec) % 60] if sec >= 60.0 else "%d S" % (ceili(sec / 5.0) * 5)


static func _far(metres: float) -> String:
	if metres >= 10000.0:
		return "%d km" % int(metres / 1000.0)
	return "%.1f km" % (metres / 1000.0) if metres >= 1000.0 else "%d m" % int(metres)


func _spot(camera: Camera3D, at: Vector3, radius := 0.0) -> Dictionary:
	return view.on_screen(camera, at, radius)


## A name and a second line beside a mark, where no other name is: above it, below, to the right or to the left.
## Without room it stays away. aimed: the name the pilot steers at comes first and is always there.
func _label(at: Vector2, away: float, text: String, under: String, color: Color, aimed := false) -> void:
	var wide := maxf(_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, _font.get_string_size(under, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x) + 8.0
	var tall := 30.0
	for middle: Vector2 in [at - Vector2(0, away + tall * 0.5), at + Vector2(0, away + tall * 0.5 + 2.0), at + Vector2(away + wide * 0.5, 0), at - Vector2(away + wide * 0.5, 0)]:
		var box := Rect2(middle - Vector2(wide, tall) * 0.5, Vector2(wide, tall))
		if not Rect2(Vector2.ZERO, size).encloses(box):
			continue
		if not aimed and _taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
			continue
		_taken.append(box)
		_center(middle + Vector2(0, -2), text, color, 13)
		_center(middle + Vector2(0, 11), under, Color(color, 0.75), 11)
		return
