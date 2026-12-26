extends SceneTree

## Saves that are written by a thread of their own: read back at once, kept in order, never half there.
##   godot --headless --path . -s tests/run_store_tests.gd
## Starts itself again as a writer that is killed in the middle, 12 times.

const Store = preload("res://net/persistence/json_persist_store.gd")

var _bad := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	_bad += int(not ok)


func _open(folder: String) -> RefCounted:
	var store: RefCounted = Store.new()
	store.in_background = true
	store.open(folder)
	return store


func _initialize() -> void:
	var folder := OS.get_environment("STORE_FOLDER")
	if not folder.is_empty():
		_write_until_killed(folder)
		return
	folder = OS.get_cache_dir().path_join("store_test_%d" % Time.get_ticks_usec())
	var store := _open(folder)
	var big := []
	for i in 4000:
		big.append({"id": "item_%d" % i, "count": i, "at": [i * 0.5, 1, 2]})
	store.put_document("world", "state", {"n": 0, "big": big})
	store.finish_writing()
	var worst := 0
	for i in 20:
		var began := Time.get_ticks_usec()
		store.put_document("world", "state", {"n": i + 1, "big": big})
		worst = maxi(worst, Time.get_ticks_usec() - began)
	_check(int(store.get_document("world", "state").get("n", -1)) == 20, "what was just saved is read back at once")
	print("     the longest wait for a save was %.1f ms" % (worst * 0.001))
	store.begin_transaction()
	store.put_document("characters", "ann", {"gold": 5})
	store.put_document("characters", "bob", {"gold": 7})
	store.commit_transaction()
	store.delete_document("characters", "bob")
	_check(int(store.get_document("characters", "ann").get("gold", 0)) == 5 and store.get_document("characters", "bob").is_empty(), "a group and a removal, before they are on the disk")
	_check(store.list_ids("characters") == PackedStringArray(["ann"]), "the list of files waits for the disk")
	store.put_document("characters", "ann", {"gold": 6})
	store.close()
	var plain: RefCounted = Store.new()
	plain.open(folder)
	_check(int(plain.get_document("characters", "ann").gold) == 6 and int(plain.get_document("world", "state").n) == 20, "closing writes everything first")
	_check(not FileAccess.file_exists(folder + "/_journal.json"), "no journal is left over")
	plain.close()
	var last := 0
	var apart := 0
	var back := 0
	OS.set_environment("STORE_FOLDER", folder)
	for round_ in 12:
		var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/run_store_tests.gd"])
		var end := Time.get_ticks_msec() + 20000
		while not FileAccess.file_exists(folder + "/writing") and Time.get_ticks_msec() < end:
			OS.delay_msec(5)
		OS.delay_msec(60 + randi() % 200)
		OS.kill(pid)
		OS.delay_msec(150)
		DirAccess.remove_absolute(folder + "/writing")
		var after: RefCounted = Store.new()
		if after.open(folder) != OK:
			apart += 1
			continue
		var a := int(after.get_document("characters", "ann").get("n", -1))
		var b := int(after.get_document("characters", "bob").get("n", -1))
		apart += int(a != b or a < 0)
		back += int(a < last)
		last = a
		after.close()
	_check(apart == 0 and last > 0, "killed 12 times in the middle of saving: both halves of a group always agree (%d did not, %d groups saved)" % [apart, last])
	_check(back == 0, "no older state came back")
	print("OK" if _bad == 0 else "FAIL %d" % _bad)
	quit()


func _write_until_killed(folder: String) -> void:
	var store := _open(folder)
	var n := int(store.get_document("characters", "ann").get("n", 0))
	var bag := range(3000)
	FileAccess.open(folder + "/writing", FileAccess.WRITE).store_string("1")
	while true:
		n += 1
		store.begin_transaction()
		store.put_document("characters", "ann", {"n": n, "bag": bag})
		store.put_document("characters", "bob", {"n": n, "bag": bag})
		store.commit_transaction()
		OS.delay_msec(8)
