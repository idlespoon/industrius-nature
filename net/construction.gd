extends Node

## Server-authoritative modular construction. Clients preview; only this node creates pieces.

const ConstructionRules = preload("res://game/construction_rules.gd")
const Furnishings = preload("res://game/furnishings.gd")

var _next_id := 1
var _seen := {}
var _pending := {} # entity_id -> snapshot waiting for the client node
var settlement_state := {}
var settlement_access := {} # character_id -> {use_open, build_open}


func _process(_delta: float) -> void:
	if not _pending.is_empty():
		_flush_pending()


func piece_records() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("building"):
		if node.has_method("piece_record"):
			out.append(node.piece_record())
	return out


## Where a piece would go and what stops it, worked out the same way by the preview and the server.
func plan_place(def: Dictionary, aim: Vector3, yaw_deg: float, from: Vector3) -> Dictionary:
	if str(def.get("role", "")) == "structure":
		return Fleet.structures.plan(def, aim, yaw_deg, from)
	var all := piece_records()
	var pieces: Array = ConstructionRules.near(all, aim)
	var zone := _zone(aim, pieces)
	pieces.append_array(zone.get("pads", []))
	var base_y := float(zone.get("base_y", 0.0))
	var pose: Dictionary = ConstructionRules.snap_pose(def, aim, yaw_deg, pieces, base_y)
	var problem := str(zone.get("problem", ""))
	if problem.is_empty() and all.size() >= BuildingRegistry.STRUCTURE_LIMIT:
		problem = "The structure limit has been reached."
	if problem.is_empty():
		problem = ConstructionRules.validate(def, pose.position, float(pose.yaw), pieces, from, base_y)
	if problem.is_empty() and Fleet and Fleet.active:
		problem = Fleet.build_problem(def, pose.position)
	return {"position": pose.position, "yaw": pose.yaw, "problem": problem}


## Ground height, and in a ship the deck squares that act as foundations.
func _zone(aim: Vector3, pieces: Array) -> Dictionary:
	if Fleet and Fleet.active:
		return Fleet.build_zone(aim, pieces)
	return {}


func owned_count(character_id: String) -> int:
	var total := 0
	for node in get_tree().get_nodes_in_group("building"):
		if str(node.get("owner_character_id")) == character_id:
			total += 1
	return total


func support_text(def: Dictionary) -> String:
	match str(def.get("mount", "floor")):
		"wall":
			return "Aim at a wall."
		"ceiling":
			return "There is no ceiling above."
	return "Objects must stand on something."


func _is_supported(position: Vector3, def: Dictionary, yaw_deg := 0.0) -> bool:
	var host := _host() as Node3D
	if host == null or not host.is_inside_tree() or host.get_world_3d() == null:
		return true
	var size: Vector3 = def.size
	if str(def.get("mount", "floor")) != "floor":
		# Hung pieces must touch a wall or a ceiling.
		var away := Vector3.UP * (size.y * 0.5 + 0.3)
		if str(def.mount) == "wall":
			away = Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(yaw_deg)) * (size.z * 0.5 + 0.3)
		var reach := PhysicsRayQueryParameters3D.create(position, position + away, 1)
		reach.hit_from_inside = false
		var found := host.get_world_3d().direct_space_state.intersect_ray(reach)
		if found.is_empty():
			return false
		# A sofa or a crate is not a wall.
		var owner_piece: Node = (found.collider as Node).get_parent()
		if owner_piece != null and owner_piece.is_in_group("building") and str(owner_piece.get("role")) == "decor":
			return false
		return str(def.mount) != "wall" or absf((found.normal as Vector3).y) < 0.5
	var foot := position - Vector3(0, size.y * 0.5, 0)
	# A ray exactly on a grid line of the terrain can slip between two of its cells, so a second one goes just beside it.
	for aside: Vector3 in [Vector3.ZERO, Vector3(0.013, 0, 0.017)]:
		var query := PhysicsRayQueryParameters3D.create(foot + aside + Vector3(0, 0.35, 0), foot + aside - Vector3(0, 0.45, 0), 1)
		query.hit_from_inside = true
		if not host.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return true
	return false


func snapshots() -> Array:
	var out: Array = []
	for node in get_tree().get_nodes_in_group("building"):
		if node.has_method("snapshot"):
			out.append(node.snapshot())
	return out


func find_piece(entity_id: String) -> Node:
	for node in get_tree().get_nodes_in_group("building"):
		if str(node.get("entity_id")) == entity_id:
			return node
	return null


func request_place_local(peer_id: int, def_id: String, aim: Vector3, yaw_deg: float, request_id: String, finish := 0) -> Dictionary:
	return _place(peer_id, def_id, aim, yaw_deg, request_id, finish)


@rpc("any_peer", "reliable", "call_remote")
func request_place(def_id: String, ax: float, ay: float, az: float, yaw_deg: float, request_id: String, finish: int = 0) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var result := _place(peer_id, def_id, Vector3(ax, ay, az), yaw_deg, request_id, finish)
	_reply(peer_id, result)


@rpc("any_peer", "reliable", "call_remote")
func request_pickup(entity_id: String, request_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_reply(peer_id, pickup_local(peer_id, entity_id, request_id))


func pickup_local(peer_id: int, entity_id: String, request_id: String) -> Dictionary:
	if not _accept(peer_id, request_id):
		return _fail("duplicate")
	var player := _player(peer_id)
	var piece := find_piece(entity_id)
	if player == null or piece == null:
		return _fail("missing")
	if not piece.can_reach(player.global_position):
		return _fail("range")
	if not piece.can_modify(_character(player)) and Fleet.place_owner(piece.global_position) != _character(player):
		return _fail("permission")
	var role := str(piece.role)
	if role == "decor":
		return _pick_up_decor(player, piece)
	if role != "storage" and role != "station":
		return _fail("Only placed objects can be picked up.")
	var blocked := str(piece.contents_block_dismantle())
	if not blocked.is_empty():
		return _fail(blocked)
	var kit_id := str(BuildingRegistry.get_def(str(piece.def_id)).get("kit_id", ""))
	if kit_id.is_empty():
		return _fail("That object cannot be picked up.")
	var kit: ItemInstance = Items.catalog().make_instance(kit_id, 1)
	if player.inventory.find_fit(kit).x < 0:
		return _fail("No room in the bag.")
	var leftover: ItemInstance = player.inventory.add_or_stack(kit)
	if leftover != null:
		return _fail("No room in the bag.")
	piece.remove_from_group("building")
	var spawner := get_tree().get_first_node_in_group("building_spawner")
	if spawner != null and spawner.has_method("despawn_piece"):
		spawner.despawn_piece(piece)
	else:
		piece.queue_free()
	_note_and_check(player, player.global_position)
	_commit(player)
	_push_inventory(player)
	return {"ok": true, "reason": "picked_up", "entity_id": entity_id}


## Furniture and other objects go back to all of their materials, so a base can be rearranged for free.
func _pick_up_decor(player: Node, piece: Node) -> Dictionary:
	var entity_id := str(piece.entity_id)
	var blocked := str(piece.contents_block_dismantle())
	if not blocked.is_empty():
		return _fail(blocked)
	var costs := Furnishings.costs(BuildingRegistry.get_def(str(piece.def_id)), int(piece.finish))
	Journal.homestead.cleared(player, piece)
	piece.remove_from_group("building")
	var spawner := get_tree().get_first_node_in_group("building_spawner")
	if spawner != null and spawner.has_method("despawn_piece"):
		spawner.despawn_piece(piece)
	else:
		piece.queue_free()
	if not (player.has_method("server_dev_cheat_active") and bool(player.server_dev_cheat_active())):
		_grant(player, costs)
	_commit(player)
	return {"ok": true, "reason": "picked_up", "entity_id": entity_id}


@rpc("any_peer", "reliable", "call_remote")
func request_dismantle(entity_id: String, request_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_reply(peer_id, dismantle_local(peer_id, entity_id, request_id))


@rpc("any_peer", "reliable", "call_remote")
func request_repair(entity_id: String, request_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_reply(peer_id, repair_local(peer_id, entity_id, request_id))


@rpc("any_peer", "reliable", "call_remote")
func request_cycle_permission(entity_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_reply(peer_id, cycle_permission_local(peer_id, entity_id))


@rpc("any_peer", "reliable", "call_remote")
func request_toggle_lock(entity_id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_reply(peer_id, toggle_lock_local(peer_id, entity_id))


func handle_interact(piece: Node, peer_id: int, lock_action: bool) -> void:
	var player := _player(peer_id)
	if player == null or piece == null or not piece.can_reach(player.global_position):
		return
	var cid := _character(player)
	if lock_action:
		_reply(peer_id, toggle_lock_local(peer_id, str(piece.entity_id)))
		return
	var role := str(piece.role)
	if role.is_empty():
		role = str(BuildingRegistry.get_def(str(piece.def_id)).get("role", ""))
		piece.role = role
	if role == "door":
		_reply(peer_id, toggle_door_local(peer_id, str(piece.entity_id)))
		return
	if role == "storage" or role == "station" or BuildingRegistry.is_equipment(str(piece.def_id)):
		if not piece.can_use(cid):
			_tell(player, "You do not have access to that facility.")
			return
		var facility: Node = piece.facility()
		if facility != null and facility.has_method("_open_for"):
			facility._open_for(peer_id)
		return
	var def: Dictionary = BuildingRegistry.get_def(str(piece.def_id))
	if str(piece.def_id) == "planter" and Journal.active:
		Journal.homestead.open_planter(player, piece)
		return
	if not (def.get("makes", []) as Array).is_empty():
		_tell(player, collect(player, piece))
		return
	if str(def.get("does", "")) == "cook":
		Journal.homestead.open_stove(player, "hs:" + str(piece.entity_id))
		return
	if str(def.get("does", "")) == "teleport":
		Fleet.teleporters.show_panel(player, piece)
		return
	if str(def.get("does", "")) != "":
		_tell(player, _comfort(player, piece, str(def.does)))
		return
	var line := "%s  health %d/%d  owner %s  %s" % [
		str(BuildingRegistry.get_def(str(piece.def_id)).get("display_name", piece.def_id)),
		int(piece.health),
		int(piece.max_health),
		_owner_label(str(piece.owner_character_id)),
		str(piece.permission_mode),
	]
	_tell(player, line)


## Empties a planter, a solar panel or a drill into the bag. What does not fit stays in the machine.
func collect(player: Node, piece: Node) -> String:
	if not piece.can_modify(_character(player)):
		return "This belongs to somebody else."
	var makes: Array = BuildingRegistry.get_def(str(piece.def_id)).makes
	var ore: String = Furnishings.DRILL_ORE.get(Fleet.Galaxy.site_at(piece.global_position), "iron_ore")
	var made: String = ore if str(makes[0]) == "ore" else str(makes[0])
	var now := int(Time.get_unix_time_from_system())
	var due: Dictionary = Furnishings.ready(makes, maxi(int(piece.worked_unix), int(piece.built_unix)), now)
	if int(due.qty) <= 0:
		return "Nothing is ready yet. Come back in %d min." % ceili(float(due.wait) / 60.0)
	var item: ItemInstance = Items.catalog().make_instance(made, int(due.qty))
	var title: String = Items.catalog().get_def(made).display_name
	var leftover: ItemInstance = player.inventory.add_or_stack(item)
	var kept := 0 if leftover == null else int(leftover.quantity)
	if kept >= int(due.qty):
		return "Your bag is full."
	# Whatever stayed behind counts as made already.
	piece.worked_unix = int(due.since) - ceili(float(kept) / float(makes[1])) * int(makes[2])
	_push_inventory(player)
	_commit(player)
	return "Collected %d %s." % [int(due.qty) - kept, title]


## A bunk or a med kit.
func _comfort(player: Node, piece: Node, what: String) -> String:
	var health: Health = player.get("_health")
	if health == null or not health.alive:
		return ""
	var now := int(Time.get_unix_time_from_system())
	if what == "rest":
		return player.server_rest()
	var left: int = maxi(int(piece.worked_unix), int(piece.built_unix)) + Furnishings.MED_KIT_SECONDS - now
	if left > 0:
		return "The med kit is empty. It refills in %d s." % left
	if health.current >= health.max_health:
		return "You are in good health."
	health.current = minf(health.max_health, health.current + Furnishings.MED_KIT_HEALS)
	piece.worked_unix = now
	player._push_stats()
	Persist.mark_world_dirty()
	return "The med kit patches you up."


func dismantle_local(peer_id: int, entity_id: String, request_id: String) -> Dictionary:
	if not _accept(peer_id, request_id):
		return _fail("duplicate")
	var player := _player(peer_id)
	var piece := find_piece(entity_id)
	if player == null or piece == null:
		return _fail("missing")
	if not piece.can_reach(player.global_position):
		return _fail("range")
	if not piece.can_modify(_character(player)):
		return _fail("permission")
	var blocked := str(piece.contents_block_dismantle())
	if not blocked.is_empty():
		return _fail(blocked)
	var def: Dictionary = BuildingRegistry.get_def(str(piece.def_id))
	var refunds := _refunds(def)
	var refund_at: Vector3 = piece.global_position
	Journal.homestead.cleared(player, piece)
	piece.remove_from_group("building")
	var spawner := get_tree().get_first_node_in_group("building_spawner")
	if spawner != null and spawner.has_method("despawn_piece"):
		spawner.despawn_piece(piece)
	else:
		piece.queue_free()
	_grant(player, refunds)
	_note_and_check(player, refund_at)
	_commit(player)
	return {"ok": true, "reason": "dismantled", "entity_id": entity_id}


func repair_local(peer_id: int, entity_id: String, request_id: String) -> Dictionary:
	if not _accept(peer_id, request_id):
		return _fail("duplicate")
	var player := _player(peer_id)
	var piece := find_piece(entity_id)
	if player == null or piece == null:
		return _fail("missing")
	if not piece.can_reach(player.global_position):
		return _fail("range")
	if not piece.can_modify(_character(player)):
		return _fail("permission")
	if float(piece.health) >= float(piece.max_health):
		return _fail("already intact")
	var def: Dictionary = BuildingRegistry.get_def(str(piece.def_id))
	var costs: Array = def.get("costs", [])
	if costs.is_empty():
		return _fail("no repair material")
	var primary := "scrap_metal" if str(def.get("category", "")) == "trophies" else str(costs[0].get("def_id", ""))
	if player.inventory.count_def(primary) < 1:
		return _fail("missing materials")
	if not player.inventory.consume_def(primary, 1):
		return _fail("missing materials")
	piece.health = minf(float(piece.max_health), float(piece.health) + float(piece.max_health) * 0.5)
	_sync_piece(piece)
	_push_inventory(player)
	_commit(player)
	return {"ok": true, "reason": "repaired", "entity_id": entity_id}


func access_for(character_id: String) -> Dictionary:
	var saved: Dictionary = settlement_access.get(character_id, {})
	return {
		"use_open": bool(saved.get("use_open", true)),
		"build_open": bool(saved.get("build_open", false)),
	}


func permission_for_owner(character_id: String, def_id: String) -> String:
	var access := access_for(character_id)
	if bool(access.get("build_open", false)):
		return "SHARED"
	var role := str(BuildingRegistry.get_def(def_id).get("role", ""))
	if (role in ["door", "storage", "station"] or BuildingRegistry.is_equipment(def_id)) and bool(access.get("use_open", true)):
		return "PUBLIC"
	return "PRIVATE"


func set_settlement_access_local(peer_id: int, use_open: bool, build_open: bool) -> Dictionary:
	var player := _player(peer_id)
	if player == null:
		return _fail("missing")
	var cid := _character(player)
	settlement_access[cid] = {"use_open": use_open, "build_open": build_open}
	for node in get_tree().get_nodes_in_group("building"):
		if str(node.get("owner_character_id")) != cid:
			continue
		node.permission_mode = permission_for_owner(cid, str(node.get("def_id")))
		_sync_piece(node)
	if Persist:
		Persist.mark_world_dirty()
	return {"ok": true, "reason": "saved"}


@rpc("any_peer", "reliable", "call_remote")
func request_set_settlement_access(use_open: bool, build_open: bool) -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	_reply(peer_id, set_settlement_access_local(peer_id, use_open, build_open))


@rpc("any_peer", "reliable", "call_remote")
func request_toggle_settlement_access() -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := _player(peer_id)
	if player == null:
		return
	var access := access_for(_character(player))
	_reply(peer_id, set_settlement_access_local(peer_id, not bool(access.get("use_open", true)), bool(access.get("build_open", false))))


func cycle_permission_local(peer_id: int, entity_id: String) -> Dictionary:
	var player := _player(peer_id)
	var piece := find_piece(entity_id)
	if player == null or piece == null:
		return _fail("missing")
	if _character(player) != str(piece.owner_character_id):
		return _fail("permission")
	var order := ["PRIVATE", "SHARED", "PUBLIC"]
	var index := order.find(str(piece.permission_mode))
	piece.permission_mode = order[(index + 1) % order.size()]
	_sync_piece(piece)
	_commit(player)
	return {"ok": true, "reason": str(piece.permission_mode), "entity_id": entity_id}


func toggle_door_local(peer_id: int, entity_id: String) -> Dictionary:
	var player := _player(peer_id)
	var piece := find_piece(entity_id)
	if player == null or piece == null or str(piece.role) != "door":
		return _fail("missing")
	if not piece.can_reach(player.global_position):
		return _fail("range")
	var cid := _character(player)
	if bool(piece.door_locked) and not piece.can_modify(cid):
		return _fail("locked")
	if not piece.can_use(cid):
		return _fail("permission")
	piece.door_open = not bool(piece.door_open)
	piece._refresh_door()
	_sync_piece(piece)
	if Persist:
		Persist.mark_world_dirty()
	return {"ok": true, "reason": "open" if piece.door_open else "closed", "entity_id": entity_id}


func toggle_lock_local(peer_id: int, entity_id: String) -> Dictionary:
	var player := _player(peer_id)
	var piece := find_piece(entity_id)
	if player == null or piece == null or str(piece.role) != "door":
		return _fail("missing")
	if not piece.can_reach(player.global_position):
		return _fail("range")
	if not piece.can_modify(_character(player)):
		return _fail("permission")
	piece.door_locked = not bool(piece.door_locked)
	if piece.door_locked:
		piece.door_open = false
	piece._refresh_door()
	_sync_piece(piece)
	if Persist:
		Persist.mark_world_dirty()
	return {"ok": true, "reason": "locked" if piece.door_locked else "unlocked", "entity_id": entity_id}


func restore(buildings: Array, settlement: Dictionary) -> void:
	var host := _host()
	if host != null:
		for child in host.get_children():
			child.free()
	_next_id = 1
	var seen := {}
	for entry in buildings:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var eid := str(entry.get("entity_id", ""))
		if eid.is_empty() or seen.has(eid):
			continue
		seen[eid] = true
		_spawn(entry)
		var serial := eid.trim_prefix("bldg_")
		if serial.is_valid_int():
			_next_id = maxi(_next_id, int(serial) + 1)
	settlement_state = settlement.duplicate(true)
	settlement_access = (settlement.get("access", {}) as Dictionary).duplicate(true)
	var project := _project()
	if project != null and not settlement.is_empty():
		project.apply_state(settlement)


func capture_settlement() -> Dictionary:
	var project := _project()
	var data := settlement_state.duplicate(true)
	if project != null and project.has_method("snapshot_state"):
		data = project.snapshot_state()
	data["access"] = settlement_access.duplicate(true)
	return data


func sync_peer(peer_id: int) -> void:
	if peer_id <= 1:
		return
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	receive_world.rpc_id(peer_id, snapshots(), capture_settlement())
	var player := _player(peer_id)
	recheck_outpost(player)
	if player != null:
		_deliver_reward_later(peer_id)


@rpc("authority", "reliable", "call_remote")
func receive_world(buildings: Array, settlement: Dictionary) -> void:
	for entry in buildings:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var piece := find_piece(str(entry.get("entity_id", "")))
		if piece != null and piece.has_method("apply_spawn"):
			piece.apply_spawn(entry)
		else:
			_pending[str(entry.get("entity_id", ""))] = entry
	var project := _project()
	if project != null:
		project.apply_state(settlement)
	_flush_pending()


@rpc("authority", "reliable", "call_remote")
func receive_piece(data: Dictionary) -> void:
	var piece := find_piece(str(data.get("entity_id", "")))
	if piece != null:
		piece.apply_spawn(data)
	else:
		_pending[str(data.get("entity_id", ""))] = data


func note_storage_deposit(container: Node, player: Node) -> void:
	if container == null or player == null:
		return
	if str(container.get("entity_id")) != "outpost_stores":
		return
	var project := _project()
	if project == null:
		return
	project.note_contributor(_character(player))
	if project.try_complete(piece_records(), player):
		_announce_completion()
	elif bool(project.get("completed")):
		project.reward_if_due(player)
	project.broadcast()
	if Persist:
		Persist.mark_world_dirty()


func _place(peer_id: int, def_id: String, aim: Vector3, yaw_deg: float, request_id: String, finish := 0) -> Dictionary:
	if not _accept(peer_id, request_id):
		return _fail("duplicate")
	var player := _player(peer_id)
	if player == null:
		return _fail("missing character")
	finish = clampi(finish, 0, Furnishings.FINISHES.size() - 1)
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	if def.is_empty() or not BuildingRegistry.validate_def(def).is_empty():
		return _fail("Unknown building.")
	if not aim.is_finite():
		return _fail("Invalid placement.")
	var plan := plan_place(def, aim, yaw_deg, player.global_position)
	var position: Vector3 = plan.position
	var yaw := int(plan.yaw)
	var problem := str(plan.problem)
	if problem.is_empty():
		problem = Fleet.guest_problem(_character(player), position)
	if problem.is_empty() and str(def.get("role", "")) == "structure":
		problem = Fleet.structures.owner_problem(_character(player), str(def.structure), position)
	if problem.is_empty() and str(def.get("role", "")) == "decor" and not _is_supported(position, def, yaw):
		problem = support_text(def)
	if not problem.is_empty():
		return _fail(problem)
	if owned_count(_character(player)) >= BuildingRegistry.OWNER_LIMIT:
		return _fail("You have reached your structure limit.")
	var costs := Furnishings.costs(def, finish)
	var free_build := player.has_method("server_dev_cheat_active") and bool(player.server_dev_cheat_active())
	var backup: Dictionary = player.inventory.to_dict()
	var kit_id := str(def.get("kit_id", ""))
	if not free_build:
		if not kit_id.is_empty() and player.inventory.count_def(kit_id) > 0:
			if not player.inventory.consume_def(kit_id, 1):
				player.inventory.from_dict(backup)
				return _fail("Missing placeable kit.")
		elif not _has_costs(player.inventory, costs):
			return _fail("Missing construction materials.")
		elif not _consume_costs(player.inventory, costs):
			player.inventory.from_dict(backup)
			return _fail("Missing construction materials.")
	else:
		print("Development free build peer %d piece %s" % [peer_id, def_id])
	if str(def.get("role", "")) == "structure":
		if Fleet.structures.raise(_character(player), str(player.get("display_name")), str(def.structure), plan, finish) < 0:
			player.inventory.from_dict(backup)
			return _fail("All the land is taken.")
		_push_inventory(player)
		_commit(player)
		return {"ok": true, "reason": "placed", "entity_id": ""}
	var entity_id := "bldg_%d" % _next_id
	_next_id += 1
	var data := {
		"entity_id": entity_id,
		"def_id": def_id,
		"owner_character_id": _character(player),
		"permission_mode": permission_for_owner(_character(player), def_id),
		"health": float(def.get("max_health", 100)),
		"max_health": float(def.get("max_health", 100)),
		"yaw": yaw,
		"door_open": false,
		"door_locked": false,
		"built_unix": int(Time.get_unix_time_from_system()),
		"finish": finish,
		"x": position.x,
		"y": position.y,
		"z": position.z,
	}
	var spawned := _spawn(data)
	if spawned == null:
		player.inventory.from_dict(backup)
		_next_id -= 1
		return _fail("Could not create the structure.")
	_push_inventory(player)
	_note_and_check(player, position)
	_commit(player)
	return {"ok": true, "reason": "placed", "entity_id": entity_id}


## Puts a piece somewhere without a builder, such as the first furniture in a new ship.
func furnish(owner_id: String, def_id: String, foot: Vector3, yaw: int, finish := 0) -> Node:
	var def: Dictionary = BuildingRegistry.get_def(def_id)
	var up := (def.size as Vector3).y * (-0.5 if str(def.get("mount", "floor")) == "ceiling" else 0.5)
	var entity_id := "bldg_%d" % _next_id
	_next_id += 1
	return _spawn({
		"entity_id": entity_id, "def_id": def_id, "owner_character_id": owner_id, "permission_mode": permission_for_owner(owner_id, def_id),
		"health": float(def.max_health), "max_health": float(def.max_health), "yaw": yaw, "door_open": false, "door_locked": false,
		"built_unix": int(Time.get_unix_time_from_system()), "finish": finish, "x": foot.x, "y": foot.y + up, "z": foot.z,
	})


func _spawn(data: Dictionary) -> Node:
	var spawner := get_tree().get_first_node_in_group("building_spawner")
	if spawner != null and spawner.has_method("spawn_piece"):
		return spawner.spawn_piece(data)
	var host := _host()
	if host == null:
		return null
	var piece: Node = load("res://scenes/build/building_piece.tscn").instantiate()
	piece.name = str(data.get("entity_id", "building"))
	piece.apply_spawn(data)
	host.add_child(piece)
	return piece


func _note_and_check(player: Node, at: Vector3) -> void:
	var project := _project()
	if project == null:
		return
	if project.in_zone(at):
		project.note_contributor(_character(player))
	if project.try_complete(piece_records(), player):
		_announce_completion()
	elif bool(project.get("completed")):
		project.reward_if_due(player)
	project.broadcast()


func recheck_outpost(player: Node = null) -> void:
	var project := _project()
	if project == null:
		return
	if project.try_complete(piece_records(), player):
		_announce_completion()
	elif bool(project.get("completed")) and player != null:
		project.reward_if_due(player)
	project.broadcast()


func _announce_completion() -> void:
	for node in get_tree().get_nodes_in_group("player"):
		_tell(node, "Settlement achievement: Industrial Outpost established.")


func _refunds(def: Dictionary) -> Array:
	var out: Array = []
	var ratio := float(def.get("refund_ratio", BuildingRegistry.REFUND_RATIO))
	for cost in def.get("costs", []):
		var qty := int(floor(float(cost.get("qty", 0)) * ratio))
		if qty > 0:
			out.append({"def_id": str(cost.get("def_id", "")), "qty": qty})
	return out


func _grant(player: Node, refunds: Array) -> void:
	for entry in refunds:
		var item: ItemInstance = Items.catalog().make_instance(str(entry.def_id), int(entry.qty))
		var leftover: ItemInstance = player.inventory.add_or_stack(item)
		if leftover != null:
			var world_items := get_tree().get_first_node_in_group("world_item_spawner")
			if world_items != null and world_items.has_method("spawn_instance"):
				world_items.spawn_instance(leftover, player.global_position + Vector3(0.0, 0.1, 0.0))
	_push_inventory(player)


func _has_costs(bag: InventoryGrid, costs: Array) -> bool:
	for cost in costs:
		if bag.count_def(str(cost.get("def_id", ""))) < int(cost.get("qty", 0)):
			return false
	return true


func _consume_costs(bag: InventoryGrid, costs: Array) -> bool:
	for cost in costs:
		if not bag.consume_def(str(cost.get("def_id", "")), int(cost.get("qty", 0))):
			return false
	return true


func _sync_piece(piece: Node) -> void:
	if piece == null or not piece.has_method("snapshot"):
		return
	var data: Dictionary = piece.snapshot()
	if multiplayer.multiplayer_peer != null and multiplayer.is_server() and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		receive_piece.rpc(data)


func _commit(player: Node) -> void:
	if Persist == null or player == null:
		return
	var cid := _character(player)
	if cid.is_empty():
		Persist.mark_world_dirty()
		Persist.save_world_now()
		return
	Persist.commit_related([cid], true)


func _accept(peer_id: int, request_id: String) -> bool:
	var clean := request_id.strip_edges()
	if clean.is_empty() or clean.length() > 64:
		return false
	var key := "%d:%s" % [peer_id, clean]
	if _seen.has(key):
		return false
	_seen[key] = true
	if _seen.size() > 512:
		_seen.clear()
		_seen[key] = true
	return true


func _reply(peer_id: int, result: Dictionary) -> void:
	var player := _player(peer_id)
	if player == null:
		return
	if bool(result.get("ok", false)):
		var reason := str(result.get("reason", "ok"))
		if reason != "placed" and reason != "dismantled" and reason != "repaired" and reason != "picked_up":
			_tell(player, reason.capitalize())
		elif reason == "placed":
			_tell(player, "Structure placed.")
		elif reason == "dismantled":
			_tell(player, "Structure dismantled.")
		elif reason == "picked_up":
			_tell(player, "Object picked up.")
		elif reason == "repaired":
			_tell(player, "Structure repaired.")
		return
	_tell(player, str(result.get("reason", "rejected")))


func _tell(player: Node, message: String) -> void:
	if player != null and player.has_method("client_build_message") and int(player.get("owner_peer_id")) > 1:
		if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			player.client_build_message.rpc_id(int(player.owner_peer_id), message)
			return
	if player != null and player.has_method("show_build_message"):
		player.show_build_message(message)


func _push_inventory(player: Node) -> void:
	if player != null and player.has_method("_push_inventory"):
		player._push_inventory()
	if player != null and player.has_method("_mark_persist_dirty"):
		player._mark_persist_dirty()


func _player(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _owner_label(character_id: String) -> String:
	if Persist != null and Persist.has_method("display_name_for_character"):
		var shown := str(Persist.display_name_for_character(character_id)).strip_edges()
		if not shown.is_empty() and shown != character_id:
			return shown
	for node in get_tree().get_nodes_in_group("player"):
		if str(node.get("character_id")) == character_id:
			var named := str(node.get("display_name")).strip_edges()
			if not named.is_empty():
				return named
	return "Unknown owner"


func _character(player: Node) -> String:
	if player == null:
		return ""
	var cid := str(player.get("character_id"))
	if Persist != null and int(player.get("owner_peer_id")) > 1:
		var claimed := Persist.character_of_peer(int(player.owner_peer_id))
		if not claimed.is_empty():
			return claimed
	return cid


func _host() -> Node:
	return get_tree().get_first_node_in_group("building_host")


func _deliver_reward_later(peer_id: int) -> void:
	await get_tree().create_timer(0.6).timeout
	var player := _player(peer_id)
	var project := _project()
	if player != null and project != null and project.has_method("reward_if_due"):
		project.reward_if_due(player)


func _project() -> Node:
	return get_tree().get_first_node_in_group("settlement_project")


func _flush_pending() -> void:
	var done: Array = []
	for entity_id in _pending.keys():
		var piece := find_piece(str(entity_id))
		if piece != null:
			piece.apply_spawn(_pending[entity_id])
			done.append(entity_id)
	for entity_id in done:
		_pending.erase(entity_id)


func _fail(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason, "entity_id": ""}
