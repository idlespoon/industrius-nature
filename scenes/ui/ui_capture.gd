extends Node

## Playtest capture for Build 0.0.7. Not used during normal play.

var _player: Node


func run(player: Node) -> void:
	_player = player
	_player.ui_capture_active = true
	await _capture()


func _capture() -> void:
	var dir := Session.ui_capture_dir
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(1.5).timeout
	var tab_opened := await _tap_inventory()
	var tab_closed := await _tap_inventory()
	var esc_opened := await _tap_inventory()
	var esc_closed := await _tap_cancel()
	var sizes := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]
	for size in sizes:
		DisplayServer.window_set_size(size)
		await get_tree().create_timer(0.4).timeout
		if _player._ui:
			_player._ui.open_inventory()
		await get_tree().process_frame
		await get_tree().process_frame
		_select_first_item()
		await get_tree().process_frame
		await _save(dir.path_join("inventory_%dx%d.png" % [size.x, size.y]))
		if _player._ui:
			_player._ui.close_active()
		await get_tree().process_frame
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await get_tree().create_timer(0.3).timeout
	await _capture_drag_preview(dir)
	await _open_station("Production/Furnace")
	for size in sizes:
		DisplayServer.window_set_size(size)
		await get_tree().create_timer(0.4).timeout
		await get_tree().process_frame
		await _save(dir.path_join("production_%dx%d.png" % [size.x, size.y]))
	DisplayServer.window_set_size(Vector2i(1100, 700))
	await get_tree().create_timer(0.4).timeout
	await _save(dir.path_join("production_resized_1100x700.png"))
	DisplayServer.window_set_size(Vector2i(800, 520))
	await get_tree().create_timer(0.4).timeout
	await get_tree().process_frame
	if _player._ui:
		_player._ui.close_active()
	await get_tree().process_frame
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await get_tree().create_timer(0.3).timeout
	await _open_station("Production/Workbench")
	await _save(dir.path_join("workbench_recipes.png"))
	if _player._ui:
		_player._ui.close_active()
	await get_tree().process_frame
	await _capture_storage(dir)
	if _player._ui:
		_player._ui.close_active()
	await get_tree().process_frame
	await _save(dir.path_join("equipped_weapon.png"))
	if _player._prod_ui != null and _player._prod_ui.get("_tabs") != null:
		var tabs: TabContainer = _player._prod_ui.get("_tabs") as TabContainer
		if tabs != null and tabs.visible:
			tabs.current_tab = 0
			await get_tree().process_frame
	await _save(dir.path_join("production_narrow_800x500.png"))
	var report := FileAccess.open(dir.path_join("capture_report.txt"), FileAccess.WRITE)
	if report:
		var station_open := false
		if _player._prod_ui != null:
			station_open = bool(_player._prod_ui.visible)
		var furnace := get_tree().current_scene.get_node_or_null("Production/Furnace")
		var station_scrap := 0
		if furnace:
			station_scrap = furnace.input_inventory.count_def("scrap_metal")
		report.store_string("tab_open=%s tab_close=%s esc_open=%s esc_close=%s station_open=%s bag_scrap=%d station_scrap=%d window=%s viewport=%s\n" % [
			str(tab_opened), str(not tab_closed), str(esc_opened), str(esc_closed), str(station_open),
			_player.inventory.count_def("scrap_metal"), station_scrap, str(DisplayServer.window_get_size()),
			str(get_viewport().get_visible_rect().size)
		])
		if _player._inv_ui != null and _player._inv_ui.has_node("Root/Window"):
			var inv_window: Control = _player._inv_ui.get_node("Root/Window") as Control
			report.store_string("inventory_window=%s pos=%s\n" % [str(inv_window.size), str(inv_window.position)])
		if _player._prod_ui != null and _player._prod_ui.has_node("Root/Window"):
			var prod_window: Control = _player._prod_ui.get_node("Root/Window") as Control
			var bag_visible := false
			var bag_view: Control = _player._prod_ui.get("_player_view") as Control
			if bag_view:
				bag_visible = bag_view.visible and bag_view.is_visible_in_tree()
			report.store_string("production_window=%s pos=%s bag_visible=%s\n" % [str(prod_window.size), str(prod_window.position), str(bag_visible)])
		if _player.inventory != null:
			report.store_string("bag=%dx%d items=%d occupied=%d\n" % [_player.inventory.width, _player.inventory.height, _player.inventory.items.size(), _player.inventory.occupied_count()])
			for def_id in ["stone", "iron_ore", "primitive_axe", "primitive_pickaxe", "basic_melee", "wood"]:
				var def: ItemDef = Items.catalog().get_def(def_id)
				if def:
					report.store_string("size %s %dx%d\n" % [def_id, def.width, def.height])
			for uid in _player.inventory.items.keys():
				var item: ItemInstance = _player.inventory.get_item(str(uid))
				if item == null:
					continue
				var footprint: Vector2i = item.footprint(Items.catalog())
				var entry: Dictionary = _player.inventory.get_entry(str(uid))
				report.store_string("item %s %dx%d at %d,%d\n" % [item.def_id, footprint.x, footprint.y, int(entry.get("x", -1)), int(entry.get("y", -1))])
		if furnace:
			report.store_string("furnace_dist=%.2f can_reach=%s player=%s furnace=%s\n" % [
				_player.global_position.distance_to(furnace.global_position),
				str(furnace.can_reach(_player.global_position)),
				str(_player.global_position),
				str(furnace.global_position),
			])
	get_tree().quit()


func _open_station(path: String = "Production/Furnace") -> void:
	var furnace := get_tree().current_scene.get_node_or_null(path)
	if furnace == null:
		return
	# Walk toward the furnace until the server accepts the station interaction.
	var last_pos: Vector3 = _player.global_position
	var stuck_frames := 0
	for _step in 240:
		if furnace.can_reach(_player.global_position):
			break
		var offset: Vector3 = furnace.global_position - _player.global_position
		var wish := Vector2(offset.x, offset.z)
		if wish.length() > 0.01:
			wish = wish.normalized()
		if _player.global_position.distance_to(last_pos) < 0.01:
			stuck_frames += 1
		else:
			stuck_frames = 0
			last_pos = _player.global_position
		if stuck_frames > 8:
			wish = Vector2(-wish.y, wish.x)
		_player.submit_input.rpc_id(1, wish.x, wish.y, false, true, 0.0)
		await get_tree().physics_frame
	_player.submit_input.rpc_id(1, 0.0, 0.0, false, false, 0.0)
	for _attempt in 12:
		if furnace.has_method("request_interact"):
			furnace.request_interact.rpc_id(1)
		await get_tree().create_timer(0.25).timeout
		if _player._prod_ui != null and _player._prod_ui.visible:
			break
	if _player._prod_ui == null or not _player._prod_ui.visible:
		return
	var scrap_uid := ""
	for uid in _player.inventory.items.keys():
		var item: ItemInstance = _player.inventory.get_item(str(uid))
		if item != null and item.def_id == "scrap_metal":
			scrap_uid = str(uid)
			break
	if not scrap_uid.is_empty() and furnace.has_method("request_deposit"):
		furnace.request_deposit.rpc_id(1, scrap_uid, -1, -1, -1, "capture-deposit")
		await get_tree().create_timer(0.4).timeout
		furnace.request_deposit.rpc_id(1, scrap_uid, -1, -1, -1, "capture-deposit")
		await get_tree().create_timer(0.3).timeout


func _capture_storage(dir: String) -> void:
	var crate := get_tree().current_scene.get_node_or_null("SupplyCrate")
	if crate == null:
		return
	var last_pos: Vector3 = _player.global_position
	var stuck_frames := 0
	for _step in 240:
		if crate.can_reach(_player.global_position):
			break
		var offset: Vector3 = crate.global_position - _player.global_position
		var wish := Vector2(offset.x, offset.z)
		if wish.length() > 0.01:
			wish = wish.normalized()
		if _player.global_position.distance_to(last_pos) < 0.01:
			stuck_frames += 1
		else:
			stuck_frames = 0
			last_pos = _player.global_position
		if stuck_frames > 8:
			wish = Vector2(-wish.y, wish.x)
		_player.submit_input.rpc_id(1, wish.x, wish.y, false, true, 0.0)
		await get_tree().physics_frame
	_player.submit_input.rpc_id(1, 0.0, 0.0, false, false, 0.0)
	for _attempt in 12:
		if crate.has_method("request_interact"):
			crate.request_interact.rpc_id(1)
		await get_tree().create_timer(0.25).timeout
		if _player._inv_ui != null and _player._inv_ui.visible:
			break
	await get_tree().process_frame
	await _save(dir.path_join("storage_inventory.png"))


func _capture_drag_preview(dir: String) -> void:
	if _player._ui:
		_player._ui.open_inventory()
	await get_tree().process_frame
	await get_tree().process_frame
	var pick_uid := ""
	var pick_entry := {}
	for uid in _player.inventory.items.keys():
		var item: ItemInstance = _player.inventory.get_item(str(uid))
		if item != null and item.def_id == "primitive_pickaxe":
			pick_uid = str(uid)
			pick_entry = _player.inventory.get_entry(pick_uid)
			break
	if pick_uid.is_empty() or _player._inv_ui == null:
		return
	_player._inv_ui._on_cell_pressed(int(pick_entry.get("x", 0)), int(pick_entry.get("y", 0)), pick_uid, false, false, false, _player._inv_ui._player_view)
	await get_tree().process_frame
	var view: Control = _player._inv_ui._player_view.get_node("Grid")
	var cell := _drop_cell_for(pick_uid)
	var local := Vector2((float(cell.x) + 0.5) * float(view.cell_size), (float(cell.y) + 0.5) * float(view.cell_size))
	var canvas_pos: Vector2 = view.get_global_transform_with_canvas() * local
	Input.warp_mouse(canvas_pos)
	await get_tree().process_frame
	await get_tree().process_frame
	await _save(dir.path_join("inventory_drag_preview.png"))
	Input.warp_mouse(Vector2(8, 8))
	await get_tree().process_frame
	await get_tree().process_frame
	await _save(dir.path_join("inventory_preview_cleared.png"))
	Input.warp_mouse(canvas_pos)
	await get_tree().process_frame
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = canvas_pos
	release.global_position = canvas_pos
	get_viewport().push_input(release)
	await get_tree().create_timer(0.45).timeout
	await get_tree().process_frame
	await _save(dir.path_join("inventory_after_drag.png"))
	if _player._ui:
		_player._ui.close_active()
	await get_tree().process_frame


func _drop_cell_for(uid: String) -> Vector2i:
	var item: ItemInstance = _player.inventory.get_item(uid)
	var entry: Dictionary = _player.inventory.get_entry(uid)
	var origin := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
	if item == null:
		return origin
	for y in range(_player.inventory.height - 1, -1, -1):
		for x in range(_player.inventory.width - 1, -1, -1):
			if Vector2i(x, y) == origin:
				continue
			if _player.inventory.can_place(item, x, y, uid):
				return Vector2i(x, y)
	return origin


func _select_first_item() -> void:
	if _player._inv_ui == null or _player.inventory == null:
		return
	for uid in _player.inventory.items.keys():
		var item: ItemInstance = _player.inventory.get_item(str(uid))
		if item == null:
			continue
		var entry: Dictionary = _player.inventory.get_entry(str(uid))
		_player._inv_ui._on_cell_pressed(int(entry.get("x", 0)), int(entry.get("y", 0)), str(uid), false, false, false, _player._inv_ui._player_view)
		return


func _tap_inventory() -> bool:
	var press := InputEventKey.new()
	press.keycode = KEY_TAB
	press.physical_keycode = KEY_TAB
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	await get_tree().process_frame
	var release := InputEventKey.new()
	release.keycode = KEY_TAB
	release.physical_keycode = KEY_TAB
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame
	await get_tree().process_frame
	var opened := false
	if _player._inv_ui != null:
		opened = bool(_player._inv_ui.visible)
	return opened


func _tap_cancel() -> bool:
	var press := InputEventKey.new()
	press.keycode = KEY_ESCAPE
	press.physical_keycode = KEY_ESCAPE
	press.pressed = true
	Input.parse_input_event(press)
	await get_tree().process_frame
	await get_tree().process_frame
	var release := InputEventKey.new()
	release.keycode = KEY_ESCAPE
	release.physical_keycode = KEY_ESCAPE
	release.pressed = false
	Input.parse_input_event(release)
	await get_tree().process_frame
	await get_tree().process_frame
	var closed := _player._ui == null or not bool(_player._ui.is_blocking())
	return closed


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image:
		image.save_png(path)
