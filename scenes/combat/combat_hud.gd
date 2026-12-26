extends CanvasLayer

## Shield, flux, class powers, active effects, hit marks and the health of whatever is under the crosshair.

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const CombatRays = preload("res://game/combat_rays.gd")
const PowerSlot = preload("res://scenes/combat/power_slot.gd")
const Hud = preload("res://scenes/ui/hud.gd")

var player: CharacterBody3D
var _bars: VBoxContainer
var _shield := 0.0
var _flux: ProgressBar
var _stamina: ProgressBar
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


## A power on the same plate as the hotbar slots.
class PlateSlot extends PowerSlot:
	const SIDE := 52.0
	const CUT := 7.0
	const LOCKED := Color(0.45, 0.52, 0.57, 0.55)

	var locked := false
	var _plate := UiTheme.slot_style()


	func _ready() -> void:
		custom_minimum_size = Vector2(SIDE, SIDE)
		mouse_filter = Control.MOUSE_FILTER_IGNORE


	func set_locked(on: bool) -> void:
		if on != locked:
			locked = on
			queue_redraw()


	func _draw() -> void:
		if _power.is_empty():
			return
		var usable := _ready_now and not locked
		var tint := _color if usable else (LOCKED if locked else Color(0.55, 0.60, 0.65))
		_plate.border_color = Color(tint, 0.9 if usable else 0.4)
		draw_style_box(_plate, Rect2(0, 0, SIDE, SIDE))
		var center := Vector2.ONE * SIDE * 0.5
		Glyphs.paint(self, str(_power.id), center + Vector2(0, 2), SIDE * 0.24, tint)
		var font := get_theme_default_font()
		if _left > 0.0:
			_draw_sweep(center, clampf(_left / maxf(0.1, float(_power.cool)), 0.0, 1.0))
			draw_string_outline(font, center + Vector2(-20, 9), str(ceili(_left)), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, 4, Color(0, 0, 0, 0.8))
			draw_string(font, center + Vector2(-20, 9), str(ceili(_left)), HORIZONTAL_ALIGNMENT_CENTER, 40, 20, UiTheme.TEXT)
		if locked:
			draw_rect(Rect2(SIDE - 17, SIDE - 13, 8, 6), UiTheme.MUTED)
			draw_arc(Vector2(SIDE - 13, SIDE - 13), 2.6, PI, TAU, 10, UiTheme.MUTED, 1.4, true)
		# A long name such as Right mouse gets smaller until it fits.
		var key := Keys.name_of(action)
		var tall := 11
		while tall > 7 and font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x > SIDE - 9.0:
			tall -= 1
		draw_string_outline(font, Vector2(5, 12), key, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 4, Color(0.01, 0.02, 0.03, 0.8))
		draw_string(font, Vector2(5, 12), key, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, UiTheme.MUTED if locked else UiTheme.TEXT)


	## The part of the plate that still has to run down, clockwise from the top.
	func _draw_sweep(center: Vector2, share: float) -> void:
		if share < 0.01:
			return
		var half := SIDE * 0.5 - 1.0
		var inner := half - CUT
		var points := PackedVector2Array()
		if share < 0.99:
			points.append_array([center, center + Vector2(0, -half)])
		# The corners of the plate, two of them cut, as far as the hand has not passed them yet.
		for corner: Vector2 in [Vector2(half, -half), Vector2(half, inner), Vector2(inner, half), Vector2(-half, half), Vector2(-half, -inner), Vector2(-inner, -half)]:
			if share >= 0.99 or fposmod(corner.angle() + PI * 0.5, TAU) < TAU * share - 0.02:
				points.append(center + corner)
		if share < 0.99:
			var way := Vector2.from_angle(-PI * 0.5 + TAU * share)
			var reach := half / maxf(absf(way.x), absf(way.y))
			if way.x * way.y > 0.0:
				reach = minf(reach, (half * 2.0 - CUT) / absf(way.x + way.y))
			points.append(center + way * reach)
		draw_colored_polygon(points, Color(0, 0, 0, 0.6))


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
	_bars.add_theme_constant_override("separation", 2)
	_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.anchor_left = 0.5
	_bars.anchor_right = 0.5
	_bars.anchor_top = 1.0
	_bars.anchor_bottom = 1.0
	_bars.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_bars)
	_effects = Label.new()
	_effects.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_label(_effects, 12, UiTheme.ACCENT)
	_effects.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.8))
	_effects.add_theme_constant_override("outline_size", 4)
	_bars.add_child(_effects)
	_stamina = _named_bar("Stamina", Color(0.62, 0.9, 0.5), Color(0.55, 0.86, 0.42))
	_flux = _named_bar("Flux", Color(0.78, 0.64, 1.0), Color(0.68, 0.45, 1.0))

	_slot_row = HBoxContainer.new()
	_slot_row.anchor_left = 0.5
	_slot_row.anchor_right = 0.5
	_slot_row.anchor_top = 1.0
	_slot_row.anchor_bottom = 1.0
	_slot_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slot_row.add_theme_constant_override("separation", int(Hud.GAP))
	add_child(_slot_row)
	for i in Abilities.KEYS.size():
		var slot := PlateSlot.new()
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
	_fit()
	get_viewport().size_changed.connect(_fit)


func _named_bar(title: String, ink: Color, color: Color) -> ProgressBar:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_bars.add_child(line)
	var word := Label.new()
	word.text = title
	word.custom_minimum_size.x = 46
	UiTheme.apply_label(word, 11, ink)
	word.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.8))
	word.add_theme_constant_override("outline_size", 4)
	line.add_child(word)
	return _bar(line, color)


func _bar(parent: Node, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 3)
	bar.add_theme_font_size_override("font_size", 1)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	UiTheme.apply_bar(bar, color)
	parent.add_child(bar)
	return bar


func _fit() -> void:
	var left := Hud.WIDE * 0.5 + Hud.SIDE_GAP
	var right := left + PlateSlot.SIDE * _slots.size() + Hud.GAP * (_slots.size() - 1)
	for part: Control in [_slot_row, _bars]:
		part.offset_left = left
		part.offset_right = right
	_slot_row.offset_top = -Hud.LOW - PlateSlot.SIDE
	_slot_row.offset_bottom = -Hud.LOW
	# The flux line has its middle where health has it.
	_bars.offset_bottom = -Hud.VITALS_LOW + 1.0
	_bars.offset_top = _bars.offset_bottom
	# With a large interface there is less room beside the hotbar.
	var room := get_viewport().get_visible_rect().size.x * 0.5 - 6.0
	for part: Control in [_slot_row, _bars]:
		part.pivot_offset = Vector2(0, part.offset_bottom - part.offset_top)
		part.scale = Vector2.ONE * clampf((room - left) / maxf(1.0, right - left), 0.5, 1.0)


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
		if _hit > 0.0 or _target.visible:
			hud.stir()
		_slot_row.modulate.a = hud.seen
		_target.modulate.a = hud.seen
		_bars.modulate.a = hud.seen * (hud.calm if kit.flux >= kit.max_flux - 0.5 and player._motion.stamina >= player._motion.MAX_STAMINA - 0.5 and kit.buffs.is_empty() else 1.0)
	_flux.max_value = kit.max_flux
	_flux.value = lerpf(_flux.value, kit.flux, 1.0 - exp(-14.0 * delta))
	var motion: Node = player._motion
	_stamina.max_value = motion.MAX_STAMINA
	_stamina.value = lerpf(_stamina.value, motion.stamina, 1.0 - exp(-14.0 * delta))
	_stamina.modulate = Color(1.0, 0.55, 0.4) if motion.has(motion.TIRED) else Color.WHITE
	for i in _slots.size():
		var power: Dictionary = kit.power(i)
		_slots[i].set_locked(not kit.power_unlocked(i))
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
