extends RefCounted

## Shared snap and support checks. The server reruns these before creating a piece.

const GRID := 2.0


## Free-standing objects snap to this instead of the grid.
const FINE_GRID := 0.25
const NEAR := 60.0


## base_y is the height of the ground or deck under the building. Every other height is measured from it.
static func snap_pose(def: Dictionary, raw: Vector3, yaw_deg: float, pieces: Array, base_y := 0.0) -> Dictionary:
	if base_y != 0.0:
		var low := snap_pose(def, raw - Vector3(0, base_y, 0), yaw_deg, lowered(pieces, base_y))
		low.position.y += base_y
		return low
	var role := str(def.get("role", ""))
	var yaw := _normalize_yaw(yaw_deg)
	var snapped := Vector3(_snap(raw.x), raw.y, _snap(raw.z))
	match role:
		"decor":
			var decor_size: Vector3 = def.get("size", Vector3.ONE)
			match str(def.get("mount", "floor")):
				"ceiling":
					snapped = Vector3(snappedf(raw.x, FINE_GRID), raw.y - decor_size.y * 0.5, snappedf(raw.z, FINE_GRID))
				"wall":
					# The back of the piece touches the wall at the aimed point.
					snapped = raw + Vector3.BACK.rotated(Vector3.UP, deg_to_rad(yaw)) * (decor_size.z * 0.5 + 0.01)
				_:
					snapped = Vector3(snappedf(raw.x, FINE_GRID), raw.y + decor_size.y * 0.5, snappedf(raw.z, FINE_GRID))
		"foundation":
			snapped.y = 0.125
			var neighbor := _nearest_role(pieces, "foundation", raw, 3.1)
			if not neighbor.is_empty():
				snapped = _adjacent_foundation(neighbor.position, raw)
		"wall", "doorway":
			var foundation := _nearest_role(pieces, "foundation", raw, 2.2)
			if not foundation.is_empty():
				var wall := _wall_on_foundation(foundation.position, raw)
				snapped = wall.position
				yaw = int(wall.yaw)
			else:
				var other := _nearest_wall(pieces, raw, 2.15)
				if not other.is_empty():
					snapped = other.position
					snapped.x += GRID if raw.x >= other.position.x else -GRID
					if absf(raw.z - other.position.z) > absf(raw.x - other.position.x):
						snapped.x = other.position.x
						snapped.z = other.position.z + (GRID if raw.z >= other.position.z else -GRID)
					yaw = int(other.get("yaw", yaw))
		"floor":
			snapped.y = 0.31
			var support := _nearest_role(pieces, "foundation", raw, 1.2)
			if not support.is_empty():
				snapped.x = support.position.x
				snapped.z = support.position.z
		"roof":
			snapped.y = 2.55
			var wall := _nearest_wall(pieces, raw, 2.4)
			if not wall.is_empty():
				var pad := _nearest_role(pieces, "foundation", wall.position, 1.6)
				if not pad.is_empty():
					snapped.x = pad.position.x
					snapped.z = pad.position.z
				else:
					snapped.x = _snap(wall.position.x)
					snapped.z = _snap(wall.position.z)
		"door":
			var doorway := _nearest_role(pieces, "doorway", raw, 2.4)
			if not doorway.is_empty():
				snapped = doorway.position
				# Seat the door on the doorway floor, under the lintel.
				snapped.y -= 0.15
				yaw = int(doorway.get("yaw", yaw))
		"stairs":
			var pad := _nearest_role(pieces, "foundation", raw, 3.1)
			if not pad.is_empty():
				snapped = _adjacent_foundation(pad.position, raw)
				snapped.y = 0.6
		"storage", "station":
			var base := _pad_under_aim(pieces, raw)
			if base.is_empty():
				var floor_piece := _nearest_role(pieces, "floor", raw, 2.0)
				base = floor_piece if not floor_piece.is_empty() else _nearest_role(pieces, "foundation", raw, 2.0)
			var piece_size: Vector3 = def.get("size", Vector3.ONE)
			if not base.is_empty():
				snapped.x = base.position.x
				snapped.z = base.position.z
				snapped.y = support_top(base) + piece_size.y * 0.5
			else:
				snapped.y = piece_size.y * 0.5
	return {"position": snapped, "yaw": yaw}


static func snap_position(def: Dictionary, raw: Vector3, yaw_deg: float, pieces: Array) -> Vector3:
	return snap_pose(def, raw, yaw_deg, pieces).position


## The same pieces with heights measured from base_y.
static func lowered(pieces: Array, base_y: float) -> Array:
	return pieces.map(func(piece: Dictionary) -> Dictionary:
		return piece.merged({"position": (piece.position as Vector3) - Vector3(0, base_y, 0)}, true))


## Pieces close enough to matter. Bases elsewhere must not attract or block this one.
static func near(pieces: Array, at: Vector3) -> Array:
	return pieces.filter(func(piece: Dictionary) -> bool: return (piece.position as Vector3).distance_to(at) < NEAR)


static func validate(def: Dictionary, position: Vector3, yaw_deg: float, pieces: Array, player_position: Vector3, base_y := 0.0) -> String:
	if base_y != 0.0:
		var down := Vector3(0, base_y, 0)
		return validate(def, position - down, yaw_deg, lowered(pieces, base_y), player_position - down)
	if def.is_empty():
		return "Unknown building."
	if player_position.distance_to(position) > float(def.get("range", BuildingRegistry.PLACE_RANGE)):
		return "That spot is out of range."
	if pieces.size() >= BuildingRegistry.STRUCTURE_LIMIT:
		return "The structure limit has been reached."
	var yaw := _normalize_yaw(yaw_deg)
	var allowed := false
	for step in def.get("rotations", []):
		if int(step) == yaw:
			allowed = true
	if not allowed:
		return "That rotation is not allowed."
	if _overlaps(def, position, yaw, pieces):
		return "That space is already occupied."
	return _support_error(def, position, pieces)


static func support_top(piece: Dictionary) -> float:
	var size: Vector3 = piece.get("size", Vector3(2.0, 0.25, 2.0))
	var pos: Vector3 = piece.get("position", Vector3.ZERO)
	return pos.y + size.y * 0.5


static func surface_height(pieces: Array, at: Vector3) -> float:
	var best := _pad_under_aim(pieces, at)
	if best.is_empty():
		return 0.0
	return support_top(best)


static func foundations_connected(pieces: Array) -> int:
	var pads: Array = []
	for piece in pieces:
		if str(piece.get("role", "")) == "foundation":
			pads.append(piece)
	if pads.is_empty():
		return 0
	var seen := {0: true}
	var stack: Array = [0]
	while not stack.is_empty():
		var index: int = stack.pop_back()
		var origin: Vector3 = pads[index].position
		for other_i in pads.size():
			if seen.has(other_i):
				continue
			var delta: Vector3 = pads[other_i].position - origin
			delta.y = 0.0
			if delta.length() <= GRID + 0.15:
				seen[other_i] = true
				stack.append(other_i)
	return seen.size()


static func _support_error(def: Dictionary, position: Vector3, pieces: Array) -> String:
	var role := str(def.get("role", ""))
	match role:
		"decor":
			return ""
		"foundation":
			if absf(position.y - 0.125) > 0.05:
				return "Foundations must sit on the ground."
			if _count_role(pieces, "foundation") > 0 and _nearest_role(pieces, "foundation", position, 2.15).is_empty():
				return "Foundations must snap to another foundation."
		"wall", "doorway":
			if _nearest_role(pieces, "foundation", position, 1.6).is_empty() and _nearest_wall(pieces, position, 2.15).is_empty():
				return "Walls need a foundation or another wall."
		"floor":
			if _nearest_role(pieces, "foundation", position, 1.2).is_empty() and _nearest_wall(pieces, position, 1.6).is_empty():
				return "Floors need a foundation or wall support."
		"roof":
			if _nearest_wall(pieces, position, 2.6).is_empty():
				return "Roofs need wall support."
		"door":
			if _nearest_role(pieces, "doorway", position, 1.6).is_empty():
				return "Doors must snap into a doorway."
			if _door_taken(pieces, position):
				return "That doorway already has a door."
		"stairs":
			if _nearest_role(pieces, "foundation", position, 2.3).is_empty():
				return "Stairs must meet a foundation."
		"storage", "station":
			if _nearest_role(pieces, "floor", position, 1.6).is_empty() and _nearest_role(pieces, "foundation", position, 1.6).is_empty():
				return "Equipment must sit on a floor or foundation."
		_:
			return "That piece has no support rule."
	return ""


static func _overlaps(def: Dictionary, position: Vector3, yaw: int, pieces: Array) -> bool:
	var size: Vector3 = def.get("size", Vector3.ONE)
	if yaw == 90 or yaw == 270:
		size = Vector3(size.z, size.y, size.x)
	var role := str(def.get("role", ""))
	for piece in pieces:
		var other_role := str(piece.get("role", ""))
		if role == "door" and other_role == "doorway":
			continue
		if role == "doorway" and other_role == "door":
			continue
		if role == "decor" or other_role == "decor":
			if _decor_overlaps(position, size, piece, role == "decor" and other_role == "decor"):
				return true
			continue
		if role in ["wall", "doorway", "door"] and other_role in ["foundation", "floor", "roof", "stairs", "storage", "station"]:
			continue
		if other_role in ["wall", "doorway", "door"] and role in ["foundation", "floor", "roof", "stairs", "storage", "station"]:
			continue
		if role in ["storage", "station"] and other_role in ["foundation", "floor"]:
			continue
		if other_role in ["storage", "station"] and role in ["foundation", "floor"]:
			continue
		var other: Vector3 = piece.get("size", Vector3.ONE)
		var other_yaw := int(piece.get("yaw", 0))
		if other_yaw == 90 or other_yaw == 270:
			other = Vector3(other.z, other.y, other.x)
		var delta: Vector3 = position - piece.position
		if absf(delta.x) < (size.x + other.x) * 0.5 - 0.08 and absf(delta.z) < (size.z + other.z) * 0.5 - 0.08 and absf(delta.y) < (size.y + other.y) * 0.5 - 0.05:
			return true
	return false


## Objects stand on floors, foundations and other objects, so only a real overlap counts.
static func _decor_overlaps(position: Vector3, size: Vector3, piece: Dictionary, both_free: bool) -> bool:
	var other: Vector3 = piece.get("size", Vector3.ONE)
	var other_yaw := int(piece.get("yaw", 0))
	if other_yaw == 90 or other_yaw == 270:
		other = Vector3(other.z, other.y, other.x)
	var slack := 0.12 if both_free else 0.2
	var delta: Vector3 = position - piece.position
	return absf(delta.x) < (size.x + other.x) * 0.5 - slack and absf(delta.z) < (size.z + other.z) * 0.5 - slack and absf(delta.y) < (size.y + other.y) * 0.5 - 0.08


static func _door_taken(pieces: Array, position: Vector3) -> bool:
	for piece in pieces:
		if str(piece.get("role", "")) == "door" and _flat_distance(piece.position, position) < 0.6:
			return true
	return false


static func _adjacent_foundation(origin: Vector3, raw: Vector3) -> Vector3:
	var delta := raw - origin
	if absf(delta.x) >= absf(delta.z):
		return Vector3(origin.x + (GRID if delta.x >= 0.0 else -GRID), 0.125, origin.z)
	return Vector3(origin.x, 0.125, origin.z + (GRID if delta.z >= 0.0 else -GRID))


static func _wall_on_foundation(origin: Vector3, raw: Vector3) -> Dictionary:
	var delta := raw - origin
	var pos := origin
	var yaw := 0
	if absf(delta.x) >= absf(delta.z):
		pos.x += 1.0 if delta.x >= 0.0 else -1.0
		yaw = 90
	else:
		pos.z += 1.0 if delta.z >= 0.0 else -1.0
		yaw = 0
	pos.y = 1.45
	return {"position": pos, "yaw": yaw}


static func _pad_under_aim(pieces: Array, raw: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	var best_floor := false
	for piece in pieces:
		var role := str(piece.get("role", ""))
		if role != "floor" and role != "foundation":
			continue
		var size: Vector3 = piece.get("size", Vector3(2.0, 0.25, 2.0))
		var yaw := int(piece.get("yaw", 0))
		if yaw == 90 or yaw == 270:
			size = Vector3(size.z, size.y, size.x)
		var pos: Vector3 = piece.position
		if absf(raw.x - pos.x) > size.x * 0.5 + 0.25 or absf(raw.z - pos.z) > size.z * 0.5 + 0.25:
			continue
		var dist := _flat_distance(pos, raw)
		var is_floor := role == "floor"
		if best.is_empty() or (is_floor and not best_floor) or (is_floor == best_floor and dist < best_d):
			best = piece
			best_d = dist
			best_floor = is_floor
	return best


static func _nearest_role(pieces: Array, role: String, at: Vector3, radius: float) -> Dictionary:
	var best := {}
	var best_d := radius
	for piece in pieces:
		if str(piece.get("role", "")) != role:
			continue
		var dist := _flat_distance(piece.position, at)
		if dist <= best_d:
			best_d = dist
			best = piece
	return best


static func _nearest_wall(pieces: Array, at: Vector3, radius: float) -> Dictionary:
	var best := {}
	var best_d := radius
	for piece in pieces:
		var role := str(piece.get("role", ""))
		if role != "wall" and role != "doorway":
			continue
		var dist := _flat_distance(piece.position, at)
		if dist <= best_d:
			best_d = dist
			best = piece
	return best


static func _count_role(pieces: Array, role: String) -> int:
	var total := 0
	for piece in pieces:
		if str(piece.get("role", "")) == role:
			total += 1
	return total


static func _flat_distance(a: Vector3, b: Vector3) -> float:
	var delta := a - b
	delta.y = 0.0
	return delta.length()


static func _snap(value: float) -> float:
	return round(value / GRID) * GRID


static func _normalize_yaw(yaw_deg: float) -> int:
	var yaw := int(round(yaw_deg)) % 360
	if yaw < 0:
		yaw += 360
	return yaw
