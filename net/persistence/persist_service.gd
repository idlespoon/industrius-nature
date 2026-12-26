extends Node

## Server-side persistence orchestrator (autoload: Persist).
## Dev identity: --character + --dev-token. Not production authentication.

const PersistStoreScript = preload("res://net/persistence/persist_store.gd")
const JsonPersistStoreScript = preload("res://net/persistence/json_persist_store.gd")

signal character_loaded(character_id: String, peer_id: int)
signal save_completed(ok: bool, detail: String)

var enabled := true
var autosave_sec := 30.0
var persist_dir := ""

var _store: RefCounted
var _peer_character := {} # peer_id -> character_id
var _character_peer := {} # character_id -> peer_id
var _dirty_characters := {} # character_id -> true
var _world_dirty := false
var _autosave_left := 30.0
var _booted := false


func _ready() -> void:
	if not enabled:
		return
	# Persist is server-only; clients keep the autoload inert.
	set_process(false)


func configure_from_session() -> void:
	persist_dir = Session.persist_dir
	autosave_sec = Session.autosave_sec
	_autosave_left = autosave_sec


func boot_server() -> Error:
	if not multiplayer.is_server():
		return ERR_UNAVAILABLE
	configure_from_session()
	if persist_dir.is_empty():
		if Session.inv_probe:
			# Ephemeral store so inventory probes are not polluted by playtest saves.
			persist_dir = OS.get_cache_dir().path_join("industrius_nature_inv_probe_%d" % Time.get_ticks_msec())
		else:
			persist_dir = OS.get_user_data_dir().path_join("industrius_nature/persist")
	_store = JsonPersistStoreScript.new()
	_store.in_background = true
	var err: Error = _store.open(persist_dir)
	if err != OK:
		push_error("Persist: failed to open store at %s (%s)" % [persist_dir, error_string(err)])
		return err
	var meta: Dictionary = _store.get_document("meta", "world")
	if meta.is_empty():
		_store.put_document("meta", "world", {
			"schema_version": PersistStoreScript.SCHEMA_VERSION,
			"world_id": _active_world_id(),
			"created_unix": Time.get_unix_time_from_system(),
		})
	set_process(true)
	_booted = true
	print("Persist: store ready at %s" % persist_dir)
	return OK


func shutdown_server() -> void:
	if not _booted:
		return
	save_all(true)
	print("Persist: shutdown saved characters and world")
	if _store:
		_store.close()
	_store = null
	_booted = false
	set_process(false)


func _process(delta: float) -> void:
	if not _booted or not multiplayer.is_server():
		return
	_autosave_left -= delta
	if _autosave_left <= 0.0:
		_autosave_left = autosave_sec
		if not _dirty_characters.is_empty() or _world_dirty:
			save_all(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:
		if not _booted or not is_inside_tree():
			return
		if multiplayer == null or multiplayer.multiplayer_peer == null:
			return
		if multiplayer.is_server():
			shutdown_server()


func character_of_peer(peer_id: int) -> String:
	return str(_peer_character.get(peer_id, ""))


func display_name_for_character(character_id: String) -> String:
	var fingerprint := _fingerprint_owns_character(character_id)
	if fingerprint.is_empty() or _store == null:
		return character_id
	var account: Dictionary = _store.get_document("accounts", fingerprint)
	var username := str(account.get("username", "")).strip_edges()
	var tag := str(account.get("discriminator", "")).strip_edges()
	if username.is_empty():
		var split := Session.split_public_name(str(account.get("display_name", "")))
		username = str(split.get("username", "")).strip_edges()
		if tag.is_empty():
			tag = str(split.get("discriminator", "")).strip_edges()
	var shown := Session.public_name(username, tag)
	if shown.begins_with("peer_"):
		shown = ""
	if not shown.is_empty():
		return shown
	if character_id.begins_with("peer_"):
		return ""
	return character_id


func _ensure_account_identity(account: Dictionary, fingerprint: String, character_id: String) -> void:
	var username := str(account.get("username", "")).strip_edges()
	var tag := str(account.get("discriminator", "")).strip_edges()
	if username.is_empty():
		var split := Session.split_public_name(str(account.get("display_name", "")))
		username = str(split.get("username", "")).strip_edges()
		if tag.is_empty():
			tag = str(split.get("discriminator", "")).strip_edges()
	if username.is_empty():
		username = character_id
	if tag.length() != 4 or not _reservation_owner(username, tag).is_empty() and _reservation_owner(username, tag) != character_id:
		tag = _assign_discriminator(username)
	account["username"] = username
	account["discriminator"] = tag
	account["display_name"] = Session.public_name(username, tag)
	_store.put_document("accounts", fingerprint, account)


func _reservation_owner(username: String, tag: String) -> String:
	if _store == null or username.is_empty() or tag.length() != 4:
		return ""
	for account_id in _store.list_ids("accounts"):
		var account: Dictionary = _store.get_document("accounts", str(account_id))
		var saved_name := str(account.get("username", "")).strip_edges()
		if saved_name.is_empty():
			saved_name = str(Session.split_public_name(str(account.get("display_name", ""))).get("username", "")).strip_edges()
		var saved_tag := str(account.get("discriminator", "")).strip_edges()
		if saved_tag.is_empty():
			saved_tag = str(Session.split_public_name(str(account.get("display_name", ""))).get("discriminator", "")).strip_edges()
		if saved_name == username and saved_tag == tag:
			return str(account.get("character_id", ""))
	return ""


func _assign_discriminator(username: String) -> String:
	var crypto := Crypto.new()
	for _attempt in 40:
		var tag := "%04d" % (crypto.generate_random_bytes(2).decode_u16(0) % 10000)
		if _reservation_owner(username, tag).is_empty():
			return tag
	for number in 10000:
		var tag := "%04d" % number
		if _reservation_owner(username, tag).is_empty():
			return tag
	return ""


func peer_of_character(character_id: String) -> int:
	return int(_character_peer.get(character_id, 0))


func is_character_online(character_id: String) -> bool:
	return _character_peer.has(character_id)


## Dev-only claim. Token proves ownership of an existing character binding.
@rpc("any_peer", "reliable", "call_remote")
func claim_character(character_id: String, dev_token: String) -> void:
	if not multiplayer.is_server() or not _booted:
		return
	if not Session.allow_dev_auth:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var result := _claim_for_peer(peer_id, character_id, dev_token)
	claim_result.rpc_id(peer_id, result.ok, result.reason, result.character_id)


@rpc("authority", "reliable", "call_remote")
func claim_result(ok: bool, reason: String, character_id: String) -> void:
	# Clients may listen later; Session can store last claim.
	Session.last_claim_ok = ok
	Session.last_claim_reason = reason
	Session.last_claim_character = character_id


func claim_for_peer_local(peer_id: int, character_id: String, dev_token: String) -> Dictionary:
	return _claim_for_peer(peer_id, character_id, dev_token)


func claim_playtest(peer_id: int, display_name: String, credential: String, discriminator: String = "") -> Dictionary:
	if peer_id <= 1:
		return {"ok": false, "reason": "bad_peer", "character_id": "", "credential": "", "public_name": ""}
	if _peer_character.has(peer_id):
		return {"ok": false, "reason": "already_claimed", "character_id": str(_peer_character[peer_id]), "credential": "", "public_name": ""}
	var token := credential.strip_edges()
	if not token.is_empty() and not Session.validate_credential(token).is_empty():
		return {"ok": false, "reason": "bad_credential", "character_id": "", "credential": "", "public_name": ""}
	var split := Session.split_public_name(display_name)
	var username := str(split.get("username", "")).strip_edges()
	var tag := discriminator.strip_edges()
	if tag.is_empty():
		tag = str(split.get("discriminator", "")).strip_edges()
	if not token.is_empty():
		var fingerprint := _token_fingerprint(token)
		var account: Dictionary = _store.get_document("accounts", fingerprint)
		if account.is_empty():
			return {"ok": false, "reason": "bad_credential", "character_id": "", "credential": "", "public_name": ""}
		var owned := str(account.get("character_id", ""))
		if owned.is_empty():
			return {"ok": false, "reason": "bad_credential", "character_id": "", "credential": "", "public_name": ""}
		if _character_peer.has(owned):
			return {"ok": false, "reason": "character_online", "owner": true, "character_id": owned, "credential": "", "public_name": ""}
		_ensure_account_identity(account, fingerprint, owned)
		_peer_character[peer_id] = owned
		_character_peer[owned] = peer_id
		return {"ok": true, "reason": "ok", "character_id": owned, "credential": "", "public_name": display_name_for_character(owned)}
	if not Session.validate_display_name(username).is_empty():
		return {"ok": false, "reason": "bad_name", "character_id": "", "credential": "", "public_name": ""}
	if not Session.validate_discriminator(tag, true).is_empty():
		return {"ok": false, "reason": "bad_tag", "character_id": "", "credential": "", "public_name": ""}
	if tag.is_empty():
		tag = _assign_discriminator(username)
		if tag.is_empty():
			return {"ok": false, "reason": "name_taken", "character_id": "", "credential": "", "public_name": ""}
	elif not _reservation_owner(username, tag).is_empty():
		return {"ok": false, "reason": "name_taken", "character_id": "", "credential": "", "public_name": ""}
	var base := _sanitize_id(username)
	if base.is_empty():
		return {"ok": false, "reason": "bad_name", "character_id": "", "credential": "", "public_name": ""}
	var cid := base
	var guard := 0
	while (not _store.get_document("characters", cid).is_empty() or _character_peer.has(cid) or not _fingerprint_owns_character(cid).is_empty()) and guard < 8:
		cid = "%s_%s" % [base.substr(0, 24), _random_suffix()]
		guard += 1
	if not _store.get_document("characters", cid).is_empty() or _character_peer.has(cid) or not _fingerprint_owns_character(cid).is_empty():
		return {"ok": false, "reason": "character_taken", "character_id": "", "credential": "", "public_name": ""}
	var issued := _random_credential()
	var issued_print := _token_fingerprint(issued)
	var shown := Session.public_name(username, tag)
	_store.put_document("accounts", issued_print, {
		"character_id": cid,
		"username": username,
		"discriminator": tag,
		"display_name": shown,
		"created_unix": Time.get_unix_time_from_system(),
		"dev_auth": false,
	})
	_peer_character[peer_id] = cid
	_character_peer[cid] = peer_id
	return {"ok": true, "reason": "ok", "character_id": cid, "credential": issued, "public_name": shown}


func _random_credential() -> String:
	var crypto := Crypto.new()
	return crypto.generate_random_bytes(16).hex_encode()


func _random_suffix() -> String:
	var crypto := Crypto.new()
	return crypto.generate_random_bytes(3).hex_encode()


func _claim_for_peer(peer_id: int, character_id: String, dev_token: String) -> Dictionary:
	var cid := _sanitize_id(character_id)
	var token := dev_token.strip_edges()
	if peer_id <= 1:
		return {"ok": false, "reason": "bad_peer", "character_id": ""}
	if cid.is_empty() or token.is_empty():
		return {"ok": false, "reason": "missing_identity", "character_id": ""}
	if _peer_character.has(peer_id):
		return {"ok": false, "reason": "already_claimed", "character_id": str(_peer_character[peer_id])}
	if _character_peer.has(cid):
		var bound: Dictionary = _store.get_document("accounts", _token_fingerprint(token))
		return {"ok": false, "reason": "character_online", "owner": str(bound.get("character_id", "")) == cid, "character_id": cid}
	var fingerprint := _token_fingerprint(token)
	var account: Dictionary = _store.get_document("accounts", fingerprint)
	if account.is_empty():
		# New binding: character must not already belong to another token.
		if not _store.get_document("characters", cid).is_empty():
			return {"ok": false, "reason": "character_taken", "character_id": cid}
		if _fingerprint_owns_character(cid) != "":
			return {"ok": false, "reason": "character_taken", "character_id": cid}
		_store.put_document("accounts", fingerprint, {
			"character_id": cid,
			"created_unix": Time.get_unix_time_from_system(),
			"dev_auth": true,
		})
	else:
		if str(account.get("character_id", "")) != cid:
			return {"ok": false, "reason": "token_mismatch", "character_id": ""}
	_peer_character[peer_id] = cid
	_character_peer[cid] = peer_id
	return {"ok": true, "reason": "ok", "character_id": cid}


func release_peer(peer_id: int) -> void:
	var cid := character_of_peer(peer_id)
	if cid.is_empty():
		return
	_peer_character.erase(peer_id)
	_character_peer.erase(cid)


func mark_character_dirty(character_id: String) -> void:
	if character_id.is_empty():
		return
	_dirty_characters[character_id] = true


func mark_peer_dirty(peer_id: int) -> void:
	mark_character_dirty(character_of_peer(peer_id))


func mark_world_dirty() -> void:
	_world_dirty = true


func load_character_blob(character_id: String) -> Dictionary:
	if _store == null:
		return {}
	return _store.get_document("characters", character_id)


func character_exists(character_id: String) -> bool:
	return not load_character_blob(character_id).is_empty()


func apply_player_from_blob(player: Node, blob: Dictionary) -> void:
	if player == null or blob.is_empty():
		return
	if player.has_method("apply_persist_blob"):
		player.apply_persist_blob(blob)


func capture_player_blob(player: Node) -> Dictionary:
	if player == null:
		return {}
	if player.has_method("to_persist_blob"):
		return player.to_persist_blob()
	return {}


func save_character_now(character_id: String, player: Node = null) -> Error:
	if not _booted or character_id.is_empty():
		return ERR_UNCONFIGURED
	var node := player
	if node == null:
		var peer_id := peer_of_character(character_id)
		if peer_id > 1:
			node = _player_node(peer_id)
	var blob := capture_player_blob(node) if node else load_character_blob(character_id)
	if blob.is_empty():
		return ERR_DOES_NOT_EXIST
	blob["character_id"] = character_id
	blob["updated_unix"] = Time.get_unix_time_from_system()
	var err: Error = _store.put_document("characters", character_id, blob)
	if err == OK:
		_dirty_characters.erase(character_id)
	return err


func save_peer_now(peer_id: int) -> Error:
	return save_character_now(character_of_peer(peer_id), _player_node(peer_id))


func load_world_into_scene(scene_root: Node) -> void:
	if not _booted or scene_root == null:
		return
	var state: Dictionary = _store.get_document("world", "state")
	if state.is_empty():
		return
	# Ships first: their cargo holds and the decks people built on must exist before what is in them.
	if Fleet and Fleet.active:
		Fleet.wilds.restore(state.get("wilds"))
		Fleet.restore(state.get("ships", []))
		Fleet.homes.restore(state.get("homes", []))
		Fleet.structures.restore(state.get("structures", []))
	if Construction:
		Construction.restore(state.get("buildings", []), state.get("settlement", {}))
	Vehicles.restore(state.get("vehicles", []))
	Journal.company.restore(state.get("crews", {}))
	Journal.homestead.restore(state.get("crops", {}))
	Vehicles.owned = state.get("garage", {})
	Vehicles.workshop.tunes = state.get("garage_tunes", {})
	# Storages
	var storages: Dictionary = state.get("storages", {})
	for node in scene_root.get_tree().get_nodes_in_group("storage_container"):
		var eid := _entity_id_for(node)
		if storages.has(eid) and node.has_method("apply_snapshot"):
			node.apply_snapshot(storages[eid])
	# Resources
	var resources: Dictionary = state.get("resources", {})
	for node in scene_root.get_tree().get_nodes_in_group("resource_node"):
		var eid := _entity_id_for(node)
		if resources.has(eid) and node.has_method("apply_persist_blob"):
			node.apply_persist_blob(resources[eid])
	var stations: Dictionary = state.get("stations", {})
	for node in scene_root.get_tree().get_nodes_in_group("production_station"):
		var eid := _entity_id_for(node)
		if stations.has(eid) and Production:
			Production.restore_station(node, stations[eid])
	var projects: Dictionary = state.get("projects", {})
	for node in scene_root.get_tree().get_nodes_in_group("generator_project"):
		var eid := _entity_id_for(node)
		if projects.has(eid) and node.has_method("apply_state"):
			node.apply_state(projects[eid])
	# World items: clear existing then respawn
	var drops: Array = state.get("world_items", [])
	_clear_world_items(scene_root)
	var spawner := scene_root.get_tree().get_first_node_in_group("world_item_spawner")
	if spawner and spawner.has_method("spawn_instance"):
		for drop in drops:
			if typeof(drop) != TYPE_DICTIONARY:
				continue
			var item := ItemInstance.from_dict(drop.get("item", {}))
			var at := Vector3(float(drop.get("x", 0)), float(drop.get("y", 0)), float(drop.get("z", 0)))
			spawner.spawn_instance(item, at)
	if Construction and Construction.has_method("recheck_outpost"):
		Construction.recheck_outpost()
	_world_dirty = false


func capture_world_blob(scene_root: Node) -> Dictionary:
	var storages := {}
	for node in scene_root.get_tree().get_nodes_in_group("storage_container"):
		var eid := _entity_id_for(node)
		if node.has_method("snapshot"):
			storages[eid] = node.snapshot()
	var resources := {}
	for node in scene_root.get_tree().get_nodes_in_group("resource_node"):
		var eid := _entity_id_for(node)
		if node.has_method("to_persist_blob"):
			resources[eid] = node.to_persist_blob()
	var stations := {}
	for node in scene_root.get_tree().get_nodes_in_group("production_station"):
		var eid := _entity_id_for(node)
		if node.has_method("snapshot_state"):
			stations[eid] = node.snapshot_state()
	var projects := {}
	for node in scene_root.get_tree().get_nodes_in_group("generator_project"):
		var eid := _entity_id_for(node)
		if node.has_method("snapshot_state"):
			projects[eid] = node.snapshot_state()
	var world_items := []
	var host := scene_root.get_node_or_null("WorldItems")
	if host:
		for child in host.get_children():
			if child.has_method("to_persist_blob"):
				world_items.append(child.to_persist_blob())
			elif child.has_method("get_item_dict"):
				var d: Dictionary = child.get_item_dict()
				world_items.append({
					"item": d,
					"x": (child as Node3D).global_position.x,
					"y": (child as Node3D).global_position.y,
					"z": (child as Node3D).global_position.z,
				})
	var buildings := []
	if Construction:
		buildings = Construction.snapshots()
	var settlement := {}
	if Construction:
		settlement = Construction.capture_settlement()
	return {
		"schema_version": PersistStoreScript.SCHEMA_VERSION,
		"updated_unix": Time.get_unix_time_from_system(),
		"storages": storages,
		"resources": resources,
		"stations": stations,
		"projects": projects,
		"world_items": world_items,
		"buildings": buildings,
		"settlement": settlement,
		"ships": Fleet.snapshots() if Fleet and Fleet.active else [],
		"wilds": Fleet.wilds.snapshot() if Fleet and Fleet.active else {},
		"homes": Fleet.homes.snapshots() if Fleet and Fleet.active else [],
		"structures": Fleet.structures.snapshots() if Fleet and Fleet.active else [],
		"vehicles": Vehicles.capture(),
		"crews": Journal.company.snapshot(),
		"crops": Journal.homestead.snapshot(),
		"garage": Vehicles.owned.duplicate(true),
		"garage_tunes": Vehicles.workshop.tunes.duplicate(true),
	}


func save_world_now(scene_root: Node = null) -> Error:
	if not _booted:
		return ERR_UNCONFIGURED
	var root := scene_root if scene_root else get_tree().current_scene
	if root == null:
		return ERR_DOES_NOT_EXIST
	var blob := capture_world_blob(root)
	_store.begin_transaction()
	var err: Error = _store.put_document("world", "state", blob)
	if err == OK:
		err = _store.put_document("meta", "world", {
			"schema_version": PersistStoreScript.SCHEMA_VERSION,
			"world_id": _active_world_id(root),
			"updated_unix": Time.get_unix_time_from_system(),
		})
	if err != OK:
		_store.rollback_transaction()
		return err
	err = _store.commit_transaction()
	if err == OK:
		_world_dirty = false
	return err


func save_all(force: bool = false) -> Error:
	if not _booted:
		return ERR_UNCONFIGURED
	var chars: Array = _dirty_characters.keys() if not force else _character_peer.keys()
	if force:
		for cid in _character_peer.keys():
			if not chars.has(cid):
				chars.append(cid)
	_store.begin_transaction()
	var ok := true
	for cid in chars:
		var peer_id := peer_of_character(str(cid))
		var player := _player_node(peer_id)
		var blob := capture_player_blob(player)
		if blob.is_empty():
			continue
		blob["character_id"] = str(cid)
		blob["updated_unix"] = Time.get_unix_time_from_system()
		if _store.put_document("characters", str(cid), blob) != OK:
			ok = false
	if force or _world_dirty:
		var root := get_tree().current_scene
		if root:
			var world_blob := capture_world_blob(root)
			if _store.put_document("world", "state", world_blob) != OK:
				ok = false
	var cerr: Error = _store.commit_transaction() if ok else _store.rollback_transaction()
	if ok and cerr == OK:
		_dirty_characters.clear()
		_world_dirty = false
		save_completed.emit(true, "ok")
		return OK
	save_completed.emit(false, "commit_failed")
	return ERR_CANT_CREATE


## Atomic save of related characters + optional world (e.g. after trade).
func commit_related(character_ids: Array, include_world: bool = false) -> Error:
	if not _booted:
		return ERR_UNCONFIGURED
	_store.begin_transaction()
	var ok := true
	for cid in character_ids:
		var id := str(cid)
		if id.is_empty():
			continue
		var peer_id := peer_of_character(id)
		var blob := capture_player_blob(_player_node(peer_id))
		if blob.is_empty():
			blob = load_character_blob(id)
		if blob.is_empty():
			continue
		blob["character_id"] = id
		blob["updated_unix"] = Time.get_unix_time_from_system()
		if _store.put_document("characters", id, blob) != OK:
			ok = false
	if include_world:
		var root := get_tree().current_scene
		if root and _store.put_document("world", "state", capture_world_blob(root)) != OK:
			ok = false
	if not ok:
		_store.rollback_transaction()
		return ERR_CANT_CREATE
	var err: Error = _store.commit_transaction()
	if err == OK:
		for cid in character_ids:
			_dirty_characters.erase(str(cid))
		if include_world:
			_world_dirty = false
	return err


func _player_node(peer_id: int) -> Node:
	if peer_id <= 1:
		return null
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _entity_id_for(node: Node) -> String:
	if node.get("entity_id") != null and str(node.get("entity_id")) != "":
		return str(node.get("entity_id"))
	return str(node.name)


func _clear_world_items(scene_root: Node) -> void:
	var host := scene_root.get_node_or_null("WorldItems")
	if host == null:
		return
	for child in host.get_children():
		child.queue_free()


func _active_world_id(scene_root: Node = null) -> String:
	var root := scene_root if scene_root else get_tree().current_scene
	if root == null:
		return "industrial_frontier"
	var path := str(root.scene_file_path)
	if path.contains("test_range"):
		return "test_range"
	if path.contains("worldbuilding"):
		return "worldbuilding_test"
	if path.contains("terrain_hill"):
		return "terrain_hill"
	if path.contains("outpost"):
		return "outpost"
	if path.contains("world/galaxy"):
		return "galaxy"
	if path.contains("tidewater"):
		return "tidewater"
	if path.contains("world/valley"):
		return "valley"
	if path.contains("facility"):
		return "facility"
	if path.contains("industrial_frontier"):
		return "industrial_frontier"
	return "industrial_frontier"


func _sanitize_id(value: String) -> String:
	var cleaned := value.strip_edges().to_lower()
	var out := ""
	for i in cleaned.length():
		var ch := cleaned.unicode_at(i)
		var ok := (ch >= 97 and ch <= 122) or (ch >= 48 and ch <= 57) or ch == 45 or ch == 95
		if ok:
			out += char(ch)
	return out.substr(0, 32)


func _token_fingerprint(token: String) -> String:
	# Dev-only fingerprint; not a KDF. Production auth must replace this.
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(token.to_utf8_buffer())
	ctx.update(String("industrius-nature-dev").to_utf8_buffer())
	return ctx.finish().hex_encode()


func _fingerprint_owns_character(character_id: String) -> String:
	if _store == null:
		return ""
	for account_id in _store.list_ids("accounts"):
		var account: Dictionary = _store.get_document("accounts", account_id)
		if str(account.get("character_id", "")) == character_id:
			return account_id
	return ""

