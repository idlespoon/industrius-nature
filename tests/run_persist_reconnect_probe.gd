extends SceneTree

## Headless reconnect/restart simulation for persistence (no windowed clients).
## Simulates: claim → mutate → save → release → reclaim → verify; then world save/load.

const JsonPersistStoreScript = preload("res://net/persistence/json_persist_store.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var dir := ProjectSettings.globalize_path("res://").path_join("tests/results/persist_reconnect")
	DirAccess.make_dir_recursive_absolute(dir)
	_wipe(dir)
	DirAccess.make_dir_recursive_absolute(dir)

	var P: Node = root.get_node("Persist")
	P.persist_dir = dir
	P._store = JsonPersistStoreScript.new()
	_check(P._store.open(dir) == OK, "open persist dir")
	P._booted = true
	P._peer_character.clear()
	P._character_peer.clear()

	_check(bool(P.claim_for_peer_local(2, "alpha", "tok-alpha").ok), "alpha claims")
	_check(bool(P.claim_for_peer_local(3, "bravo", "tok-bravo").ok), "bravo claims")

	# Fake character docs as if players progressed
	P._store.put_document("characters", "alpha", {
		"character_id": "alpha", "level": 3, "xp": 120, "credits": 240,
		"strength": 3, "endurance": 2, "magazine": 4, "equipped_uid": "uid_blade",
		"hotbar": ["uid_blade", "uid_gun", "", "", ""],
		"inventory": _bag_with("scrap_metal", 9),
		"health": {"max_health": 120.0, "current": 80.0, "resistance": 0.0, "alive": true},
		"position": {"x": 1.5, "y": 0.0, "z": -2.0},
		"model_id": "regular_female",
		"skin_id": "light",
		"hair_id": "female_bob",
	})
	P._store.put_document("characters", "bravo", {
		"character_id": "bravo", "level": 2, "xp": 55, "credits": 130,
		"strength": 2, "endurance": 1, "magazine": 0, "equipped_uid": "",
		"hotbar": ["", "", "", "", ""],
		"inventory": _bag_with("wood_plank", 4),
		"health": {"max_health": 110.0, "current": 110.0, "resistance": 0.0, "alive": true},
	})
	var crate := InventoryGrid.new()
	crate.setup(5, 4, "storage_supplycrate")
	crate.place(Items.catalog().make_instance("ration_pack", 3), 0, 0)
	P._store.put_document("world", "state", {
		"storages": {"SupplyCrate": crate.to_dict()},
		"resources": {"Resource_tree_0": {"durability": 5.0, "depleted": false, "respawn_left": 0.0, "visible": true}},
		"world_items": [],
	})

	# Disconnect both (server restart simulation: close store, clear maps)
	P.release_peer(2)
	P.release_peer(3)
	P._store.close()
	P._booted = false
	P._store = null

	# Restart
	P._store = JsonPersistStoreScript.new()
	_check(P._store.open(dir) == OK, "reopen after restart")
	P._booted = true
	var bad: Dictionary = P.claim_for_peer_local(8, "alpha", "wrong-token")
	_check(not bool(bad.ok), "restart: wrong token rejected")
	var a: Dictionary = P.claim_for_peer_local(8, "alpha", "tok-alpha")
	var b: Dictionary = P.claim_for_peer_local(9, "bravo", "tok-bravo")
	_check(bool(a.ok) and bool(b.ok), "restart: both reclaim")
	var alpha: Dictionary = P.load_character_blob("alpha")
	var bravo: Dictionary = P.load_character_blob("bravo")
	_check(int(alpha.get("level", 0)) == 3 and int(alpha.get("credits", 0)) == 240, "alpha progress restored")
	_check(str(alpha.get("model_id", "")) == "regular_female" and str(alpha.get("hair_id", "")) == "female_bob" and str(alpha.get("skin_id", "")) == "light", "alpha appearance restored")
	_check(int(bravo.get("xp", 0)) == 55 and int(bravo.get("credits", 0)) == 130, "bravo progress restored")
	var inv := InventoryGrid.new()
	inv.from_dict(alpha.get("inventory", {}))
	_check(inv.count_def("scrap_metal") == 9, "alpha inventory restored")
	var world: Dictionary = P._store.get_document("world", "state")
	var storage := InventoryGrid.new()
	storage.from_dict(world["storages"]["SupplyCrate"])
	_check(storage.count_def("ration_pack") == 3, "shared storage restored")
	_check(float(world["resources"]["Resource_tree_0"].get("durability", 0)) == 5.0, "resource durability restored")

	# No duplication: reclaim twice should fail while online
	var dup: Dictionary = P.claim_for_peer_local(10, "alpha", "tok-alpha")
	_check(not bool(dup.ok), "online character cannot double-claim")

	P.release_peer(8)
	P.release_peer(9)
	P._store.close()
	P._booted = false

	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("persist_reconnect.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _bag_with(def_id: String, qty: int) -> Dictionary:
	var bag := InventoryGrid.new()
	bag.setup(8, 10, "bag")
	bag.place(Items.catalog().make_instance(def_id, qty), 0, 0)
	return bag.to_dict()


func _wipe(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name != "." and name != "..":
			var full := path.path_join(name)
			if dir.current_is_dir():
				_wipe(full)
				DirAccess.remove_absolute(full)
			else:
				DirAccess.remove_absolute(full)
		name = dir.get_next()
	dir.list_dir_end()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
