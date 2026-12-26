extends CanvasLayer

## Speed, height, hull and controls while riding.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Water = preload("res://game/water.gd")
const UiTheme = preload("res://scenes/ui/ui_theme.gd")

var _vehicle: Node3D
var _title := Label.new()
var _speed := Label.new()
var _detail := Label.new()
var _hull := ProgressBar.new()
var _keys := Label.new()
var _told := false


func _ready() -> void:
	layer = 15
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.52))
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.position = Vector2.ZERO
	panel.offset_right = -14
	panel.offset_bottom = -14
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(170, 0)
	box.add_theme_constant_override("separation", 1)
	panel.add_child(box)
	UiTheme.apply_label(_title, 13, UiTheme.CYAN)
	UiTheme.apply_label(_speed, 20)
	UiTheme.apply_label(_detail, 12, UiTheme.MUTED)
	UiTheme.apply_bar(_hull, UiTheme.CYAN)
	_hull.custom_minimum_size = Vector2(160, 8)
	_hull.show_percentage = false
	for part: Control in [_title, _speed, _detail, _hull]:
		box.add_child(part)
	_keys.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.offset_bottom = -124
	UiTheme.apply_label(_keys, 13)
	_keys.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_keys.add_theme_constant_override("outline_size", 4)
	add_child(_keys)


func show_for(vehicle: Node3D) -> void:
	_vehicle = vehicle
	_title.text = str(vehicle.def.label).to_upper()
	_keys.text = Catalog.keys(vehicle.kind) if vehicle.driver() == multiplayer.get_unique_id() else "{interact} get out"
	if vehicle.def.has("gun") and vehicle.driver() == multiplayer.get_unique_id():
		_keys.text += "   {attack} fire"
	_hull.max_value = float(vehicle.def.hull)
	# The controls fade once they have been read.
	var tween := create_tween()
	tween.tween_interval(12.0)
	tween.tween_property(_keys, "modulate:a", 0.35, 1.5)


func _process(_delta: float) -> void:
	if not is_instance_valid(_vehicle):
		return
	_speed.text = "%d km/h" % roundi(Vector2(_vehicle.velocity.x, _vehicle.velocity.z).length() * 3.6)
	_hull.max_value = float(_vehicle.def.hull)
	_hull.value = _vehicle.hull
	if _vehicle.hull < float(_vehicle.def.hull) * 0.6 and not _told:
		_told = true
		_keys.text += "   {reload} use a Repair Kit"
		_keys.modulate.a = 1.0
	var lines := "Hull %d%%" % roundi(100.0 * float(_vehicle.hull) / float(_vehicle.def.hull))
	match str(_vehicle.def.drive):
		"flyer":
			lines += "    Height %d m" % roundi(_height())
		"legs":
			lines += "    Jets %d%%" % roundi(100.0 * float(_vehicle.fuel))
		"sub":
			var depth := Water.depth(get_tree(), _vehicle.global_position)
			lines += "    Depth %d m" % roundi(maxf(0.0, depth))
	_detail.text = lines


func _height() -> float:
	var from := _vehicle.global_position + Vector3.UP
	var hit := _vehicle.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 400.0, 1, [_vehicle.get_rid()]))
	var floor_y := float(hit.position.y) if not hit.is_empty() else from.y - 400.0
	var wet := Water.surface(get_tree(), from)
	if not is_nan(wet):
		floor_y = maxf(floor_y, wet)
	return maxf(0.0, _vehicle.global_position.y - floor_y)
