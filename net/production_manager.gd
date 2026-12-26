extends Node

## Server-authoritative manufacturing. Clients never supply quantities or completion times.

const TICK_SEC := 0.25
const MAX_QUEUE := 8

var _stations := {}
var _accum := 0.0
var _test_now := -1.0
var _job_seq := 0


func _ready() -> void:
	set_process(true)


func register_station(station: Node) -> void:
	if station == null:
		return
	var eid := str(station.get("entity_id"))
	if eid.is_empty():
		return
	_stations[eid] = station


func station_by_id(entity_id: String) -> Node:
	return _stations.get(entity_id) as Node


func set_test_now(unix_time: float) -> void:
	_test_now = unix_time


func clear_test_now() -> void:
	_test_now = -1.0


func now() -> float:
	if _test_now >= 0.0:
		return _test_now
	return float(Time.get_unix_time_from_system())


func _process(delta: float) -> void:
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		return
	_accum += delta
	if _accum < TICK_SEC:
		return
	_accum = 0.0
	tick(now())


func tick(at_time: float) -> void:
	for station in _stations.values():
		if station == null or not is_instance_valid(station):
			continue
		var queue: Array = station.queue
		if queue.is_empty():
			if bool(station.active):
				station.active = false
				station.broadcast()
			continue
		_advance_station(station, at_time)


func submit_job(station: Node, peer_id: int, recipe_id: String, request_id: String) -> Dictionary:
	var player := _authorized_player(station, peer_id)
	if player == null:
		return _fail("unauthorized")
	var clean_request := request_id.strip_edges()
	if clean_request.is_empty() or clean_request.length() > 64:
		return _fail("bad_request")
	if station._seen_requests.has(clean_request):
		return {"ok": true, "reason": "duplicate", "job_id": str(station._seen_requests[clean_request])}
	if station.queue.size() >= MAX_QUEUE:
		return _fail("queue_full")
	var recipe: Dictionary = RecipeRegistry.get_recipe(recipe_id)
	if recipe.is_empty():
		return _fail("unknown_recipe")
	if str(recipe.get("station_type", "")) != str(station.station_type):
		return _fail("wrong_station")
	if int(player.get("level")) < int(recipe.get("min_level", 1)):
		return _fail("skill")
	if not Journal.block_for(str(player.get("character_id")), recipe_id).is_empty() and not (player.has_method("server_dev_cheat_active") and bool(player.server_dev_cheat_active())):
		return _fail("skill")
	if int(recipe.get("energy_cost", 0)) > 0:
		return _fail("energy")
	var used := {}
	var gear: bool = Journal.Professions.kind(str(recipe.outputs[0].def_id)) in ["weapon", "armor"]
	var free_craft := player.has_method("server_dev_cheat_active") and bool(player.server_dev_cheat_active())
	if not free_craft:
		if Journal.active:
			if not Journal.pay_inputs(player, station.input_inventory, recipe.get("inputs", []), gear):
				return _fail("ingredients")
			used = Journal.last_paid.duplicate()
		elif not _has_inputs(station.input_inventory, recipe.get("inputs", [])):
			return _fail("ingredients")
		elif not _consume_inputs(station.input_inventory, recipe.get("inputs", [])):
			return _fail("ingredients")
	elif free_craft:
		print("Development free craft peer %d recipe %s" % [peer_id, recipe_id])
	var grade: Dictionary = Journal.Variety.grade(used)
	_job_seq += 1
	var job := {
		"job_id": "job_%s_%d" % [str(station.entity_id), _job_seq],
		"recipe_id": str(recipe.id),
		"character_id": str(player.get("character_id")),
		"request_id": clean_request,
		"status": "queued",
		"duration_sec": float(recipe.duration_sec) * Journal.craft_speed(str(player.get("character_id")), str(station.station_type)) * (1.0 - 0.2 * float(grade.energy)),
		"purity": float(grade.purity),
		"strength": float(grade.strength),
		"as": Journal.Variety.carry(str(recipe.outputs[0].def_id), used),
		"queued_unix": now(),
		"started_unix": 0.0,
		"completes_unix": 0.0,
		"output_created": false,
	}
	station._seen_requests[clean_request] = job.job_id
	station.queue.append(job)
	_start_head_if_idle(station, now())
	station.broadcast()
	_commit_actor(player)
	return {"ok": true, "reason": "queued", "job_id": str(job.job_id)}


func deposit(station: Node, peer_id: int, item_uid: String, x: int = -1, y: int = -1, quantity: int = -1) -> Dictionary:
	var player := _authorized_player(station, peer_id)
	if player == null:
		return _fail("unauthorized")
	var result: Dictionary
	if x < 0 or y < 0:
		result = player.inventory.transfer_auto(station.input_inventory, item_uid, quantity)
	else:
		result = player.inventory.transfer_at(station.input_inventory, item_uid, x, y, quantity)
	if not bool(result.get("ok", false)):
		return _fail(str(result.get("reason", "transfer")))
	player._push_inventory()
	player._mark_persist_dirty()
	station.broadcast()
	_commit_actor(player)
	return {"ok": true, "reason": str(result.get("reason", "transferred")), "job_id": "", "moved": int(result.get("moved", 0))}


func take(station: Node, peer_id: int, bin: String, item_uid: String, x: int = -1, y: int = -1, quantity: int = -1) -> Dictionary:
	var player := _authorized_player(station, peer_id)
	if player == null:
		return _fail("unauthorized")
	var source := _bin(station, bin)
	if source == null:
		return _fail("bad_bin")
	var result: Dictionary
	if x < 0 or y < 0:
		result = source.transfer_auto(player.inventory, item_uid, quantity)
	else:
		result = source.transfer_at(player.inventory, item_uid, x, y, quantity)
	if not bool(result.get("ok", false)) and x < 0 and Journal.active and bin == "output":
		var item: ItemInstance = source.get_item(item_uid)
		var moved: int = Journal.stow_item(player, item)
		if moved > 0:
			source.consume_def(item.def_id, moved)
			result = {"ok": true, "reason": "case", "moved": moved}
	if not bool(result.get("ok", false)):
		return _fail(str(result.get("reason", "transfer")))
	player._push_inventory()
	player._mark_persist_dirty()
	station.broadcast()
	_advance_station(station, now())
	_commit_actor(player)
	return {"ok": true, "reason": str(result.get("reason", "transferred")), "job_id": "", "moved": int(result.get("moved", 0))}


func move_inside(station: Node, peer_id: int, bin: String, item_uid: String, x: int, y: int, quantity: int = -1) -> Dictionary:
	var player := _authorized_player(station, peer_id)
	if player == null:
		return _fail("unauthorized")
	var grid := _bin(station, bin)
	if grid == null:
		return _fail("bad_bin")
	var result: Dictionary = grid.move_or_merge(item_uid, x, y, quantity)
	if not bool(result.get("ok", false)):
		return _fail(str(result.get("reason", "blocked")))
	station.broadcast()
	_commit_actor(player)
	return {"ok": true, "reason": str(result.get("reason", "moved")), "job_id": "", "moved": int(result.get("moved", 0))}


func _bin(station: Node, bin: String) -> InventoryGrid:
	if bin == "input":
		return station.input_inventory
	if bin == "output":
		return station.output_inventory
	return null


func restore_station(station: Node, data: Dictionary) -> void:
	station.apply_state(data)
	_sanitize_queue(station)
	_advance_station(station, now())


func _advance_station(station: Node, at_time: float) -> void:
	var changed := false
	while not station.queue.is_empty():
		var job: Dictionary = station.queue[0]
		if not _job_valid(job):
			job["status"] = "failed"
			station.queue.remove_at(0)
			changed = true
			continue
		if str(job.get("status", "")) == "queued" or float(job.get("started_unix", 0.0)) <= 0.0:
			_begin_job(job, at_time)
			changed = true
		if at_time + 0.0001 < float(job.get("completes_unix", 0.0)):
			station.active = true
			break
		if bool(job.get("output_created", false)):
			station.queue.remove_at(0)
			changed = true
			continue
		var recipe: Dictionary = RecipeRegistry.get_recipe(str(job.get("recipe_id", "")))
		if recipe.is_empty() or not _outputs_fit(station.output_inventory, recipe.get("outputs", []), job):
			job["status"] = "blocked"
			station.active = true
			changed = true
			break
		if not _create_outputs(station.output_inventory, recipe.get("outputs", []), str(job.get("character_id", "")), job):
			job["status"] = "blocked"
			station.active = true
			break
		job["output_created"] = true
		job["status"] = "complete"
		_add_extra(station.output_inventory, recipe, job)
		Journal.note_craft(str(job.get("character_id", "")), recipe, station)
		station.queue.remove_at(0)
		changed = true
		var finished_at := float(job.get("completes_unix", at_time))
		if not station.queue.is_empty():
			_begin_job(station.queue[0], finished_at)
	if station.queue.is_empty():
		station.active = false
	if changed:
		station.broadcast()
		if Persist and Persist._booted:
			Persist.save_world_now()


func _start_head_if_idle(station: Node, at_time: float) -> void:
	if station.queue.is_empty():
		station.active = false
		return
	var head: Dictionary = station.queue[0]
	if str(head.get("status", "")) == "queued":
		_begin_job(head, at_time)
	station.active = true


func _begin_job(job: Dictionary, at_time: float) -> void:
	var duration := maxf(0.1, float(job.get("duration_sec", 1.0)))
	job["status"] = "running"
	job["started_unix"] = at_time
	job["completes_unix"] = at_time + duration


func _sanitize_queue(station: Node) -> void:
	var kept: Array[Dictionary] = []
	var seen := {}
	for job in station.queue:
		if typeof(job) != TYPE_DICTIONARY or not _job_valid(job):
			continue
		var job_id := str(job.get("job_id", ""))
		if seen.has(job_id):
			continue
		seen[job_id] = true
		kept.append(job)
	station.queue = kept


func _job_valid(job: Dictionary) -> bool:
	if str(job.get("job_id", "")).is_empty():
		return false
	if not RecipeRegistry.has_recipe(str(job.get("recipe_id", ""))):
		return false
	var duration := float(job.get("duration_sec", 0.0))
	if not is_finite(duration) or duration <= 0.0:
		return false
	var status := str(job.get("status", ""))
	return status == "queued" or status == "running" or status == "blocked" or status == "complete"


func _has_inputs(grid: InventoryGrid, inputs: Array) -> bool:
	for entry in inputs:
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		var need := int(entry.get("qty", 0))
		if need <= 0 or grid.count_def(str(entry.get("def_id", ""))) < need:
			return false
	return true


func _consume_inputs(grid: InventoryGrid, inputs: Array) -> bool:
	if not _has_inputs(grid, inputs):
		return false
	for entry in inputs:
		var def_id := str(entry.get("def_id", ""))
		if not grid.consume_def(def_id, int(entry.get("qty", 0))):
			return false
	return true


## Pure materials sometimes give one more.
func _add_extra(grid: InventoryGrid, recipe: Dictionary, job: Dictionary) -> void:
	var made := str(recipe.outputs[0].def_id)
	if randf() < 0.25 * float(job.get("purity", 0.0)) and Journal.Professions.kind(made) == "material":
		grid.add_or_stack(Items.catalog().make_instance(_named(made, job), 1))


## The product under the name of the variety it is made from.
func _named(def_id: String, job: Dictionary) -> String:
	var name: String = Journal.Variety.safe(str(job.get("as", "")))
	return name if Journal.Variety.base(name) == def_id and Items.catalog().has_def(name) else def_id


func _outputs_fit(grid: InventoryGrid, outputs: Array, job := {}) -> bool:
	var probe := InventoryGrid.new()
	probe.from_dict(grid.to_dict())
	return _create_outputs(probe, outputs, "", job)


func _create_outputs(grid: InventoryGrid, outputs: Array, maker := "", job := {}) -> bool:
	for entry in outputs:
		if typeof(entry) != TYPE_DICTIONARY:
			return false
		var qty := int(entry.get("qty", 0))
		var def_id := str(entry.get("def_id", ""))
		if qty <= 0 or not Items.catalog().has_def(def_id):
			return false
		var item: ItemInstance = Journal.crafted(maker, _named(def_id, job), qty, float(job.get("strength", 0.0)))
		var leftover: ItemInstance = grid.add_or_stack(item)
		if leftover != null:
			return false
	return true


func _authorized_player(station: Node, peer_id: int) -> Node:
	if station == null or peer_id <= 1:
		return null
	if multiplayer.multiplayer_peer != null and not multiplayer.is_server():
		return null
	var player: Node = station._player_for(peer_id)
	if player == null or not station.can_reach(player.global_position):
		return null
	var host := station.get_parent()
	if host != null and host.has_method("can_use") and not bool(host.can_use(str(player.get("character_id")))):
		return null
	return player


func _commit_actor(player: Node) -> void:
	if Persist == null or player == null:
		return
	var cid := str(player.get("character_id"))
	if cid.is_empty():
		Persist.mark_world_dirty()
		return
	Persist.commit_related([cid], true)


func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "job_id": ""}
