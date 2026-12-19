extends Node3D

const ConstructionRules = preload("res://game/construction_rules.gd")

signal state_changed

@export var prompt_text := "Settlement project"
@export var max_range := 3.4
@export var entity_id := "industrial_outpost"

const XP_REWARD := 40
const ZONE_CENTER := Vector3(0.0, 0.0, -10.0)
const ZONE_HALF := Vector3(7.0, 4.0, 7.0)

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
	var delta := at - ZONE_CENTER
	return absf(delta.x) <= ZONE_HALF.x and absf(delta.z) <= ZONE_HALF.z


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


func progress_report(pieces: Array) -> Dictionary:
	var local: Array = []
	for piece in pieces:
		if in_zone(piece.position):
			local.append(piece)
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
		if role == "foundation":
			foundations += 1
		elif role == "wall" or role == "doorway":
			walls += 1
		if role == "doorway":
			doorways += 1
		elif role == "door":
			doors += 1
		elif role == "roof":
			roofs += 1
		elif role == "storage":
			storage += 1
		elif def_id == "furnace_install":
			furnace += 1
		elif def_id == "workbench_install":
			workbench += 1
		elif def_id == "fabricator_install":
			fabricator += 1
	var connected := ConstructionRules.foundations_connected(local)
	var checks := {
		"foundations": connected >= 4,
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
		"complete": done == checks.size(),
	}


func try_complete(pieces: Array) -> bool:
	if completed:
		return false
	var report := progress_report(pieces)
	if not bool(report.get("complete", false)):
		return false
	completed = true
	_award_online()
	_apply_visual()
	state_changed.emit()
	if Persist:
		Persist.mark_world_dirty()
	return true


func reward_if_due(player: Node) -> void:
	if not completed or player == null:
		return
	var cid := str(player.get("character_id"))
	if cid.is_empty() or not contributors.has(cid) or rewarded.has(cid):
		return
	if player.has_method("server_add_xp"):
		player.server_add_xp(XP_REWARD)
	rewarded[cid] = true
	if Persist:
		Persist.mark_world_dirty()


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
	var line := status_line(pieces)
	var report := progress_report(pieces)
	var missing: PackedStringArray = []
	var checks: Dictionary = report.get("checks", {})
	for key in ["foundations", "walls", "doorway", "roof", "storage", "furnace", "workbench", "fabricator"]:
		if not bool(checks.get(key, false)):
			missing.append(key)
	if not missing.is_empty() and not completed:
		line += "  still need: " + ", ".join(missing)
	line += "  Deposit materials in the project crate."
	if player.has_method("client_build_message"):
		player.client_build_message.rpc_id(peer_id, line)
	sync_state.rpc_id(peer_id, snapshot_state())


func _award_online() -> void:
	for node in get_tree().get_nodes_in_group("player"):
		reward_if_due(node)


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _apply_visual() -> void:
	var mesh := get_node_or_null("Mesh") as MeshInstance3D
	if mesh == null:
		return
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.28, 0.5, 0.32) if completed else Color(0.46, 0.38, 0.22)
	mesh.material_override = material
	prompt_text = "Industrial Outpost complete" if completed else "Review outpost project"
