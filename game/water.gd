extends RefCounted

## Finds the water surface at a point. Water is any node in the group "water_body" that has
## surface_height(point) -> float, which returns NAN away from its water.

const GROUP := "water_body"
const SWIM_DEPTH := 1.15
const SWIM_SPEED := 3.4


static func surface(tree: SceneTree, at: Vector3) -> float:
	if tree == null:
		return NAN
	for body in tree.get_nodes_in_group(GROUP):
		var height: float = body.surface_height(at)
		if not is_nan(height):
			return height
	return NAN


## Metres of water above the feet. Zero or less means dry.
static func depth(tree: SceneTree, at: Vector3) -> float:
	var height := surface(tree, at)
	return -INF if is_nan(height) else height - at.y


## Keeps a swimmer's head above water. Space and holding jump climb a little, so shores are easy to leave.
static func swim(velocity: Vector3, water_depth: float, jump_held: bool) -> Vector3:
	var flat := Vector3(velocity.x, 0.0, velocity.z).limit_length(SWIM_SPEED)
	var lift := clampf((water_depth - SWIM_DEPTH) * 4.0, -1.5, 3.0)
	if jump_held:
		lift = maxf(lift, 1.6 if water_depth > SWIM_DEPTH - 0.15 else 0.0)
	return Vector3(flat.x, lift, flat.z)
