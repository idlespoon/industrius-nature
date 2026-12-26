extends "res://scenes/ui/sharp_view.gd"

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const CharacterCatalog = preload("res://game/character_catalog.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const GearVisual = preload("res://scenes/player/gear_visual.gd")
## The tan skin of the body texture under the light of the preview. The tints of the tones are multiplied with it.
const TAN := Color(0.75, 0.53, 0.37)
const SWATCH := 24.0

## For a page of its own: a backdrop, light on the floor, and the mouse wheel brings the face closer.
## Set it before adding the preview to the tree.
var stage := false
## What the figure wears, as in player.gear_look, and whose coverall it is.
var wears := ",,,"
var who := ""
var _shown := []
var _host: Node3D
var _camera: Camera3D
## Height of the face, and how close the camera is to it, from 0 for the whole figure to 1.
var _face := 1.62
var _near := 0.0
var _near_wanted := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(140, 160)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_HSIZE
	set_process(false)
	var viewport := view
	viewport.name = "PreviewViewport"
	_host = Node3D.new()
	_host.name = "PreviewHost"
	# Characters face away from this camera by default.
	_host.rotation.y = PI
	var visual := Node3D.new()
	visual.name = "Visual"
	_host.add_child(visual)
	viewport.add_child(_host)
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 1.15, 3.6)
	_camera.fov = 33.0
	viewport.add_child(_camera)
	_camera.look_at(Vector3(0, 0.94, 0))
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, 30, 0)
	light.light_energy = 1.3
	viewport.add_child(light)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 205, 0)
	rim.light_color = Color(0.36, 0.86, 0.96)
	rim.light_energy = 2.2
	viewport.add_child(rim)
	var fill := WorldEnvironment.new()
	fill.environment = Environment.new()
	fill.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	fill.environment.ambient_light_color = Color(0.55, 0.65, 0.75)
	fill.environment.ambient_light_energy = 0.5
	viewport.add_child(fill)
	if stage:
		_build_stage()
		_place_camera()


func _build_stage() -> void:
	var backdrop := TextureRect.new()
	backdrop.texture = _glow(Color(0.075, 0.140, 0.180), Color(UiTheme.WELL, 1.0), Vector2(0.5, 0.42), Vector2(0.5, 1.05))
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.show_behind_parent = true
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := Panel.new()
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.border_color = Color(UiTheme.BORDER, 0.5)
	line.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", line)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var floor_light := MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2(1.7, 1.7)
	floor_light.mesh = sheet
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = _glow(Color(UiTheme.CYAN, 0.26), Color(UiTheme.CYAN, 0.0), Vector2(0.5, 0.5), Vector2(0.5, 1.0))
	floor_light.material_override = paint
	view.add_child(floor_light)
	var keys := UiTheme.key_row(self, [["Drag", "turn"], ["Wheel", "closer"]])
	keys.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	keys.grow_horizontal = Control.GROW_DIRECTION_BOTH
	keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	keys.offset_top = -7.0
	keys.offset_bottom = -7.0


static func _glow(inside: Color, outside: Color, from: Vector2, to: Vector2) -> GradientTexture2D:
	var colors := Gradient.new()
	colors.set_color(0, inside)
	colors.set_color(1, outside)
	var made := GradientTexture2D.new()
	made.gradient = colors
	made.width = 256
	made.height = 256
	made.fill = GradientTexture2D.FILL_RADIAL
	made.fill_from = from
	made.fill_to = to
	return made


func show_appearance(model_id: String, tone_id: String, hair_id: String) -> void:
	if _host == null:
		return
	# A new body is shown from head to toe, new hair or skin from close by.
	if stage and not _shown.is_empty() and _shown != [model_id, tone_id, hair_id]:
		_near_wanted = 0.0 if _shown[0] != model_id else maxf(_near_wanted, 0.85)
		set_process(true)
	_shown = [model_id, tone_id, hair_id]
	var anim := CharacterVisual.rebuild(_host, model_id, tone_id, hair_id)
	GearVisual.apply(_host, wears, who)
	if anim == null:
		return
	# The tree of the game would copy what the player in the world does, for example the arms of a held gun.
	var tree := anim.get_parent().get_node_or_null("LocomotionTree")
	if tree != null:
		tree.free()
	if anim.has_animation(CharacterVisual.CLIP_IDLE):
		anim.play(CharacterVisual.CLIP_IDLE)
	var skeleton := anim.get_parent().find_child("Skeleton3D", true, false) as Skeleton3D
	var head := skeleton.find_bone(CharacterVisual.BONE_HEAD) if skeleton != null else -1
	if head >= 0 and skeleton.is_inside_tree():
		_face = (skeleton.global_transform * skeleton.get_bone_global_rest(head).origin).y + 0.08
	if stage:
		_place_camera()


## Starts over with the whole body.
func whole() -> void:
	_shown = []
	_near_wanted = 0.0
	set_process(true)


## Also stops the breathing of a figure nobody sees.
func pause(stopped: bool) -> void:
	super(stopped)
	view.process_mode = Node.PROCESS_MODE_DISABLED if stopped else Node.PROCESS_MODE_INHERIT


func _place_camera() -> void:
	_camera.position = Vector3(0, lerpf(1.1, _face + 0.03, _near), lerpf(3.9, 1.05, _near))
	_camera.look_at(Vector3(0, lerpf(0.86, _face, _near), 0))


func _process(delta: float) -> void:
	_near = lerpf(_near, _near_wanted, 1.0 - exp(-10.0 * delta))
	if absf(_near - _near_wanted) < 0.002:
		_near = _near_wanted
		set_process(false)
	_place_camera()


## Dragging turns the character around.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_host.rotation.y += event.relative.x * 0.012
	elif stage and event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			_near_wanted = clampf(_near_wanted + (0.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.2), 0.0, 1.0)
			set_process(true)
		# The page around it must not scroll as well.
		accept_event()


## The skin tones as a row of colors. The dropdown keeps the choice; it is hidden and the colors press it.
## Returns what shows a choice that was made in code.
static func add_swatches(parent: Control, skin: OptionButton, caption: Label, what := "Skin tone", color_of := Callable()) -> Callable:
	skin.visible = false
	# Many colors share one line and get narrower, so that none is left alone in a second one.
	var many := skin.item_count > 7
	var row: Container = HBoxContainer.new() if many else HFlowContainer.new()
	for gap: String in ["separation", "h_separation", "v_separation"]:
		row.add_theme_constant_override(gap, 1)
	parent.add_child(row)
	var rings: Array[StyleBoxFlat] = []
	var show_choice := func() -> void:
		for i in rings.size():
			rings[i].border_color = UiTheme.CYAN if i == skin.selected else Color(UiTheme.CYAN, 0.0)
		caption.text = "%s: %s" % [what, skin.get_item_text(skin.selected)] if skin.selected >= 0 else what
	for i in skin.item_count:
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(14 if many else SWATCH, SWATCH)
		if many:
			swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.tooltip_text = skin.get_item_text(i)
		var ring := _plate(Color(UiTheme.CYAN, 0.0), Color(UiTheme.CYAN, 0.0), 2)
		rings.append(ring)
		swatch.add_theme_stylebox_override("normal", ring)
		swatch.add_theme_stylebox_override("pressed", ring)
		swatch.add_theme_stylebox_override("hover", _plate(Color(UiTheme.CYAN, 0.0), UiTheme.TEXT, 2))
		swatch.add_theme_stylebox_override("focus", _plate(Color(UiTheme.CYAN, 0.0), Color(UiTheme.TEXT, 0.6), 1))
		var id := str(skin.get_item_metadata(i))
		var tone: Color = color_of.call(id) if color_of.is_valid() else TAN * CharacterCatalog.tone_tint(id)
		var patch := Panel.new()
		patch.add_theme_stylebox_override("panel", _plate(tone.clamp(), Color(1, 1, 1, 0.18), 1))
		patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_child(patch)
		patch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		swatch.pressed.connect(func() -> void:
			skin.select(i)
			show_choice.call()
			skin.item_selected.emit(i))
		row.add_child(swatch)
	show_choice.call()
	skin.item_selected.connect(func(_index: int) -> void: show_choice.call())
	return show_choice


static func _plate(fill: Color, edge: Color, wide: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(wide)
	style.set_corner_radius_all(4)
	return style
