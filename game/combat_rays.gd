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


## The same towards a player, whose own vehicle does not count as cover.
static func clear_line_to(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, target: Node3D) -> bool:
	var ride: Variant = target.get("riding")
	if space == null or not ride is CollisionObject3D:
		return clear_line(space, from, to)
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK, [ride.get_rid()])).is_empty()


## Nearest living enemy on the shot line that is not behind world geometry, or null.
static func shot_target(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, range_m: float, enemies: Array[Node]) -> Node3D:
	if space == null:
		return null
	var end := from + dir * range_m
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, WORLD_MASK))
	if not wall.is_empty():
		end = wall.position
	var struck := shot_targets(space, from, end, enemies)
	return null if struck.is_empty() else struck[0].enemy


## Every living enemy along a line, nearest first, as {enemy, point, dist}. Without a space, walls are ignored.
static func shot_targets(space: PhysicsDirectSpaceState3D, from: Vector3, end: Vector3, enemies: Array[Node], width: float = ASSIST_RADIUS) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for node in enemies:
		var enemy := node as Node3D
		if enemy == null or not is_living(enemy):
			continue
		var body := body_of(enemy)
		var pair := Geometry3D.get_closest_points_between_segments(from, end, body.low, body.high)
		if pair[0].distance_to(pair[1]) > width + float(body.radius) - 0.35:
			continue
		if space != null and not clear_line(space, from, pair[1]):
			continue
		out.append({"enemy": enemy, "point": pair[1], "dist": from.distance_to(pair[1])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dist < b.dist)
	return out


## The upright line through an enemy's body and how wide it is. Large or flying enemies describe their own.
static func body_of(enemy: Node3D) -> Dictionary:
	if enemy.has_method("combat_body"):
		return enemy.combat_body()
	var base := enemy.global_position
	return {"low": base + Vector3(0.0, 0.35, 0.0), "high": base + Vector3(0.0, 1.05, 0.0), "radius": 0.35}


static func is_living(enemy: Node) -> bool:
	if not enemy.has_method("server_receive_damage"):
		return false
	var health: Variant = enemy.get("health")
	return health == null or bool(health.alive)
