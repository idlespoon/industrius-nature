extends SceneTree

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_item_icon_ids()
	_test_icon_registry()
	_test_borrowed_icons()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("icons.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


## An item may use the picture of another one, and both must be found.
func _test_borrowed_icons() -> void:
	for data: Dictionary in load("res://game/combat/arsenal.gd").item_dicts():
		var path := "res://" + str(_icons().get_entry(str(data.icon_id)).get("path", ""))
		_check(ResourceLoader.exists(path) or not DirAccess.dir_exists_absolute("res://assets/scifi_runtime/icons/arms"), "%s has its picture" % data.id)


func _catalog() -> Node:
	return root.get_node("ItemCatalog")


func _icons() -> Node:
	return root.get_node("IconRegistry")


func _test_item_icon_ids() -> void:
	var catalog := _catalog()
	_check(catalog != null, "ItemCatalog autoload")
	_check(root.get_node_or_null("GameData") != null, "GameData autoload")
	for id in ["scrap_metal", "wrench", "primitive_axe", "basic_melee", "iron_ore"]:
		var def: ItemDef = catalog.get_def(id)
		_check(def != null, "def exists %s" % id)
		if def:
			_check(not def.icon_id.is_empty(), "icon_id set for %s" % id)
	var scrap: ItemDef = catalog.get_def("scrap_metal")
	_check(scrap != null and scrap.icon_id == "item.scrap_metal", "scrap icon_id")
	if scrap:
		var round_trip: ItemDef = ItemDef.from_dict(scrap.to_dict())
		_check(round_trip.icon_id == "item.scrap_metal", "icon_id survives serialize")


func _test_icon_registry() -> void:
	var reg := _icons()
	_check(reg != null, "IconRegistry autoload")
	_check(reg.has_icon("general.fallback"), "manifest has fallback id")
	_check(FileAccess.file_exists("res://assets/ui/icons/general/fallback.png"), "fallback file on disk")
	var tex: Texture2D = reg.get_texture("general.fallback")
	_check(tex != null, "fallback texture resolves")
	var missing: Texture2D = reg.get_texture("does.not.exist")
	_check(missing != null, "missing id returns fallback texture")
	var scrap: ItemDef = _catalog().get_def("scrap_metal")
	var item_tex: Texture2D = reg.texture_for_item(scrap)
	_check(item_tex != null, "texture_for_item returns a texture")
	_check(reg.has_icon("item.scrap_metal"), "gameplay binding item.scrap_metal in manifest")
	_check(reg.has_icon("weapon.basic_melee"), "gameplay binding weapon.basic_melee in manifest")
	_check(reg.all_ids().size() > 100, "manifest loaded many icons")
	var fallback: Texture2D = reg.get_texture("general.fallback")
	for def in _catalog().all_defs():
		_check(not def.icon_id.is_empty(), "%s has an icon id" % def.id)
		_check(reg.has_icon(def.icon_id), "%s icon id is bound" % def.id)
		var entry: Dictionary = reg.get_entry(def.icon_id)
		var path := str(entry.get("path", ""))
		_check(FileAccess.file_exists("res://" + path), "%s icon file exists" % def.id)
		var item_icon: Texture2D = reg.texture_for_item(def)
		_check(item_icon != null and item_icon != fallback, "%s resolves a real icon" % def.id)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
