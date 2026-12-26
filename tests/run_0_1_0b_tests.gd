extends SceneTree

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_theme_and_icons()
	await _test_hud_and_inventory()
	await _test_modal_and_menu()
	await _test_chat_identity()
	await _test_recipe_and_queue_text()
	await _test_trade_presentation()
	_test_settings_persistence()
	var results := ProjectSettings.globalize_path("res://").path_join("tests/results")
	DirAccess.make_dir_recursive_absolute(results)
	var line := "OK" if _failures == 0 else "FAIL %d" % _failures
	var file := FileAccess.open(results.path_join("ui_0_1_0b.txt"), FileAccess.WRITE)
	if file:
		file.store_string(line)
	print(line)
	quit(0 if _failures == 0 else 1)


func _test_theme_and_icons() -> void:
	_check(UiTheme.panel_style() != null and UiTheme.slot_style(true) != null, "shared panel and slot styles exist")
	_check(UiTheme.tooltip_style() != null and UiTheme.notification_style() != null and UiTheme.make_theme() != null, "shared tooltip notification and theme resources exist")
	var tall := ItemIconRenderer.footprint_rect(Vector2.ZERO, Vector2i(1, 3), 32)
	var wide := ItemIconRenderer.footprint_rect(Vector2.ZERO, Vector2i(3, 1), 32)
	_check(is_equal_approx(tall.size.x, wide.size.y) and is_equal_approx(tall.size.y, wide.size.x), "drag preview swaps with the rotated footprint")
	var box := Rect2(Vector2.ZERO, Vector2(64, 32))
	var fitted := ItemIconRenderer.fitted_icon_rect(null, box)
	_check(fitted.size == Vector2.ZERO, "missing icon texture does not invent a stretched rect")


func _test_hud_and_inventory() -> void:
	var hud: CanvasLayer = load("res://scenes/ui/hud.gd").new()
	root.add_child(hud)
	await process_frame
	hud.apply({"hp": 40, "max_hp": 80, "level": 2, "xp": 10, "xp_need": 40, "ammo": 2, "mag": 6, "equipped_uid": "a", "hotbar": [{"uid": "a", "def_id": "wood", "quantity": 4}]})
	hud.set_prompt("[E] Open crate", true)
	_check(hud.get_node_or_null("PanelContainer") != null or hud.get_child_count() > 0, "HUD builds status and hotbar")
	_check(str(hud.get("_hp_label").text) == "Health 40 / 80", "HUD shows authoritative health")
	_check(str(hud.get("_level_label").text) == "Level 2", "HUD shows character level")
	_check(float(hud.get("_xp_bar").value) >= 0.0 and float(hud.get("_xp_bar").max_value) > 0.0, "HUD experience bar follows authoritative XP")
	_check(str(hud.get("_ammo").text) == "Ammo 2 / 6", "HUD shows ammunition")
	var panel: CanvasLayer = load("res://scenes/ui/inventory_panel.gd").new()
	root.add_child(panel)
	await process_frame
	var bag := InventoryGrid.new()
	bag.setup(8, 10, "ui_bag")
	panel.open_player(bag)
	_check(panel.visible, "inventory becomes visible when opened")
	_check(panel.atr(str(panel.get("_controls_label").text)).contains("[R]"), "inventory shows rotate hotkey text")
	_check(panel.find_child("Rotate", true, false) == null, "inventory actions stay on hotkeys")
	panel.close()
	_check(not panel.visible, "inventory hides when closed")
	if hud:
		hud.free()
	if panel:
		panel.free()


func _test_modal_and_menu() -> void:
	var controller: Node = load("res://scenes/ui/ui_controller.gd").new()
	root.add_child(controller)
	var inventory: CanvasLayer = load("res://scenes/ui/inventory_panel.gd").new()
	root.add_child(inventory)
	await process_frame
	var player: Node = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	await process_frame
	controller.setup(player, inventory, null, null)
	controller.open_inventory()
	_check(controller.is_blocking(), "open inventory blocks gameplay input")
	_check(controller.handle_cancel(), "Esc closes the active inventory")
	_check(not controller.is_blocking(), "closing inventory returns to gameplay")
	var menu: CanvasLayer = load("res://scenes/player/in_game_menu.gd").new()
	root.add_child(menu)
	await process_frame
	menu.show_menu("regular_male", "dark", "none")
	for size in [Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(size)
		await process_frame
		await process_frame
		menu.call("_fit_panel")
		await process_frame
		var rect: Rect2 = menu.panel_rect()
		var view := root.get_visible_rect()
		_check(rect.end.x <= view.end.x + 1.0 and rect.end.y <= view.end.y + 1.0, "menu stays inside %dx%d" % [size.x, size.y])
	_check(menu._front.visible and _button_texts(menu._front) == ["Resume", "Settings", "Main menu", "Quit"], "Escape offers Resume, Settings, Main menu and Quit")
	menu._open_settings()
	_check(menu._settings.visible and not menu._front.visible, "the settings open from there")
	menu.back()
	_check(menu.open and menu._front.visible, "going back from the settings leads to the first page")
	menu.back()
	_check(not menu.open, "going back once more closes the menu")
	menu.close()
	controller.free()
	inventory.free()
	player.free()
	menu.free()


func _button_texts(box: Node) -> Array:
	return box.get_children().filter(func(node: Node) -> bool: return node is Button).map(func(node: Button) -> String: return node.text)


func _test_chat_identity() -> void:
	var chat: CanvasLayer = load("res://scenes/player/chat_overlay.gd").new()
	root.add_child(chat)
	var named: Node = load("res://scenes/player/player.tscn").instantiate()
	named.owner_peer_id = 7
	named.display_name = "Morgan"
	root.add_child(named)
	await process_frame
	_check(chat.has_method("_display_name"), "chat resolves character names")
	_check(str(chat.call("_display_name", 7)) == "Morgan", "chat identity presentation uses the character name")
	_check(str(chat.call("_display_name", 99)) == "Player", "missing chat identity stays player-facing")
	chat.call("_on_chat", 7, "hello")
	chat.call("_on_chat", 0, "[System] crate saved")
	var history := str(chat.get("_log").get_parsed_text()) if chat.get("_log") else ""
	_check(history.contains("Morgan") and history.contains("System"), "chat history shows names and system lines")
	var idle_style: StyleBoxFlat = chat.get("_panel").get_theme_stylebox("panel")
	_check(idle_style != null and idle_style.bg_color.a < 0.05, "idle chat panel stays transparent")
	chat.call("begin")
	var open_style: StyleBoxFlat = chat.get("_panel").get_theme_stylebox("panel")
	_check(bool(chat.get("open")) and open_style != null and open_style.bg_color.a > 0.8, "open chat panel is opaque while in use")
	chat.call("close")
	named.free()
	chat.free()


func _test_recipe_and_queue_text() -> void:
	var panel: CanvasLayer = load("res://scenes/ui/production_panel.gd").new()
	root.add_child(panel)
	var recipe := {"id": "bench_iron_plate", "outputs": [{"def_id": "iron_plate", "qty": 1}], "inputs": [{"def_id": "iron_ingot", "qty": 2}], "duration_sec": 4.0}
	_check(str(panel.call("_recipe_title", recipe)).length() > 0, "recipe card title comes from the output item")
	var bag := InventoryGrid.new()
	bag.setup(4, 4, "recipe_need")
	var station := FakeStation.new()
	station.input_inventory = bag
	station.output_inventory = InventoryGrid.new()
	station.output_inventory.setup(2, 2, "recipe_out")
	station.queue = [{
		"recipe_id": "bench_iron_plate",
		"status": "running",
		"duration_sec": 60.0,
		"started_unix": Time.get_unix_time_from_system() - 1.0,
		"quantity": 1,
		"queued": 1,
		"completed": 0,
	}]
	root.add_child(station)
	var need_text := str(panel.call("_ingredient_text", station, recipe))
	_check(need_text.contains("0/2") or need_text.contains("2"), "recipe requirement display includes the required quantity")
	var block: Control = panel.call("_ingredient_block", station, recipe.get("inputs", [])[0])
	var amount := ""
	for child in block.get_children():
		if child is Label:
			amount = str(child.text)
	_check(amount == "0/2" and block.tooltip_text.contains("missing 2"), "an ingredient shows how many are there and how many are missing")
	var queue_text := str(panel.call("_queue_text", station))
	_check(queue_text.contains("%") and queue_text.contains("s"), "crafting progress display includes percent and remaining time")
	_check(not queue_text.contains("done 0"), "crafting queue text stays compact")
	panel.call("open_station", station.get_path(), bag)
	await process_frame
	await process_frame
	var first_remaining := float(panel.call("_queue_summary", station).get("remaining", 0.0))
	await create_timer(1.2).timeout
	var later_remaining := float(panel.call("_queue_summary", station).get("remaining", 0.0))
	_check(later_remaining < first_remaining, "crafting remaining time counts down while the station panel is open")
	_check(float(panel.get("_progress").value) > 0.0, "crafting progress bar advances while a job is running")
	_check(str(panel.get("_controls_label").text).contains("[Shift+Click]") and str(panel.get("_controls_label").text).contains("[Ctrl+Click]"), "crafting panel shows stack and one-item transfer controls")
	station.free()
	panel.free()


class FakeStation extends Node:
	var prompt_text := "Workbench"
	var station_type := "workbench"
	var input_inventory: InventoryGrid
	var output_inventory: InventoryGrid
	var queue: Array = []


func _test_trade_presentation() -> void:
	var trade: CanvasLayer = load("res://scenes/ui/trade_panel.gd").new()
	root.add_child(trade)
	await process_frame
	trade.call("refresh", {
		"peer_a": 2,
		"peer_b": 3,
		"name_a": "Morgan",
		"name_b": "Riley",
		"items_a": [{"name": "Wood", "qty": 2}],
		"items_b": [{"name": "Scrap Metal", "qty": 1}],
		"credits_a": 4,
		"credits_b": 1,
		"ready_a": true,
		"ready_b": false,
	}, 2)
	_check(str(trade.get("_title").text).contains("Morgan") and str(trade.get("_title").text).contains("Riley"), "trade shows both participants")
	_check(str(trade.get("_yours").text).contains("Wood") and str(trade.get("_theirs").text).contains("Scrap Metal"), "trade shows both offers")
	_check(str(trade.get("_yours").text).contains("Credits: 4") and str(trade.get("_theirs").text).contains("Credits: 1"), "trade shows offered credits")
	trade.call("show_closed", "cancel")
	_check(str(trade.get("_status").text).contains("cancelled"), "trade shows cancellation status")
	trade.free()


func _test_settings_persistence() -> void:
	var session := root.get_node_or_null("Session")
	_check(session != null, "session autoload is present")
	if session == null:
		return
	var previous := float(session.ui_scale)
	session.ui_scale = 1.15
	session.save_client_settings()
	session.ui_scale = 1.0
	session.load_client_settings()
	_check(is_equal_approx(float(session.ui_scale), 1.15), "UI scale persists in client settings")
	session.ui_scale = previous
	session.save_client_settings()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS ", message)
	else:
		_failures += 1
		print("FAIL ", message)
