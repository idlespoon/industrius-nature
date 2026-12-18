extends "res://net/persistence/persist_store.gd"

## Atomic JSON document store with a simple write-ahead journal.
## Layout: <root>/<collection>/<id>.json plus <root>/_journal.json during commits.

var _root := ""
var _opened := false
var _tx := false
var _tx_ops: Array[Dictionary] = []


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
	_opened = false
	_root = ""
	_tx_ops.clear()


func is_open() -> bool:
	return _opened


func get_document(collection: String, id: String) -> Dictionary:
	if not _opened:
		return {}
	var path := _doc_path(collection, id)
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
	return _atomic_write(_doc_path(collection, id), payload)


func delete_document(collection: String, id: String) -> Error:
	if not _opened:
		return ERR_UNCONFIGURED
	if _tx:
		_tx_ops.append({"op": "delete", "collection": collection, "id": id})
		return OK
	var path := _doc_path(collection, id)
	if not FileAccess.file_exists(path):
		return OK
	var err := DirAccess.remove_absolute(path)
	return OK if err == OK else err


func list_ids(collection: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not _opened:
		return out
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
	var jerr := _atomic_write(jpath, journal)
	if jerr != OK:
		_tx = false
		_tx_ops.clear()
		return jerr
	for op in _tx_ops:
		var err := OK
		if str(op.get("op", "")) == "put":
			err = _atomic_write(_doc_path(str(op.collection), str(op.id)), op.data)
		elif str(op.get("op", "")) == "delete":
			var path := _doc_path(str(op.collection), str(op.id))
			if FileAccess.file_exists(path):
				err = DirAccess.remove_absolute(path)
		if err != OK:
			# Leave journal for recovery; abort in-memory tx state.
			_tx = false
			_tx_ops.clear()
			return err
	DirAccess.remove_absolute(jpath)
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
