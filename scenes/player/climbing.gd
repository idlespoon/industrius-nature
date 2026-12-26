extends RefCounted

## What a player can climb: low walls to vault, edges to pull up to, and ladders.
## Nothing here changes anything. The server and the player's own computer ask the same and get the same answer.

const Movement = preload("res://net/movement.gd")
const REACH := 0.8
const LOWEST := 0.42
const HIGHEST := 2.25
## A jump brings the body nearer, but then the arms have less strength. Walls of 3 m stay walls.
const HIGHEST_IN_AIR := 1.3
## A wall up to here is vaulted in a run, if there is room behind it.
const VAULT_HIGH := 1.25
const VAULT_PACE := 2.5
## Nobody climbs over something with a longer drop behind it than this, counted from the feet. Railings stay railings.
const DEEPEST := 1.2
const BODY := 0.35
## Between the rungs and the middle of the body.
const LADDER_GAP := 0.4
## Rungs lie this far apart, as the animation has them. Two steps of it bring each hand and foot back.
const RUNG := 0.37
const LADDER_CYCLE := 1.48


## Skip is the part of the movement that is already over when somebody catches an edge in the air: the crouch before it.
## The edge in this direction, or nothing. Fresh means that the feet have only just left the ground. The answer holds kind ("mantle" or "vault"), from, top (world height), high, inward,
## edge (the point on the edge in front of the body) and across (metres to go forward).
static func find(player: CharacterBody3D, way: Vector3, further: float = 0.0, fresh: bool = false, running: bool = false) -> Dictionary:
	way.y = 0.0
	if way.length() < 0.05:
		return {}
	way = way.normalized()
	var space := player.get_world_3d().direct_space_state
	var feet := player.global_position
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	var reach := REACH + clampf((pace - 1.5) * 0.24, 0.0, 1.3) + further
	var wall := {}
	var gap := INF
	for high: float in [0.32, 0.7, 1.1, 1.5, 1.9, 2.15]:
		var from := feet + Vector3.UP * high
		query.from = from
		query.to = from + way * reach
		var hit := space.intersect_ray(query)
		if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.5:
			continue
		var far := from.distance_to(hit.position)
		if far < gap - 0.02:
			gap = far
			wall = hit
	if wall.is_empty() or not _solid(wall.collider):
		return {}
	var inward := -Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()
	if inward.dot(way) < 0.5:
		return {}
	var face := Vector3(wall.position.x, feet.y, wall.position.z)
	var top := _down(space, query, face + inward * 0.06, feet.y + HIGHEST + 0.05, feet.y + 0.1)
	if top.is_empty() or top.normal.y < 0.7 or not _solid(top.collider):
		return {}
	var high: float = top.position.y - feet.y
	var stands := fresh or player.is_on_floor()
	if high < (LOWEST if stands and not fresh else 0.15) or high > (HIGHEST if stands or player.locomotion == Movement.LOCO_SWIM else HIGHEST_IN_AIR):
		return {}
	# The edge right in front of the body, not where a slanted look meets the wall.
	var edge := feet + inward * (face - feet).dot(inward)
	edge.y = top.position.y
	var near := maxf(0.0, (edge - feet).dot(inward))
	var up := Vector3.UP * (high + 0.05)
	var here := player.global_transform
	if player.test_move(here, up):
		return {}
	var raised := here.translated(up)
	var across := near + BODY + 0.1
	if player.test_move(raised, inward * across):
		return {}
	var below := _down(space, query, feet + inward * across, top.position.y + 0.3, feet.y - DEEPEST)
	if below.is_empty():
		return {}
	# Out of a run the leap comes from the last step. From standing the body crouches first.
	var leaps := pace > VAULT_PACE or running
	var kind := "mantle"
	if high <= VAULT_HIGH and (running or pace > VAULT_PACE):
		var behind := _down(space, query, feet + inward * (near + 1.35), top.position.y + 0.3, feet.y - DEEPEST)
		if not behind.is_empty() and behind.position.y < top.position.y - 0.35 and not player.test_move(raised, inward * (near + 1.5)):
			kind = "vault"
			across = near + 1.3
	return {"kind": kind, "from": feet, "top": float(top.position.y), "high": high, "inward": inward, "edge": edge, "near": near, "across": across, "skip": 0.0 if kind == "vault" or (stands and not leaps) or high < 1.0 else 0.2}


static func seconds(plan: Dictionary) -> float:
	if plan.kind == "vault":
		return 0.62
	return lerpf(0.6, 1.15, clampf((float(plan.high) - 0.6) / 1.5, 0.0, 1.0))


## Where the feet are after this share of the time: first up along the wall, then over the edge.
static func place(plan: Dictionary, share: float) -> Vector3:
	share = clampf((share - float(plan.skip)) / (1.0 - float(plan.skip)), 0.0, 1.0)
	var vault: bool = plan.kind == "vault"
	var turn := 0.34 if vault else 0.6
	var up := smoothstep(0.0, 1.0, clampf(share / turn, 0.0, 1.0)) if not vault else sin(clampf(share / turn, 0.0, 1.0) * PI * 0.5)
	var close := maxf(0.0, float(plan.near) - BODY - 0.03)
	var on := close * clampf(share / turn, 0.0, 1.0)
	if share > turn:
		var rest := (share - turn) / (1.0 - turn)
		on = lerpf(close, float(plan.across), rest if vault else rest * (2.0 - rest))
	if vault:
		# The body is already coming down when the feet have passed the wall.
		var down := clampf((share - 0.78) / 0.22, 0.0, 1.0)
		up -= down * down * 0.35
	return (plan.from as Vector3) + Vector3.UP * ((float(plan.high) + 0.04) * up) + (plan.inward as Vector3) * on


static func _down(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, at: Vector3, from: float, to: float) -> Dictionary:
	query.from = Vector3(at.x, from, at.z)
	query.to = Vector3(at.x, to, at.z)
	return space.intersect_ray(query)


static func _solid(body: Object) -> bool:
	return body is Node and not body is CharacterBody3D and not body is RigidBody3D and not (body as Node).is_in_group("no_climb")


# --- Ladders ------------------------------------------------------------------------------------------

## Puts up a ladder. Whoever climbs it looks along yaw, and the wall is right behind the rungs.
static func add_ladder(host: Node3D, title: String, at: Vector3, yaw: float, high: float) -> Node3D:
	var ladder := Node3D.new()
	ladder.name = title
	ladder.position = at
	ladder.rotation.y = yaw
	ladder.set_meta("high", high)
	ladder.add_to_group("ladder")
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.45, 0.47, 0.5)
	steel.metallic = 0.7
	steel.roughness = 0.45
	var rail := BoxMesh.new()
	rail.size = Vector3(0.05, high + 0.9, 0.06)
	rail.material = steel
	var rung := CylinderMesh.new()
	rung.top_radius = 0.018
	rung.bottom_radius = 0.018
	rung.height = 0.5
	rung.radial_segments = 8
	rung.rings = 1
	rung.material = steel
	for side: float in [-0.27, 0.27]:
		var part := MeshInstance3D.new()
		part.mesh = rail
		part.position = Vector3(side, (high + 0.9) * 0.5, 0.0)
		ladder.add_child(part)
	var rungs := MultiMesh.new()
	rungs.transform_format = MultiMesh.TRANSFORM_3D
	rungs.mesh = rung
	rungs.instance_count = floori(high / RUNG)
	for i in rungs.instance_count:
		rungs.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, (i + 1) * RUNG, 0.0)))
	var all := MultiMeshInstance3D.new()
	all.multimesh = rungs
	ladder.add_child(all)
	host.add_child(ladder)
	return ladder


static func inward(ladder: Node3D) -> Vector3:
	return -ladder.global_basis.z.normalized()


## The ladder that somebody at this place, walking this way, takes hold of.
static func ladder_for(player: CharacterBody3D, way: Vector3, further: float = 0.0) -> Node3D:
	for node in player.get_tree().get_nodes_in_group("ladder"):
		var ladder := node as Node3D
		if ladder == null or ladder.global_position.distance_squared_to(player.global_position) > 900.0:
			continue
		var at := ladder.global_transform.orthonormalized().affine_inverse() * player.global_position
		var high := float(ladder.get_meta("high"))
		var towards := way.dot(inward(ladder))
		if absf(at.x) > 0.45 + further * 0.3:
			continue
		if towards > 0.6 and at.z > -0.05 and at.z < 0.8 + further and at.y > -0.4 and at.y < high - 1.1:
			return ladder
		if towards < -0.6 and not player._sprint and at.z > -0.95 - further and at.z < 0.2 and absf(at.y - high) < 0.35:
			return ladder
	return null


## The ladder that somebody seen from afar is on.
static func ladder_near(player: Node3D) -> Node3D:
	for node in player.get_tree().get_nodes_in_group("ladder"):
		var at: Vector3 = (node as Node3D).global_transform.affine_inverse() * player.global_position
		if absf(at.x) < 0.8 and absf(at.z) < 1.4 and at.y > -1.0 and at.y < float(node.get_meta("high")) + 1.0:
			return node
	return null
