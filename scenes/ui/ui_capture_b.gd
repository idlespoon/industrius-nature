extends Node

## Windowed UI capture for Build 0.1.0b. Not used during normal play.

var _player: Node


func run(player: Node) -> void:
	_player = player
	_player.ui_capture_active = true
	await _capture()


func _capture() -> void:
	var dir := Session.ui_capture_dir
	DirAccess.make_dir_recursive_absolute(dir)
	await get_tree().create_timer(1.6).timeout
	var sizes := [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await get_tree().create_timer(0.4).timeout
	await _save(dir.path_join("hud_1280x720.png"))
	if _player._systems:
		_player._systems.open_page("quests")
		await get_tree().process_frame
		await get_tree().process_frame
		await _save(dir.path_join("quests_1280x720.png"))
		_player._systems.open_page("craft")
		await get_tree().process_frame
		await _save(dir.path_join("craft_1280x720.png"))
		_player._systems.open_page("settlement")
		await get_tree().process_frame
		await _save(dir.path_join("skills_1280x720.png"))
		_player._systems.open_page("quests")
		await get_tree().process_frame
		await _save(dir.path_join("class_1280x720.png"))
		_player._systems.open_page("craft")
		await get_tree().process_frame
		await _save(dir.path_join("bank_1280x720.png"))
		_player._systems.close_panel()
		await get_tree().process_frame
	if _player._dialogue:
		var mara := get_tree().current_scene.get_node_or_null("TownNpcs/Mara") if get_tree().current_scene else null
		if mara != null and mara.has_method("dialogue_payload"):
			_player._dialogue.open_dialogue(mara.dialogue_payload())
			await get_tree().process_frame
			await _save(dir.path_join("dialogue_choices_1280x720.png"))
			_player._dialogue.close()
			await get_tree().process_frame
		var bram := get_tree().current_scene.get_node_or_null("TownNpcs/Bram") if get_tree().current_scene else null
		if bram != null and bram.has_method("dialogue_payload"):
			_player._dialogue.open_dialogue(bram.dialogue_payload())
			await get_tree().process_frame
			await _save(dir.path_join("dialogue_pages_1280x720.png"))
			_player._dialogue.close()
			await get_tree().process_frame
		var iris := get_tree().current_scene.get_node_or_null("TownNpcs/Iris") if get_tree().current_scene else null
		if iris != null and iris.has_method("dialogue_payload"):
			_player._dialogue.open_dialogue(iris.dialogue_payload())
			await get_tree().process_frame
			await _save(dir.path_join("dialogue_topics_1280x720.png"))
			_player._dialogue.close()
			await get_tree().process_frame
	for size in sizes:
		DisplayServer.window_set_size(size)
		await get_tree().create_timer(0.35).timeout
		if _player._ui:
			_player._ui.open_inventory()
		await get_tree().process_frame
		await get_tree().process_frame
		await _save(dir.path_join("inventory_%dx%d.png" % [size.x, size.y]))
		if _player._ui:
			_player._ui.close_active()
		await get_tree().process_frame
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await get_tree().create_timer(0.3).timeout
	await _open_station("Production/Workbench")
	for size in sizes:
		DisplayServer.window_set_size(size)
		await get_tree().create_timer(0.35).timeout
		await _save(dir.path_join("crafting_%dx%d.png" % [size.x, size.y]))
	if _player._ui:
		_player._ui.close_active()
	await get_tree().process_frame
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await get_tree().create_timer(0.25).timeout
	await _capture_storage(dir)
	if _player._ui:
		_player._ui.close_active()
	await get_tree().process_frame
	if _player._trade_ui:
		_player._trade_ui.refresh({
			"peer_a": int(_player.owner_peer_id),
			"peer_b": int(_player.owner_peer_id) + 1,
			"name_a": str(_player.display_name) if str(_player.display_name) != "" else "Player",
			"name_b": "Riley",
			"items_a": [{"name": "Wood", "qty": 4}],
			"items_b": [{"name": "Scrap Metal", "qty": 2}],
			"credits_a": 6,
			"credits_b": 2,
			"ready_a": true,
			"ready_b": false,
		}, int(_player.owner_peer_id))
		await get_tree().process_frame
		await get_tree().process_frame
		await _save(dir.path_join("trading_1280x720.png"))
		_player._trade_ui.show_closed("cancel")
		await get_tree().process_frame
		await _save(dir.path_join("trading_cancelled_1280x720.png"))
		_player._trade_ui.close_trade()
	if _player._build:
		if not bool(_player._build.get("active")):
			_player._build.toggle()
		await get_tree().process_frame
		await get_tree().process_frame
		await _save(dir.path_join("construction_1280x720.png"))
		_player._build.exit_mode()
	if _player._chat:
		_player._chat.begin()
		_player._chat.call("_on_chat", int(_player.owner_peer_id), "hello from capture")
		_player._chat.call("_on_chat", 0, "[System] capture ready")
		await get_tree().process_frame
		await _save(dir.path_join("chat_1280x720.png"))
		_player._chat.close()
		await get_tree().process_frame
		await _save(dir.path_join("chat_idle_1280x720.png"))
	if _player._menu:
		_player._menu.show_menu(_player.model_id, _player.skin_id, _player.hair_id)
		for size in sizes:
			DisplayServer.window_set_size(size)
			await get_tree().create_timer(0.3).timeout
			_player._menu.call("_fit_panel")
			await get_tree().process_frame
			await _save(dir.path_join("menu_%dx%d.png" % [size.x, size.y]))
		_player._menu.close()
	DisplayServer.window_set_size(Vector2i(960, 540))
	await get_tree().create_timer(0.3).timeout
	await _save(dir.path_join("hud_960x540.png"))
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await get_tree().create_timer(0.3).timeout
	await _save(dir.path_join("hud_1920x1080.png"))
	get_tree().quit()


func _open_station(path: String) -> void:
	var station := get_tree().current_scene.get_node_or_null(path)
	if station == null:
		return
	for _step in 240:
		if station.can_reach(_player.global_position):
			break
		var offset: Vector3 = station.global_position - _player.global_position
		var wish := Vector2(offset.x, offset.z)
		if wish.length() > 0.01:
			wish = wish.normalized()
		_player.submit_input.rpc_id(1, wish.x, wish.y, false, true, 0.0)
		await get_tree().physics_frame
	_player.submit_input.rpc_id(1, 0.0, 0.0, false, false, 0.0)
	for _attempt in 12:
		if station.has_method("request_interact"):
			station.request_interact.rpc_id(1)
		await get_tree().create_timer(0.25).timeout
		if _player._prod_ui != null and _player._prod_ui.visible:
			return


func _capture_storage(dir: String) -> void:
	var crate := get_tree().current_scene.get_node_or_null("SupplyCrate")
	if crate == null:
		crate = get_tree().current_scene.find_child("SupplyCrate", true, false)
	if crate == null:
		await _save(dir.path_join("storage_missing.png"))
		return
	for _step in 240:
		if crate.can_reach(_player.global_position):
			break
		var offset: Vector3 = crate.global_position - _player.global_position
		var wish := Vector2(offset.x, offset.z)
		if wish.length() > 0.01:
			wish = wish.normalized()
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
	await _save(dir.path_join("storage_1280x720.png"))


func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image:
		image.save_png(path)
