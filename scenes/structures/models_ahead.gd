extends RefCounted

## Reads the models of buildings in the background, a few at a time, and keeps them, so that a new building
## does not make the picture stand still. net/structures.gd calls step() twice a second for a player with a window.

const Art = preload("res://game/art.gd")
const AT_ONCE := 2

static var _kept := {} # path -> PackedScene, or null when it could not be read
static var _reading: Array[String] = []
static var _left: Array = [null] # null until the list is made


static func step(paths: Callable) -> void:
	if _left == [null]:
		_left = (paths.call() as Array).filter(func(path: String) -> bool: return ResourceLoader.exists(path))
	for path: String in _reading.duplicate():
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_kept[path] = ResourceLoader.load_threaded_get(path) if state == ResourceLoader.THREAD_LOAD_LOADED else null
		_reading.erase(path)
	while _reading.size() < AT_ONCE and not _left.is_empty():
		var path: String = _left.pop_front()
		if ResourceLoader.load_threaded_request(path) == OK:
			_reading.append(path)


static func ready() -> bool:
	return _left.is_empty() and _reading.is_empty()
