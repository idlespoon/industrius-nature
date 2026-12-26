extends RefCounted

## Reads what a player sees in the first moments (the world, characters, their ship) from disk, a little
## each frame, while the server is starting. Without this the screen freezes for seconds after joining.
## It stays on the main thread on purpose: reading scripts on a background thread while the menu reads
## others sometimes locks Godot up for good.

const Art = preload("res://game/art.gd")
const Catalog = preload("res://game/character_catalog.gd")
const PROPS := ["Prop_Chair", "Prop_Desk_Medium", "Prop_Desk_Large", "Prop_Screen", "Prop_HologramHexagonPlanet", "Prop_Shelves_WideShort", "Prop_Locker", "Prop_Chest"]

## Kept, so Godot does not throw the files away again before the world asks for them.
static var _kept := {}
static var _queue := PackedStringArray()
static var _total := 0


static func start(world: String, model_id: String, hair_id: String) -> void:
	_queue.clear()
	if DisplayServer.get_name() != "headless":
		for path in ["res://scenes/player/player.tscn", Catalog.UAL1_PATH, Catalog.UAL2_PATH]:
			_add(path)
		for id in ["regular_male", "regular_female", model_id]:
			_add(str(Catalog.MODELS.get(id, "")))
		for id in ["male_simple_parted", "female_bob", hair_id]:
			_add(str(Catalog.HAIR.get(id, "")))
		for file in ResourceLoader.list_directory(Art.KIT):
			if file.ends_with(".gltf"):
				_add(Art.KIT + file)
		for file in ResourceLoader.list_directory(Art.SOUNDS):
			if file.ends_with(".ogg"):
				_add(Art.SOUNDS + file)
		for tune in ["Airy", "Pulse"]:
			_add(Art.MUSIC + tune + ".mp3")
		for piece in PROPS:
			_add(Art.ESSENTIALS + piece + ".gltf")
	_add_with_parts(world, 2)
	_total = _queue.size()


## What a server needs each time somebody joins, builds or drops something. Godot throws a file away when its last user is
## gone and reads it again for the next, and a hard disk that others read too takes a tenth of a second for each of them.
static func keep_for_server() -> void:
	for folder in ["res://art/props/survival/", "res://art/weapons/"]:
		for file in ResourceLoader.list_directory(folder):
			if file.get_extension() in ["glb", "gltf", "tscn"]:
				_add(folder + file)
	for path in ["res://scenes/player/player.tscn", "res://scenes/build/building_piece.tscn", "res://scenes/interact/storage_container.tscn"]:
		_add(path)
	for piece in PROPS:
		_add(Art.ESSENTIALS + piece + ".gltf")
	for path in _queue:
		_kept[path] = load(path)
	_queue.clear()


## Files a scene is made of come first, so that no single step takes long.
static func _add_with_parts(path: String, depth: int) -> void:
	if depth > 0:
		for part in ResourceLoader.get_dependencies(path):
			var file := part.get_slice("::", 2) if part.contains("::") else part
			if file.ends_with(".tscn") or file.ends_with(".gltf") or file.ends_with(".glb"):
				_add_with_parts(file, depth - 1)
			else:
				_add(file)
	_add(path)


static func _add(path: String) -> void:
	if not path.is_empty() and not _kept.has(path) and not _queue.has(path) and ResourceLoader.exists(path):
		_queue.append(path)


## Reads for about this long. Returns how much is done, from 0 to 1.
static func step(budget_ms := 30) -> float:
	var stop := Time.get_ticks_msec() + budget_ms
	while not _queue.is_empty() and Time.get_ticks_msec() < stop:
		_kept[_queue[0]] = load(_queue[0])
		_queue.remove_at(0)
	return 1.0 if _queue.is_empty() else 1.0 - float(_queue.size()) / _total


static func world(path: String) -> PackedScene:
	return _kept.get(path) as PackedScene
