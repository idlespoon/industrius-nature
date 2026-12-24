extends Node

enum State { GAMEPLAY, INVENTORY, PRODUCTION, STORAGE, TRADE }

var state := State.GAMEPLAY
var player: Node
var inventory_panel: CanvasLayer
var production_panel: CanvasLayer
var trade_panel: CanvasLayer


func setup(owner_player: Node, inv: CanvasLayer, prod: CanvasLayer, trade: CanvasLayer) -> void:
	player = owner_player
	inventory_panel = inv
	production_panel = prod
	trade_panel = trade
	state = State.GAMEPLAY


func is_blocking() -> bool:
	return state != State.GAMEPLAY


func toggle_tab() -> void:
	if state == State.GAMEPLAY:
		open_inventory()
	else:
		close_active()


func handle_cancel() -> bool:
	if state == State.GAMEPLAY:
		return false
	close_active()
	return true


func open_inventory() -> void:
	_close_panels()
	_end_bank_session()
	state = State.INVENTORY
	if inventory_panel and player:
		inventory_panel.open_player(player.inventory)
		inventory_panel.set_credits(player.credits)
		inventory_panel.set_hotbar(player.hotbar)
		player._sync_inv_icon_state()
	_show_mouse()
	AudioHooks.play_ui("inventory_open")


func open_bank() -> void:
	_close_panels()
	state = State.STORAGE
	if player:
		player._bank_open = true
		player._open_container_path = NodePath()
	if inventory_panel and player:
		inventory_panel.open_bank(player.inventory, player.bank)
		inventory_panel.set_credits(player.credits)
		inventory_panel.set_hotbar(player.hotbar)
		player._sync_inv_icon_state()
	_show_mouse()


func open_storage(container_path: NodePath) -> void:
	_close_panels()
	_end_bank_session()
	state = State.STORAGE
	# Closing the previous panel clears the client path. Restore it before the storage view opens.
	if player:
		player._open_container_path = container_path
	var container := player.get_node_or_null(container_path) if player else null
	if inventory_panel and player and container:
		inventory_panel.open_with_container(player.inventory, container.inventory)
		inventory_panel.set_credits(player.credits)
		inventory_panel.set_hotbar(player.hotbar)
		player._sync_inv_icon_state()
	_show_mouse()


func open_production(path: NodePath, project: bool) -> void:
	var previous_container: NodePath = player._open_container_path if player else NodePath()
	_close_panels()
	_end_bank_session()
	state = State.PRODUCTION
	if player:
		if player.has_method("release_container_session"):
			player.release_container_session(previous_container)
		player._open_production_path = path
		player._open_container_path = NodePath()
	if production_panel and player:
		if project:
			production_panel.open_project(path, player.inventory)
		else:
			production_panel.open_station(path, player.inventory)
	_show_mouse()


func open_trade_invite() -> void:
	state = State.TRADE
	_show_mouse()


func open_trade() -> void:
	state = State.TRADE
	if inventory_panel and player:
		if inventory_panel.has_method("set_trade_mode"):
			inventory_panel.set_trade_mode(true)
		inventory_panel.open_player(player.inventory)
		inventory_panel.set_credits(player.credits)
		inventory_panel.set_hotbar(player.hotbar)
		player._sync_inv_icon_state()
	_show_mouse()


func close_active() -> void:
	var was_trade := state == State.TRADE
	var container_path: NodePath = player._open_container_path if player else NodePath()
	_close_panels()
	state = State.GAMEPLAY
	if player:
		if player.has_method("release_container_session"):
			player.release_container_session(container_path)
		else:
			player._open_container_path = NodePath()
		_end_bank_session()
		player._open_production_path = NodePath()
		if was_trade and player.has_method("_on_trade_cancel_pressed"):
			player._on_trade_cancel_pressed()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_set_hint_visible(true)
	AudioHooks.play_ui("inventory_close")


func refresh() -> void:
	if player == null:
		return
	if state == State.INVENTORY or state == State.TRADE or state == State.STORAGE:
		if inventory_panel and inventory_panel.visible:
			inventory_panel.apply_player_snapshot(player.inventory.to_dict())
			inventory_panel.set_hotbar(player.hotbar)
			inventory_panel.set_credits(player.credits)
	if state == State.PRODUCTION and production_panel and production_panel.visible:
		production_panel.refresh(player.inventory)


func _end_bank_session() -> void:
	if player != null and bool(player.get("_bank_open")) and player.has_method("_close_bank_session"):
		player._close_bank_session()


func _close_panels() -> void:
	if inventory_panel:
		inventory_panel.close()
	if production_panel:
		production_panel.close()
	if inventory_panel and inventory_panel.has_method("set_trade_mode"):
		inventory_panel.set_trade_mode(false)
	if trade_panel and state == State.TRADE:
		trade_panel.close_trade()


func _show_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_hint_visible(false)


func _set_hint_visible(show_hint: bool) -> void:
	if player != null and player.get("_hint_layer") != null:
		player._hint_layer.visible = show_hint
	if player != null and player.get("_hud") != null:
		player._hud.visible = show_hint
