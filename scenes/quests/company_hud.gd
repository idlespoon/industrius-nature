extends CanvasLayer

## The other people of the group on the left edge of the screen, and an open invitation (F6 to accept).

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Galaxy = preload("res://game/galaxy.gd")
const TOP := 150.0
const WIDE := 190.0
const TALL := 30.0

var _sheet: Control


func _ready() -> void:
	layer = 14
	_sheet = Control.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.draw.connect(_draw_group)
	add_child(_sheet)
	Journal.company.changed.connect(_sheet.queue_redraw)


func _process(_delta: float) -> void:
	if not _mates().is_empty():
		_sheet.queue_redraw()


## Everybody else in the group who is on the same world as the camera and far enough away to be looked for.
func _mates() -> Array:
	var group: Array = Journal.company.view.get("group", [])
	var camera := get_viewport().get_camera_3d()
	if group.size() < 2 or camera == null:
		return []
	var ids := group.map(func(row: Dictionary) -> int: return int(row.peer) if str(row.id) != str(Journal.company.view.me) else 0)
	return get_tree().get_nodes_in_group("player").filter(func(p: Node3D) -> bool:
		var gap := p.global_position.distance_to(camera.global_position)
		return ids.has(int(p.owner_peer_id)) and gap > 18.0 and gap < 600.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("accept_invite") and not (Journal.company.view.get("invite", {}) as Dictionary).is_empty():
		Journal.company.request.rpc_id(1, "accept", "", 0)


func _draw_group() -> void:
	var view: Dictionary = Journal.company.view
	var font: Font = UiTheme.font()
	var camera := get_viewport().get_camera_3d()
	for mate: Node3D in _mates():
		var at := mate.global_position + Vector3.UP * 2.6
		if camera.is_position_behind(at):
			continue
		var on := camera.unproject_position(at)
		_sheet.draw_colored_polygon(PackedVector2Array([on + Vector2(-5, -8), on + Vector2(5, -8), on]), Color(0.36, 0.78, 0.82, 0.9))
		_say(font, on + Vector2(9, -2), "%s  %d m" % [str(mate.display_name), int(mate.global_position.distance_to(camera.global_position))], 11, Color(0.75, 0.93, 0.95), 140)
	var y := TOP
	for row: Dictionary in view.get("group", []):
		if str(row.id) == str(view.me):
			continue
		var here := bool(row.here)
		var near := bool(row.near)
		_sheet.draw_rect(Rect2(12, y, WIDE, TALL), Color(0.03, 0.06, 0.09, 0.62))
		_sheet.draw_rect(Rect2(12, y, 2, TALL), UiTheme.ACCENT if str(row.id) == str(view.lead) else Color(0.36, 0.78, 0.82))
		_say(font, Vector2(20, y + 13), str(row.name), 12, UiTheme.TEXT if here else UiTheme.MUTED, 110)
		var place := "away"
		if here:
			place = "Lv %d" % int(row.level) if near else ("in space" if str(row.site).is_empty() else str(Galaxy.SITES[row.site].name))
		_say(font, Vector2(128, y + 13), place, 11, UiTheme.MUTED, 72)
		var share := clampf(float(row.hp) / float(row.max), 0.0, 1.0) if here else 0.0
		_sheet.draw_rect(Rect2(20, y + 19, WIDE - 28, 6), Color(0, 0, 0, 0.6))
		_sheet.draw_rect(Rect2(20, y + 19, (WIDE - 28) * share, 6), Color(0.42, 0.85, 0.5) if share > 0.35 else Color(0.92, 0.35, 0.3))
		y += TALL + 4
	var ask: Dictionary = view.get("invite", {})
	if not ask.is_empty():
		_sheet.draw_rect(Rect2(12, y, WIDE + 40, 36), Color(0.03, 0.06, 0.09, 0.78))
		_sheet.draw_rect(Rect2(12, y, 2, 36), UiTheme.ACCENT)
		_say(font, Vector2(20, y + 14), "%s: %s" % [str(ask.by), "join my group" if str(ask.kind) == "group" else "join " + str(ask.crew)], 12, UiTheme.TEXT, WIDE + 24)
		_say(font, Vector2(20, y + 29), "%s to accept" % preload("res://game/keys.gd").name_of("accept_invite"), 11, UiTheme.ACCENT, WIDE + 24)


func _say(font: Font, at: Vector2, text: String, size: int, color: Color, wide: float) -> void:
	_sheet.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, wide, size, color)
