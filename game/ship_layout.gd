extends RefCounted

## Where things are inside a ship, in metres from its origin. Forward is -Z and the deck is y = 0.
## The cockpit and the front of the bay never move, so a bigger hull keeps everything already built.

const CELL := 4.0
const HEIGHT := 5.0
const COCKPIT_FRONT := -16.0
const BAY_FRONT := -8.0
const REAR_ROWS := 2
const SEAT := Vector3(0, 0.05, -12.6)
const SEAT_EXIT := Vector3(0, 0.1, -10.4)


static func bay_back(spec: Dictionary) -> float:
	return BAY_FRONT + CELL * int(spec.get("bay_rows", 3))


static func rear_back(spec: Dictionary) -> float:
	return bay_back(spec) + CELL * REAR_ROWS


static func half_width(spec: Dictionary) -> float:
	return CELL * int(spec.get("bay_cols", 3)) * 0.5


static func spawn_point(spec: Dictionary) -> Vector3:
	return Vector3(-3.0, 0.1, bay_back(spec) + 2.2)


static func airlock_point(spec: Dictionary) -> Vector3:
	return Vector3(0, 0.1, rear_back(spec) - 2.2)


## Centres of the 2 m deck squares that accept structures.
static func build_cells(spec: Dictionary) -> Array[Vector2]:
	var cells: Array[Vector2] = []
	var half := int(half_width(spec)) - 2
	var z := int(BAY_FRONT) + 2
	while z <= int(bay_back(spec)) - 2:
		for x in range(-half, half + 1, 2):
			cells.append(Vector2(x, z))
		z += 2
	return cells


static func in_bay(spec: Dictionary, local: Vector3, margin := 0.0) -> bool:
	return absf(local.x) <= half_width(spec) - 0.4 + margin and local.z >= BAY_FRONT + 0.4 - margin and local.z <= bay_back(spec) - 0.4 + margin and local.y > -1.0 and local.y < HEIGHT
