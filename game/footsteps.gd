extends RefCounted

## Which ground somebody walks on, and how a step on it sounds.
## Recorded steps lie in assets/scifi_runtime/steps/<ground>/ as walk_1.wav, run_1.wav, land_1.wav and so on, put there by
## tools/moves/step_sounds.sh. Without them the sounds below are used.

const FOLDER := "res://assets/scifi_runtime/steps/%s"
const SAND := ["player_fantozzi_sandl1", "player_fantozzi_sandl2", "player_fantozzi_sandl3", "player_fantozzi_sandr1", "player_fantozzi_sandr2", "player_fantozzi_sandr3"]
const STONE := ["player_fantozzi_stonel1", "player_fantozzi_stonel2", "player_fantozzi_stonel3", "player_fantozzi_stoner1", "player_fantozzi_stoner2", "player_fantozzi_stoner3"]
const RING := ["res://assets/scifi_runtime/sounds/impactMetal_000.ogg", "res://assets/scifi_runtime/sounds/impactMetal_002.ogg", "res://assets/scifi_runtime/sounds/impactMetal_004.ogg"]

## The recordings, how high and how loud they play, and a second sound under them.
const SURFACES := {
	"sand": {"files": SAND, "pitch": 1.0, "db": 0.0},
	"dirt": {"files": SAND, "pitch": 0.84, "db": -1.0},
	"grass": {"files": SAND, "pitch": 1.25, "db": -4.0},
	"snow": {"files": SAND, "pitch": 0.7, "db": 1.0},
	"stone": {"files": STONE, "pitch": 1.0, "db": 0.0},
	"metal": {"files": STONE, "pitch": 0.82, "db": -1.0, "under": RING, "under_pitch": 0.62, "under_db": -21.0},
	"wood": {"files": STONE, "pitch": 0.68, "db": 0.0},
	"water": {"files": SAND, "pitch": 0.55, "db": 2.0},
	"gravel": {"files": STONE, "pitch": 1.1, "db": -1.0},
	"tile": {"files": STONE, "pitch": 1.05, "db": -2.0},
	"mud": {"files": SAND, "pitch": 0.7, "db": 0.0},
	"plate": {"files": STONE, "pitch": 0.9, "db": -1.0, "under": RING, "under_pitch": 0.7, "under_db": -24.0},
	"leaves": {"files": SAND, "pitch": 1.3, "db": -3.0},
}
const BIOMES := {"moon": "sand", "desert": "sand", "ice": "snow", "alien": "grass", "ocean": "sand"}
## The script of the thing that is stood on, or of whatever it belongs to.
const MADE_BY := {
	"ship_hull": "metal", "ship_interior": "plate", "ship_console": "metal", "station_site": "plate", "landing_pad": "metal", "structure_interior": "tile",
	"structure_exterior": "metal", "facility": "metal", "vehicle": "metal", "kit_room": "metal", "home_interior": "wood", "tidewater_zone": "sand", "tidewater_places": "metal",
	"terrain_hill": "grass", "valley": "grass", "passage": "stone", "colony": "stone", "outpost": "wood", "map_builder": "dirt", "proving_grounds": "dirt",
}

const PAINTS := ["grass", "rock", "dirt", "gravel"]

static var _known := {} # instance id of a collider -> surface
static var _files := {}
static var _last := {}


static func surface_of(ground: Object, at: Vector3 = Vector3.ZERO) -> String:
	var node := ground as Node
	if node == null:
		return "dirt"
	if node.is_class("Terrain3D"):
		return _painted(node, at)
	var id := node.get_instance_id()
	if not _known.has(id):
		if _known.size() > 4000:
			_known.clear()
		_known[id] = _look_up(node)
	return _known[id]


static func _look_up(node: Node) -> String:
	var rock := str(node.name).to_lower()
	if "rock" in rock or "boulder" in rock or "cliff" in rock:
		return "stone"
	var at := node
	while at != null:
		if at.has_meta("surface"):
			return str(at.get_meta("surface"))
		var made: Script = at.get_script()
		var maker := made.resource_path.get_file().get_basename() if made != null else ""
		if maker == "building_piece":
			return _of_material(str(at.get("def_id")))
		if maker == "planet_site":
			return BIOMES.get(_biome(at), "sand")
		if maker.begins_with("vehicle"):
			return "metal"
		if MADE_BY.has(maker):
			return MADE_BY[maker]
		if maker == "place":
			return "metal"
		at = at.get_parent()
	return "dirt"


static func _biome(site: Node) -> String:
	for key: String in ["biome", "spec", "data"]:
		var value: Variant = site.get(key)
		if value is String and not value.is_empty():
			return value
		if value is Dictionary and value.has("biome"):
			return str(value.biome)
	return ""


static func _of_material(id: String) -> String:
	for word: String in ["wood", "timber", "plank"]:
		if word in id:
			return "wood"
	for word: String in ["brick", "stone", "concrete"]:
		if word in id:
			return "stone"
	return "metal"


static func _painted(terrain: Node, at: Vector3) -> String:
	var data: Object = terrain.get("data")
	var assets: Object = terrain.get("assets")
	if data == null or assets == null or not data.has_method("get_texture_id"):
		return "grass"
	var found: Vector3 = data.get_texture_id(at)
	if is_nan(found.x):
		return "grass"
	var index := int(found.y) if found.z > 0.5 else int(found.x)
	# Without a screen the paints are not loaded. Every map has them in this order.
	var title: String = PAINTS[clampi(index, 0, PAINTS.size() - 1)]
	if index < int(assets.get_texture_count()):
		title = str(assets.get_texture(index).name).to_lower()
	for word: Array in [["grass", "grass"], ["moss", "grass"], ["sand", "sand"], ["snow", "snow"], ["rock", "stone"], ["stone", "stone"], ["gravel", "gravel"], ["dirt", "dirt"], ["mud", "mud"], ["path", "dirt"]]:
		if word[0] in title:
			return word[1]
	return "grass"


## Everything AudioManager needs for one step: [file or id, pitch, volume] for each sound that plays.
static func sounds(surface: String, side: int, way: String = "walk") -> Array:
	var one: Dictionary = SURFACES.get(surface, SURFACES.dirt)
	var own := recorded(surface, way)
	if not own.is_empty():
		return [[own, randf_range(0.94, 1.06), 0.0]]
	var files: Array = one.files
	# The recordings are made for the left and the right foot.
	var half := files.size() / 2
	var out := [[files[side * half + randi() % half], one.pitch, one.db]]
	if one.has("under"):
		out.append([one.under[randi() % one.under.size()], one.under_pitch, one.under_db])
	return out


## One of the recordings for a way of stepping, never the same twice in a row, or nothing.
static func recorded(surface: String, way: String) -> String:
	return pick(FOLDER % surface, way if not _list(FOLDER % surface, way).is_empty() else "run")


static func pick(folder: String, start: String) -> String:
	var files := _list(folder, start)
	if files.is_empty():
		return ""
	var one: String = files[randi() % files.size()]
	if one == _last.get(folder, "") and files.size() > 1:
		one = files[(files.find(one) + 1) % files.size()]
	_last[folder] = one
	return one


static func _list(folder: String, start: String) -> Array:
	var key := folder + start
	if not _files.has(key):
		var found := []
		if DirAccess.dir_exists_absolute(folder):
			for file in ResourceLoader.list_directory(folder):
				if file.begins_with(start + "_") and file.get_extension() in ["ogg", "wav", "mp3"]:
					found.append(folder.path_join(file))
		_files[key] = found
	return _files[key]
