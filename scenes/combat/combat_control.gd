extends Node

## The owning player's side of combat: trigger, aiming, powers, HUD and the armor and class screens.

const Arsenal = preload("res://game/combat/arsenal.gd")
const Tempo = preload("res://game/combat/tempo.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const CombatHud = preload("res://scenes/combat/combat_hud.gd")
const LoadoutPanel = preload("res://scenes/combat/loadout_panel.gd")

const AIM_INTERVAL := 0.05
const BASE_ARM := 4.5

var player: CharacterBody3D
var panel: CanvasLayer
var _hud: CanvasLayer
var _down := false
var _held_sec := 0.0
var _aiming := false
var _aim_left := 0.0
var _zoom := 0.0
var _base_fov := 75.0
var _asked_class := false
var _age := 0.0


func _ready() -> void:
	name = "CombatControl"
	player = get_parent() as CharacterBody3D
	for i in Abilities.KEYS.size():
		_bind("power_%d" % (i + 1), OS.find_keycode_from_string(Abilities.KEYS[i]))
	if player._no_screen():
		set_process(false)
		return
	_hud = CombatHud.new()
	_hud.name = "CombatHud"
	player.add_child.call_deferred(_hud)
	panel = LoadoutPanel.new()
	panel.name = "LoadoutPanel"
	player.add_child.call_deferred(panel)
	_base_fov = _camera().fov


func _bind(action: String, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)


func _camera() -> Camera3D:
	return player.get_node("CameraRig/SpringArm3D/Camera3D") as Camera3D


func _scripted() -> bool:
	return Session.drive or Session.watch or Session.stance_watch or Session.prod_watch or Session.build_watch or not Session.ui_capture_dir.is_empty()


func _connected() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not peer is OfflineMultiplayerPeer and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## True while the player is in the world with nothing open.
func in_world() -> bool:
	if (not Session.steering() and not player.ui_capture_active and not player.has_meta("live_check")) or not player.is_alive() or panel.visible:
		return false
	if not str(player.held_by).is_empty() or Fleet.blocks_input():
		return false
	if player._ui != null and bool(player._ui.is_blocking()):
		return false
	for other: Node in [player._chat, player._menu]:
		if other != null and bool(other.get("open")):
			return false
	for other: Node in [player._systems, player._dialogue]:
		if other != null and bool(other.visible):
			return false
	return player._build == null or not bool(player._build.get("active"))


func _process(delta: float) -> void:
	if not _connected():
		return
	_age += delta
	# Wait for the server's word, so that nobody who already has a class is asked again.
	if not _asked_class and _age > 2.0 and player._kit.synced and not _scripted():
		_asked_class = true
		if player._kit.granted.is_empty():
			panel.open("class")
	var free := in_world()
	if Input.is_action_just_pressed("class_menu") and (free or panel.visible):
		panel.toggle("class")
		return
	if Input.is_action_just_pressed("skills") and (free or panel.visible):
		panel.toggle("talents")
		return
	var def: ItemDef = player._equipped_def()
	var armed: bool = player._kit.handles(def)
	var down: bool = free and armed and player.harvest_left <= 0.0 and Input.is_action_pressed("attack")
	var kit: Node = player._kit
	if down != _down:
		_down = down
		kit.set_trigger.rpc_id(1, down, player._client_aim_point())
		_held_sec = 0.0
		if down:
			kit.own_swing.press(def, Arsenal.weapon(def.id))
		_aim_left = AIM_INTERVAL
	elif down:
		if _held_sec < Tempo.HOLD_SEC and _held_sec + delta >= Tempo.HOLD_SEC:
			kit.hold_trigger.rpc_id(1)
		_held_sec += delta
		_aim_left -= delta
		if _aim_left <= 0.0:
			_aim_left = AIM_INTERVAL
			kit.update_aim.rpc_id(1, player._client_aim_point())
	var weapon := Arsenal.weapon(def.id) if armed else {}
	var blade := str(weapon.get("kind", "")) == "blade" # all of them can block
	var can_aim := str(weapon.get("kind", "")) == "gun" or blade or (def != null and def.equip_slot == "firearm")
	var aiming: bool = free and can_aim and Input.is_action_pressed("aim")
	if aiming != _aiming:
		_aiming = aiming
		kit.set_aiming.rpc_id(1, aiming)
	if free:
		for i in Abilities.KEYS.size():
			if Input.is_action_just_pressed("power_%d" % (i + 1)):
				kit.request_power.rpc_id(1, i, player._client_aim_point())
	# A vehicle has its own camera distance and hides its driver itself.
	if player.riding == null:
		_zoom_view(delta, weapon, aiming and not blade)


func _zoom_view(delta: float, weapon: Dictionary, on: bool) -> void:
	_zoom = move_toward(_zoom, 1.0 if on else 0.0, delta * 7.0)
	var camera := _camera()
	var arm := camera.get_parent() as SpringArm3D
	var tight := float(weapon.get("zoom", 55.0)) if on or _zoom <= 0.0 else camera.fov
	if on:
		camera.set_meta("tight", tight)
	tight = float(camera.get_meta("tight", 55.0))
	_base_fov = Session.field_of_view
	var eased := smoothstep(0.0, 1.0, _zoom)
	var scoped := tight < 25.0
	camera.fov = lerpf(_base_fov, tight, eased)
	arm.spring_length = lerpf(BASE_ARM, 0.4 if scoped else 1.9, eased)
	player.get_node("CameraRig").set("look_scale", lerpf(1.0, tight / _base_fov, eased))
	player.get_node("Visual").visible = not (scoped and _zoom > 0.6) and not player.get_node("CameraRig").too_close and not (player.has_node("TalkCamera") and player.get_node("TalkCamera").hides_player())
	if _hud and _hud.is_inside_tree():
		_hud.set_scope(scoped and _zoom > 0.6)
