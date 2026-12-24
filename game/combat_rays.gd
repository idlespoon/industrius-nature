extends RefCounted

## Shared aiming and line-of-sight checks. The server decides every hit with these.

const WORLD_MASK := 1
const BODY_MASK := 2
const MUZZLE_HEIGHT := 1.2
const ENEMY_CHEST := 0.7
## Extra room around an enemy capsule, so a shot still lands when the target moved during transit.
const ASSIST_RADIUS := 0.6


static func forward(yaw: float) -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD


## Direction from the muzzle to the requested point. A bad or backwards point falls back to facing.
static func direction(from: Vector3, yaw: float, aim_point: Vector3) -> Vector3:
	var facing := forward(yaw)
	if not aim_point.is_finite():
		return facing
	var to_point := aim_point - from
	if to_point.length() < 0.3:
		return facing
	var flat := Vector3(to_point.x, 0.0, to_point.z)
	if flat.dot(facing) < 0.0:
		return facing
	return to_point.normalized()


static func clear_line(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	if space == null:
		return false
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)).is_empty()


## Nearest living enemy on the shot line that is not behind world geometry, or null.
static func shot_target(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, range_m: float, enemies: Array[Node]) -> Node3D:
	if space == null:
		return null
	var end := from + dir * range_m
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, WORLD_MASK))
	if not wall.is_empty():
		end = wall.position
	var best: Node3D = null
	var best_dist := INF
	for node in enemies:
		var enemy := node as Node3D
		if enemy == null or not is_living(enemy):
			continue
		var base := enemy.global_position
		var pair := Geometry3D.get_closest_points_between_segments(
			from, end, base + Vector3(0.0, 0.35, 0.0), base + Vector3(0.0, 1.05, 0.0)
		)
		if pair[0].distance_to(pair[1]) > ASSIST_RADIUS:
			continue
		var dist := from.distance_to(pair[1])
		if dist >= best_dist or not clear_line(space, from, pair[1]):
			continue
		best = enemy
		best_dist = dist
	return best


static func is_living(enemy: Node) -> bool:
	if not enemy.has_method("server_receive_damage"):
		return false
	var health: Variant = enemy.get("health")
	return health == null or bool(health.alive)
