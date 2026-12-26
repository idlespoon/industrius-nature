extends RefCounted

## Reads the models of buildings in the background, a few at a time, and keeps them, so that a new building
## does not make the picture stand still. net/structures.gd calls step() a few times a second for a player with a window.

const Art = preload("res://game/art.gd")
const AT_ONCE := 2

static var _kept := {} # path -> PackedScene, or null when it could not be read
static var _reading: Array[String] = []
static var _raw: Array[String] = [] # read, but never put up yet
static var _done := false
static var _left: Array = [null] # null until the list is made


static func step(paths: Callable, prepare: Callable) -> void:
	if _left == [null]:
		_left = (paths.call() as Array).filter(func(path: String) -> bool: return ResourceLoader.exists(path))
	for path: String in _reading.duplicate():
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_kept[path] = ResourceLoader.load_threaded_get(path) if state == ResourceLoader.THREAD_LOAD_LOADED else null
		_reading.erase(path)
		if _kept[path] != null:
			_raw.append(path)
	# The materials of a model are made when it is put up for the first time.
	if not _raw.is_empty():
		var nowhere := Node3D.new()
		Art.place(nowhere, _raw.pop_front())
		nowhere.free()
	elif _left.is_empty() and _reading.is_empty() and not _done:
		_done = not prepare.call()
	while _reading.size() < AT_ONCE and not _left.is_empty():
		var path: String = _left.pop_front()
		if ResourceLoader.load_threaded_request(path) == OK:
			_reading.append(path)


static func ready() -> bool:
	return _done
