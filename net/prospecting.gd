extends Node

## The scanner: what lies under the ground around a player, samples taken by hand, and the skill that grows with both.
## Lives under Journal. The server decides; the screen is scenes/quests/scanner_hud.gd, the ground game/strata.gd.

const Strata = preload("res://game/strata.gd")
const Variety = preload("res://items/variety.gd")
const Professions = preload("res://game/quests/professions.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Galaxy = preload("res://game/galaxy.gd")
const CELLS := 25 # a scan is a square of this many cells each way
const SCAN_SEC := 3.0
const SAMPLE_SEC := 6.0
const SAMPLE_MOVE := 1.6 # metres a player may drift while the drill runs
const SAMPLE_LEAST := 0.12 # poorer ground gives nothing by hand
const NEW_GROUND := 25.0 # metres between two scans, or two samples, that both teach something
const LESSONS := 60 # remembered for each player
const SEEN := 90.0 # metres from which others see somebody at work

signal scanned(result: Dictionary)
signal sampled(result: Dictionary)
signal seen(who: Node3D, material: String, seconds: float) # somebody near scans (0), drills, or stops drilling (-1)

var _next := {} # character id -> msec of the next scan
var _taught := {} # character id -> [[what, position], ...] of the latest lessons, newest last
var _drills := {} # character id -> {"until", "at", "site", "material"}


func _ready() -> void:
	multiplayer.server_disconnected.connect(func() -> void: _drills.clear())


# --- rules shared with the screen --------------------------------------------------------------------

static func rank_of(state: Dictionary) -> int:
	return Professions.rank(int((state.get("mastery", {}) as Dictionary).get(Professions.PROSPECTING, 0)))


## Metres a scan reaches each way.
static func reach_at(rank: int, inventory: InventoryGrid) -> float:
	var out := 60.0 + 8.0 * rank
	if inventory != null and inventory.count_def("scanner_mk3") > 0:
		out *= 1.8
	elif inventory != null and inventory.count_def("scanner_mk2") > 0:
		out *= 1.35
	return out


## The world whose ground this point stands on, or "" in rooms, rifts, ships and stations.
static func ground_site(point: Vector3) -> String:
	var site := Galaxy.site_at(point)
	if site.is_empty() or absf(point.y - (Galaxy.SITES[site].at as Vector3).y) > 400.0 or Strata.materials(site).is_empty():
		return ""
	return site


static func away(site: String, point: Vector3) -> Vector3:
	return point - (Galaxy.SITES[site].at as Vector3)


# --- scanning ----------------------------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request_scan(material: String) -> void:
	var player: Node3D = Journal._sender()
	if player != null:
		scan(player, material.left(40))


func scan(player: Node3D, material: String) -> Dictionary:
	var cid := str(player.character_id)
	var now := Time.get_ticks_msec()
	if now < int(_next.get(cid, 0)):
		return {}
	var here := player.global_position
	var site := ground_site(here)
	if site.is_empty() or not material in Strata.materials(site):
		Journal._tell(cid, "info", "Scanner", "Go outside, onto open ground." if site.is_empty() else "There is none of that on this world.")
		return {}
	_next[cid] = now + int(SCAN_SEC * 1000.0) - 200
	var state: Dictionary = Journal.state_of(cid)
	var rank := rank_of(state)
	var reach := reach_at(rank, player.inventory)
	var middle := away(site, here)
	var step := reach * 2.0 / CELLS
	var levels := 6.0 if rank < 3 else 12.0 if rank < 6 else 40.0 # a better hand reads finer differences
	var cells := PackedByteArray()
	cells.resize(CELLS * CELLS)
	var best := 0.0
	var peak := Vector2.ZERO
	for z in CELLS:
		for x in CELLS:
			var off := Vector2((x + 0.5) * step - reach, (z + 0.5) * step - reach)
			if off.length() > reach + step * 0.5:
				continue
			var rich := Strata.density(site, material, middle + Vector3(off.x, 0, off.y))
			cells[z * CELLS + x] = roundi(maxf(rich, 0.01) * levels) * roundi(240.0 / levels)
			if rich > best and off.length() <= reach:
				best = rich
				peak = off
	# The middle of a deposit inside the reach is better than the middle of a cell.
	for spot: Dictionary in Strata.deposits(site, material):
		var off: Vector2 = spot.at - Vector2(middle.x, middle.z)
		if off.length() <= reach and float(spot.power) >= best:
			best = float(spot.power)
			peak = off
	var at_peak := Strata.look(site, material, middle + Vector3(peak.x, 0, peak.y))
	var out := {"site": site, "material": material, "at": here, "reach": reach, "cells": cells, "best": best, "peak": peak, "variety": at_peak.variety, "known": rank >= 4 or at_peak.variety in (state.get("assays", []) as Array)}
	if best < 0.3: # nothing worth digging: say where to go
		var next := Strata.nearest(site, material, middle)
		if not next.is_empty():
			out.hint = [Strata.direction(next.way), roundi((next.way as Vector2).length() / 20.0) * 20]
	if _teaches(cid, "scan " + material, here):
		learn(player, 2)
	_show(player, material, 0.0)
	# The same press finds what else is hidden here, and counts as a survey reading.
	Journal.scan(player, true)
	var peer_id := int(player.owner_peer_id)
	if Journal._remote(peer_id):
		_receive_scan.rpc_id(peer_id, out)
	else:
		_receive_scan(out)
	return out


@rpc("authority", "reliable", "call_remote")
func _receive_scan(result: Dictionary) -> void:
	scanned.emit(result)


## The same thing teaches again only on other ground, so nobody learns by standing still.
func _teaches(cid: String, what: String, here: Vector3) -> bool:
	var lessons: Array = _taught.get_or_add(cid, [])
	if lessons.any(func(one: Array) -> bool: return str(one[0]) == what and (one[1] as Vector3).distance_to(here) <= NEW_GROUND):
		return false
	lessons.append([what, here])
	if lessons.size() > LESSONS:
		lessons.pop_front()
	return true


## Lets everybody close by see the scanner and the drill.
func _show(player: Node3D, material: String, seconds: float) -> void:
	for other: Node3D in get_tree().get_nodes_in_group("player"):
		if other.global_position.distance_to(player.global_position) < SEEN:
			if Journal._remote(int(other.owner_peer_id)):
				_receive_show.rpc_id(int(other.owner_peer_id), str(player.character_id), material, seconds)


@rpc("authority", "reliable", "call_remote")
func _receive_show(cid: String, material: String, seconds: float) -> void:
	for player: Node3D in get_tree().get_nodes_in_group("player"):
		if str(player.character_id) == cid:
			seen.emit(player, material, seconds)


## Every point counts toward the next rank.
func learn(player: Node, points: int) -> void:
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	var before := rank_of(state)
	state.mastery[Professions.PROSPECTING] = int(state.mastery.get(Professions.PROSPECTING, 0)) + points
	var now := rank_of(state)
	if now > before:
		var more: String = {3: " It shows finer differences.", 4: " It reads the quality of a variety from afar.", 6: " It shows the finest differences."}.get(now, "")
		Journal._tell(cid, "rank", "Prospecting rank %d" % now, "Your scanner reaches %d metres.%s" % [roundi(reach_at(now, player.inventory)), more])
	Journal._touch(cid)


# --- samples -----------------------------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request_sample(material: String) -> void:
	var player: Node3D = Journal._sender()
	if player != null:
		start_sample(player, material.left(40))


func start_sample(player: Node3D, material: String) -> bool:
	var cid := str(player.character_id)
	if _drills.has(cid):
		return false
	var site := ground_site(player.global_position)
	if site.is_empty() or not material in Strata.materials(site) or not player.is_alive() or (player.get("held_by") != null and not str(player.held_by).is_empty()):
		_answer(player, {"problem": "Stand on open ground to take a sample."})
		return false
	if Strata.density(site, material, away(site, player.global_position)) < SAMPLE_LEAST:
		_answer(player, {"problem": "Only traces here. Go where the scan is brighter."})
		return false
	_drills[cid] = {"until": Time.get_ticks_msec() + int(SAMPLE_SEC * 1000.0), "at": player.global_position, "site": site, "material": material}
	_answer(player, {"seconds": SAMPLE_SEC, "material": material})
	_show(player, material, SAMPLE_SEC)
	return true


func _physics_process(_delta: float) -> void:
	if _drills.is_empty() or not Journal._is_server():
		return
	for cid: String in _drills.keys():
		var drill: Dictionary = _drills[cid]
		var player: Node3D = Journal._player_of(cid)
		if player == null or not player.is_alive():
			_drills.erase(cid)
		elif player.global_position.distance_to(drill.at) > SAMPLE_MOVE:
			_drills.erase(cid)
			_answer(player, {"problem": "You moved, so the drill stopped."})
			_show(player, str(drill.material), -1.0)
		elif Time.get_ticks_msec() >= int(drill.until):
			_drills.erase(cid)
			_finish(player, drill)


func _finish(player: Node3D, drill: Dictionary) -> void:
	var cid := str(player.character_id)
	var here := Strata.look(str(drill.site), str(drill.material), away(str(drill.site), drill.at))
	var state: Dictionary = Journal.state_of(cid)
	var many := pieces(float(here.rich), str(drill.material), rank_of(state), randf())
	var variety := str(here.variety)
	var first := variety.contains(Variety.MARK) and not variety in (state.assays as Array)
	if first:
		state.assays.append(variety)
	if many > 0:
		Journal.give(player, variety, many)
		Journal.event(player, "harvest", str(drill.material), many)
	var fresh := _teaches(cid, "sample " + str(drill.material), drill.at)
	if first or fresh:
		learn(player, 10 if first else 2)
	_answer(player, {"variety": variety, "got": many, "first": first, "rich": here.rich})


## What a sample gives. Worth less by the minute than digging with a pickaxe or owning a machine.
static func pieces(rich: float, material: String, rank: int, roll: float) -> int:
	var most := minf(1.6 + 0.2 * rank, 8.0 / maxf(1.0, float(Crafting.VALUES.get(material, 1))))
	return floori(most * rich + roll)


func _answer(player: Node, result: Dictionary) -> void:
	var peer_id := int(player.owner_peer_id)
	if Journal._remote(peer_id):
		_receive_sample.rpc_id(peer_id, result)
	else:
		_receive_sample(result)


@rpc("authority", "reliable", "call_remote")
func _receive_sample(result: Dictionary) -> void:
	sampled.emit(result)
