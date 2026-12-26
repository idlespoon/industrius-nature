extends Control

## Where to come down on an uncharted world: a map of it from above and a list of its landing sites, with what lies in
## the ground there and who is there already. It only asks. Whoever opened it gets the answer from the signal.

## site_id, the number of the landing site, and its place from the middle of the world.
signal chosen(site_id: String, index: int, at: Vector3)

const Galaxy = preload("res://game/galaxy.gd")
const LandingSites = preload("res://game/landing_sites.gd")
const Riches = preload("res://game/riches.gd")
const PlanetSite = preload("res://scenes/space/planet_site.gd")
const CYAN := Color(0.45, 0.9, 1.0)
const GOOD := Color(0.4, 1.0, 0.7)
const WARM := Color(1.0, 0.8, 0.45)
const LIST := 470.0
const POINTS := 150
const BARS := {"ore": Color(1.0, 0.66, 0.36), "water": Color(0.4, 0.72, 1.0), "gas": Color(0.72, 0.95, 0.45)}

var site_id := ""
var picked := 0
var _all := []
var _font: Font
var _image: ImageTexture
var _title: Label
var _about: Label
var _rows: VBoxContainer
var _land: Button
var _had_mouse := Input.MOUSE_MODE_CAPTURED
var _drawn_for := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	var side := VBoxContainer.new()
	side.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	side.offset_left = -LIST
	side.offset_right = -26
	side.offset_top = 26
	side.offset_bottom = -24
	side.add_theme_constant_override("separation", 7)
	add_child(side)
	_title = _label(side, 23, CYAN)
	_about = _label(side, 13, Color(0.75, 0.86, 0.92))
	var roll := ScrollContainer.new()
	roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(roll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 5)
	roll.add_child(_rows)
	_land = _button(side)
	_land.custom_minimum_size.y = 42
	_land.pressed.connect(_choose)
	var back := _button(side)
	back.text = "Stay in orbit"
	back.pressed.connect(close)
	Fleet.ships_changed.connect(func() -> void:
		if visible:
			_refresh())


func open(id: String) -> void:
	site_id = id
	_all = LandingSites.of(id)
	picked = _quietest()
	visible = true
	_had_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	_survey()


func close() -> void:
	visible = false
	Input.mouse_mode = _had_mouse


func _choose() -> void:
	if not visible or _land.disabled:
		return
	close()
	chosen.emit(site_id, picked, _all[picked].at)


## Start with a free place where nobody has built yet, the richest first.
func _quietest() -> int:
	var best := 0
	var most := -INF
	for i in range(1, _all.size()):
		var one: Dictionary = _all[i]
		var worth := float(one.ore) + float(one.water) + float(one.gas) - LandingSites.buildings(site_id, i, Fleet.structures.structures) * 0.5 - (10.0 if _free_pads(i) == 0 else 0.0)
		if worth > most:
			most = worth
			best = i
	return best


func _ships(index: int) -> int:
	var count := 0
	for slot: int in Fleet.ships:
		var data: Dictionary = Fleet.ships[slot]
		if str(data.site) != site_id or not str(data.mode) in [Fleet.DOCKED, Fleet.LANDING, Fleet.LAUNCHING]:
			continue
		if (LandingSites.nearest(site_id, data.spot) if data.has("spot") else LandingSites.of_pad(int(data.pad))) == index:
			count += 1
	return count


func _free_pads(index: int) -> int:
	if Fleet.PodPath.on: # no pads: a ship finds level ground beside the site, and where it finds none a pod still does
		return 1
	return maxi(0, LandingSites.pads_of(index).size() - _ships(index))


## The map is made in a thread, once for each world.
func _survey() -> void:
	if _drawn_for == site_id:
		return
	var id := site_id
	_drawn_for = id
	_image = null
	var land := PlanetSite.new()
	land.setup(id)
	var made := []
	var task := WorkerThreadPool.add_task(func() -> void: made.append(LandingSites.chart(land, POINTS)))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	land.free()
	if site_id == id:
		_image = ImageTexture.create_from_image(made[0])
		queue_redraw()


func _refresh() -> void:
	var spec: Dictionary = Galaxy.SITES[site_id]
	_title.text = "CHOOSE A LANDING SITE"
	var danger := "Calm, nothing hostile was seen" if bool(spec.calm) else "Hostile life, level %d" % int(spec.level)
	if not str(spec.get("hazard", "")).is_empty():
		danger += ". Warning: %s" % str(Galaxy.Frontier.HAZARD_WORDS[spec.hazard]).to_lower()
	_about.text = "%s. %s. %s." % [spec.name, Galaxy.Frontier.KINDS[spec.wild].word, danger]
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for i in _all.size():
		_row(i)
	_land.text = "Land at %s" % _all[picked].name
	_land.disabled = _free_pads(picked) == 0
	if _land.disabled:
		_land.text = "No free landing pad there"
	queue_redraw()
	_show_picked()


func _row(index: int) -> void:
	var one: Dictionary = _all[index]
	var button := _button(_rows)
	button.custom_minimum_size.y = 62
	button.pressed.connect(_pick.bind(index))
	if index == picked:
		var lit := StyleBoxFlat.new()
		lit.bg_color = Color(0.07, 0.3, 0.32, 0.95)
		lit.border_color = GOOD
		lit.border_width_left = 4
		for state in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(state, lit)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -12
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", -2)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(words)
	var name_line := _label(words, 15, GOOD if index == picked else Color(0.9, 0.97, 1.0))
	name_line.text = "%d  %s" % [index, one.name] if index > 0 else str(one.name)
	var land_line := _label(words, 11, Color(0.64, 0.77, 0.84))
	land_line.text = "%s. %s" % [one.ground, "Level ground %d m wide" % roundi(float(one.town.z) * 2.0) if index > 0 else "The way in for everybody"]
	var people := _label(words, 11, WARM)
	var houses := LandingSites.buildings(site_id, index, Fleet.structures.structures)
	var parked := _ships(index)
	var towns := _settlements(index)
	people.text = "Nobody here yet" if houses + parked + towns.size() == 0 else ", ".join((towns + [_count(houses, "building"), _count(parked, "ship")]).filter(func(text: String) -> bool: return not text.is_empty()))
	if houses + parked + towns.size() == 0:
		people.add_theme_color_override("font_color", Color(0.5, 0.85, 0.7))
	for label: Label in [name_line, land_line, people]:
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bars := VBoxContainer.new()
	bars.custom_minimum_size.x = 150
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bars.add_theme_constant_override("separation", 2)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bars)
	var ore := str(Items.catalog().get_def(Riches.ore_of(site_id)).display_name)
	for what: String in BARS:
		_bar(bars, ore if what == "ore" else what.capitalize(), float(one[what]), BARS[what])


## The names of settlements that players founded near a landing site.
func _settlements(index: int) -> Array:
	if not Fleet.structures.has_method("settlements"):
		return []
	var at: Vector3 = _all[index].at
	var out := []
	for town: Dictionary in Fleet.structures.settlements(site_id):
		if Vector2(town.position.x - at.x, town.position.z - at.z).length() < float(town.radius) + 60.0:
			out.append(str(town.name))
	return out


func _count(many: int, what: String) -> String:
	return "" if many == 0 else "%d %s%s" % [many, what, "" if many == 1 else "s"]


func _bar(parent: Node, text: String, amount: float, color: Color) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	var label := _label(line, 10, Color(0.72, 0.82, 0.88))
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = true
	label.custom_minimum_size.x = 78
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.color = Color(1, 1, 1, 0.1)
	back.custom_minimum_size = Vector2(66, 6)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(back)
	var full := ColorRect.new()
	full.color = color
	full.size = Vector2(66.0 * clampf(amount, 0.0, 1.0), 6)
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(full)


func _pick(index: int) -> void:
	picked = index
	_refresh()


## The chosen site is always in sight in the list.
func _show_picked() -> void:
	await get_tree().process_frame
	if visible and picked >= 0 and picked < _rows.get_child_count():
		(_rows.get_parent() as ScrollContainer).ensure_control_visible(_rows.get_child(picked))


func _label(parent: Node, size_px: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 34
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color(0.05, 0.17, 0.24, 0.9), "hover": Color(0.08, 0.32, 0.42), "pressed": Color(0.1, 0.5, 0.6), "disabled": Color(0.05, 0.08, 0.1, 0.7)}[state]
		style.border_color = Color(CYAN, 0.2 if state == "disabled" else 0.6)
		style.border_width_left = 3
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_color", Color(0.85, 0.97, 1.0))
	button.add_theme_font_size_override("font_size", 15)
	parent.add_child(button)
	return button


# --- the map -----------------------------------------------------------------------------------------

func _middle() -> Vector2:
	return Vector2((size.x - LIST) * 0.5, size.y * 0.5 - 8.0)


func _reach() -> float:
	return minf((size.x - LIST) * 0.5 - 40.0, size.y * 0.5 - 76.0)


func _on_map(index: int) -> Vector2:
	var at: Vector3 = _all[index].at
	return _middle() + Vector2(at.x, at.z) / (float(PlanetSite.BIOMES[site_id].size) * 0.48) * _reach()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in _all.size():
			if _on_map(i).distance_to(event.position) < 26.0:
				_pick(i)
				break
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_choose()
	elif event.keycode in [KEY_UP, KEY_DOWN]:
		_pick(posmod(picked + (1 if event.keycode == KEY_DOWN else -1), _all.size()))
	else:
		return
	get_viewport().set_input_as_handled()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.02, 0.045, 0.93))
	if _all.is_empty():
		return
	var mid := _middle()
	var reach := _reach()
	draw_circle(mid, reach + 3.0, Color(0.03, 0.07, 0.1))
	if _image != null:
		draw_texture_rect(_image, Rect2(mid - Vector2.ONE * reach, Vector2.ONE * reach * 2.0), false)
	else:
		_text(mid, "SCANNING THE GROUND", 15, CYAN)
	draw_arc(mid, reach + 3.0, 0, TAU, 160, Color(CYAN, 0.6), 1.6, true)
	for k in 36:
		var way := Vector2.from_angle(TAU * k / 36.0)
		draw_line(mid + way * (reach + 7.0), mid + way * (reach + (16.0 if k % 9 == 0 else 11.0)), Color(CYAN, 0.5), 1.2, true)
	for k in 4:
		_text(mid + Vector2.from_angle(TAU * k / 4.0) * (reach + 28.0), ["E", "S", "W", "N"][k], 14, Color(CYAN, 0.9))
	for spot: Dictionary in Riches.spots(site_id) if Riches.MAP_SHOWS_SPOTS else []: # rich ground
		draw_circle(mid + (spot.at as Vector2) / (float(PlanetSite.BIOMES[site_id].size) * 0.48) * reach, 5.0, Color(BARS[spot.kind], 0.35 + 0.5 * float(spot.power)))
	for i in _all.size():
		var at := _on_map(i)
		var tone := GOOD if i == picked else (Color(0.9, 0.97, 1.0) if _free_pads(i) > 0 else Color(1.0, 0.45, 0.38))
		draw_circle(at, 15.0, Color(0.01, 0.04, 0.07, 0.88))
		draw_arc(at, 15.0, 0, TAU, 40, tone, 2.4 if i == picked else 1.5, true)
		if i == picked:
			draw_arc(at, 21.0, 0, TAU, 40, Color(GOOD, 0.5), 1.4, true)
		_text(at, str(i) if i > 0 else "B", 15, tone)
	var key := Vector2(26, size.y - 30.0)
	for what: String in BARS if Riches.MAP_SHOWS_SPOTS else {}:
		draw_circle(key, 5.0, BARS[what])
		var label: String = "Rich in " + what
		draw_string(_font, key + Vector2(11, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.78, 0.88, 0.94))
		key.x += 34.0 + _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var wide := reach * 200.0 / (float(PlanetSite.BIOMES[site_id].size) * 0.48)
	var from := Vector2(26, size.y - 56.0)
	draw_line(from, from + Vector2(wide, 0), Color(0.78, 0.88, 0.94), 1.6)
	draw_string(_font, from + Vector2(0, -7), "200 m", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.78, 0.88, 0.94))


func _text(at: Vector2, text: String, size_px: int, color: Color) -> void:
	var wide := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
	draw_string(_font, at + Vector2(-wide.x * 0.5, size_px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
