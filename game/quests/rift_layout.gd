extends RefCounted

## Draws up a rift from a number: which rooms it has, how they hang together, what waits in them, and the
## riddle of its lock. The same number always gives the same rift, so nothing but the number is ever sent.
##
## Rooms sit in the middle of squares of SPAN cells. Corridors one cell wide join squares that touch. The first
## room is in square (0, 0) and the way leads towards -Z. Points are measured from the middle of that room.

const CELL := 4.0
const SPAN := 7
const HEIGHT := 5.0
const NORTH := Vector2i(0, -1)
const SIDES: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]
const LAMPS := ["Amber", "Blue", "Green", "Red"]
const LAMP_COLORS := [Color(1.0, 0.72, 0.2), Color(0.3, 0.6, 1.0), Color(0.35, 1.0, 0.45), Color(1.0, 0.28, 0.22)]
const PLACES := ["first", "second", "third", "last"]

## Who lives behind the door. "lead" is one of the first two for gentle worlds, and the last ones for harsh worlds.
const FAMILIES := {
	"machines": {"title": "Forgotten machines", "foes": ["watcher", "stinger", "strider"], "heavy": ["strider", "raptor"], "lead": ["strider", "raptor", "mech_siege"]},
	"brood": {"title": "Something nesting", "foes": ["skitter", "gnasher", "drifter_moth"], "heavy": ["gnasher", "brood_giant"], "lead": ["gnasher", "brood_giant", "brood_giant"]},
	"lost": {"title": "People who stayed", "foes": ["raider", "raider_gunner", "enforcer"], "heavy": ["enforcer", "void_adept"], "lead": ["raider", "enforcer", "mech_scout"]},
}
const TITLES := {
	"start": "The threshold", "fight": "Clear the room", "hold": "Stand in the ring until it falls silent",
	"lock": "Light the lamps in the right order", "boss": "Bring down the keeper", "vault": "A room that is on no plan",
}


static func make(number: int, danger: float, depth: int) -> Dictionary:
	for attempt in 40:
		var plan := _try(number * 41 + attempt, danger, depth)
		if not plan.is_empty():
			return plan
	return {}


static func _try(number: int, danger: float, depth: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("rift %d" % number)
	var family: String = FAMILIES.keys()[rng.randi() % FAMILIES.size()]
	var kinds := ["lock", "hold"]
	for i in 1 + clampi(int(depth / 5.0), 0, 3):
		kinds.append("fight")
	# The lock is never the first thing, so that everybody has seen how the doors work.
	for i in range(kinds.size() - 1, 0, -1):
		var other := rng.randi() % (i + 1)
		var kept: String = kinds[i]
		kinds[i] = kinds[other]
		kinds[other] = kept
	kinds = ["start", "fight"] + kinds + ["boss"]
	var taken := {}
	var rooms: Array[Dictionary] = []
	var square := Vector2i.ZERO
	var cells := {}
	for i in kinds.size():
		var kind: String = kinds[i]
		if i > 0:
			var ways := SIDES.filter(func(way: Vector2i) -> bool: return not taken.has(square + way) and absi((square + way).x) <= 1)
			if ways.is_empty():
				return {}
			var way: Vector2i = ways[rng.randi() % ways.size()]
			rooms[i - 1]["way"] = way
			square += way
		taken[square] = i
		var size := Vector2i(3, 3)
		match kind:
			"fight", "hold":
				size = Vector2i([3, 5, 5][rng.randi() % 3], 5)
			"lock":
				size = Vector2i(5, 3)
			"boss":
				size = Vector2i(7, 7)
		rooms.append({"kind": kind, "square": square, "size": size, "way": Vector2i.ZERO, "at": middle(square)})
	# A room that no door leads to hangs on one of the rooms in between.
	var hosts := []
	for i in range(1, rooms.size() - 1):
		for way: Vector2i in SIDES + [Vector2i(0, 1)]:
			if not taken.has(rooms[i].square + way):
				hosts.append([i, way])
	if hosts.is_empty():
		return {}
	var pick: Array = hosts[rng.randi() % hosts.size()]
	var vault := {"kind": "vault", "square": rooms[pick[0]].square + pick[1], "size": Vector2i(3, 3), "way": -pick[1], "at": middle(rooms[pick[0]].square + pick[1]), "host": pick[0]}
	for room: Dictionary in rooms + [vault]:
		var half: Vector2i = (room.size - Vector2i.ONE) / 2
		for x in range(-half.x, half.x + 1):
			for z in range(-half.y, half.y + 1):
				cells[(room.square as Vector2i) * SPAN + Vector2i(x, z)] = true
	for i in rooms.size() - 1:
		_corridor(cells, rooms[i], rooms[i].way)
	_corridor(cells, rooms[pick[0]], pick[1])
	# The loose plate that opens it is in the same room or an earlier one, never beside a door.
	var from: int = rng.randi_range(1, pick[0])
	var plan := {"rooms": rooms, "vault": vault, "vault_way": pick[1], "cells": cells, "family": family, "panel_room": from}
	var spots := _wall_spots(plan, from)
	if spots.is_empty():
		return {}
	plan["panel"] = spots[rng.randi() % spots.size()]
	for i in range(1, rooms.size()):
		rooms[i]["foes"] = _foes(rng, str(rooms[i].kind), FAMILIES[family], danger, depth)
	plan.merge(_riddle(rng))
	return plan


static func middle(square: Vector2i) -> Vector3:
	return Vector3(square.x * SPAN * CELL, 0, square.y * SPAN * CELL)


static func _corridor(cells: Dictionary, room: Dictionary, way: Vector2i) -> void:
	for step in SPAN:
		cells[(room.square as Vector2i) * SPAN + way * step] = true


## The middle of a room's doorway in one direction, on the edge of its floor.
static func doorway(room: Dictionary, way: Vector2i) -> Vector3:
	return (room.at as Vector3) + Vector3(way.x * room.size.x, 0, way.y * room.size.y) * CELL * 0.5


## Places along a room's walls with no opening next to them, as [point, way to the wall].
static func _wall_spots(plan: Dictionary, index: int) -> Array:
	var room: Dictionary = plan.rooms[index]
	var out := []
	var half: Vector2i = (room.size - Vector2i.ONE) / 2
	for way: Vector2i in SIDES + [Vector2i(0, 1)]:
		var reach := half.x if way.x != 0 else half.y
		var along := half.y if way.x != 0 else half.x
		for i in range(-along, along + 1):
			var cell: Vector2i = (room.square as Vector2i) * SPAN + way * reach + Vector2i(absi(way.y), absi(way.x)) * i
			if i != 0 and not plan.cells.has(cell + way):
				out.append([Vector3(cell.x, 0, cell.y) * CELL + Vector3(way.x, 0, way.y) * (CELL * 0.5 - 0.35), way])
	return out


## Entries for the enemy camp. The first ones always come, one more for every friend.
static func _foes(rng: RandomNumberGenerator, kind: String, family: Dictionary, danger: float, depth: int) -> Array:
	var out := []
	var pool: Array = family.foes
	match kind:
		"fight":
			for i in 3 + mini(3, int(depth / 4.0)):
				out.append(pool[rng.randi() % pool.size()])
			if danger > 1.5 or depth > 2:
				out[0] = str(family.heavy[rng.randi() % 2]) + ":elite"
			for i in 4:
				out.append(pool[rng.randi() % pool.size()])
		"hold":
			for i in 2 + mini(2, int(depth / 5.0)):
				out.append(pool[rng.randi() % pool.size()])
			for i in 4:
				out.append(pool[rng.randi() % pool.size()])
		"lock":
			out = [pool[0], pool[0]]
		"boss":
			out = [str(family.lead[0 if danger < 1.2 else (1 if danger < 2.0 else 2)]) + ":boss"]
			for i in 1 + mini(2, int(depth / 5.0)):
				out.append(pool[rng.randi() % pool.size()])
			for i in 4:
				out.append(str(family.heavy[rng.randi() % 2]) + ":elite")
	return out


## How many of a room's entries come for this many people.
static func crowd(room: Dictionary, people: int) -> int:
	if str(room.kind) == "lock":
		return 2
	return clampi((room.foes as Array).size() - 4 + people - 1, 1, (room.foes as Array).size())


# --- the lock ----------------------------------------------------------------------------------

## Four lamps and just enough lines to know their order: exactly one order fits all of them, and no line is spare.
static func _riddle(rng: RandomNumberGenerator) -> Dictionary:
	var order := [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var other := rng.randi() % (i + 1)
		var kept: int = order[i]
		order[i] = order[other]
		order[other] = kept
	var clues := []
	for a in 4:
		for b in 4:
			if a == b:
				continue
			if order.find(a) < order.find(b):
				clues.append(["before", a, b])
			if order.find(a) + 1 == order.find(b):
				clues.append(["next", a, b])
			if a < b and absi(order.find(a) - order.find(b)) > 1:
				clues.append(["apart", a, b])
		for place in 4:
			if order[place] != a:
				clues.append(["not", a, place])
	var chosen := []
	var left := orders()
	while left.size() > 1:
		var clue: Array = clues[rng.randi() % clues.size()]
		var fewer := left.filter(func(o: Array) -> bool: return fits(o, clue))
		if fewer.size() < left.size():
			left = fewer
			chosen.append(clue)
	for clue: Array in chosen.duplicate():
		var rest := chosen.filter(func(c: Array) -> bool: return c != clue)
		if orders().filter(func(o: Array) -> bool: return rest.all(func(c: Array) -> bool: return fits(o, c))).size() == 1:
			chosen = rest
	return {"order": order, "clues": chosen}


static func orders() -> Array:
	var out := []
	for a in 4:
		for b in 4:
			for c in 4:
				if a != b and a != c and b != c:
					out.append([a, b, c, 6 - a - b - c])
	return out


static func fits(order: Array, clue: Array) -> bool:
	var a := order.find(clue[1])
	match str(clue[0]):
		"before":
			return a < order.find(clue[2])
		"next":
			return a + 1 == order.find(clue[2])
		"apart":
			return absi(a - order.find(clue[2])) > 1
	return a != int(clue[2])


static func say(clue: Array) -> String:
	var a: String = LAMPS[clue[1]]
	match str(clue[0]):
		"before":
			return "%s wakes some time before %s." % [a, str(LAMPS[clue[2]]).to_lower()]
		"next":
			return "%s follows right after %s." % [LAMPS[clue[2]], a.to_lower()]
		"apart":
			return "%s and %s are never neighbours in time." % [a, str(LAMPS[clue[2]]).to_lower()]
	return "%s is not the %s." % [a, PLACES[clue[2]]]
