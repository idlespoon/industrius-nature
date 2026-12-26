extends Control

## The star map: pick a system to jump to, or a planet, station or belt to fly to. Drag to move it, turn the wheel
## to come closer or go further out. The circle shows how far the fuel goes.

const Galaxy = preload("res://game/galaxy.gd")
const Riches = preload("res://game/riches.gd")
const CYAN := Color(0.45, 0.9, 1.0)
const PANEL := 360.0
const HAZARDS := {"heat": ["HEAT", Color(1.0, 0.55, 0.3)], "cold": ["COLD", Color(0.55, 0.8, 1.0)], "toxic": ["TOXIC", Color(0.7, 0.95, 0.35)]}

var view: Node3D
var slot := -1
var system := ""
var target := ""
var _font: Font
var _go: Button
var _launch: Button
var _shut: Button
var _bodies: VBoxContainer
var _note: Label
var _title: Label
var _about: Label
var _status: Label
var _had_mouse := Input.MOUSE_MODE_CAPTURED
var _stars := PackedVector2Array()
var _focus := Vector2.ZERO ## The light year in the middle of the map.
var _zoom := 38.0 ## Pixels for one light year.
var _dragged := 0.0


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
	var roll := ScrollContainer.new()
	roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(roll)
	_bodies = VBoxContainer.new()
	_bodies.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bodies.add_theme_constant_override("separation", 4)
	roll.add_child(_bodies)
	_note = _label(side, 13, Color(0.85, 0.93, 0.97))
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
	_focus = (Galaxy.SYSTEMS[system].star as Vector2) + Vector2(0, 1.0)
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
	_about.text = "You are here. %s space." % spec.danger if here else "%.1f light years away. %s space. Jump cost: %d fuel." % [Galaxy.distance_ly(str(data.system), system), spec.danger, int(Fleet.jump_cost(data, system))]
	for child in _bodies.get_children():
		child.queue_free()
	var rows: Array = spec.bodies.keys()
	rows.sort_custom(func(a: String, b: String) -> bool: return _rank(spec.bodies[a]) < _rank(spec.bodies[b]))
	for id: String in rows:
		_row(id, spec.bodies[id])
	var picked := str((spec.bodies.get(target, {}) as Dictionary).get("site", ""))
	_note.text = _about_site(picked)
	_note.visible = not picked.is_empty()
	_launch.visible = mode in [Fleet.DOCKED, Fleet.ORBIT]
	_launch.text = "Leave orbit" if mode == Fleet.ORBIT else "Launch"
	_status.text = "Fuel %d of %d" % [int(data.fuel), int(Galaxy.MAX_FUEL)]
	if mode == Fleet.DOCKED:
		_status.text += "\nThe ship is docked at %s. Launch to travel." % Galaxy.SITES[str(data.site)].name
	elif mode == Fleet.ORBIT:
		_status.text += "\nThe ship waits in orbit above %s. Leave orbit to travel." % Galaxy.SITES[str(data.site)].name
	if here:
		_go.text = "Fly to %s" % spec.bodies[target].name if spec.bodies.has(target) else "Choose a destination"
		_go.disabled = mode != Fleet.FLYING or not spec.bodies.has(target)
	else:
		_go.text = "Jump to %s" % spec.name
		_go.disabled = mode != Fleet.FLYING or float(data.fuel) < Fleet.jump_cost(data, system)


## People first, then worlds to land on, the easy ones before the hard ones, and what cannot be landed on last.
func _rank(body: Dictionary) -> float:
	var site := str(body.get("site", ""))
	if site.is_empty():
		return 1000.0
	return 100.0 + float(Galaxy.SITES[site].level) if Galaxy.is_wild(site) else float(Galaxy.SITES[site].get("level", 0))


## One planet, station or belt: its colour, its name, and small signs for what it is like there.
func _row(id: String, body: Dictionary) -> void:
	var site := str(body.get("site", ""))
	var button := _button(_bodies, "")
	button.custom_minimum_size.y = 42
	button.tooltip_text = _about_site(site)
	button.pressed.connect(_pick_body.bind(id))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 12
	row.offset_right = -8
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2.ONE * (18.0 if str(body.kind) == "planet" else 13.0)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ball := StyleBoxFlat.new()
	ball.bg_color = (body.colors[1] as Color).lightened(0.25) if body.has("colors") else Color(0.6, 0.68, 0.75)
	ball.set_corner_radius_all(9)
	dot.add_theme_stylebox_override("panel", ball)
	row.add_child(dot)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", -3)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var spec: Dictionary = Galaxy.SITES.get(site, {})
	var kind: String = {"planet": "Planet", "moon": "Moon", "gas": "Gas giant", "station": "Station", "belt": "Asteroids to mine"}.get(str(body.kind), "")
	if Galaxy.is_wild(site):
		kind = str(Galaxy.Frontier.KINDS[spec.wild].word)
	elif site.is_empty() and str(body.kind) != "belt":
		kind += ", no landing"
	var title := _label(words, 14, Color(0.4, 1.0, 0.7) if id == target else Color(0.88, 0.97, 1.0))
	var under := _label(words, 11, Color(0.62, 0.75, 0.82))
	title.text = str(body.name)
	under.text = kind
	for one: Label in [title, under]:
		one.autowrap_mode = TextServer.AUTOWRAP_OFF
		one.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if site.is_empty():
		return
	if Fleet.structures.has_method("owns_on") and Fleet.structures.owns_on(site):
		_sign(row, "YOURS", Color(0.4, 1.0, 0.7))
	if Fleet.structures.has_method("settlements"):
		var towns: Array = Fleet.structures.settlements(site)
		if not towns.is_empty():
			_sign(row, str(towns[0].name).to_upper() if towns.size() == 1 else "%d SETTLEMENTS" % towns.size(), Color(0.4, 1.0, 0.85))
	if not Galaxy.is_wild(site):
		_sign(row, "PEOPLE", Color(1.0, 0.82, 0.45))
	elif bool(spec.trader):
		_sign(row, "TRADER", Color(1.0, 0.82, 0.45))
	if HAZARDS.has(str(spec.get("hazard", ""))):
		_sign(row, HAZARDS[spec.hazard][0], HAZARDS[spec.hazard][1])
	if Galaxy.is_wild(site):
		_sign(row, "CALM" if bool(spec.calm) else "LV %d" % int(spec.level), {"Low": Color(0.5, 0.9, 0.7), "Medium": Color(1.0, 0.75, 0.35)}.get(str(spec.danger), Color(1.0, 0.42, 0.36)))


func _sign(row: Control, text: String, color: Color) -> void:
	var label := _label(row, 10, color)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(color, 0.14)
	frame.border_color = Color(color, 0.6)
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(3)
	frame.content_margin_left = 5
	frame.content_margin_right = 5
	frame.content_margin_top = 1
	frame.content_margin_bottom = 1
	label.add_theme_stylebox_override("normal", frame)


func _pick_body
(id: String) -> void:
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


func _about_site(site: String) -> String:
	if site.is_empty():
		return ""
	var text := str(Galaxy.SITES[site].note)
	if Fleet.wilds.found.has(site):
		text += "\nFirst landing: %s." % Fleet.wilds.found[site].by
	if Galaxy.is_wild(site):
		text += "\nBest for: %s." % _best(site)
	return text


## What lies under the ground there most.
func _best(site: String) -> String:
	var sum := {"ore": 0.0, "water": 0.0, "gas": 0.0}
	for spot: Dictionary in Riches.spots(site):
		sum[spot.kind] += float(spot.power)
	var order := sum.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return sum[a] > sum[b])
	var words := {"ore": "mines (%s)" % Items.catalog().get_def(Riches.ore_of(site)).display_name.to_lower(), "water": "water wells", "gas": "gas wells"}
	return "%s, then %s" % [words[order[0]], words[order[1]]]


func _middle() -> Vector2:
	return Vector2((size.x - PANEL - 18.0) * 0.5, size.y * 0.5 + 20.0)


func _spot(id: String) -> Vector2:
	return _middle() + ((Galaxy.SYSTEMS[id].star as Vector2) - _focus) * _zoom


func _on_map(at: Vector2) -> bool:
	return at.x > -30.0 and at.x < size.x - PANEL - 10.0 and at.y > 40.0 and at.y < size.y + 40.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_dragged += event.relative.length()
		if _dragged > 6.0:
			_focus = (_focus - event.relative / _zoom).limit_length(45.0)
		accept_event()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		# What lies under the pointer stays there.
		var under: Vector2 = _focus + (event.position - _middle()) / _zoom
		_zoom = clampf(_zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 11.0, 90.0)
		_focus = (under - (event.position - _middle()) / _zoom).limit_length(45.0)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragged = 0.0
		elif _dragged <= 6.0:
			for id: String in Galaxy.SYSTEMS:
				if _spot(id).distance_to(event.position) < 34.0:
					system = id
					target = ""
					view.play("computerNoise_003", -18.0)
					_refresh()
					break
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.02, 0.045, 0.94))
	for x in range(0, int(size.x), 48):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(CYAN, 0.035))
	for y in range(0, int(size.y), 48):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(CYAN, 0.035))
	for i in _stars.size():
		draw_circle(_stars[i] * size, 0.6 + (i % 3) * 0.35, Color(0.7, 0.85, 1.0, 0.18 + (i % 5) * 0.07))
	var data: Dictionary = Fleet.ship(slot)
	if data.is_empty():
		return
	var here := str(data.system)
	var home := _spot(here)
	var per_ly := Galaxy.JUMP_FUEL_PER_LY * (1.0 - Fleet.Crew.adds(data, "fuel"))
	var tank := float(data.fuel) / per_ly * _zoom
	draw_circle(home, tank, Color(CYAN, 0.025))
	draw_arc(home, tank, 0, TAU, 160, Color(CYAN, 0.4), 1.4, true)
	if system != here:
		var ok: bool = float(data.fuel) >= Fleet.jump_cost(data, system)
		draw_dashed_line(home, _spot(system), Color(CYAN, 0.8) if ok else Color(1.0, 0.4, 0.3, 0.7), 1.8, 7.0)
	var small := _zoom < 24.0
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	for id: String in Galaxy.SYSTEMS:
		var at := _spot(id)
		if not _on_map(at):
			continue
		var color: Color = Galaxy.SYSTEMS[id].star_color
		for ring in 4:
			draw_circle(at, 9.0 + ring * 6.0, Color(color, 0.11 - ring * 0.02))
		draw_circle(at, 7.0, color)
		draw_circle(at, 3.5, Color.WHITE)
		var bodies: Dictionary = Galaxy.SYSTEMS[id].bodies
		for i in bodies.size() if not small else 0:
			var reach := 16.0 + i * minf(6.0, 24.0 / bodies.size())
			draw_arc(at, reach, 0, TAU, 40, Color(CYAN, 0.14), 1.0, true)
			var turn := i * 2.1 + Time.get_ticks_msec() * 0.00025 / (1 + i)
			var body: Dictionary = bodies.values()[i]
			draw_circle(at + Vector2.from_angle(turn) * reach, 2.6, Color(0.4, 1.0, 0.7) if not str(body.get("site", "")).is_empty() else Color(0.6, 0.7, 0.8))
		if id == system:
			draw_arc(at, 42.0, 0, TAU, 48, Color(CYAN, 0.9), 1.6, true)
		if id == here:
			draw_arc(at, 46.0 + beat * 5.0, 0, TAU, 48, Color(0.4, 1.0, 0.7, 1.0 - beat * 0.6), 1.6, true)
			draw_string(_font, at + Vector2(-60, 66), "YOU ARE HERE", HORIZONTAL_ALIGNMENT_CENTER, 120, 11, Color(0.4, 1.0, 0.7))
		draw_string(_font, at + Vector2(-80, -16 if small else -52), str(Galaxy.SYSTEMS[id].name), HORIZONTAL_ALIGNMENT_CENTER, 160, 12 if small else 16, Color(0.9, 0.97, 1.0, 0.75 if Galaxy.SYSTEMS[id].has("wild") else 1.0))
		if small:
			continue
		var danger := str(Galaxy.SYSTEMS[id].danger)
		draw_string(_font, at + Vector2(-80, 58 if id != here else 80), danger, HORIZONTAL_ALIGNMENT_CENTER, 160, 11, {"Patrolled": Color(0.5, 0.9, 0.7, 0.8), "Contested": Color(1.0, 0.75, 0.35, 0.9), "Lawless": Color(1.0, 0.4, 0.35, 0.95), "Uncharted": Color(0.75, 0.65, 1.0, 0.8)}.get(danger, CYAN))
	draw_rect(Rect2(size.x - PANEL - 18, 0, PANEL + 18, size.y), Color(0.01, 0.06, 0.09, 0.94))
	draw_line(Vector2(size.x - PANEL - 18, 0), Vector2(size.x - PANEL - 18, size.y), Color(CYAN, 0.5), 1.5)
	var top := Color(0.008, 0.02, 0.045, 0.97) # the stars pass under the title
	var wide := size.x - PANEL - 18
	draw_rect(Rect2(0, 0, wide, 66), top)
	draw_polygon([Vector2(0, 66), Vector2(wide, 66), Vector2(wide, 96), Vector2(0, 96)], [top, top, Color(top, 0), Color(top, 0)])
	draw_string(_font, Vector2(26, 42), "STAR MAP", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, CYAN)
	draw_string(_font, Vector2(26, 62), "Drag to move, wheel to zoom. The circle is as far as your fuel goes.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.75, 0.86, 0.92))
