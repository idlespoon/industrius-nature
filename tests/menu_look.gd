extends "res://tests/newcomer.gd"

## Pictures of the main menu, the keys page, the hints with changed keys, the Escape menu and the way back.
## Run through tests/menu_look.sh.

const Keys = preload("res://game/keys.gd")


func _run() -> void:
	await process_frame
	fleet = root.get_node("Fleet")
	change_scene_to_file("res://scenes/boot/boot.tscn")
	await until(func() -> bool: return current_scene != null and current_scene.get("_host") != null, 30.0)
	await wait(4.0)
	await shot("menu")
	frames.clear()
	await wait(4.0)
	speed("the main menu")
	var menu := current_scene
	for caption: String in ["Host a game", "Join a friend", "Character", "What's new", "Credits"]:
		menu._on_tab(caption)
		await wait(1.2)
		await shot("page_" + caption.to_lower().replace(" ", "_").replace("'", ""))
	menu._show_page("")
	menu._on_tab("Settings")
	await wait(0.6)
	await shot("settings")
	var settings: Node = root.find_children("*", "CanvasLayer", true, false).filter(func(l: Node) -> bool: return l.get("settings_only") == true)[0]
	settings._show_tab("Controls")
	await wait(0.6)
	await shot("keys")
	var page: Control = settings._pages["Controls"]
	page.buttons.scan.pressed.emit()
	await wait(0.4)
	await shot("keys_asking")
	await tap(KEY_E)
	await wait(0.4)
	await shot("keys_twice")
	settings._scroll.scroll_vertical = 700
	await wait(0.4)
	await shot("keys_down")
	settings._show_tab("Gameplay")
	await wait(0.4)
	await shot("gameplay")
	Keys.reset()
	var side := InputEventMouseButton.new()
	side.button_index = MOUSE_BUTTON_XBUTTON1
	Keys.set_key("interact", side)
	Keys.set_key("power_1", side)
	settings.back()
	menu._name.text = "Nova"
	menu._port.text = port
	menu._host.pressed.emit()
	await wait(2.5)
	await shot("loading")
	note(await until(func() -> bool:
		me = fleet.player_of(root.multiplayer.get_unique_id()) if fleet.active else null
		return me != null and not mine().is_empty(), 90.0), "joined from the menu")
	await wait(2.5)
	await pick_class()
	await wait(2.0)
	await shot("aboard_new_keys")
	var lock := find_prop("Ship_%d/Airlock" % int(mine().slot)) as Node3D
	await walk_to(lock.global_position + Vector3(0, 0, -2.0), 20.0)
	look(PI, 0.0)
	await wait(0.6)
	await shot("airlock_prompt")
	await press("interact")
	await wait(3.0)
	await shot("valley")
	await go(Vector3(-28, 0, 92), 2.0, 40.0)
	look(atan2(18.0, -12.0), 0.05)
	await wait(1.0)
	await shot("dome")
	look(atan2(-18.0, -20.0), 0.05)
	await wait(0.6)
	await shot("round_house")
	await press("ui_cancel")
	await wait(0.5)
	await shot("escape")
	(me._menu.find_child("MainMenu", true, false) as Button).pressed.emit()
	note(await until(func() -> bool: return current_scene != null and current_scene.get("_host") != null, 20.0), "Main menu leaves the game")
	await wait(3.0)
	await shot("menu_again")
	note(root.multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "no connection is left")
	print("DONE")
	quit()
