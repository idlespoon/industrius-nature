extends CanvasLayer

## The window of a vehicle terminal: a list on the left, the chosen vehicle turning on the right.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Look = preload("res://scenes/vehicles/vehicle_look.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")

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
	scroll.custom_minimum_size = Vector2(250, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sides.add_child(scroll)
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
	holder.custom_minimum_size = Vector2(420, 220)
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
	view.add_child(_stand)
	return holder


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


func _has(kind: String) -> bool:
	return int(Catalog.def(kind).price) <= 0 or _mine.has(kind)


func _choose(kind: String) -> void:
	if kind.is_empty():
		return
	_note.text = ""
	_kind = kind
	for old in _stand.get_children():
		old.queue_free()
	var path := Catalog.model_path(kind)
	if not path.is_empty():
		var art := (load(path) as PackedScene).instantiate() as Node3D
		_stand.add_child(art)
		art.rotation_degrees.y = float(Catalog.def(kind).turn_model)
		var box := Look.bounds(art, _stand)
		var by := 1.25 / maxf(0.01, maxf(box.size.x, maxf(box.size.z, box.size.y * 1.3)))
		art.scale = Vector3.ONE * by
		art.position = -box.get_center() * by + Vector3.UP * 0.25
	_refresh()


func _refresh() -> void:
	_purse.text = "%d credits" % _credits
	for kind: String in _rows:
		var price := int(Catalog.def(kind).price)
		_rows[kind].text = "  %s%s" % [Catalog.def(kind).label, "" if _has(kind) else "   %d" % price]
		_rows[kind].modulate = Color.WHITE if _has(kind) else Color(0.72, 0.76, 0.82)
	var def := Catalog.def(_kind)
	_name.text = def.label
	_made_by.modulate.a = 1.0 if str(def.model).begins_with(Catalog.CARS) else 0.0
	_about.text = def.about
	_facts.text = "Top speed %d km/h     Seats %d     Hull %d" % [roundi(float(def.top) * 3.6), (def.seats as Array).size(), int(def.hull)] + ("     Armed" if def.has("gun") else "")
	_go.text = "Bring it to the bay" if _has(_kind) else "Buy for %d credits" % int(def.price)
	_go.disabled = not _has(_kind) and _credits < int(def.price)


func _call() -> void:
	if is_instance_valid(_terminal):
		Vehicles.request_vehicle.rpc_id(1, _terminal.key, _kind)
