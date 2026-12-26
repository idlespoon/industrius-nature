extends SceneTree

## Finds a loop around each planet that a rover can drive without hitting anything, and prints its gates for
## game/planet_courses.gd. Run: godot --headless --path . -s res://tools/find_course.gd

const Galaxy = preload("res://game/galaxy.gd")
const STEPS := 14
const RADII := [46.0, 52.0, 58.0, 64.0, 70.0, 76.0, 82.0, 90.0, 98.0, 106.0, 114.0]
## Parked vehicles and the terminal with its bay: x, z, radius.
const KEEP_OFF := [Vector3(-14, 53, 7), Vector3(0, 53, 7), Vector3(14, 53, 7), Vector3(29, 50, 11)]

var _world: Node3D
var _space: PhysicsDirectSpaceState3D
var _box := BoxShape3D.new()
var _steep := 0.42


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_world = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(_world)
	current_scene = _world
	for _i in 60:
		await physics_frame
	_space = _world.get_world_3d().direct_space_state
	for site: String in Galaxy.SITES:
		if str(Galaxy.SITES[site].kind) == "planet":
			# Rough worlds get a narrower and steeper road.
			for road: Array in [[9.0, 0.42], [7.5, 0.5], [5.5, 0.42], [4.4, 0.55], [3.6, 0.7]]:
				_box.size = Vector3(road[0], 1.6, road[0])
				_steep = road[1]
				if _find(site):
					break
	quit()


func _point(k: int, radius: float) -> Vector2:
	return Vector2.from_angle(TAU * k / STEPS + PI * 0.5) * radius


func _cost(site: String, a: Vector2, b: Vector2) -> float:
	var base: Vector3 = Galaxy.SITES[site].at
	var count := ceili(a.distance_to(b) / 2.5)
	var cost := a.distance_to(b)
	var last := NAN
	for i in count + 1:
		var at := a.lerp(b, float(i) / count)
		for off: Vector3 in KEEP_OFF:
			if at.distance_to(Vector2(off.x, off.y)) < off.z:
				return INF
		var y: float = _world.ground_height(site, base.x + at.x, base.z + at.y)
		if not is_nan(last):
			var slope := absf(y - last) / (a.distance_to(b) / count)
			if slope > _steep:
				return INF
			cost += slope * 12.0
		last = y
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _box
		query.transform.origin = Vector3(base.x + at.x, y + 2.9, base.z + at.y)
		query.collision_mask = 1
		if not _space.intersect_shape(query, 1).is_empty():
			return INF
	return cost


func _find(site: String) -> bool:
	var best := INF
	var picked := []
	for start: float in RADII:
		var costs := {start: 0.0}
		var paths := {start: [start]}
		for k in STEPS:
			var next := {}
			var ways := {}
			for r: float in ([start] if k == STEPS - 1 else RADII):
				for was: float in costs:
					if absf(was - r) > 25.0:
						continue
					var total: float = costs[was] + _cost(site, _point(k, was), _point(k + 1, r))
					if total < float(next.get(r, INF)):
						next[r] = total
						ways[r] = paths[was] + [r]
			costs = next
			paths = ways
		if float(costs.get(start, INF)) < best:
			best = costs[start]
			picked = paths[start]
	if picked.is_empty():
		print("COURSE %s: none at slope %.2f" % [site, _steep])
		return false
	var gates := []
	for k in picked.size():
		var at := _point(k, picked[k])
		gates.append("Vector2(%d, %d)" % [roundi(at.x), roundi(at.y)])
	print('COURSE "%s": [%s], # %.0f' % [site, ", ".join(gates), best])
	return true
