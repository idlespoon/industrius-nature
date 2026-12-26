extends CanvasLayer

## The name of a class's world when its new player first stands on it, and the clock of a training trial.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const ClassHomes = preload("res://game/class_homes.gd")
const Data = preload("res://game/quests/origins.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")
const JournalHud = preload("res://scenes/quests/journal_hud.gd")
const CARD_SEC := 6.5


var _sheet: Control
var _class := ""
var _card := -1.0
var _left := 0.0
var _felled := 0
var _bump := 0.0
var _second := -1
var _course := ""
var _gate := 0
var _run_left := 0.0
var _ran := 0.0


func _ready() -> void:
	layer = 15
	_sheet = Control.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_all)
	add_child(_sheet)
	set_process(false)


## The card waits until the player stands on the ground there.
func arrive(class_id: String) -> void:
	_class = class_id
	_card = -1.0
	set_process(true)


## left is in seconds and includes the countdown before the minute. 0 ends the trial.
func trial(left: float, felled: int) -> void:
	if felled > _felled and left > 0.0:
		_bump = 1.0
	if _left <= 0.0 and left > 0.0:
		var player: Node = Fleet.player_of(multiplayer.get_unique_id())
		if player != null and player.get("_dialogue") != null and player._dialogue.visible:
			player._dialogue.close()
	_left = left
	_felled = felled
	set_process(true)
	_sheet.queue_redraw()


## next 0 means that the clock has not started.
func course(id: String, next: int, left: float) -> void:
	if next > _gate or id.is_empty() and not _course.is_empty():
		_bump = 1.0
		AudioHooks.play_ui("click")
	if id.is_empty() and not _course.is_empty():
		_ran = 2.5
	else:
		_course = id
	_gate = next
	_run_left = left if not id.is_empty() else _run_left
	set_process(true)


func _process(delta: float) -> void:
	_bump = move_toward(_bump, 0.0, delta * 4.0)
	if _ran > 0.0:
		_ran -= delta
		if _ran <= 0.0:
			_course = ""
	elif _gate > 0:
		_run_left = maxf(0.0, _run_left - delta)
	if _left > 0.0:
		_left = maxf(0.0, _left - delta)
		var second := ceili(_left)
		if second != _second and (second <= 3 or second > Data.TRIAL_SEC and second <= Data.TRIAL_SEC + 3):
			AudioHooks.play_ui("click")
		_second = second
	if not _class.is_empty():
		if _card < 0.0:
			var player: Node3D = Fleet.player_of(multiplayer.get_unique_id())
			if player != null and str(player.get("held_by")) in ["", "<null>"] and Galaxy.site_at(player.global_position) == str((ClassHomes.HOMES[_class] as Dictionary).site) and not Fleet.ship_at(player.global_position).has("slot"):
				_card = 0.0
		else:
			_card += delta
			JournalHud.title_until = Time.get_ticks_msec() + 200
			if _card > CARD_SEC:
				_class = ""
	if _class.is_empty() and _left <= 0.0 and _course.is_empty():
		set_process(false)
	_sheet.queue_redraw()


func _draw_all() -> void:
	if _card >= 0.0 and not _class.is_empty():
		_draw_card()
	if _left > 0.0:
		_draw_trial()
	elif not _course.is_empty() and (_gate > 0 or _ran > 0.0):
		_draw_course()


func _middle(font: Font, text: String, y: float, tall: int, color: Color) -> float:
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	var at := Vector2((_sheet.size.x - wide) * 0.5, y)
	_sheet.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 6, Color(0, 0, 0, color.a * 0.55))
	_sheet.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)
	return wide


func _draw_card() -> void:
	var seen := smoothstep(0.3, 1.2, _card) * (1.0 - smoothstep(CARD_SEC - 1.2, CARD_SEC, _card))
	var color: Color = Abilities.class_def(_class).color
	var home := (ClassHomes.HOMES[_class] as Dictionary)
	var y := _sheet.size.y * 0.3
	var white := Color(1, 1, 1, seen)
	_middle(UiTheme.font(), "%s  ·  WHERE THE %s BEGINS" % [str(Galaxy.SYSTEMS[Galaxy.SITES[home.site].system].name).to_upper(), str(Abilities.class_def(_class).title).to_upper()], y - 62.0, 14, Color(color, seen))
	var wide := _middle(UiTheme.title_font(), str(home.world).to_upper(), y, 58, white)
	var half := wide * 0.5 * smoothstep(0.5, 1.6, _card)
	_sheet.draw_line(Vector2(_sheet.size.x * 0.5 - half, y + 18.0), Vector2(_sheet.size.x * 0.5 + half, y + 18.0), Color(color, seen), 2.0, true)
	_middle(UiTheme.font(), str(home.line), y + 46.0, 17, Color(0.9, 0.93, 0.95, seen))


func _draw_trial() -> void:
	var middle := _sheet.size.x * 0.5
	var y := 118.0
	if _left > Data.TRIAL_SEC:
		_middle(UiTheme.title_font(), str(ceili(_left - Data.TRIAL_SEC)), y + 60.0, 64, Color(1.0, 0.85, 0.5))
		_middle(UiTheme.font(), "Get ready", y + 88.0, 15, Color.WHITE)
		return
	var goal: int = Data.MEDALS[-1]
	var wide := 320.0
	var from := middle - wide * 0.5
	_sheet.draw_rect(Rect2(from - 14, y - 40, wide + 28, 78), Color(0.03, 0.045, 0.06, 0.72))
	var tone := Color(1.0, 0.4, 0.3) if _left < 10.0 else Color.WHITE
	_sheet.draw_string(UiTheme.title_font(), Vector2(from, y - 8), "0:%02d" % mini(59, ceili(_left)) if _left <= 59.0 else "1:00", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, tone)
	_sheet.draw_string(UiTheme.title_font(), Vector2(from, y - 8), str(_felled), HORIZONTAL_ALIGNMENT_RIGHT, wide, 26 + int(_bump * 8.0), Color(1.0, 0.85, 0.5))
	_sheet.draw_rect(Rect2(from, y + 4, wide, 6), Color(1, 1, 1, 0.14))
	_sheet.draw_rect(Rect2(from, y + 4, wide * clampf(float(_felled) / goal, 0.0, 1.0), 6), Color(1.0, 0.75, 0.35))
	for i in Data.MEDALS.size():
		var x := from + wide * float(Data.MEDALS[i]) / goal
		var got: bool = _felled >= int(Data.MEDALS[i])
		_sheet.draw_line(Vector2(x, y), Vector2(x, y + 14), Color(1, 1, 1, 0.9 if got else 0.4), 2.0)
		_sheet.draw_string(UiTheme.font(), Vector2(x - 84, y + 29), "%s %d" % [Data.MEDAL_NAMES[i + 1], int(Data.MEDALS[i])], HORIZONTAL_ALIGNMENT_RIGHT, 84, 12, Color(1.0, 0.85, 0.5) if got else Color(0.8, 0.84, 0.87))


func _draw_course() -> void:
	var rings: int = (Data.COURSES[_course].gates as Array).size()
	var passed := rings if _ran > 0.0 else _gate
	var tone := Color(0.55, 1.0, 0.65) if _ran > 0.0 else (Color(1.0, 0.4, 0.3) if _run_left < 6.0 else Color.WHITE)
	var y := 118.0
	_middle(UiTheme.title_font(), "%.1f" % _run_left, y, 34 + int(_bump * 6.0), tone)
	var from := _sheet.size.x * 0.5 - (rings - 1) * 11.0
	for i in rings:
		var at := Vector2(from + i * 22.0, y + 18.0)
		if i < passed:
			_sheet.draw_circle(at, 6.0, Color(1.0, 0.82, 0.4), true, -1.0, true)
		else:
			_sheet.draw_arc(at, 6.0, 0.0, TAU, 24, Color(1, 1, 1, 0.6), 1.5, true)
	if _ran > 0.0:
		_middle(UiTheme.font(), "Course done", y + 48.0, 15, tone)
