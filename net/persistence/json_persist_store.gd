extends "res://net/persistence/persist_store.gd"

## Atomic JSON document store with a simple write-ahead journal.
## Layout: <root>/<collection>/<id>.json plus <root>/_journal.json during commits.

var _root := ""
var _opened := false
var _tx := false
var _tx_ops: Array[Dictionary] = []

## With this on, a thread of its own puts the files on the disk, one after the other and in the order they were saved, so that
## the game never waits for the disk. Each file is still written beside the old one and then takes its place, and a
## group still goes through the journal, so a crash leaves the state before or after a save and never half of it.
var in_background := false
var _writer: Thread
var _wake := Semaphore.new()
var _lock := Mutex.new()
var _jobs: Array[Dictionary] = [] # {path, data}, and no data for a file that goes away
var _waiting := {} # path -> what was saved last, until it is on the disk; null for a file that goes away
var _closing := false


func open(root_path: String) -> Error:
	close()
	_root = root_path.replace("\\", "/").rstrip("/")
	if _root.is_empty():
		return ERR_INVALID_PARAMETER
	var err := DirAccess.make_dir_recursive_absolute(_root)
	if err != OK and err != ERR_ALREADY_EXISTS:
		# make_dir_recursive_absolute returns OK even if exists on recent Godot; tolerate.
		pass
	if not DirAccess.dir_exists_absolute(_root):
		return ERR_CANT_CREATE
	_opened = true
	var journal_err := _recover_journal()
	if journal_err != OK:
		_opened = false
		return journal_err
	return OK


func close() -> void:
	if _tx:
		rollback_transaction()
	_stop_writer()
	_opened = false
	_root = ""
	_tx_ops.clear()


func is_open() -> bool:
	return _opened


func get_document(collection: String, id: String) -> Dictionary:
	if not _opened:
		return {}
	var path := _doc_path(collection, id)
	_lock.lock()
	var waits := _waiting.has(path)
	var text := JSON.stringify(_waiting[path]) if waits and _waiting[path] != null else ""
	_lock.unlock()
	if waits:
		var fresh: Variant = JSON.parse_string(text) if not text.is_empty() else null
		return fresh if fresh is Dictionary else {}
	_recover_doc(path)
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_string(path)
	var data = JSON.parse_string(raw)
	return data if typeof(data) == TYPE_DICTIONARY else {}


func put_document(collection: String, id: String, data: Dictionary) -> Error:
	if not _opened:
		return ERR_UNCONFIGURED
	if collection.is_empty() or id.is_empty():
		return ERR_INVALID_PARAMETER
	var payload := data.duplicate(true)
	payload["_collection"] = collection
	payload["_id"] = id
	payload["_schema"] = SCHEMA_VERSION
	if _tx:
		_tx_ops.append({"op": "put", "collection": collection, "id": id, "data": payload})
		return OK
	return _write(_doc_path(collection, id), payload)


func delete_document(collection: String, id: String) -> Error:
	if not _opened:
		return ERR_UNCONFIGURED
	if _tx:
		_tx_ops.append({"op": "delete", "collection": collection, "id": id})
		return OK
	var path := _doc_path(collection, id)
	if in_background:
		return _write(path, null)
	if not FileAccess.file_exists(path):
		return OK
	var err := DirAccess.remove_absolute(path)
	return OK if err == OK else err


func list_ids(collection: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not _opened:
		return out
	finish_writing()
	var dir_path := "%s/%s" % [_root, collection]
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not dir.current_is_dir() and name.ends_with(".json"):
			out.append(name.substr(0, name.length() - 5))
		name = dir.get_next()
	dir.list_dir_end()
	return out


func begin_transaction() -> Error:
	if not _opened:
		return ERR_UNCONFIGURED
	if _tx:
		return ERR_BUSY
	_tx = true
	_tx_ops.clear()
	return OK


func commit_transaction() -> Error:
	if not _opened:
		return ERR_UNCONFIGURED
	if not _tx:
		return ERR_UNCONFIGURED
	var journal := {"schema": SCHEMA_VERSION, "ops": _tx_ops.duplicate(true)}
	var jpath := "%s/_journal.json" % _root
	var jerr := _write(jpath, journal)
	if jerr != OK:
		_tx = false
		_tx_ops.clear()
		return jerr
	for op in _tx_ops:
		var err := OK
		if str(op.get("op", "")) == "put":
			err = _write(_doc_path(str(op.collection), str(op.id)), op.data)
		elif str(op.get("op", "")) == "delete":
			var path := _doc_path(str(op.collection), str(op.id))
			err = _write(path, null)
		if err != OK:
			# Leave journal for recovery; abort in-memory tx state.
			_tx = false
			_tx_ops.clear()
			return err
	_write(jpath, null)
	_tx = false
	_tx_ops.clear()
	return OK


func rollback_transaction() -> Error:
	_tx = false
	_tx_ops.clear()
	return OK


func in_transaction() -> bool:
	return _tx


func _recover_journal() -> Error:
	var jpath := "%s/_journal.json" % _root
	if not FileAccess.file_exists(jpath):
		return OK
	var raw := FileAccess.get_file_as_string(jpath)
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Persist journal is unreadable; refusing to discard it: %s" % jpath)
		return ERR_FILE_CORRUPT
	var ops: Array = data.get("ops", [])
	for op in ops:
		if typeof(op) != TYPE_DICTIONARY:
			continue
		if str(op.get("op", "")) == "put":
			_atomic_write(_doc_path(str(op.get("collection", "")), str(op.get("id", ""))), op.get("data", {}))
		elif str(op.get("op", "")) == "delete":
			var path := _doc_path(str(op.get("collection", "")), str(op.get("id", "")))
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(jpath)
	return OK


func _doc_path(collection: String, id: String) -> String:
	var safe_c := _safe(collection)
	var safe_i := _safe(id)
	return "%s/%s/%s.json" % [_root, safe_c, safe_i]


func _safe(value: String) -> String:
	var out := ""
	for i in value.length():
		var ch := value.unicode_at(i)
		var ok := (ch >= 97 and ch <= 122) or (ch >= 65 and ch <= 90) or (ch >= 48 and ch <= 57) or ch == 45 or ch == 95
		out += char(ch) if ok else "_"
	return out if not out.is_empty() else "_"


func _recover_doc(path: String) -> void:
	if FileAccess.file_exists(path):
		return
	var bak := path + ".bak"
	var tmp := path + ".tmp"
	if FileAccess.file_exists(bak):
		DirAccess.rename_absolute(bak, path)
	elif FileAccess.file_exists(tmp):
		DirAccess.rename_absolute(tmp, path)


func _atomic_write(path: String, data: Dictionary) -> Error:
	var dir_path := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir_path)
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.flush()
	file = null
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	if FileAccess.file_exists(path):
		var backed := DirAccess.rename_absolute(path, bak)
		if backed != OK:
			return backed
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		if FileAccess.file_exists(bak) and not FileAccess.file_exists(path):
			DirAccess.rename_absolute(bak, path)
		return err
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	return OK


## Saves a file now, or hands it to the writer. No data means that the file goes away.
func _write(path: String, data: Variant) -> Error:
	if not in_background:
		return _put_on_disk(path, data)
	_lock.lock()
	_jobs.append({"path": path, "data": data})
	_waiting[path] = data
	_lock.unlock()
	if _writer == null:
		_closing = false
		_writer = Thread.new()
		_writer.start(_write_on)
	_wake.post()
	return OK


func _put_on_disk(path: String, data: Variant) -> Error:
	if data != null:
		return _atomic_write(path, data)
	return DirAccess.remove_absolute(path) if FileAccess.file_exists(path) else OK


func _write_on() -> void:
	while true:
		_wake.wait()
		_lock.lock()
		var job: Dictionary = _jobs[0] if not _jobs.is_empty() else {}
		var done := _closing and _jobs.is_empty()
		_lock.unlock()
		if done:
			return
		if job.is_empty():
			continue
		# A disk that is full or a file somebody else holds: the save stays here and is tried again, and nothing overtakes it.
		var tries := 0
		while _put_on_disk(job.path, job.data) != OK:
			tries += 1
			if tries % 10 == 1:
				push_error("Persist: %s could not be written, trying again" % job.path)
			if _closing and tries >= 20:
				break
			OS.delay_msec(250)
		_lock.lock()
		_jobs.pop_front()
		if not _jobs.any(func(other: Dictionary) -> bool: return other.path == job.path):
			_waiting.erase(job.path)
		_lock.unlock()


## Waits until everything saved so far is on the disk.
func finish_writing() -> void:
	while _writer != null:
		_lock.lock()
		var left := _jobs.size()
		_lock.unlock()
		if left == 0:
			return
		OS.delay_msec(1)


func _stop_writer() -> void:
	if _writer == null:
		return
	_closing = true
	_wake.post()
	_writer.wait_to_finish()
	_writer = null
	_closing = false
