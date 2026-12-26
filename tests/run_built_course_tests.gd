extends "res://tests/run_planet_course_tests.gd"

## The ground races with houses along both sides, as close as race_course.gd lets anyone build.

const HOUSE := Vector3(8, 5, 8)
## From the middle of a house to its corner.
const ROUND := 5.7

var _houses: Array[Node3D] = []


func _kinds(course: Node3D, short: String) -> Array:
	return super._kinds(course, short) if course.domain == "ground" else []


func _prepare(course: Node3D) -> void:
	var gates: Array = course.gates
	_check(course.on_track(course.to_global(gates[1]), 0.0), "%s keeps its gates free" % course.title)
	_check(course.on_track(course.to_global((gates[1] + gates[2]) * 0.5), 0.0), "%s keeps its track free" % course.title)
	_check(not course.on_track(course.to_global(gates[1] + Vector3(-60, 0, 0)), 2.0), "%s leaves the land around it to builders" % course.title)
	var built := 0
	for i in gates.size() - 1:
		var way: Vector3 = (gates[i + 1] - gates[i]).normalized()
		for part: float in [0.25, 0.5, 0.75]:
			for side: float in [-1.0, 1.0]:
				for out: float in [12.0, 14.0, 16.0]:
					var at: Vector3 = course.to_global((gates[i] as Vector3).lerp(gates[i + 1], part) + way.cross(Vector3.UP) * side * out + Vector3.UP)
					if course.on_track(at, ROUND) or _houses.any(func(h: Node3D) -> bool: return h.global_position.distance_to(at) < HOUSE.x):
						continue
					_house(course, at, atan2(way.x, way.z))
					built += 1
					break
	print("       %d houses stand along %s" % [built, course.title])


func _house(course: Node3D, at: Vector3, yaw: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = HOUSE
	body.add_child(shape)
	body.collision_layer = 1
	course.add_child(body)
	body.global_position = at
	body.rotation.y = yaw
	_houses.append(body)
