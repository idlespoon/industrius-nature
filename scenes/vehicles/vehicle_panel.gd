extends CanvasLayer

## The window of a vehicle terminal: a list on the left, the chosen vehicle turning on the right.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Tuning = preload("res://game/vehicle_tuning.gd")
const Look = preload("res://scenes/vehicles/vehicle_look.gd")
const MechLook = preload("res://scenes/vehicles/mech_look.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const RaceHud = preload("res://scenes/world/race_hud.gd")
const RaceCourse = preload("res://scenes/world/race_course.gd")

var _terminal: Node3D
var _mine := []
var _credits := 0
var _kind := ""
var _list := VBoxContainer.new()
var _name := Label.new()
var _about := Label.new()
var _facts := Label.new()
var _note := Label.new()
var _purse := Label.new()
var _go := Button.new()
var _made_by := Label.new()
var _stand := Node3D.new()
var _rows := {}
var _shop := VBoxContainer.new()
var _parts := {} # part -> [label, button]
var _paints: Array[Button] = []
var _art: Node3D
var _job_rows := VBoxContainer.new()
var _job := {}


func _ready() -> void:
	layer = 30
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.theme = UiTheme.make_theme()
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.86))
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	panel.add_child(body)
	var top := HBoxContainer.new()
	body.add_child(top)
	var title := Label.new()
	title.text = "Vehicle terminal"
	UiTheme.apply_header(title)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	UiTheme.apply_label(_purse, 14, UiTheme.CYAN)
	top.add_child(_purse)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 16)
	body.add_child(sides)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, 250)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	sides.add_child(left)
	left.add_child(scroll)
	var work := Label.new()
	work.text = "Jobs"
	UiTheme.apply_label(work, 15, UiTheme.ACCENT)
	left.add_child(work)
	left.add_child(_job_rows)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(420, 0)
	right.add_theme_constant_override("separation", 6)
	sides.add_child(right)
	right.add_child(_preview())
	UiTheme.apply_label(_name, 22)
	UiTheme.apply_label(_about, 13, UiTheme.MUTED)
	UiTheme.apply_label(_facts, 13)
	UiTheme.apply_label(_note, 13, UiTheme.CYAN)
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for part: Control in [_name, _about, _facts, _note]:
		right.add_child(part)
	right.add_child(_shop)
	_build_shop()
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	right.add_child(buttons)
	_go.custom_minimum_size = Vector2(220, 38)
	_go.pressed.connect(_call)
	buttons.add_child(_go)
	var leave := Button.new()
	leave.text = "Close"
	leave.custom_minimum_size = Vector2(90, 38)
	leave.pressed.connect(close)
	buttons.add_child(leave)
	# The licence of the hover cars asks for this.
	UiTheme.apply_label(_made_by, 11, UiTheme.MUTED)
	_made_by.text = "Hover car models by Papptimus, CC BY 4.0 (creativecommons.org/licenses/by/4.0), converted and recolored"
	right.add_child(_made_by)


func _preview() -> Control:
	var holder := SubViewportContainer.new()
	holder.custom_minimum_size = Vector2(420, 190)
	holder.stretch = true
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	holder.add_child(view)
	var camera := Camera3D.new()
	camera.fov = 32.0
	camera.position = Vector3(0, 0.85, 3.0)
	camera.rotation.x = -0.2
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0)
	sun.light_energy = 1.6
	view.add_child(sun)
	var back := DirectionalLight3D.new()
	back.rotation = Vector3(-0.3, -2.4, 0)
	back.light_color = Color(0.5, 0.8, 1.0)
	view.add_child(back)
	# Something for the shiny finishes to reflect.
	var air := Environment.new()
	air.background_mode = Environment.BG_CLEAR_COLOR
	air.sky = Sky.new()
	air.sky.sky_material = ProceduralSkyMaterial.new()
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.ambient_light_energy = 0.7
	var around := WorldEnvironment.new()
	around.environment = air
	view.add_child(around)
	view.add_child(_stand)
	return holder


## Upgrades and finishes for a vehicle the player owns.
func _build_shop() -> void:
	_shop.add_theme_constant_override("separation", 4)
	for part: String in Tuning.PARTS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var text := Label.new()
		UiTheme.apply_label(text, 13)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(text)
		var button := Button.new()
		button.custom_minimum_size = Vector2(216, 28)
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(_improve.bind(part, 0))
		line.add_child(button)
		_shop.add_child(line)
		_parts[part] = [text, button, line]
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 6)
	_shop.add_child(swatches)
	for i in Tuning.PAINTS.size():
		var finish := Tuning.PAINTS[i]
		var button := Button.new()
		button.custom_minimum_size = Vector2(46, 26)
		button.tooltip_text = "%s finish, %d credits" % [finish.label, int(finish.price)]
		for state: String in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(finish.tint, 1.0) if i > 0 else Color(0.55, 0.6, 0.66)
			box.set_corner_radius_all(4)
			box.border_color = UiTheme.CYAN if state != "normal" else Color(1, 1, 1, 0.25)
			box.set_border_width_all(2 if state != "normal" else 1)
			button.add_theme_stylebox_override(state, box)
		# Pointing at a finish shows it on the model.
		button.mouse_entered.connect(_try_on.bind(i))
		button.mouse_exited.connect(_wear)
		button.pressed.connect(_improve.bind("paint", i))
		swatches.add_child(button)
		_paints.append(button)


func _tune() -> Dictionary:
	return Vehicles.workshop.mine.get(_kind, {})


func _try_on(index: int) -> void:
	if is_instance_valid(_art):
		Look.paint(_art, Tuning.PAINTS[index])
	_note.add_theme_color_override("font_color", UiTheme.CYAN)
	_note.text = "%s finish, %d credits" % [Tuning.PAINTS[index].label, int(Tuning.PAINTS[index].price)]


func _wear() -> void:
	if is_instance_valid(_art):
		Look.paint(_art, Tuning.PAINTS[Tuning.paint(_tune())])


func tunes_changed() -> void:
	if visible:
		_wear()
		_refresh()


func _improve(what: String, choice: int) -> void:
	if is_instance_valid(_terminal):
		Vehicles.workshop.request_improve.rpc_id(1, _terminal.key, _kind, what, choice)


func _process(delta: float) -> void:
	if not visible:
		return
	_stand.rotate_y(delta * 0.7)
	if not is_instance_valid(_terminal):
		close()


func open(terminal: Node3D, mine: Array, credits: int) -> void:
	if terminal == null:
		return
	_terminal = terminal
	_mine = mine
	_credits = credits
	_note.text = ""
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for row in _list.get_children():
		row.queue_free()
	_rows.clear()
	var first := ""
	for domain: String in terminal.domains:
		var kinds := Catalog.kinds(domain)
		kinds.sort_custom(func(a: String, b: String) -> bool: return int(Catalog.def(a).price) < int(Catalog.def(b).price))
		for kind in kinds:
			var row := Button.new()
			row.alignment = HORIZONTAL_ALIGNMENT_LEFT
			row.custom_minimum_size.y = 34
			row.pressed.connect(_choose.bind(kind))
			_list.add_child(row)
			_rows[kind] = row
			if first.is_empty():
				first = kind
	jobs_changed()
	_choose(_kind if _rows.has(_kind) else first)


func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func reply(ok: bool, text: String, mine: Array, credits: int) -> void:
	_mine = mine
	_credits = credits
	_note.text = text
	_note.add_theme_color_override("font_color", UiTheme.CYAN if ok else Color(1.0, 0.55, 0.4))
	_refresh()
	if ok and visible:
		AudioHooks.play_ui("level_up")


func jobs_changed() -> void:
	for row in _job_rows.get_children():
		row.queue_free()
	for job: Dictionary in Vehicles.jobs.shown:
		var row := Button.new()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 32
		row.text = "  %s   %d" % [job.title, int(job.pay)]
		row.add_theme_font_size_override("font_size", 13)
		row.pressed.connect(_choose_job.bind(job))
		_job_rows.add_child(row)
	if not Vehicles.jobs.races.is_empty():
		var head := Label.new()
		head.text = "Races"
		UiTheme.apply_label(head, 15, UiTheme.ACCENT)
		_job_rows.add_child(head)
	for race: Dictionary in Vehicles.jobs.races:
		var row := Button.new()
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.custom_minimum_size.y = 30
		row.text = "  %s   %s" % [race.title, "not finished yet" if float(race.time) <= 0.0 else "%s %s" % [RaceHud.clock(float(race.time)), RaceCourse.MEDALS[int(race.medal)]]]
		row.add_theme_font_size_override("font_size", 13)
		row.pressed.connect(_choose_race.bind(race))
		_job_rows.add_child(row)


func _choose_race(race: Dictionary) -> void:
	_choose_job({"kind": "race", "race": race, "title": race.title, "about": "", "metres": 0, "pay": 0, "domain": race.domain, "drive": race.drive, "seats": 1, "cargo": 0})
	var pars: Array = race.pars
	_about.text = "Gold under %s, silver under %s, bronze under %s. Needs %s." % [RaceHud.clock(float(pars[0])), RaceHud.clock(float(pars[1])), RaceHud.clock(float(pars[2])), Vehicles.jobs.need(_job)]
	_facts.text = "Nobody has finished it yet." if float(race.record) <= 0.0 else "Record %s by %s" % [RaceHud.clock(float(race.record)), race.holder]
	_go.text = "Show me the start"


func _choose_job(job: Dictionary) -> void:
	_job = job
	_name.text = job.title
	_about.text = job.about
	_facts.text = "%d m     %d credits, %d on time     Needs %s" % [int(job.metres), int(job.pay), roundi(float(job.pay) * 1.5), Vehicles.jobs.need(job)]
	_note.text = ""
	_made_by.modulate.a = 0.0
	_shop.modulate.a = 0.0
	_go.text = "Take the job"
	_go.disabled = false
	for old in _stand.get_children():
		old.queue_free()


func _has(kind: String) -> bool:
	return int(Catalog.def(kind).price) <= 0 or _mine.has(kind)


func _choose(kind: String) -> void:
	if kind.is_empty():
		return
	_note.text = ""
	_job = {}
	_kind = kind
	for old in _stand.get_children():
		old.queue_free()
	var path := Catalog.model_path(kind)
	if not path.is_empty():
		var art := (load(path) as PackedScene).instantiate() as Node3D
		_stand.add_child(art)
		_art = art
		if str(Catalog.def(kind).drive) == "legs":
			var moves := MechLook.empty_seat(art)
			if moves:
				moves.play("Idle")
		art.rotation_degrees.y = float(Catalog.def(kind).turn_model)
		var box := Look.bounds(art, _stand)
		var by := 1.7 / maxf(0.01, maxf(box.size.x, maxf(box.size.z, box.size.y * 1.3)))
		art.scale = Vector3.ONE * by
		art.position = -box.get_center() * by + Vector3.UP * 0.25
	_wear()
	_refresh()


func _refresh() -> void:
	if not _job.is_empty():
		_purse.text = "%d credits" % _credits
		return
	_purse.text = "%d credits" % _credits
	for kind: String in _rows:
		var price := int(Catalog.def(kind).price)
		_rows[kind].text = "  %s%s" % [Catalog.def(kind).label, "" if _has(kind) else "   %d" % price]
		_rows[kind].modulate = Color.WHITE if _has(kind) else Color(0.72, 0.76, 0.82)
	var tune := _tune()
	var def := Tuning.apply(_kind, tune)
	_name.text = def.label
	_made_by.modulate.a = 1.0 if str(def.model).begins_with(Catalog.CARS) else 0.0
	_about.text = def.about
	_facts.text = "Top speed %d km/h     Seats %d     Hull %d     Cargo %d" % [roundi(float(def.top) * 3.6), (def.seats as Array).size(), int(def.hull), Catalog.cargo(_kind)] + ("     Armed" if def.has("gun") else "")
	# Kept in place while hidden, so that the window does not jump.
	_shop.modulate.a = 1.0 if _has(_kind) else 0.0
	var me := Vehicles.player_of(multiplayer.get_unique_id())
	for part: String in _parts:
		var text: Label = _parts[part][0]
		var button: Button = _parts[part][1]
		(_parts[part][2] as Control).modulate.a = 1.0 if Tuning.fits(_kind, part) else 0.0
		var level := Tuning.level(tune, part)
		text.text = "%s  %d/%d   %s" % [Tuning.PARTS[part].label, level, Tuning.MAX_LEVEL, Tuning.PARTS[part].gain]
		var cost := Tuning.cost(_kind, part, level)
		if cost.is_empty():
			button.text = "Complete"
			button.disabled = true
			continue
		button.text = "%d credits, %d %s" % [int(cost.credits), int(cost.count), ItemCatalog.get_def(cost.item).display_name]
		button.disabled = not _has(_kind) or _credits < int(cost.credits) or me == null or me.inventory.count_def(cost.item) < int(cost.count)
	for i in _paints.size():
		_paints[i].disabled = not _has(_kind)
	_go.text = "Bring it to the bay" if _has(_kind) else "Buy for %d credits" % int(def.price)
	_go.disabled = not _has(_kind) and _credits < int(def.price)


func _call() -> void:
	if str(_job.get("kind", "")) == "race":
		if Vehicles.jobs.guide_to(_job.race):
			close()
		else:
			_note.text = "Finish your job first."
		return
	if is_instance_valid(_terminal) and not _job.is_empty():
		Vehicles.jobs.request_job.rpc_id(1, _terminal.key, int(_job.id))
		_go.disabled = true
	elif is_instance_valid(_terminal):
		Vehicles.request_vehicle.rpc_id(1, _terminal.key, _kind)
