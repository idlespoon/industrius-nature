extends Node3D

## Race courses on the planets: a dash on the ground, found with tools/find_course.gd, and a loop in the air
## that follows the hills. The same on the server and on every computer.

const Galaxy = preload("res://game/galaxy.gd")
const Course = preload("res://scenes/world/race_course.gd")

## Gates on the ground, relative to the middle of the site. The last one is the first again.
## Crater Dash stays west of the camp and turns back before the mass driver at (38, -66).
## They start away from the parked vehicles, so that nobody starts a race by accident.
const DASHES := {
	"cinder": {"title": "Crater Dash", "pars": [16.5, 21.0, 31.0], "gates": [Vector2(-36, 29), Vector2(-57, 13), Vector2(-57, -13), Vector2(-55, -44), Vector2(-30, -63), Vector2(8, -61), Vector2(15, -50), Vector2(-6, -40), Vector2(-28, -41), Vector2(-36, -30), Vector2(-56, -27), Vector2(-58, -10), Vector2(-57, 13), Vector2(-36, 29)]},
	"rustfall": {"title": "Rust Run", "pars": [16.0, 20.0, 30.0], "gates": [Vector2(-36, 29), Vector2(-45, 10), Vector2(-45, -10), Vector2(-41, -32), Vector2(-30, -63), Vector2(0, -70), Vector2(30, -63), Vector2(45, -36), Vector2(57, -13), Vector2(51, 12), Vector2(36, 29), Vector2(20, 41), Vector2(0, 46), Vector2(-20, 41), Vector2(-36, 29)]},
	"glowmire": {"title": "Lantern Trail", "pars": [15.0, 19.0, 28.0], "gates": [Vector2(-36, 29), Vector2(-45, 10), Vector2(-45, -10), Vector2(-50, -40), Vector2(-30, -63), Vector2(0, -70), Vector2(28, -58), Vector2(45, -36), Vector2(45, -10), Vector2(45, 10), Vector2(36, 29), Vector2(20, 41), Vector2(0, 46), Vector2(-20, 41), Vector2(-36, 29)]},
	# Up Halflight Street and round the blocks on both sides of it, in an eight.
	"nocturne": {"title": "Neon Eight", "pars": [26.0, 33.0, 47.0], "gates": [Vector2(0, -14), Vector2(0, -39), Vector2(0, -62), Vector2(-4, -85), Vector2(-30, -86), Vector2(-56, -84), Vector2(-59, -62), Vector2(-56, -41), Vector2(-28, -39), Vector2(0, -39), Vector2(28, -39), Vector2(51, -41), Vector2(52, -63), Vector2(50, -84), Vector2(27, -86), Vector2(3, -85), Vector2(0, -62), Vector2(0, -39), Vector2(0, -14)]},
}
## Gates in the air where the hills do not set the way: height above the site.
const FLIGHTS := {
	"nocturne": {"title": "Skyline Run", "pars": [48.0, 60.0, 84.0], "gates": [Vector3(0, 20, 6), Vector3(0, 26, -39), Vector3(0, 38, -80), Vector3(-30, 44, -96), Vector3(-59, 34, -78), Vector3(-59, 26, -41), Vector3(-26, 24, -39), Vector3(26, 24, -39), Vector3(54, 32, -41), Vector3(56, 44, -84), Vector3(96, 40, -84), Vector3(112, 34, -40), Vector3(80, 28, 2), Vector3(40, 22, 14), Vector3(0, 20, 6)]},
}
## near, far: distance of the gates from the middle, in turn. low, high: height above the hills, in turn.
const LOOPS := {
	"cinder": {"title": "Rim Circuit", "near": 92.0, "far": 110.0, "low": 16.0, "high": 30.0, "pars": [25.0, 32.0, 47.0]},
	"rustfall": {"title": "Dust Devil", "near": 80.0, "far": 124.0, "low": 15.0, "high": 36.0, "pars": [33.0, 41.0, 58.0]},
	"frosthollow": {"title": "Aurora Loop", "near": 86.0, "far": 120.0, "low": 16.0, "high": 44.0, "pars": [35.0, 43.0, 60.0]},
	"glowmire": {"title": "Canopy Flight", "near": 76.0, "far": 118.0, "low": 18.0, "high": 32.0, "pars": [33.0, 41.0, 58.0]},
}
const LOOP_GATES := 10


## Circles (x, z, radius) where a site may not place rocks, plants or ore, so that its dash stays open.
static func clear_spots(site: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var gates: Array = DASHES.get(site, {}).get("gates", [])
	for i in gates.size() - 1:
		var steps := ceili(gates[i].distance_to(gates[i + 1]) / 6.0)
		for k in steps:
			var at: Vector2 = gates[i].lerp(gates[i + 1], float(k) / steps)
			out.append(Vector3(at.x, at.y, 9.0))
	return out


## world is the galaxy, which knows how high the ground is.
func build(world: Node3D) -> void:
	for site: String in DASHES:
		var gates: Array[Vector3] = []
		for at: Vector2 in DASHES[site].gates:
			gates.append(_above(world, site, at, 1.0))
		_add(site, "dash", DASHES[site], "ground", gates, 8.0)
	for site: String in FLIGHTS:
		var gates: Array[Vector3] = []
		gates.assign(FLIGHTS[site].gates)
		_add(site, "loop", FLIGHTS[site], "sky", gates, 14.0)
	for site: String in LOOPS:
		var spec: Dictionary = LOOPS[site]
		var gates: Array[Vector3] = []
		for i in LOOP_GATES + 1:
			var odd := i % 2 == 1
			var at := Vector2.from_angle(TAU * i / LOOP_GATES + PI * 0.5) * float(spec.far if odd else spec.near)
			gates.append(_above(world, site, at, float(spec.high if odd else spec.low)))
		_add(site, "loop", spec, "sky", gates, 14.0)


func _above(world: Node3D, site: String, at: Vector2, lift: float) -> Vector3:
	var base: Vector3 = Galaxy.SITES[site].at
	return Vector3(at.x, world.ground_height(site, base.x + at.x, base.z + at.y) - base.y + lift, at.y)


func _add(site: String, short: String, spec: Dictionary, domain: String, gates: Array[Vector3], reach: float) -> void:
	var course := Course.new()
	course.name = "%s_%s" % [site, short]
	course.course_id = course.name
	course.title = spec.title
	course.domain = domain
	course.gates = gates
	course.reach = reach
	course.pars.assign(spec.pars)
	course.position = Galaxy.SITES[site].at
	add_child(course)
