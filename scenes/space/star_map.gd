extends Control

## The star map: pick a system to jump to, or a planet, station or belt to fly to.

const Galaxy = preload("res://game/galaxy.gd")
const CYAN := Color(0.45, 0.9, 1.0)
const PANEL := 300.0

var view: Node3D
var slot := -1
var system := ""
var target := ""
var _font: Font
var _go: Button
var _launch: Button
var _shut: Button
var _bodies: VBoxContainer
var _title: Label
var _about: Label
var _status: Label
var _had_mouse := Input.MOUSE_MODE_CAPTURED
var _stars := PackedVector2Array()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _i in 260:
		_stars.append(Vector2(rng.randf(), rng.randf()))
	var side := VBoxContainer.new()
	side.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	side.offset_left = -PANEL
	side.offset_right = -22
	side.offset_top = 26
	side.offset_bottom = -22
	side.add_theme_constant_override("separation", 8)
	add_child(side)
	_title = _label(side, 22, CYAN)
	_about = _label(side, 13, Color(0.75, 0.86, 0.92))
	_bodies = VBoxContainer.new()
	_bodies.add_theme_constant_override("separation", 5)
	side.add_child(_bodies)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(gap)
	_status = _label(side, 13, Color(1.0, 0.75, 0.4))
	_launch = _button(side, "Launch")
	_launch.pressed.connect(func() -> void: view.order("launch"))
	_go = _button(side, "Jump")
	_go.pressed.connect(_on_go)
	_shut = _button(side, "Close")
	_shut.pressed.connect(close)
	Fleet.ships_changed.connect(_refresh)


func _label(parent: Node, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 32
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color(0.05, 0.2, 0.28, 0.9), "hover": Color(0.08, 0.36, 0.46), "pressed": Color(0.1, 0.5, 0.6), "disabled": Color(0.05, 0.08, 0.1, 0.7)}[state]
		style.border_color = Color(CYAN, 0.2 if state == "disabled" else 0.7)
		style.border_width_left = 3
		style.set_content_margin_all(6)
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0))
	button.add_theme_font_size_override("font_size", 14)
	parent.add_child(button)
	return button


func open(ship_slot: int) -> void:
	slot = ship_slot
	var data: Dictionary = Fleet.ship(slot)
	if data.is_empty():
		return
	system = str(data.system)
	target = str(data.course)
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	view.play("computerNoise_000", -16.0)
	_refresh()


func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _refresh() -> void:
	if not visible or not Galaxy.SYSTEMS.has(system):
		return
	var data: Dictionary = Fleet.ship(slot)
	if data.is_empty():
		close()
		return
	var spec: Dictionary = Galaxy.SYSTEMS[system]
	var here := str(data.system) == system
	var mode := str(data.mode)
	_title.text = str(spec.name).to_upper()
	_about.text = "You are here. %s space." % spec.danger if here else "%.1f light years away. %s space. Jump cost: %d fuel." % [Galaxy.distance_ly(str(data.system), system), spec.danger, int(Galaxy.jump_cost(str(data.system), system))]
	for child in _bodies.get_children():
		child.queue_free()
	for id: String in spec.bodies:
		var body: Dictionary = spec.bodies[id]
		var site := str(body.get("site", ""))
		var kind: String = {"planet": "Planet", "moon": "Moon", "gas": "Gas giant", "station": "Station", "belt": "Asteroids"}[str(body.kind)]
		var button := _button(_bodies, "%s   %s%s" % [body.name, kind, "" if site.is_empty() else "   LANDING SITE"])
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id == target:
			button.add_theme_color_override("font_color", Color(0.4, 1.0, 0.7))
		button.tooltip_text = str(Galaxy.SITES[site].note) if not site.is_empty() else ""
		button.pressed.connect(_pick_body.bind(id))
	_launch.visible = mode == Fleet.DOCKED
	_status.text = "Fuel %d of %d" % [int(data.fuel), int(Galaxy.MAX_FUEL)]
	if mode == Fleet.DOCKED:
		_status.text += "\nThe ship is docked at %s. Launch to travel." % Galaxy.SITES[str(data.site)].name
	if here:
		_go.text = "Fly to %s" % spec.bodies[target].name if spec.bodies.has(target) else "Choose a destination"
		_go.disabled = mode != Fleet.FLYING or not spec.bodies.has(target)
	else:
		_go.text = "Jump to %s" % spec.name
		_go.disabled = mode != Fleet.FLYING or float(data.fuel) < Galaxy.jump_cost(str(data.system), system)


func _pick_body(id: String) -> void:
	target = id
	view.play("computerNoise_003", -18.0)
	_refresh()


func _on_go() -> void:
	var data: Dictionary = Fleet.ship(slot)
	if str(data.system) == system:
		view.order("course", target)
	else:
		view.order("jump", system)
	close()


func _spot(id: String) -> Vector2:
	var area := Vector2(size.x - PANEL - 60.0, size.y - 90.0)
	var at: Vector2 = Galaxy.SYSTEMS[id].star
	# The stars span -3.6..5.6 by -7.8..0 light years.
	return Vector2(50 + (at.x + 3.6) / 9.2 * (area.x - 60.0), 80 + (at.y + 7.8) / 7.8 * (area.y - 40.0))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for id: String in Galaxy.SYSTEMS:
			if _spot(id).distance_to(event.position) < 34.0:
				system = id
				target = ""
				view.play("computerNoise_003", -18.0)
				_refresh()
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.02, 0.045, 0.94))
	for x in range(0, int(size.x), 48):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(CYAN, 0.035))
	for y in range(0, int(size.y), 48):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(CYAN, 0.035))
	for i in _stars.size():
		draw_circle(_stars[i] * size, 0.6 + (i % 3) * 0.35, Color(0.7, 0.85, 1.0, 0.18 + (i % 5) * 0.07))
	draw_rect(Rect2(size.x - PANEL - 18, 0, PANEL + 18, size.y), Color(0.01, 0.06, 0.09, 0.85))
	draw_line(Vector2(size.x - PANEL - 18, 0), Vector2(size.x - PANEL - 18, size.y), Color(CYAN, 0.5), 1.5)
	draw_string(_font, Vector2(26, 42), "STAR MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CYAN)
	var data: Dictionary = Fleet.ship(slot)
	if data.is_empty():
		return
	var here := str(data.system)
	for id: String in Galaxy.SYSTEMS:
		if id != here:
			var ok: bool = float(data.fuel) >= Galaxy.jump_cost(here, id)
			draw_dashed_line(_spot(here), _spot(id), Color(CYAN, 0.7 if id == system else 0.16) if ok else Color(1.0, 0.4, 0.3, 0.35), 1.8 if id == system else 1.0, 7.0)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	for id: String in Galaxy.SYSTEMS:
		var at := _spot(id)
		var color: Color = Galaxy.SYSTEMS[id].star_color
		for ring in 4:
			draw_circle(at, 9.0 + ring * 6.0, Color(color, 0.11 - ring * 0.02))
		draw_circle(at, 7.0, color)
		draw_circle(at, 3.5, Color.WHITE)
		var bodies: Dictionary = Galaxy.SYSTEMS[id].bodies
		for i in bodies.size():
			var reach := 17.0 + i * 6.0
			draw_arc(at, reach, 0, TAU, 40, Color(CYAN, 0.14), 1.0, true)
			var turn := i * 2.1 + Time.get_ticks_msec() * 0.00025 / (1 + i)
			var body: Dictionary = bodies.values()[i]
			draw_circle(at + Vector2.from_angle(turn) * reach, 2.6, Color(0.4, 1.0, 0.7) if not str(body.get("site", "")).is_empty() else Color(0.6, 0.7, 0.8))
		if id == system:
			draw_arc(at, 42.0, 0, TAU, 48, Color(CYAN, 0.9), 1.6, true)
		if id == here:
			draw_arc(at, 46.0 + beat * 5.0, 0, TAU, 48, Color(0.4, 1.0, 0.7, 1.0 - beat * 0.6), 1.6, true)
			draw_string(_font, at + Vector2(-60, 66), "YOU ARE HERE", HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(0.4, 1.0, 0.7))
		draw_string(_font, at + Vector2(-80, -52), str(Galaxy.SYSTEMS[id].name), HORIZONTAL_ALIGNMENT_CENTER, 160, 16, Color(0.9, 0.97, 1.0))
		var danger := str(Galaxy.SYSTEMS[id].danger)
		draw_string(_font, at + Vector2(-80, 58 if id != here else 80), danger, HORIZONTAL_ALIGNMENT_CENTER, 160, 11, {"Patrolled": Color(0.5, 0.9, 0.7, 0.8), "Contested": Color(1.0, 0.75, 0.35, 0.9), "Lawless": Color(1.0, 0.4, 0.35, 0.95)}.get(danger, CYAN))
