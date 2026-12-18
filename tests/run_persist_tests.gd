extends SceneTree

## Persistence unit tests for build 0.0.5 (no live multiplayer required).

const PersistStoreScript = preload("res://net/persistence/persist_store.gd")
const JsonPersistStoreScript = preload("res://net/persistence/json_persist_store.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_json_store_atomic()
	_test_identity_and_character_roundtrip()
	_test_world_blob_roundtrip()
	_test_token_cannot_steal_character()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("persist.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_dir() -> String:
	var path := ProjectSettings.globalize_path("res://").path_join("tests/results/persist_unit")
	DirAccess.make_dir_recursive_absolute(path)
	_wipe_dir(path)
	DirAccess.make_dir_recursive_absolute(path)
	return path


func _wipe_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name == "." or name == "..":
			name = dir.get_next()
			continue
		var full := path.path_join(name)
		if dir.current_is_dir():
			_wipe_dir(full)
			DirAccess.remove_absolute(full)
		else:
			DirAccess.remove_absolute(full)
		name = dir.get_next()
	dir.list_dir_end()


func _test_json_store_atomic() -> void:
	var root := _test_dir().path_join("atomic")
	DirAccess.make_dir_recursive_absolute(root)
	var store = JsonPersistStoreScript.new()
	_check(store.open(root) == OK, "json store opens")
	_check(store.begin_transaction() == OK, "begin tx")
	_check(store.put_document("characters", "alpha", {"xp": 10, "credits": 150}) == OK, "tx put a")
	_check(store.put_document("characters", "bravo", {"xp": 3, "credits": 100}) == OK, "tx put b")
	_check(store.commit_transaction() == OK, "commit tx")
	var a: Dictionary = store.get_document("characters", "alpha")
	_check(int(a.get("xp", 0)) == 10 and int(a.get("credits", 0)) == 150, "alpha persisted")
	_check(store.list_ids("characters").size() == 2, "two character docs")
	store.begin_transaction()
	store.put_document("characters", "alpha", {"xp": 99, "credits": 1})
	_check(store.commit_transaction() == OK, "second commit")
	store.close()
	var store2 = JsonPersistStoreScript.new()
	_check(store2.open(root) == OK, "reopen store")
	_check(int(store2.get_document("characters", "alpha").get("xp", 0)) == 99, "value survives reopen")
	store2.close()


func _persist() -> Node:
	return root.get_node("Persist")


func _test_identity_and_character_roundtrip() -> void:
	var root_path := _test_dir().path_join("identity")
	DirAccess.make_dir_recursive_absolute(root_path)
	var P: Node = _persist()
	P.enabled = true
	P.persist_dir = root_path
	P._store = JsonPersistStoreScript.new()
	_check(P._store.open(root_path) == OK, "persist service store open")
	P._booted = true
	P._peer_character.clear()
	P._character_peer.clear()
	var claim: Dictionary = P.claim_for_peer_local(2, "alpha", "secret-a")
	_check(bool(claim.ok), "first claim alpha ok")
	_check(P.character_of_peer(2) == "alpha", "peer maps to alpha")
	var steal: Dictionary = P.claim_for_peer_local(3, "alpha", "other-token")
	_check(not bool(steal.ok), "other token cannot claim existing character name unbound")
	P._store.put_document("characters", "alpha", {
		"character_id": "alpha",
		"level": 2,
		"xp": 40,
		"credits": 175,
		"inventory": {"inventory_id": "player_alpha", "width": 8, "height": 5, "items": []},
		"hotbar": ["", "", "", "", ""],
		"health": {"max_health": 110.0, "current": 90.0, "resistance": 0.0, "alive": true},
	})
	P.release_peer(2)
	var reclaim_bad: Dictionary = P.claim_for_peer_local(4, "alpha", "wrong")
	_check(not bool(reclaim_bad.ok), "wrong token cannot reclaim alpha")
	var reclaim: Dictionary = P.claim_for_peer_local(4, "alpha", "secret-a")
	_check(bool(reclaim.ok), "correct token reclaims alpha")
	var blob: Dictionary = P.load_character_blob("alpha")
	_check(int(blob.get("level", 0)) == 2 and int(blob.get("credits", 0)) == 175, "character blob loads")
	P.release_peer(4)
	P._store.close()
	P._booted = false
	P._store = null


func _test_world_blob_roundtrip() -> void:
	var bag := InventoryGrid.new()
	bag.setup(5, 4, "storage_supplycrate")
	bag.place(Items.catalog().make_instance("scrap_metal", 7), 0, 0)
	var world := {
		"storages": {"SupplyCrate": bag.to_dict()},
		"resources": {"Resource_tree_0": {"durability": 12.0, "depleted": false, "respawn_left": 0.0, "visible": true}},
		"world_items": [{
			"item": Items.catalog().make_instance("wood_plank", 2).to_dict(),
			"x": 1.0, "y": 0.0, "z": 2.0,
		}],
	}
	var root := _test_dir().path_join("world")
	DirAccess.make_dir_recursive_absolute(root)
	var store = JsonPersistStoreScript.new()
	store.open(root)
	store.put_document("world", "state", world)
	store.close()
	var store2 = JsonPersistStoreScript.new()
	store2.open(root)
	var loaded: Dictionary = store2.get_document("world", "state")
	_check(loaded.get("storages", {}).has("SupplyCrate"), "storage key restored")
	var restored := InventoryGrid.new()
	restored.from_dict(loaded["storages"]["SupplyCrate"])
	_check(restored.count_def("scrap_metal") == 7, "storage scrap quantity restored")
	_check((loaded.get("world_items", []) as Array).size() == 1, "world item saved")
	store2.close()


func _test_token_cannot_steal_character() -> void:
	var root_path := _test_dir().path_join("steal")
	DirAccess.make_dir_recursive_absolute(root_path)
	var P: Node = _persist()
	P._store = JsonPersistStoreScript.new()
	P._store.open(root_path)
	P._booted = true
	P._peer_character.clear()
	P._character_peer.clear()
	_check(bool(P.claim_for_peer_local(2, "solo", "tok-a").ok), "solo claimed")
	P._store.put_document("characters", "solo", {"character_id": "solo", "credits": 200})
	P.release_peer(2)
	var bad: Dictionary = P.claim_for_peer_local(9, "solo", "tok-b")
	_check(not bool(bad.ok), "different token cannot load solo")
	P._store.close()
	P._booted = false
	P._store = null


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
