extends SceneTree

## Every parked vehicle in the galaxy, and one called to every bay, can drive off straight ahead.
## Nobody steers here, so what is hit after 20 m does not count.

const Layout = preload("res://game/vehicle_layout.gd")
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 120:
		await physics_frame
	for spec: Dictionary in Layout.terminals_for(world.scene_file_path):
		if not (spec.domains as Array).has("water"):
			vehicles.spawn_vehicle("sedan", spec.bay, vehicles.open_yaw(spec.bay, spec.yaw), "bay:" + str(spec.key))
	var wanted := OS.get_cmdline_user_args()
	var from := {}
	var peer := 10
	for vehicle: Node3D in vehicles.all():
		if str(vehicle.def.domain) == "water":
			continue
		# One after the other in groups, so that they do not meet: say which with -- <word in the pad name> ...
		if not wanted.is_empty() and not Array(wanted).any(func(word: String) -> bool: return str(vehicle.pad_key).contains(word)):
			continue
		peer += 1
		vehicle.seats[0] = peer
		from[vehicle] = vehicle.global_position
	for i in 150:
		for vehicle: Node3D in from:
			vehicle.server_input(0, Vector3(0, 0.6, 1.0 if str(vehicle.def.drive) == "flyer" and i < 60 else 0.0), false)
		await physics_frame
	for vehicle: Node3D in from:
		var far: float = from[vehicle].distance_to(vehicle.global_position)
		var ok: bool = far > 20.0 or (far > 12.0 and vehicle.hull > float(vehicle.def.hull) * 0.8)
		if not ok and vehicle.get_last_slide_collision():
			var wall: Node = vehicle.get_last_slide_collision().get_collider()
			print("       from %s yaw %.2f into %s (%s)" % [from[vehicle], vehicle.yaw, wall.get_path(), wall.get("kind")])
		print("  %s %s %s drives off (%.0f m, hull %.0f of %.0f)" % ["ok  " if ok else "FAIL", vehicle.pad_key, vehicle.kind, far, vehicle.hull, vehicle.def.hull])
		if not ok:
			_failures += 1
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)
