extends RefCounted

## Rising winds, and air thick enough to glide on. The server and the client that predicts its own player both ask
## here, so they agree. A wind is a Node3D in the group "wind" with the metas radius, top (height above it) and speed.
## On a site whose entry in galaxy.gd has "glide", holding jump while falling opens the arms and slows the fall.

const Galaxy = preload("res://game/galaxy.gd")
const PULL := 34.0 ## How fast a wind takes hold, in metres per second each second.
const SINK := 3.0
const GLIDE := 12.0 ## How fast somebody flies who glides.
const STEER := 16.0


## Changes the result of Movement.step(). Whoever crouches or lies down stays on the ground.
static func carry(tree: SceneTree, at: Vector3, before: Vector3, wish: Vector2, result: Dictionary, jump_held: bool, delta: float) -> void:
	if int(result.stance) != 0:
		return
	var velocity: Vector3 = result.velocity
	for wind: Node3D in tree.get_nodes_in_group("wind"):
		var from := wind.global_position
		var up := at.y - from.y
		var top: float = wind.get_meta("top")
		var radius: float = wind.get_meta("radius")
		if up < -1.0 or up > top + 1.0 or Vector2(at.x - from.x, at.z - from.z).length_squared() > radius * radius:
			continue
		# The wind tires near its top, so that people hang there and choose where to go.
		var goal: float = float(wind.get_meta("speed")) * clampf((top - up) / 5.0, -0.1, 1.0)
		var now := maxf(velocity.y, before.y - 22.0 * delta) # letting go of jump does not stop a wind
		if now < goal:
			velocity.y = move_toward(now, goal, (PULL + 22.0) * clampf(delta, 0.0, 0.05))
			result.locomotion = 2 # in the air
		result.velocity = velocity
		return
	if jump_held and velocity.y < -0.5 and int(result.locomotion) == 2 and glides(at):
		velocity.y = maxf(velocity.y, -SINK)
		var goal := Basis(Vector3.UP, float(result.yaw)) * Vector3(wish.x, 0, wish.y).limit_length(1.0) * GLIDE
		var flat := Vector3(before.x, 0, before.z).move_toward(goal, STEER * clampf(delta, 0.0, 0.05))
		velocity.x = flat.x
		velocity.z = flat.z
		result.velocity = velocity


static func glides(at: Vector3) -> bool:
	if at.y > Galaxy.SHIP_ALTITUDE - 60.0:
		return false
	return Galaxy.SITES.get(Galaxy.site_at(at), {}).has("glide")
