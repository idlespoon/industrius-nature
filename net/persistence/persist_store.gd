extends RefCounted

## Abstract persistence backend. Gameplay talks to Persist (autoload), not this directly.
## Not registered as class_name to avoid GDScript cyclic class resolution with backends.

const SCHEMA_VERSION := 1


func open(_root_path: String) -> Error:
	return ERR_UNAVAILABLE


func close() -> void:
	pass


func is_open() -> bool:
	return false


func get_document(_collection: String, _id: String) -> Dictionary:
	return {}


func put_document(_collection: String, _id: String, _data: Dictionary) -> Error:
	return ERR_UNAVAILABLE


func delete_document(_collection: String, _id: String) -> Error:
	return ERR_UNAVAILABLE


func list_ids(_collection: String) -> PackedStringArray:
	return PackedStringArray()


func begin_transaction() -> Error:
	return ERR_UNAVAILABLE


func commit_transaction() -> Error:
	return ERR_UNAVAILABLE


func rollback_transaction() -> Error:
	return ERR_UNAVAILABLE


func in_transaction() -> bool:
	return false
