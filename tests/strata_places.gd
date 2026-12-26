extends "res://tests/run_structure_tests.gd"

## Looks for level, free ground on the hand-made worlds, for the list PLACES in game/strata.gd, and says how rich the
## best ground is where a machine really fits. Run it like a test suite. The list was made once: deposits never move.

const Strata = preload("res://game/strata.gd")


func _parts() -> void:
	for site: String in Galaxy.SITES:
		if Galaxy.is_wild(site) or Strata.materials(site).is_empty():
			continue
		var middle: Vector3 = Galaxy.SITES[site].at
		var free := []
		for x in range(-232, 233, 8):
			for z in range(-232, 233, 8):
				var from := middle + Vector3(x, 150, z)
				var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 300, 0), 1))
				if hit.is_empty():
					continue
				for yaw: int in [0, 90, 180, 270]:
					if str(land.survey("pumpjack", hit.position, yaw).problem).is_empty():
						free.append(Vector2(x, z))
						break
		# Nine places as far from each other as they can be, near the middle first.
		var chosen := []
		free.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.length() < b.length())
		for apart: float in [56.0, 44.0, 34.0, 26.0, 18.0]:
			for spot: Vector2 in free:
				if chosen.size() < 9 and spot.length() > 45.0 and chosen.all(func(other: Vector2) -> bool: return other.distance_to(spot) >= apart):
					chosen.append(spot)
		print("PLACES \t\"%s\": [%s]," % [site, ", ".join(chosen.map(func(v: Vector2) -> String: return "[%d, %d]" % [v.x, v.y]))])
		var best := PackedStringArray()
		for id: String in Strata.materials(site):
			var most := 0.0
			for spot: Vector2 in free:
				most = maxf(most, Strata.density(site, id, Vector3(spot.x, 0, spot.y)))
			best.append("%s %.2f" % [id, most])
		print("BEST %s (%s) %d free: %s" % [site, Galaxy.SITES[site].kind, free.size(), ", ".join(best)])
