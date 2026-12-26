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


## Extra decks lie straight below and above the bay. Their size and place do not depend on the hull, so what
## stands on them never has to move.
const LOWER_Y := -8.0
const UPPER_Y := 8.0
const DECK_HALF := 6.0
## A deck's lift stands at its front; next to the airlock on the main deck.
const DECK_LIFT := Vector3(0, 0, -6.7)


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


static func lift_point(spec: Dictionary) -> Vector3:
	return Vector3(-4.0, 0, rear_back(spec) - 2.4)


## Every floor of a ship that can be furnished, the bay first.
static func decks(spec: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"name": "main deck", "y": 0.0, "half": half_width(spec), "front": BAY_FRONT, "back": bay_back(spec)}]
	var level := int(spec.get("decks", 0))
	if level >= 1:
		out.append({"name": "lower deck", "y": LOWER_Y, "half": DECK_HALF, "front": BAY_FRONT, "back": BAY_FRONT + CELL * (6 if level >= 2 else 3)})
	if level >= 3:
		out.append({"name": "glass deck", "y": UPPER_Y, "half": DECK_HALF, "front": BAY_FRONT, "back": BAY_FRONT + CELL * 4})
	return out


## The deck at this height, or an empty one.
static func deck_at(spec: Dictionary, height: float) -> Dictionary:
	for deck in decks(spec):
		if height > float(deck.y) - 1.0 and height < float(deck.y) + HEIGHT:
			return deck
	return {}


## Where the lift goes next from this height: down, then up, then back.
static func lift_stop(spec: Dictionary, height: float) -> Dictionary:
	var all := decks(spec)
	return all[(maxi(0, all.find(deck_at(spec, height))) + 1) % all.size()]


## Centres of the 2 m deck squares that accept structures.
static func build_cells(deck: Dictionary) -> Array[Vector2]:
	var cells: Array[Vector2] = []
	var half := int(deck.half) - 2
	var z := int(deck.front) + 2
	while z <= int(deck.back) - 2:
		for x in range(-half, half + 1, 2):
			cells.append(Vector2(x, z))
		z += 2
	return cells


static func in_bay(spec: Dictionary, local: Vector3, margin := 0.0) -> bool:
	var deck := deck_at(spec, local.y)
	return not deck.is_empty() and absf(local.x) <= float(deck.half) - 0.4 + margin and local.z >= float(deck.front) + 0.4 - margin and local.z <= float(deck.back) - 0.4 + margin
