extends Node

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

var players := {}
var _cursor := 0
## peer_id -> pending claim {character_id, token} when claim arrives before spawn or vice versa
var _pending_claim := {}


func _ready() -> void:
	$MultiplayerSpawner.spawn_path = NodePath("../../Players")
	$MultiplayerSpawner.spawn_function = _spawn
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


@rpc("any_peer", "reliable", "call_remote")
func request_spawn(character_id: String = "", dev_token: String = "") -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if players.has(peer_id) or peer_id <= 1:
		return
	var cid := character_id.strip_edges()
	var token := dev_token.strip_edges()
	if cid.is_empty():
		cid = "peer_%d" % peer_id
	if token.is_empty():
		token = "dev-token-%d" % peer_id
	var claim: Dictionary = Persist.claim_for_peer_local(peer_id, cid, token)
	if not bool(claim.get("ok", false)):
		print("Spawn refused peer %d: %s" % [peer_id, claim.get("reason", "?")])
		spawn_rejected.rpc_id(peer_id, str(claim.get("reason", "claim_failed")))
		return
	cid = str(claim.get("character_id", cid))
	var markers := get_parent().get_node("SpawnPoints").get_children()
	if markers.is_empty():
		push_error("No spawn points")
		return
	var marker: Node3D = markers[_cursor % markers.size()]
	_cursor += 1
	var origin := marker.global_position
	var blob: Dictionary = Persist.load_character_blob(cid)
	if not blob.is_empty() and blob.has("position"):
		var pos: Dictionary = blob.get("position", {})
		origin = Vector3(float(pos.get("x", origin.x)), float(pos.get("y", origin.y)), float(pos.get("z", origin.z)))
	$MultiplayerSpawner.spawn({
		"id": peer_id,
		"character_id": cid,
		"x": origin.x,
		"y": origin.y,
		"z": origin.z,
		"has_save": not blob.is_empty(),
	})
	print("Spawned peer %d as character %s (save=%s)" % [peer_id, cid, str(not blob.is_empty())])


@rpc("authority", "reliable", "call_remote")
func spawn_rejected(reason: String) -> void:
	push_warning("Spawn rejected: %s" % reason)
	Session.write_report("FAIL spawn %s" % reason)


func _spawn(data: Variant) -> Node:
	var player := PLAYER_SCENE.instantiate()
	var peer_id := int(data["id"])
	var character_id := str(data.get("character_id", "peer_%d" % peer_id))
	player.name = str(peer_id)
	player.owner_peer_id = peer_id
	player.character_id = character_id
	player.position = Vector3(float(data["x"]), float(data["y"]), float(data["z"]))
	player.set_multiplayer_authority(1)
	player._persist_has_save = bool(data.get("has_save", false))
	players[peer_id] = player
	return player


func _on_peer_disconnected(peer_id: int) -> void:
	if not players.has(peer_id):
		Persist.release_peer(peer_id)
		return
	var player: Node = players[peer_id]
	players.erase(peer_id)
	print("Removed peer %d" % peer_id)
	if multiplayer.is_server():
		var cid := Persist.character_of_peer(peer_id)
		if cid != "":
			# Character and world must commit together. A split save can duplicate
			# or lose an item that moved between a bag and shared storage.
			var saved := Persist.commit_related([cid], true)
			if saved != OK:
				Persist.save_peer_now(peer_id)
				Persist.save_world_now(get_tree().current_scene)
		Persist.release_peer(peer_id)
		Economy.clear_peer(peer_id)
		if is_instance_valid(player):
			player.queue_free()
