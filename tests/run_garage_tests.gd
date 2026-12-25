extends "res://tests/run_vehicle_tests.gd"

## The vehicles that only terminals provide, the guns, and the terminals themselves.

func _parts() -> PackedStringArray:
	return ["bought", "guns", "terminal"]
