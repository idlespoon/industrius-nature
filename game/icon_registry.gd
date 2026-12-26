extends Node

## Data-driven icon lookup (autoload: IconRegistry).
## Loads assets/ui/icons/icon_manifest.json and resolves Texture2D lazily.

const Arsenal = preload("res://game/combat/arsenal.gd")
const MANIFEST_PATH := "res://assets/ui/icons/icon_manifest.json"
const FALLBACK_PATH := "res://assets/ui/icons/general/fallback.png"
const FALLBACK_ID := "general.fallback"

var _by_id: Dictionary = {}
var _textures: Dictionary = {} # id -> Texture2D
var _fallback: Texture2D


func _ready() -> void:
	_load_manifest()
	# Weapons and armor, drawn from their models by tools/arms/make_icons.gd.
	for data: Dictionary in Arsenal.item_dicts():
		# Two things can share one picture, which is named after the first of them.
		if not _by_id.has(str(data.icon_id)) or not str(_by_id[str(data.icon_id)].path).begins_with("assets/scifi_runtime/icons/arms/"):
			_by_id[str(data.icon_id)] = {"id": data.icon_id, "path": "assets/scifi_runtime/icons/arms/%s.png" % data.id}
	# Older items with a new look get the picture of that look.
	for id: String in Arsenal.LOOKS:
		for icon_id: String in ["tool." + id, "weapon." + id]:
			if _by_id.has(icon_id) and ResourceLoader.exists("res://assets/scifi_runtime/icons/arms/%s.png" % id):
				_by_id[icon_id] = {"id": icon_id, "path": "assets/scifi_runtime/icons/arms/%s.png" % id}
	_fallback = _load_texture_path(FALLBACK_PATH)
	if _fallback:
		_textures[FALLBACK_ID] = _fallback


func has_icon(icon_id: String) -> bool:
	return _by_id.has(icon_id)


func get_entry(icon_id: String) -> Dictionary:
	return _by_id.get(icon_id, {}) as Dictionary


func get_texture(icon_id: String) -> Texture2D:
	if icon_id.is_empty():
		return _fallback_tex()
	if _textures.has(icon_id):
		return _textures[icon_id]
	var entry: Dictionary = _by_id.get(icon_id, {})
	var path := str(entry.get("path", ""))
	var tex := _load_texture_path(path)
	if tex == null:
		tex = _fallback_tex()
	_textures[icon_id] = tex
	return tex


func texture_for_item(def: ItemDef) -> Texture2D:
	if def == null:
		return _fallback_tex()
	if not def.icon_id.is_empty():
		return get_texture(def.icon_id)
	# Soft convention: item.<def_id>
	var guess := "item.%s" % def.id
	if _by_id.has(guess):
		return get_texture(guess)
	return _fallback_tex()


func all_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for id in _by_id.keys():
		out.append(str(id))
	return out


func _fallback_tex() -> Texture2D:
	if _fallback:
		return _fallback
	# Last-resort 1x1 so UI never crashes if fallback file is missing.
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.35, 0.38, 0.42))
	return ImageTexture.create_from_image(img)


func _load_texture_path(path: String) -> Texture2D:
	if path.is_empty():
		return null
	var res_path := path if path.begins_with("res://") else ("res://" + path)
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path) as Texture2D
		if loaded:
			return _with_mipmaps(loaded)
	# Gitignored pack PNGs may lack .import sidecars; load pixels directly.
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	var img := Image.new()
	var err := img.load(abs_path)
	if err != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Icons are drawn far below their source size, which shimmers without mipmaps.
func _with_mipmaps(tex: Texture2D) -> Texture2D:
	var img := tex.get_image()
	if img == null or img.is_compressed() or img.has_mipmaps():
		return tex
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _load_manifest() -> void:
	_by_id.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_warning("IconRegistry: missing %s (run tools/import_icon_pack.ps1)" % MANIFEST_PATH)
		return
	var raw := FileAccess.get_file_as_string(MANIFEST_PATH)
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("IconRegistry: bad manifest JSON")
		return
	var assets: Array = data.get("assets", [])
	for entry in assets:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var id := str(entry.get("id", ""))
		if id.is_empty():
			continue
		_by_id[id] = entry
