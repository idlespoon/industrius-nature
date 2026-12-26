extends CanvasLayer

## Shield, flux, class powers, active effects, hit marks and the health of whatever is under the crosshair.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const CombatRays = preload("res://game/combat_rays.gd")
const PowerSlot = preload("res://scenes/combat/power_slot.gd")

var player: CharacterBody3D
var _bars: VBoxContainer
var _shield := 0.0
var _flux: ProgressBar
var _slots: Array[Control] = []
var _slot_row: HBoxContainer
var _effects: Label
var _marks: Control
var _target: VBoxContainer
var _target_name: Label
var _target_bar: ProgressBar
var _scope: Control
var _hit := 0.0
var _hit_color := Color.WHITE
var _shake := 0.0
var _target_hold := 0.0
var _look_left := 0.0


func _ready() -> void:
	layer = 14
	player = get_parent() as CharacterBody3D
	_scope = Control.new()
	_scope.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope.visible = false
	_scope.draw.connect(_draw_scope)
	add_child(_scope)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)

	_bars = VBoxContainer.new()
	_bars.add_theme_constant_override("separation", 3)
	_bars.anchor_left = 0.5
	_bars.anchor_right = 0.5
	_bars.anchor_top = 1.0
	_bars.anchor_bottom = 1.0
	_bars.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_bars)
	_effects = Label.new()
	_effects.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_label(_effects, 12, UiTheme.ACCENT)
	_bars.add_child(_effects)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_bars.add_child(line)
	var word := Label.new()
	word.text = "FLUX"
	UiTheme.apply_label(word, 10, Color(0.78, 0.64, 1.0))
	word.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.8))
	word.add_theme_constant_override("outline_size", 4)
	line.add_child(word)
	_flux = _bar(line, Color(0.68, 0.45, 1.0))

	_slot_row = HBoxContainer.new()
	_slot_row.anchor_left = 0.5
	_slot_row.anchor_right = 0.5
	_slot_row.anchor_top = 1.0
	_slot_row.anchor_bottom = 1.0
	_slot_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_slot_row.add_theme_constant_override("separation", 6)
	add_child(_slot_row)
	for i in Abilities.KEYS.size():
		var slot := PowerSlot.new()
		slot.action = "power_%d" % (i + 1)
		_slot_row.add_child(slot)
		_slots.append(slot)

	_target = VBoxContainer.new()
	_target.anchor_left = 0.5
	_target.anchor_right = 0.5
	_target.offset_left = -130
	_target.offset_right = 130
	_target.offset_top = 54
	_target.visible = false
	add_child(_target)
	_target_name = Label.new()
	_target_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_label(_target_name, 13)
	_target.add_child(_target_name)
	_target_bar = ProgressBar.new()
	_target_bar.custom_minimum_size = Vector2(260, 9)
	_target_bar.show_percentage = false
	UiTheme.apply_bar(_target_bar, UiTheme.DANGER)
	_target.add_child(_target_bar)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _bar(parent: Node, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 7)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	UiTheme.apply_bar(bar, color)
	parent.add_child(bar)
	return bar


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var compact := view.x < 1100.0 or view.y < 640.0
	var half := 142.0 if compact else 162.0
	_slot_row.offset_left = half + 14.0
	_slot_row.offset_right = half + 260.0
	_bars.offset_left = half + 14.0
	_bars.offset_right = half + 14.0 + _slot_row.get_combined_minimum_size().x
	_slot_row.offset_bottom = -12.0
	_slot_row.offset_top = -72.0
	_bars.offset_bottom = -74.0
	_bars.offset_top = _bars.offset_bottom - 40.0


func set_scope(on: bool) -> void:
	_scope.visible = on


func kick(amount: float) -> void:
	if Session.camera_motion:
		_shake = minf(3.0, _shake + amount)


func hit(crit: bool, dead: bool) -> void:
	_hit = 0.28 if dead else 0.16
	_hit_color = UiTheme.DANGER if dead else (Color(1.0, 0.8, 0.25) if crit else Color.WHITE)
	_target_hold = 2.0


func _process(delta: float) -> void:
	var hud: CanvasLayer = player._hud
	var building: bool = player._build != null and bool(player._build.get("active"))
	visible = hud != null and hud.visible and not building and player.held_by.is_empty() and not bool(hud.get("_gather_overlay"))
	var kit: Node = player._kit
	# The shield is drawn over the health, which belongs to the other half of the display.
	_shield = lerpf(_shield, kit.shield, 1.0 - exp(-14.0 * delta))
	if hud != null:
		hud.set_shield(_shield, kit.max_shield)
	_flux.max_value = kit.max_flux
	_flux.value = lerpf(_flux.value, kit.flux, 1.0 - exp(-14.0 * delta))
	for i in _slots.size():
		var power: Dictionary = kit.power(i)
		_slots[i].modulate.a = 1.0 if kit.power_unlocked(i) else 0.35
		_slots[i].show_power(power, float(kit.cooldowns[i]), kit.flux >= float(power.get("cost", 0)), Abilities.class_def(str(player.class_id)).color)
	var names := PackedStringArray()
	for id: String in kit.buffs:
		names.append(id.capitalize() if id == "guard" else "%s %d" % [id.capitalize(), ceili(float(kit.buffs[id]))])
	_effects.text = "   ".join(names)
	_hit = maxf(0.0, _hit - delta)
	_marks.queue_redraw()
	_shake = move_toward(_shake, 0.0, delta * 9.0)
	var camera := player.get_node("CameraRig/SpringArm3D/Camera3D") as Camera3D
	camera.rotation = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake * 0.0035
	_look_left -= delta
	_target_hold -= delta
	if _look_left <= 0.0:
		_look_left = 0.1
		_find_target()


func _find_target() -> void:
	var from: Vector3 = player._muzzle()
	var aim: Vector3 = player._client_aim_point()
	var dir := (aim - from).normalized()
	var struck := CombatRays.shot_targets(player.get_world_3d().direct_space_state, from, from + dir * 60.0, get_tree().get_nodes_in_group("enemy"), 0.4)
	if struck.is_empty():
		if _target_hold <= 0.0:
			_target.visible = false
		return
	var enemy: Node = struck[0].enemy
	var health: Health = enemy.get("health")
	if health == null:
		return
	_target.visible = true
	_target_hold = 0.6
	_target_name.text = str(enemy.title()) if enemy.has_method("title") else "Hostile"
	_target_bar.max_value = health.max_health
	_target_bar.value = health.current


func _draw_marks() -> void:
	if _hit <= 0.0:
		return
	var center := _marks.size * 0.5
	for dir: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var way := dir.normalized()
		_marks.draw_line(center + way * 7.0, center + way * 15.0, Color(0, 0, 0, 0.5), 4.0)
		_marks.draw_line(center + way * 7.0, center + way * 15.0, _hit_color, 2.0)


func _draw_scope() -> void:
	var center := _scope.size * 0.5
	var radius := _scope.size.y * 0.44
	var shade := Color(0.01, 0.015, 0.02, 0.97)
	_scope.draw_arc(center, radius + _scope.size.x * 0.5, 0.0, TAU, 128, shade, _scope.size.x)
	var line := Color(0.3, 0.9, 1.0, 0.8)
	_scope.draw_arc(center, radius, 0.0, TAU, 128, line, 2.0, true)
	for dir: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_scope.draw_line(center + dir * 22.0, center + dir * radius, Color(line, 0.45), 1.0)
		for i in range(1, 5):
			var spot := center + dir * radius * i * 0.2
			var side := Vector2(-dir.y, dir.x) * 5.0
			_scope.draw_line(spot - side, spot + side, line, 1.0)
