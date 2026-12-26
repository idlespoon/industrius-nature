extends RefCounted

## Finds the water surface at a point. Water is any node in the group "water_body" that has
## surface_height(point) -> float, which returns NAN away from its water.

const GROUP := "water_body"
const SWIM_DEPTH := 1.15
const SWIM_SPEED := 3.4
const SPRINT_SWIM := 4.8
const DIVE_SPEED := 2.6
## Water this deep slows the legs.
const WADE_DEPTH := 0.35
const POOLS := "water_pool"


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


## Like surface(), with the shallow pools and puddles that are only there to be seen and splashed in.
static func seen(tree: SceneTree, at: Vector3) -> float:
	var height := surface(tree, at)
	if not is_nan(height) or tree == null:
		return height
	for pool in tree.get_nodes_in_group(POOLS):
		height = pool.surface_height(at)
		if not is_nan(height):
			return height
	return NAN


## The speed of a swimmer, from the speed the legs would give and the one of the step before. At the surface the
## head stays above the water, and jump leaps out. Crouch dives, jump rises, and without either a diver keeps the depth while swimming on.
static func swim(wanted: Vector3, before: Vector3, water_depth: float, keys: Dictionary, delta: float) -> Vector3:
	var flat := Vector3(wanted.x, 0.0, wanted.z).limit_length(SPRINT_SWIM if keys.sprint else SWIM_SPEED)
	var under := water_depth - SWIM_DEPTH
	var lift := 0.0
	if keys.dive:
		lift = -DIVE_SPEED
	elif keys.up and under > 0.5:
		lift = 3.0
	elif under > 0.5:
		# Lungs are full of air: whoever stops swimming comes up.
		lift = 1.1 if flat.length() < 0.3 else 0.0
	else:
		lift = clampf(under * 4.0, -1.5, 1.5)
		if keys.leap and under < 0.3:
			return Vector3(flat.x, 6.6, flat.z)
		if before.y > 5.0: # on the way out
			return Vector3(flat.x, before.y, flat.z)
	return Vector3(flat.x, lerpf(before.y, lift, 1.0 - exp(-7.0 * delta)), flat.z)


## Legs in the water are slow.
static func wade(wanted: Vector3, water_depth: float) -> Vector3:
	var heavy := clampf((water_depth - WADE_DEPTH) / (SWIM_DEPTH - WADE_DEPTH), 0.0, 1.0)
	var flat := Vector3(wanted.x, 0.0, wanted.z).limit_length(lerpf(7.0, 2.6, heavy))
	return Vector3(flat.x, wanted.y, flat.z)
