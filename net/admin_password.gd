extends RefCounted

## The admin password of the person who hosts. Only a salted hash is kept, in a file on the server's own computer.
## The password itself never leaves the computer it is typed on: a client answers a one-time question that only
## somebody who knows the password can answer, and neither the answer nor the file is enough to log in again.

const FILE := "user://admin_password.cfg"
const ROUNDS := 20000
const MIN_LENGTH := 6
## Wrong tries from one address before it has to wait. The wait doubles with every further one.
const FREE_TRIES := 5
const WAIT_SEC := 60.0
const LONGEST_WAIT_SEC := 900.0

var path := FILE
var _tries := {} # address -> {wrong, until (msec)}


static func _hmac(key: PackedByteArray, message: PackedByteArray) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, key, message)


static func _sha(data: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish()


static func _mix(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(a.size())
	for i in a.size():
		out[i] = a[i] ^ b[i]
	return out


static func fresh_bytes(count: int) -> PackedByteArray:
	return Crypto.new().generate_random_bytes(count)


## Slow on purpose, so that guessing from a stolen file takes long.
static func _client_key(password: String, salt: PackedByteArray) -> PackedByteArray:
	var crypto := Crypto.new()
	var key := password.to_utf8_buffer()
	var out := salt
	for i in ROUNDS:
		out = crypto.hmac_digest(HashingContext.HASH_SHA256, key, out)
	return _hmac(out, "admin console".to_utf8_buffer())


## What the server keeps for a password.
static func stored_key(password: String, salt: PackedByteArray) -> PackedByteArray:
	return _sha(_client_key(password, salt))


## The answer to a one-time question.
static func proof(password: String, salt: PackedByteArray, question: PackedByteArray) -> PackedByteArray:
	var key := _client_key(password, salt)
	return _mix(key, _hmac(_sha(key), question))


## Why a new password will not do, or nothing.
static func problem(password: String) -> String:
	return "Use at least %d characters." % MIN_LENGTH if password.strip_edges().length() < MIN_LENGTH else ""


func is_set() -> bool:
	return salt().size() == 16 and _stored().size() == 32


func salt() -> PackedByteArray:
	return _read("salt")


func _stored() -> PackedByteArray:
	return _read("key")


func _read(what: String) -> PackedByteArray:
	var file := ConfigFile.new()
	return str(file.get_value("admin", what, "")).hex_decode() if file.load(path) == OK else PackedByteArray()


func keep(new_salt: PackedByteArray, key: PackedByteArray) -> bool:
	if new_salt.size() != 16 or key.size() != 32:
		return false
	var file := ConfigFile.new()
	file.set_value("admin", "salt", new_salt.hex_encode())
	file.set_value("admin", "key", key.hex_encode())
	return file.save(path) == OK


func place() -> String:
	return ProjectSettings.globalize_path(path)


## Seconds this address still has to wait.
func wait_left(address: String) -> int:
	return ceili(maxf(0.0, (int(_tries.get(address, {}).get("until", 0)) - Time.get_ticks_msec()) / 1000.0))


func check(address: String, question: PackedByteArray, answer: PackedByteArray) -> bool:
	var stored := _stored()
	if wait_left(address) > 0 or question.is_empty() or answer.size() != 32 or stored.size() != 32:
		return false
	var key := _mix(answer, _hmac(stored, question))
	if Crypto.new().constant_time_compare(stored, _sha(key)):
		_tries.erase(address)
		return true
	var row: Dictionary = _tries.get_or_add(address, {"wrong": 0, "until": 0})
	row.wrong = int(row.wrong) + 1
	if int(row.wrong) >= FREE_TRIES:
		row.until = Time.get_ticks_msec() + int(minf(LONGEST_WAIT_SEC, WAIT_SEC * pow(2.0, int(row.wrong) - FREE_TRIES)) * 1000.0)
	return false
