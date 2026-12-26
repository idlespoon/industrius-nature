extends "res://tests/run_course_tests.gd"

## The same for the courses on the planets, with the vehicles that are parked there.

func _world_path() -> String:
	return "res://scenes/world/galaxy.tscn"


func _kinds(course: Node3D, short: String) -> Array:
	if short.begins_with("tidewater") or course.get_parent().name != "Courses":
		return []
	return ["scout_rover"] if course.domain == "ground" else ["hover_jet"]
