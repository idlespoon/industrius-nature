extends Node3D

const ConstructionRules = preload("res://game/construction_rules.gd")

signal state_changed

@export var prompt_text := "Settlement project"
@export var max_range := 3.4
@export var entity_id := "industrial_outpost"
## Area, in world coordinates, whose buildings count towards the project.
@export var zone_center := Vector3(0.0, 0.0, -10.0)
@export var zone_half := Vector3(14.0, 6.0, 16.0)

const XP_REWARD := 40

var completed := false
var contributors := {} # character_id -> true
var rewarded := {} # character_id -> true
var _open_peers := {}


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("settlement_project")
	_apply_visual()


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 0.8, 0.0)


func in_zone(at: Vector3) -> bool:
	var delta := at - zone_center
	return absf(delta.x) <= zone_half.x and absf(delta.z) <= zone_half.z


func snapshot_state() -> Dictionary:
	return {
		"entity_id": entity_id,
		"completed": completed,
		"contributors": contributors.duplicate(true),
		"rewarded": rewarded.duplicate(true),
	}


func apply_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	completed = bool(data.get("completed", false))
	contributors = (data.get("contributors", {}) as Dictionary).duplicate(true)
	rewarded = (data.get("rewarded", {}) as Dictionary).duplicate(true)
	_apply_visual()
	state_changed.emit()


func note_contributor(character_id: String) -> void:
	if character_id.is_empty():
		return
	contributors[character_id] = true
	if completed:
		for node in get_tree().get_nodes_in_group("player"):
			if str(node.get("character_id")) == character_id:
				offer_reward(node)


func progress_report(pieces: Array) -> Dictionary:
	var local: Array = []
	for piece in pieces:
		if in_zone(_piece_position(piece)):
			local.append(_normalized_piece(piece))
	var foundations := 0
	var walls := 0
	var doorways := 0
	var doors := 0
	var roofs := 0
	var storage := 0
	var furnace := 0
	var workbench := 0
	var fabricator := 0
	for piece in local:
		var role := str(piece.get("role", ""))
		var def_id := str(piece.get("def_id", ""))
		if role == "foundation" or def_id.ends_with("_foundation"):
			foundations += 1
		elif role == "wall" or role == "doorway":
			walls += 1
		if role == "doorway" or def_id == "doorway_frame":
			doorways += 1
		elif role == "door" or def_id.ends_with("_door"):
			doors += 1
		elif role == "roof":
			roofs += 1
		elif role == "storage" or def_id in ["storage_crate", "storage_container"]:
			storage += 1
		elif def_id == "furnace_install":
			furnace += 1
		elif def_id == "workbench_install":
			workbench += 1
		elif def_id == "fabricator_install":
			fabricator += 1
	var connected := ConstructionRules.foundations_connected(local)
	if foundations > 0 and connected == 0:
		connected = foundations
	var checks := {
		"foundations": foundations >= 4 and connected >= 4,
		"walls": walls >= 4,
		"doorway": doorways >= 1 and doors >= 1,
		"roof": roofs >= 1,
		"storage": storage >= 1,
		"furnace": furnace >= 1,
		"workbench": workbench >= 1,
		"fabricator": fabricator >= 1,
	}
	var done := 0
	for key in checks.keys():
		if bool(checks[key]):
			done += 1
	return {
		"checks": checks,
		"done": done,
		"total": checks.size(),
		"connected_foundations": connected,
		"foundation_count": foundations,
		"doorway_count": doorways,
		"door_count": doors,
		"storage_count": storage,
		"complete": done == checks.size(),
	}


func stores_ready() -> bool:
	var counts := crate_counts()
	if QuestRegistry == null:
		return false
	for need in QuestRegistry.store_needs():
		if int(counts.get(str(need.get("def_id", "")), 0)) < int(need.get("qty", 1)):
			return false
	return true


func crate_counts() -> Dictionary:
	var counts := {}
	var crate := _project_crate()
	if crate == null or crate.get("inventory") == null or QuestRegistry == null:
		return counts
	for need in QuestRegistry.store_needs():
		var def_id := str(need.get("def_id", ""))
		counts[def_id] = int(crate.inventory.count_def(def_id))
	return counts


func try_complete(pieces: Array, finisher: Node = null) -> bool:
	if completed:
		if finisher != null:
			offer_reward(finisher)
		return false
	var report := progress_report(pieces)
	if not bool(report.get("complete", false)) or not stores_ready():
		return false
	completed = true
	if finisher != null:
		note_contributor(str(finisher.get("character_id")))
	_offer_online()
	if finisher != null:
		offer_reward(finisher)
	_apply_visual()
	state_changed.emit()
	if Persist:
		Persist.mark_world_dirty()
	return true


func reward_if_due(player: Node) -> void:
	offer_reward(player)


func offer_reward(player: Node) -> void:
	if not completed or player == null:
		return
	var cid := str(player.get("character_id"))
	if cid.is_empty() or rewarded.has(cid) or not _is_contributor(cid):
		return
	_show_reward(player)


func claim_reward(player: Node) -> bool:
	if not completed or player == null:
		return false
	var cid := str(player.get("character_id"))
	if cid.is_empty() or not _is_contributor(cid):
		if player.has_method("server_push_stats"):
			player.server_push_stats()
		return false
	if rewarded.has(cid):
		if player.has_method("server_push_stats"):
			player.server_push_stats()
		return false
	if player.has_method("server_add_xp"):
		player.server_add_xp(XP_REWARD)
	elif player.has_method("server_push_stats"):
		player.server_push_stats()
	rewarded[cid] = true
	if Persist:
		Persist.mark_world_dirty()
	broadcast()
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	_open_for(multiplayer.get_remote_sender_id())


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1 or not can_reach(from_position):
		return false
	_open_for(peer_id)
	return true


@rpc("authority", "reliable", "call_local")
func sync_state(data: Dictionary) -> void:
	apply_state(data)


func broadcast() -> void:
	var data := snapshot_state()
	if multiplayer.multiplayer_peer != null and multiplayer.is_server():
		sync_state.rpc(data)
	_apply_visual()


func _piece_position(piece: Variant) -> Vector3:
	if piece is Dictionary:
		return piece.get("position", Vector3.ZERO)
	if piece is Node3D:
		return (piece as Node3D).global_position
	return Vector3.ZERO


func _normalized_piece(piece: Variant) -> Dictionary:
	if piece is Dictionary:
		var record: Dictionary = (piece as Dictionary).duplicate(true)
		var def_id := str(record.get("def_id", ""))
		if str(record.get("role", "")).is_empty() and BuildingRegistry:
			record["role"] = str(BuildingRegistry.get_def(def_id).get("role", ""))
		if not record.has("position"):
			record["position"] = Vector3.ZERO
		return record
	if piece is Node and piece.has_method("piece_record"):
		return piece.piece_record()
	return {}


func status_line(pieces: Array) -> String:
	if completed:
		return "Settlement: Industrial Outpost established"
	var report := progress_report(pieces)
	return "Outpost %d/%d  foundations %d/4" % [int(report.done), int(report.total), int(report.connected_foundations)]


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	var pieces: Array = Construction.piece_records() if Construction else []
	if try_complete(pieces, player):
		broadcast()
	reward_if_due(player)
	var line := status_line(pieces)
	var report := progress_report(pieces)
	var missing: PackedStringArray = []
	var checks: Dictionary = report.get("checks", {})
	for key in ["foundations", "walls", "doorway", "roof", "storage", "furnace", "workbench", "fabricator"]:
		if not bool(checks.get(key, false)):
			missing.append(key)
	if not stores_ready():
		missing.append("chest supplies")
	if not missing.is_empty() and not completed:
		line += "  still need: " + ", ".join(missing)
	elif completed:
		line = "Industrial Outpost complete. Reward: %d XP." % XP_REWARD
	else:
		line += "  Press {quests} for the quest list and the chest supply counts."
	if player.has_method("client_build_message"):
		if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and peer_id != multiplayer.get_unique_id():
			player.client_build_message.rpc_id(peer_id, line)
		else:
			player.client_build_message(line)
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		sync_state.rpc_id(peer_id, snapshot_state())


func _award_online() -> void:
	_offer_online()


func _offer_online() -> void:
	for node in get_tree().get_nodes_in_group("player"):
		offer_reward(node)


func _is_contributor(character_id: String) -> bool:
	if contributors.has(character_id):
		return true
	var mine := _contributor_key(character_id)
	if mine.is_empty():
		return false
	for other in contributors.keys():
		if _contributor_key(str(other)) == mine:
			return true
	return false


func _contributor_key(character_id: String) -> String:
	if Persist != null and bool(Persist.get("_booted")) and Persist.has_method("display_name_for_character") and Session != null:
		var shown := str(Persist.display_name_for_character(character_id))
		var username := str(Session.split_public_name(shown).get("username", "")).strip_edges()
		if not username.is_empty() and shown != character_id:
			return username
	var cut := character_id.rfind("_")
	if cut > 0 and character_id.substr(cut + 1).length() == 6:
		return character_id.substr(0, cut)
	return character_id


@rpc("any_peer", "reliable", "call_remote")
func request_reward() -> void:
	if not multiplayer.is_server():
		return
	var player := _player_for(multiplayer.get_remote_sender_id())
	if player == null:
		return
	var pieces: Array = Construction.piece_records() if Construction else []
	if try_complete(pieces, player):
		broadcast()
	offer_reward(player)


@rpc("any_peer", "reliable", "call_remote")
func request_claim() -> void:
	if not multiplayer.is_server():
		return
	var player := _player_for(multiplayer.get_remote_sender_id())
	if player == null:
		return
	claim_reward(player)


func apply_claim_for_test(player: Node) -> bool:
	return claim_reward(player)


func _project_crate() -> Node:
	var parent := get_parent()
	if parent != null:
		var crate := parent.get_node_or_null("ProjectCrate")
		if crate != null:
			return crate
	if get_tree() != null and get_tree().current_scene != null:
		return get_tree().current_scene.get_node_or_null("Settlement/ProjectCrate")
	return null


func _show_reward(player: Node) -> void:
	if player == null or not player.has_method("client_quest_reward"):
		return
	var peer_id := int(player.get("owner_peer_id"))
	var peer := multiplayer.multiplayer_peer if multiplayer != null else null
	if peer == null or peer is OfflineMultiplayerPeer or peer_id <= 1 or peer_id == multiplayer.get_unique_id():
		player.client_quest_reward(XP_REWARD)
		return
	player.client_quest_reward.rpc_id(peer_id, XP_REWARD)


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _apply_visual() -> void:
	var mesh := get_node_or_null("Mesh") as MeshInstance3D
	if mesh:
		mesh.visible = false
	var WorldModels = load("res://game/world_models.gd")
	WorldModels.show_fitted(self, "res://art/props/survival/signpost.glb", Vector3(0.7, 1.7, 0.18))
	prompt_text = "Industrial Outpost complete" if completed else "Review outpost quest"
