extends "res://tests/run_vehicle_tests.gd"

## The vehicles that only terminals provide, the guns, the terminals themselves and their workshop.
## Name one part to run only that: bought, guns, terminal or workshop.

const Tuning = preload("res://game/vehicle_tuning.gd")


func _parts() -> PackedStringArray:
	var asked := OS.get_cmdline_user_args()
	return asked if not asked.is_empty() else PackedStringArray(["bought", "guns", "terminal", "workshop"])


func _check_workshop() -> void:
	var economy := root.get_node("Economy")
	var shop: Node = _vehicles.workshop
	var land: Node3D = _vehicles.terminal("tide_land")
	_vehicles.owned["vehicle_tester"] = ["coupe"]
	economy.set_credits(PEER, 880)
	_player.global_position = land.global_position + land.global_basis.z * 1.6
	_check(not shop.server_improve("tide_land", "sedan", "engine", 0, PEER).ok, "only owned vehicles can be improved")
	_check(not shop.server_improve("tide_land", "coupe", "gun", 0, PEER).ok, "a coupe has no weapon to improve")
	_check(not shop.server_improve("tide_land", "coupe", "hull", 0, PEER).ok and economy.credits_of(PEER) == 880, "plating needs materials")
	_give("steel_component", 3)
	_give("circuit_board", 6)
	_give("repair_kit", 2)
	_vehicles.server_call_vehicle("tide_land", "coupe", PEER)
	await _steps(30)
	var car := _called()
	var plain := Catalog.def("coupe")
	var result: Dictionary = shop.server_improve("tide_land", "coupe", "hull", 0, PEER)
	_check(result.ok and economy.credits_of(PEER) == 670 and _player.inventory.count_def("steel_component") == 2, "plating costs credits and steel (%s, %d left)" % [result.text, economy.credits_of(PEER)])
	_check(is_equal_approx(car.hull, float(plain.hull) * 1.3), "the car in the bay is stronger at once (%.0f)" % car.hull)
	shop.server_improve("tide_land", "coupe", "engine", 0, PEER)
	_check(car.def.top > float(plain.top) and float(Catalog.def("coupe").top) == float(plain.top), "the engine makes this car faster and no other")
	_check(shop.server_improve("tide_land", "coupe", "paint", 2, PEER).ok and not shop.server_improve("tide_land", "coupe", "paint", 2, PEER).ok, "a finish is paid once")
	_check(not shop.server_improve("tide_land", "coupe", "engine", 0, PEER).ok, "the next engine level costs more than is left (%d)" % economy.credits_of(PEER))
	# Saving turns whole numbers into fractions.
	shop.tunes = JSON.parse_string(JSON.stringify(shop.tunes))
	_vehicles.server_call_vehicle("tide_land", "coupe", PEER)
	await _steps(30)
	car = _called()
	_check(car.def.hull > float(plain.hull) and Tuning.paint(car.tune) == 2, "improvements survive saving and a new call")
	# Repairs: with a kit out in the open, for free in the bay.
	_player.global_position = car.global_position
	_check(_vehicles.server_enter(car, PEER), "the improved car can be entered")
	car.place(Vector3(-5, 4.4, 0), 0.0)
	car.server_receive_damage(car.hull * 0.8, 0)
	await _steps(320)
	var low: float = car.hull
	_check(low < float(car.def.hull) * 0.25, "no free repair away from a terminal")
	shop.server_use_kit(PEER)
	_check(car.hull > low + float(car.def.hull) * 0.35 and _player.inventory.count_def("repair_kit") == 1, "a repair kit mends the hull (%.0f to %.0f)" % [low, car.hull])
	shop.server_use_kit(PEER)
	_check(_player.inventory.count_def("repair_kit") == 1, "kits take a moment")
	low = car.hull
	car.place(land.bay, 0.0)
	await _steps(600)
	_check(car.hull > low + 10.0, "a terminal repairs what stands in its bay (%.0f to %.0f)" % [low, car.hull])
	_vehicles.server_leave(PEER, true)
	_vehicles.remove_vehicle(car)


func _called() -> Node3D:
	for vehicle: Node3D in _vehicles.all():
		if vehicle.pad_key == "call:vehicle_tester" and not vehicle.is_queued_for_deletion():
			return vehicle
	return null


func _give(item: String, count: int) -> void:
	_player.inventory.add_or_stack(root.get_node("ItemCatalog").make_instance(item, count))
