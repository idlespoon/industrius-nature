extends CanvasLayer

## Walks a new player through their first minutes, one line at a time. Each step ends when the player has
## done it, so nobody has to press "next". Finished steps are remembered on this computer. Somebody who plays on
## without doing a step is not held back by it, an experienced character sees none of this, and H hides it.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const ClassHomes = preload("res://game/class_homes.gd")
const Hud = preload("res://scenes/ui/hud.gd")
const PodPath = preload("res://game/pod_path.gd")
const CONFIG_SECTION := "first_steps"
## A step that the player has gone past stays this long.
const PATIENCE := 40.0
const EXPERIENCED := 5

## What "done" may say in game/class_homes.gd.
var _checks := {
	"walked": func() -> bool: return _walked > 6.0,
	"bag": func() -> bool: return _bag_seen,
	"build": func() -> bool: return _build_seen,
	"outside": func() -> bool: return _outside,
	"talked": func() -> bool: return _talked,
	"journal": func() -> bool: return _quests_seen,
	"power": func() -> bool: return _power_used,
	"fought": func() -> bool: return int(_player.get("xp")) > 0 or int(_player.get("level")) > 1,
	"seated": func() -> bool: return _in_seat() or _flew,
	"flown": func() -> bool: return _flew,
	"map": func() -> bool: return _map_seen,
	"landed": func() -> bool: return _has_landed(),
}
## key: what to press. done: checked every half second.
var _usual: Array[Dictionary] = [
	{"id": "move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk around your ship. Hold {sprint} to run.", "done": func() -> bool: return _walked > 6.0},
	{"id": "bag", "key": "{inventory}", "text": "Open your bag. You start with a blade, a sidearm and tools.", "done": func() -> bool: return _bag_seen},
	{"id": "build", "key": "{build}", "text": "Open build mode in the bay behind the cockpit to furnish your ship.", "done": func() -> bool: return _build_seen or _outside},
	{"id": "outside", "key": "{interact}", "text": "Walk to the airlock at the back of the ship and step outside.", "done": func() -> bool: return _outside},
	{"id": "talk", "key": "{interact}", "text": "Follow the yellow marker to Mara in the outpost and talk to her.", "done": func() -> bool: return _talked},
	{"id": "quests", "key": "{quests}", "text": "Open your journal. {skills} shows your talents and {class_menu} your class.", "done": func() -> bool: return _quests_seen},
	{"id": "seat", "key": "{interact}", "text": "To travel, call a pod back to your ship, walk to the cockpit and take the pilot seat." if PodPath.on else "To travel, go back aboard, walk to the cockpit and take the pilot seat.", "done": func() -> bool: return _in_seat() or _flew},
	{"id": "launch", "key": "{jump}", "text": "Leave orbit." if PodPath.on else "Launch into orbit.", "done": func() -> bool: return _flew},
	{"id": "map", "key": "{star_map}", "text": "Open the star map and choose a place to go.", "done": func() -> bool: return _map_seen},
	{"id": "land", "key": "{build_lock}", "text": "Fly close to a world, then land or go into orbit." if PodPath.on else "Fly close to a landing site, then land.", "done": func() -> bool: return _has_landed()},
]
var _steps: Array[Dictionary] = _usual.duplicate()
## The class whose home world the guide is about, empty for the usual start.
var _home := ""
var _power_used := false
var _player: Node3D
var _panel: PanelContainer
var _keys: HBoxContainer
var _text: Label
var _count: Label
var _at := 0
var _left := 0.0
var _hold := 0.0
var _shown := 0.0
var _last_spot := Vector3.INF
var _walked := 0.0
var _bag_seen := false
var _build_seen := false
var _map_seen := false
var _quests_seen := false
var _talked := false
var _outside := false
var _flew := false


func setup(player: Node3D) -> void:
	_player = player


func _ready() -> void:
	layer = 17
	_panel = PanelContainer.new()
	# Under the level. The top middle is for messages and the right side for quests.
	_panel.position = Vector2(12, 44)
	_panel.custom_minimum_size.x = 226
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.74))
	add_child(_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	_panel.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	_keys = HBoxContainer.new()
	_keys.add_theme_constant_override("separation", 4)
	row.add_child(_keys)
	_count = Label.new()
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiTheme.apply_label(_count, 11, UiTheme.MUTED)
	row.add_child(_count)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_text, 14)
	box.add_child(_text)
	var hide := UiTheme.key_row(box, [["{hide_guide}", "hide this guide"]])
	UiTheme.apply_label(hide.get_child(1) as Label, 11, UiTheme.MUTED)
	_panel.modulate.a = 0.0
	_recall()
	_show_step()


func _recall() -> void:
	var cfg := ConfigFile.new()
	_at = 0
	if cfg.load(Session.settings_path()) == OK:
		_at = clampi(int(cfg.get_value(CONFIG_SECTION, _who(), 0)), 0, _steps.size())


## A class with a world of its own gets the steps written for that world, then the usual ones it asks for.
func _follow_class() -> void:
	var kit: Node = _player.get("_kit")
	var chosen := str(_player.get("class_id")) if kit != null and not (kit.granted as Array).is_empty() else ""
	var home := ClassHomes.home(chosen)
	# Changing class later on does not start the guide again.
	if home.is_empty() or chosen == _home or not _home.is_empty():
		return
	_home = chosen
	_steps = []
	for step: Dictionary in home.get("steps", []):
		_steps.append({"id": step.id, "key": step.key, "text": step.text, "done": _check(str(step.done))})
	for id: String in home.get("then", ["bag", "quests", "seat", "launch", "map", "land"]):
		_steps.append_array(_usual.filter(func(step: Dictionary) -> bool: return str(step.id) == id))
	_recall()
	_show_step()


func _check(name: String) -> Callable:
	if name.begins_with("quest:"):
		var quest := name.trim_prefix("quest:")
		return func() -> bool: return (Journal.mine.get("done", {}) as Dictionary).has(quest)
	return _checks.get(name, func() -> bool: return false)


## A new character starts the guide again.
func _who() -> String:
	return "step_%s%s" % [str(Session.character_id).md5_text().left(12), "" if _home.is_empty() else "_" + _home]


func _process(delta: float) -> void:
	if _player != null:
		_follow_class()
	if _player == null or _at >= _steps.size():
		visible = false
		# Whoever hides the guide before choosing a class has said enough.
		set_process(_player != null and _home.is_empty() and (_player._kit.granted as Array).is_empty())
		return
	_watch()
	UiTheme.shrink(_panel)
	var open := _hold <= 0.0 and not Hud.covered(_player) and str(_player.get("held_by")) != "pod"
	_panel.modulate.a = move_toward(_panel.modulate.a, 1.0 if open else 0.0, delta * 6.0)
	visible = _panel.modulate.a > 0.0
	if _hold > 0.0:
		_hold -= delta
		return
	_left -= delta
	_shown += delta if open else 0.0
	if _left > 0.0:
		return
	_left = 0.5
	if _knows_the_game():
		_go_to(_steps.size())
		return
	# Things done early count, so their steps are skipped when their turn comes.
	var reached := _at
	while reached < _steps.size() and (_steps[reached].done as Callable).call():
		reached += 1
	if reached == _at and _shown > PATIENCE:
		for later in range(_at + 1, _steps.size()):
			if (_steps[later].done as Callable).call():
				reached = _at + 1
				break
	if reached != _at:
		_go_to(reached)


func _go_to(step: int) -> void:
	_at = step
	_shown = 0.0
	AudioHooks.play_ui("ui_confirm")
	var cfg := ConfigFile.new()
	cfg.load(Session.settings_path())
	cfg.set_value(CONFIG_SECTION, _who(), _at)
	cfg.save(Session.settings_path())
	_hold = 0.8
	_panel.modulate.a = 0.0
	visible = false
	_show_step()


func _knows_the_game() -> bool:
	return int(_player.get("level")) >= EXPERIENCED


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("hide_guide") or not visible or _at >= _steps.size():
		return
	var build: Node = _player.get("_build")
	if build == null or not bool(build.get("active")): # H repairs while building
		_go_to(_steps.size())
		get_viewport().set_input_as_handled()


func _show_step() -> void:
	if _at >= _steps.size():
		return
	for cap in _keys.get_children():
		cap.free()
	for key: String in str(_steps[_at].key).split(" ", false):
		if key != "+":
			UiTheme.key_cap(_keys, key, 14)
	_text.text = str(_steps[_at].text)
	_count.text = "%d / %d" % [_at + 1, _steps.size()]


func _watch() -> void:
	var here := _player.global_position
	if _last_spot != Vector3.INF:
		var step := here.distance_to(_last_spot)
		if step < 3.0:
			_walked += step
	_last_spot = here
	var ui: Node = _player.get("_ui")
	_bag_seen = _bag_seen or (ui != null and int(ui.get("state")) == 1)
	var build: Node = _player.get("_build")
	_build_seen = _build_seen or (build != null and bool(build.get("active")))
	_quests_seen = _quests_seen or Input.is_action_just_pressed("quests")
	for i in range(1, 5):
		_power_used = _power_used or Input.is_action_just_pressed("power_%d" % i)
	var dialogue: Node = _player.get("_dialogue")
	_talked = _talked or (dialogue != null and bool(dialogue.get("visible")))
	var fleet := get_node_or_null("/root/Fleet")
	if fleet != null and fleet.blocks_input():
		_map_seen = true
	if _flight_mode() == "flying":
		_flew = true
	_outside = _outside or here.y < 1500.0


func _ship() -> Dictionary:
	var fleet := get_node_or_null("/root/Fleet")
	if fleet == null or not fleet.has_method("ship_at"):
		return {}
	return fleet.ship_at(_player.global_position)


func _flight_mode() -> String:
	return str(_ship().get("mode", ""))


func _in_seat() -> bool:
	return int(_ship().get("pilot", 0)) == multiplayer.get_unique_id()


func _has_landed() -> bool:
	return _flew and (_flight_mode() in ["docked", "orbit"] or _player.global_position.y < 1500.0)
