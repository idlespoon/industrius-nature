extends Control

## What one screen of the dashboard shows: engines and fuel, the way ahead, or the state of the ship.

const Galaxy = preload("res://game/galaxy.gd")
const FlightPath = preload("res://game/flight_path.gd")
const SIZE := Vector2i(680, 400)
const CYAN := Color(0.45, 0.88, 1.0)
const DIM := Color(0.45, 0.88, 1.0, 0.28)
const WARN := Color(1.0, 0.6, 0.25)
const BAD := Color(1.0, 0.32, 0.25)
const GOOD := Color(0.4, 1.0, 0.7)

var kind := "engines"
var data := {}


## How hard the engines burn, 0 to 1.
func thrust(of: Dictionary) -> float:
	if str(of.mode) in [Fleet.LAUNCHING, Fleet.LANDING]:
		return clampf(float(FlightPath.pose(str(of.mode), _since(of)).power) / 1.5, 0.0, 1.0)
	return 0.0 if str(of.mode) in [Fleet.DOCKED, Fleet.ORBIT] else float(of.throttle)


func _since(of: Dictionary) -> float:
	return (FlightPath.LAUNCH_SEC if str(of.mode) == Fleet.LAUNCHING else FlightPath.LAND_SEC) - float(of.timer)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.014, 0.024))
	if data.is_empty():
		return
	match kind:
		"engines":
			_engines()
		"course":
			_course()
		"ship":
			_ship()


func _say(at: Vector2, text: String, color: Color, big := 24, align := HORIZONTAL_ALIGNMENT_LEFT, wide := -1.0) -> void:
	draw_string(ThemeDB.fallback_font, at, text, align, wide, big, color)


func _head(text: String) -> void:
	_say(Vector2(26, 44), text, Color(CYAN, 0.9), 32)
	draw_line(Vector2(26, 56), Vector2(size.x - 26, 56), DIM, 2.0)


func _bar(y: float, label: String, value: String, part: float, color: Color) -> void:
	_say(Vector2(26, y), label, Color(color, 0.95), 32)
	_say(Vector2(26, y), value, color, 34, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 52)
	var wide := (size.x - 52) / 24.0
	for i in 24:
		draw_rect(Rect2(26 + i * wide, y + 14, wide - 4, 20), color if (i + 0.5) / 24.0 < part else Color(color, 0.12))


func _engines() -> void:
	var mode := str(data.mode)
	var speed := float(data.speed)
	if mode in [Fleet.LAUNCHING, Fleet.LANDING]:
		speed = FlightPath.speed(mode, _since(data))
	var top := Fleet.top_speed(data)
	var gear := "CRUISE" if speed > top * Fleet.BOOST * 1.05 else ("BOOST" if speed > top * 1.15 else "")
	_head("ENGINES")
	_say(Vector2(26, 148), "%d" % int(speed), CYAN, 92)
	_say(Vector2(26, 148), "M/S", Color(CYAN, 0.8), 36, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 52)
	_say(Vector2(26, 104), gear if mode == Fleet.FLYING else "", WARN, 30, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 52)
	_bar(214, "THROTTLE", "%d%%" % roundi(thrust(data) * 100), thrust(data), CYAN)
	_bar(318, "JUMP FUEL", "%d" % int(data.fuel), float(data.fuel) / Galaxy.MAX_FUEL, WARN if float(data.fuel) < 25.0 else CYAN)


func _ship() -> void:
	var hull := float(data.hp) / Fleet.max_hp(data)
	_head(str(data.name).to_upper())
	_say(Vector2(26, 44), str(Galaxy.SYSTEMS[str(data.system)].name).to_upper(), Color(CYAN, 0.9), 36, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 52)
	# The hull from above, with the shield round it.
	var mid := Vector2(size.x * 0.5, 134)
	var tone := BAD if hull < 0.35 else (WARN if hull < 0.7 else GOOD)
	var shape := PackedVector2Array([Vector2(-58, 0), Vector2(-20, -12), Vector2(30, -34), Vector2(44, -34), Vector2(36, -8), Vector2(52, 0), Vector2(36, 8), Vector2(44, 34), Vector2(30, 34), Vector2(-20, 12)])
	for i in shape.size():
		shape[i] += mid
	draw_colored_polygon(shape, Color(tone, 0.25))
	shape.append(shape[0])
	draw_polyline(shape, tone, 2.5, true)
	var full := float(data.shield) / maxf(1.0, Fleet.max_shield(data))
	draw_set_transform(mid, 0.0, Vector2(1.7, 1.0))
	draw_arc(Vector2.ZERO, 58.0, -PI * full, PI * full, 60, Color(0.45, 0.7, 1.0, 0.8), 3.0, true)
	draw_set_transform(Vector2.ZERO)
	_bar(236, "SHIELD", "%d" % int(data.shield), full, Color(0.45, 0.7, 1.0))
	_bar(328, "HULL", "%d%%" % int(hull * 100), hull, tone)


func _course() -> void:
	var mode := str(data.mode)
	if mode == Fleet.FLYING:
		_radar()
		return
	var title: String = {Fleet.DOCKED: "DOCKED", Fleet.ORBIT: "IN ORBIT", Fleet.LAUNCHING: "LAUNCH SEQUENCE", Fleet.LANDING: "LANDING SEQUENCE", Fleet.WARPING: "JUMP DRIVE"}.get(mode, mode.to_upper())
	_head(title)
	var place := str(Galaxy.SITES[str(data.site)].name) if Galaxy.SITES.has(str(data.site)) else str(Galaxy.SYSTEMS.get(str(data.target), {}).get("name", ""))
	_say(Vector2(26, 112), place.to_upper(), CYAN, 48, HORIZONTAL_ALIGNMENT_CENTER, size.x - 52)
	if mode in [Fleet.DOCKED, Fleet.ORBIT]:
		var above := mode == Fleet.ORBIT
		_say(Vector2(26, 200), "PODS AT THE AIRLOCK" if above else "CLAMPS LOCKED", GOOD, 36, HORIZONTAL_ALIGNMENT_CENTER, size.x - 52)
		_say(Vector2(26, 246), "HOLDING STEADY" if above else "ENGINES COLD", Color(CYAN, 0.8), 32, HORIZONTAL_ALIGNMENT_CENTER, size.x - 52)
		for i in 5:
			draw_rect(Rect2(size.x * 0.5 - 105 + i * 44, 292, 34, 12), Color(GOOD, 0.35 + 0.5 * float(int(Time.get_ticks_msec() / 400) % 5 == i)))
		return
	var whole: float = Fleet.WARP_SEC if mode == Fleet.WARPING else FlightPath.LAUNCH_SEC
	var part := clampf(1.0 - float(data.timer) / whole, 0.0, 1.0)
	_say(Vector2(26, 232), "%.1f" % maxf(0.0, float(data.timer)), CYAN, 88, HORIZONTAL_ALIGNMENT_CENTER, size.x - 52)
	draw_rect(Rect2(60, 268, size.x - 120, 16), Color(CYAN, 0.12))
	draw_rect(Rect2(60, 268, (size.x - 120) * part, 16), CYAN)
	if mode != Fleet.WARPING:
		_say(Vector2(26, 344), "ALTITUDE  %d M" % int(FlightPath.pose(mode, _since(data)).lift), Color(CYAN, 0.75), 28, HORIZONTAL_ALIGNMENT_CENTER, size.x - 52)


## Everything near the ship as seen from above, the nose pointing up. Far things sit closer together.
func _radar() -> void:
	var mid := Vector2(size.x * 0.5, 226)
	_head("COURSE")
	var system := str(data.system)
	var course := str(data.course)
	var goal := str(Galaxy.body(system, course).get("name", "FREE FLIGHT")).to_upper() if not course.is_empty() else "FREE FLIGHT"
	_say(Vector2(26, 44), goal, GOOD if not course.is_empty() else Color(CYAN, 0.8), 32, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 52)
	for ring in 3:
		draw_set_transform(mid, 0.0, Vector2(1.75, 1.0))
		draw_arc(Vector2.ZERO, 50.0 * (ring + 1), 0, TAU, 72, DIM, 1.5, true)
	draw_set_transform(Vector2.ZERO)
	draw_line(mid + Vector2(0, -150), mid + Vector2(0, 150), Color(CYAN, 0.12), 1.5)
	draw_line(mid + Vector2(-262, 0), mid + Vector2(262, 0), Color(CYAN, 0.12), 1.5)
	draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -13), mid + Vector2(9, 10), mid + Vector2(-9, 10)]), CYAN)
	var bodies: Dictionary = Galaxy.SYSTEMS[system].bodies
	for id: String in bodies:
		var at := mid + _place(bodies[id].at)
		var tone := GOOD if id == course else (Color(0.75, 0.85, 0.95) if str(bodies[id].get("site", "")).is_empty() else CYAN)
		if id == course:
			draw_line(mid, at, Color(GOOD, 0.35), 2.0, true)
		draw_circle(at, 9.0 if float(bodies[id].radius) > 1500.0 else 6.0, tone if str(bodies[id].kind) != "belt" else Color(tone, 0.35))
		if bodies.size() <= 5 or id == course:
			_say(at + Vector2(14, 7), str(bodies[id].name), Color(tone, 0.8), 18)
	for id: int in Fleet.combat.raiders:
		var raider: Dictionary = Fleet.combat.raiders[id]
		if str(raider.system) == system:
			var at := mid + _place(raider.pos)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -8), at + Vector2(8, 0), at + Vector2(0, 8), at + Vector2(-8, 0)]), BAD)


func _place(at: Vector3) -> Vector2:
	var away: Vector3 = (data.rot as Quaternion).inverse() * (at - (data.pos as Vector3))
	var flat := Vector2(away.x, away.z)
	var far := flat.length()
	return flat / maxf(far, 1.0) * (150.0 * far / (far + 9000.0)) * Vector2(1.75, 1.0)
