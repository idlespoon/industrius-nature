extends Node

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")

## A slow computer can freeze for several seconds in the game too, so silence alone drops a client late. While it loads, Session.LOADING_MSEC counts.
const SILENT_MIN_MSEC := 60000
const SILENT_MAX_MSEC := 60000
## Somebody who answered this long without a pause is done loading.
const STEADY_MSEC := 15000
const STEADY_GAP_MSEC := 6000
## A player who comes back after a crash takes over a connection that has been silent this long.
const TAKEOVER_MSEC := 2500
## A client that hears nothing from the server for this long goes back to the menu.
const SERVER_QUIET_SEC := 30.0 # a busy server can halt for 10 to 20 s
const KEEPALIVE_SEC := 0.25
const WARM_MSEC := 8000

var players := {}
var _cursor := 0
## peer_id -> pending claim {character_id, token} when claim arrives before spawn or vice versa
var _pending_claim := {}
var _join_msec := {}
var _heard_msec := {}
## peer_id -> since when it answers without a pause. Nobody in it who has the short limit already.
var _steady_msec := {}
## peer_id -> seconds without an answer, counted like _quiet_sec. ENet itself notices a player who is gone up to twice as late.
var _silent_sec := {}
## Counts timer ticks, so time a frozen client could not listen does not count. Negative before the first one.
var _quiet_sec := -1.0


func _ready() -> void:
	$MultiplayerSpawner.spawn_path = NodePath("../../Players")
	$MultiplayerSpawner.spawn_function = _spawn
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	var timer := Timer.new()
	timer.wait_time = KEEPALIVE_SEC
	timer.autostart = true
	timer.timeout.connect(_send_keepalive)
	add_child(timer)


@rpc("any_peer", "reliable", "call_remote")
func request_spawn(character_id: String = "", dev_token: String = "") -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if players.has(peer_id) or peer_id <= 1:
		return
	if not Session.allow_dev_auth:
		print("Spawn refused peer %d: development identity disabled" % peer_id)
		spawn_rejected.rpc_id(peer_id, "This server requires the playtest join flow.")
		return
	if not _is_this_computer(peer_id):
		# These identities have no secret, so somebody else could take over the owner's character.
		print("Spawn refused peer %d: development identity from another computer" % peer_id)
		spawn_rejected.rpc_id(peer_id, "Use Join a friend in the main menu.")
		return
	if not _allow_join_attempt(peer_id):
		spawn_rejected.rpc_id(peer_id, "Join requests are arriving too quickly.")
		return
	var cid := character_id.strip_edges()
	var token := dev_token.strip_edges()
	if cid.is_empty():
		cid = "peer_%d" % peer_id
	if token.is_empty():
		token = "dev-token-%d" % peer_id
	var claim: Dictionary = Persist.claim_for_peer_local(peer_id, cid, token)
	if _take_over_silent(claim):
		claim = Persist.claim_for_peer_local(peer_id, cid, token)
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
	origin = out_of_walls(_sanitize_spawn_origin(origin, marker.global_position))
	$MultiplayerSpawner.spawn({
		"id": peer_id,
		"character_id": cid,
		"x": origin.x,
		"y": origin.y,
		"z": origin.z,
		"has_save": not blob.is_empty(),
	})
	print("Spawned peer %d as character %s (save=%s)" % [peer_id, cid, str(not blob.is_empty())])
	if Construction:
		Construction.sync_peer(peer_id)
	if Fleet:
		Fleet.welcome(peer_id, not blob.is_empty())


func _is_this_computer(peer_id: int) -> bool:
	var net := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if net == null or net.get_peer(peer_id) == null:
		return net == null
	return is_loopback(net.get_peer(peer_id).get_remote_address())


static func is_loopback(address: String) -> bool:
	return Session.is_loopback(address)


@rpc("any_peer", "reliable", "call_remote")
func request_join(protocol: int, display_name: String, credential: String, discriminator: String = "") -> void:
	if not multiplayer.is_server():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if players.has(peer_id) or peer_id <= 1:
		return
	if not _allow_join_attempt(peer_id):
		join_rejected.rpc_id(peer_id, "Join requests are arriving too quickly.")
		return
	if protocol != BuildInfo.PROTOCOL:
		print("Join refused peer %d: version mismatch client_protocol=%d server_protocol=%d" % [peer_id, protocol, BuildInfo.PROTOCOL])
		join_rejected.rpc_id(peer_id, "This server requires build protocol %d. Your client sent protocol %d." % [BuildInfo.PROTOCOL, protocol])
		_drop_peer_soon(peer_id)
		return
	var split := Session.split_public_name(display_name)
	var username := str(split.get("username", display_name))
	var tag := discriminator.strip_edges()
	if tag.is_empty():
		tag = str(split.get("discriminator", ""))
	var name_problem := Session.validate_display_name(username)
	if not name_problem.is_empty():
		join_rejected.rpc_id(peer_id, name_problem)
		return
	var tag_problem := Session.validate_discriminator(tag, true)
	if not tag_problem.is_empty():
		join_rejected.rpc_id(peer_id, tag_problem)
		return
	var credential_problem := Session.validate_credential(credential)
	if not credential_problem.is_empty():
		join_rejected.rpc_id(peer_id, credential_problem)
		return
	var claim: Dictionary = Persist.claim_playtest(peer_id, username, credential, tag)
	if _take_over_silent(claim):
		claim = Persist.claim_playtest(peer_id, username, credential, tag)
	if not bool(claim.get("ok", false)):
		print("Join refused peer %d: %s" % [peer_id, claim.get("reason", "?")])
		join_rejected.rpc_id(peer_id, _join_reason(str(claim.get("reason", "claim_failed"))))
		return
	var issued := str(claim.get("credential", ""))
	join_accepted.rpc_id(peer_id, str(claim.get("character_id", "")), issued, str(claim.get("public_name", "")))
	_spawn_claimed(peer_id, str(claim.get("character_id", "")))


@rpc("authority", "reliable", "call_remote")
func join_accepted(character_id: String, credential: String, public_name: String = "") -> void:
	Session.character_id = character_id
	if not credential.is_empty():
		Session.credential = credential
	if not public_name.strip_edges().is_empty():
		var split := Session.split_public_name(public_name)
		Session.display_name = str(split.get("username", Session.display_name))
		Session.discriminator = str(split.get("discriminator", Session.discriminator))
	Session.save_client_settings()
	Session.save_identity()
	Session.join_accepted.emit(character_id)


@rpc("authority", "reliable", "call_remote")
func join_rejected(reason: String) -> void:
	Session.last_fail_reason = reason
	Session.refused_reason = reason
	Session.join_rejected.emit(reason)
	Session.client_failed.emit(reason)
	if Session.report_path.is_empty():
		# Not in the middle of reading what the server sent.
		Session.lose_connection.call_deferred(reason)
	else:
		Session.write_report("FAIL join %s" % reason)
		get_tree().quit(1)


@rpc("authority", "reliable", "call_remote")
func spawn_rejected(reason: String) -> void:
	push_warning("Spawn rejected: %s" % reason)
	Session.write_report("FAIL spawn %s" % reason)
	Session.client_failed.emit(reason)


func _drop_peer_soon(peer_id: int) -> void:
	await get_tree().create_timer(0.35).timeout
	if multiplayer.multiplayer_peer != null and multiplayer.get_peers().has(peer_id):
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)


func _allow_join_attempt(peer_id: int) -> bool:
	var now := Time.get_ticks_msec()
	var previous := int(_join_msec.get(peer_id, 0))
	if previous > 0 and now - previous < 500:
		return false
	_join_msec[peer_id] = now
	return true


func _join_reason(reason: String) -> String:
	match reason:
		"character_online":
			return "That character is already connected."
		"bad_credential":
			return "Saved character credential was rejected. Use New character to start again."
		"bad_name":
			return "Character name was rejected."
		"character_taken":
			return "Could not allocate a character name. Try a different name."
		"name_taken":
			return "That username and number are already reserved."
		"bad_tag":
			return "Player number must be 4 digits."
		"already_claimed":
			return "This connection already claimed a character."
		_:
			return "Join rejected: %s" % reason


func _spawn_claimed(peer_id: int, cid: String) -> void:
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
	origin = out_of_walls(_sanitize_spawn_origin(origin, marker.global_position))
	$MultiplayerSpawner.spawn({
		"id": peer_id,
		"character_id": cid,
		"x": origin.x,
		"y": origin.y,
		"z": origin.z,
		"has_save": not blob.is_empty(),
	})
	print("Spawned peer %d as character %s (save=%s)" % [peer_id, cid, str(not blob.is_empty())])
	if Construction:
		Construction.sync_peer(peer_id)
	if Fleet:
		Fleet.welcome(peer_id, not blob.is_empty())


## Entering a world blocks this computer for a moment, which leaves both ends thinking the network is
## seconds slow. A quick exchange right after brings that estimate down, so lost messages are resent fast.
func warm_link() -> void:
	var stop := Time.get_ticks_msec() + WARM_MSEC
	while is_inside_tree() and Time.get_ticks_msec() < stop:
		var peer := multiplayer.multiplayer_peer
		if peer == null or multiplayer.is_server() or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
			return
		warm.rpc_id(1)
		await get_tree().create_timer(0.04).timeout


@rpc("any_peer", "reliable", "call_remote")
func warm() -> void:
	if multiplayer.is_server():
		warmed.rpc_id(multiplayer.get_remote_sender_id())


@rpc("authority", "reliable", "call_remote")
func warmed() -> void:
	pass


## Falls back to a spawn marker when a saved position is outside the active world bounds
## (e.g. old test_range coordinates after switching to industrial_frontier). Does not delete saves.
func _sanitize_spawn_origin(saved: Vector3, fallback: Vector3) -> Vector3:
	var max_xz := 55.0
	var bounds: Variant = get_parent().get("play_bounds") if get_parent() != null else null
	if bounds is AABB:
		if bounds.has_point(saved):
			return saved
		print("Spawn sanitized to marker (saved was %.1f,%.1f,%.1f)" % [saved.x, saved.y, saved.z])
		return fallback
	var invalid := (
		saved.y < -2.0
		or saved.y > 40.0
		or absf(saved.x) > max_xz
		or absf(saved.z) > max_xz
		or saved.distance_to(fallback) > 90.0
	)
	if invalid:
		print("Spawn sanitized to marker (saved was %.1f,%.1f,%.1f)" % [saved.x, saved.y, saved.z])
		return fallback
	return saved


## Worlds change between versions. Whoever left the game where a building or a rock stands now comes back on open
## ground beside it.
func out_of_walls(at: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state if is_inside_tree() else null
	if space == null or _fits(space, at):
		return at
	for ring in 14:
		for i in 12:
			var spot := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 12.0) * (ring + 1) * 1.5
			var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 3.0, spot + Vector3.DOWN * 8.0, 1))
			if ground.is_empty() or ground.normal.y < 0.75:
				continue
			spot.y = ground.position.y + 0.1
			if _fits(space, spot) and _fits(space, spot + Vector3.UP * 0.4):
				print("Spawn moved out of a wall from %s to %s" % [at, spot])
				return spot
	return at


func _fits(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = CapsuleShape3D.new()
	query.shape.radius = 0.25
	query.shape.height = 1.3
	query.collision_mask = 1
	query.transform.origin = at + Vector3(0, 0.95, 0)
	return space.intersect_shape(query, 1).is_empty()


func _spawn(data: Variant) -> Node:
	var player := PLAYER_SCENE.instantiate()
	var peer_id := int(data["id"])
	var character_id := str(data.get("character_id", "peer_%d" % peer_id))
	player.name = str(peer_id)
	player.owner_peer_id = peer_id
	player.character_id = character_id
	if Persist and Persist.has_method("display_name_for_character"):
		player.display_name = str(Persist.display_name_for_character(character_id))
	else:
		player.display_name = character_id
	player.position = Vector3(float(data["x"]), float(data["y"]), float(data["z"]))
	player.set_multiplayer_authority(1)
	player._persist_has_save = bool(data.get("has_save", false))
	players[peer_id] = player
	_heard_msec[peer_id] = Time.get_ticks_msec()
	_steady_msec[peer_id] = _heard_msec[peer_id]
	return player


## ENet only notices silence when it resends an unanswered reliable packet, and it resends less and
## less often. Regular small ones keep that check on time, because position updates are unreliable.
func _send_keepalive() -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if not multiplayer.is_server():
		if _quiet_sec >= 0.0:
			_quiet_sec += KEEPALIVE_SEC
			if _quiet_sec > SERVER_QUIET_SEC:
				_quiet_sec = -1.0
				Session.lose_connection("The server stopped answering.")
		return
	var connected := multiplayer.get_peers()
	for peer_id: int in players:
		if connected.has(peer_id):
			keepalive.rpc_id(peer_id)
			alive.rpc_id(peer_id)
			_silent_sec[peer_id] = float(_silent_sec.get(peer_id, 0.0)) + KEEPALIVE_SEC
	for peer_id: int in _silent_sec.keys():
		if float(_silent_sec[peer_id]) * 1000.0 > (Session.LOADING_MSEC if _steady_msec.has(peer_id) else SILENT_MAX_MSEC):
			print("Peer %d has not answered for %d s." % [peer_id, roundi(_silent_sec[peer_id])])
			_let_go(peer_id)


@rpc("authority", "reliable", "call_remote")
func keepalive() -> void:
	_quiet_sec = 0.0
	still_here.rpc_id(1)


## A lost reliable packet can hold back the ones after it for many seconds on a busy computer. These
## get through meanwhile, so a client does not give up on a server that is still there.
@rpc("authority", "unreliable", "call_remote")
func alive() -> void:
	if _quiet_sec >= 0.0:
		_quiet_sec = 0.0


@rpc("any_peer", "unreliable", "call_remote")
func still_here() -> void:
	if multiplayer.is_server():
		var peer_id := multiplayer.get_remote_sender_id()
		var now := Time.get_ticks_msec()
		if _steady_msec.has(peer_id):
			if now - int(_heard_msec.get(peer_id, 0)) > STEADY_GAP_MSEC:
				_steady_msec[peer_id] = now
			elif now - int(_steady_msec[peer_id]) > STEADY_MSEC:
				_steady_msec.erase(peer_id)
				_limit_silence(peer_id)
		_heard_msec[peer_id] = now
		_silent_sec[peer_id] = 0.0


## Frees a character whose own player is asking for it back while the old connection says nothing.
func _take_over_silent(claim: Dictionary) -> bool:
	if str(claim.get("reason", "")) != "character_online" or not bool(claim.get("owner", false)):
		return false
	var old_peer := Persist.peer_of_character(str(claim.get("character_id", "")))
	if not players.has(old_peer) or Time.get_ticks_msec() - int(_heard_msec.get(old_peer, 0)) < TAKEOVER_MSEC:
		return false
	print("Peer %d went silent. Its player is back." % old_peer)
	_let_go(old_peer)
	return true


func _let_go(peer_id: int) -> void:
	_on_peer_disconnected(peer_id)
	if multiplayer.get_peers().has(peer_id):
		# The multiplayer object, not the raw peer: otherwise the old peer stays on its list for good.
		(multiplayer as SceneMultiplayer).disconnect_peer(peer_id)


## Applied after the world has loaded, because loading can block a client for longer.
func _limit_silence(peer_id: int) -> void:
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet == null or not multiplayer.is_server():
		return
	var packet_peer := enet.get_peer(peer_id)
	if packet_peer:
		packet_peer.set_timeout(32, SILENT_MIN_MSEC, SILENT_MAX_MSEC)


func _on_peer_disconnected(peer_id: int) -> void:
	_heard_msec.erase(peer_id)
	_steady_msec.erase(peer_id)
	_silent_sec.erase(peer_id)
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
