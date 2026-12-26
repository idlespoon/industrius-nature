extends SceneTree

## The landing sites of every uncharted world: level, dry, apart from each other, and the same on every start.
## Usage: godot --headless --path . -s tests/run_landing_tests.gd

const Galaxy = preload("res://game/galaxy.gd")
const LandingSites = preload("res://game/landing_sites.gd")
var PlanetSite: GDScript ## Loaded once the game is there: its things need the game data.
var failed := 0
var checks := 0


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		if failed < 30:
			print("FAIL ", text)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	PlanetSite = load("res://scenes/space/planet_site.gd")
	var nearest := INF
	var slowest := 0
	var words := {}
	for id: String in Galaxy.SITES:
		if not Galaxy.is_wild(id):
			ok(LandingSites.of(id).is_empty(), "%s has pads of its own" % id)
			continue
		var began := Time.get_ticks_msec()
		var all := LandingSites.of(id)
		slowest = maxi(slowest, Time.get_ticks_msec() - began)
		ok(all.size() == 8 and LandingSites.pads(id) == Galaxy.pads(id), "%s has eight landing sites" % id)
		var land: Node3D = PlanetSite.new()
		land.setup(id)
		for i in all.size():
			words[all[i].ground] = int(words.get(all[i].ground, 0)) + 1
			ok(is_equal_approx((all[i].way as Vector3).length(), 1.0) and all[i].way.z > 0.3, "%s %d: on the side of the globe that ships see" % [id, i])
			for pad: int in LandingSites.pads_of(i):
				ok(LandingSites.of_pad(pad) == i, "pad %d belongs to site %d" % [pad, i])
				var at := LandingSites.pad_spot(id, pad)
				for corner in [Vector2(-11, -13), Vector2(11, -13), Vector2(-11, 13), Vector2(11, 13), Vector2.ZERO]:
					ok(absf(land.ground_at(at.x + corner.x, at.z + corner.y) - at.y) < 0.35, "%s pad %d lies level: %.2f" % [id, pad, land.ground_at(at.x + corner.x, at.z + corner.y) - at.y])
				ok(at.y > float(land.biome.get("sea", -INF)) + 1.0, "%s pad %d is dry" % [id, pad])
			if i > 0:
				var town: Vector3 = all[i].town
				ok(absf(land.ground_at(town.x, town.y) - float(all[i].at.y)) < 0.2, "%s %d: its ground to build on is as high as its pads" % [id, i])
				for j in i:
					var gap := Vector2(all[i].at.x - all[j].at.x, all[i].at.z - all[j].at.z).length()
					nearest = minf(nearest, gap)
					ok(gap > 85.0, "%s: sites %d and %d are %d m apart" % [id, i, j, gap])
					ok((all[i].way as Vector3).distance_to(all[j].way) > 0.2, "%s: sites %d and %d can be told apart on the globe" % [id, i, j])
		land.free()
	print("closest two sites %d m, longest survey %d ms, ground %s" % [nearest, slowest, words])
	print("%s run_landing_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(0 if failed == 0 else 1)
