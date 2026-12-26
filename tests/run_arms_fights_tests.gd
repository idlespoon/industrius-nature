extends "res://tests/run_arms_tests.gd"

## The second half of the arms checks: camps, traits, reactions, relics, city enemies and the switched-off blade.


func _checks() -> void:
	await _test_camp()
	await _test_traits()
	await _test_reactions()
	await _test_relics()
	await _test_city()
	await _test_blade_light()
