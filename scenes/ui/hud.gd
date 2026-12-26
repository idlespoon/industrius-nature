extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Crosshair = preload("res://scenes/ui/crosshair.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")

## Slots, health and shield share the width WIDE, so that everything to watch in a fight is in one place.
const SLOT := 52.0
const GAP := 6.0
const WIDE := SLOT * 5.0 + GAP * 4.0
## From the lower edge of the screen to the slots, to health above them, and to health above the build strip.
const LOW := 12.0
const VITALS_LOW := LOW + SLOT + 6.0
const BUILD_LOW := 172.0
const VITALS_TALL := 13.0
## Between the slots and what stands beside them: ammunition on the left, powers on the right.
const SIDE_GAP := 14.0
const AMMO_WIDE := 132.0
const HEALTHY := Color(0.34, 0.74, 0.53)
## Health and shield step back when they are full and nothing has happened for a while.
const REST_AFTER := 5.0
const REST := 0.4

## How strongly health and shield are shown, and everything else at the bottom.
var calm := 1.0
var seen := 1.0

var _status: VBoxContainer
var _vitals: Control
var _shield_bar: ProgressBar
var _reserve: Label
var _ammo_row: Panel
var _weapon: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _xp_bar: ProgressBar
var _level_label: Label
var _ammo: Label
var _toast_panel: PanelContainer
var _toast: Label
var _toast_time := 0.0
## Holds the whole text. It is only drawn when no key is in it, otherwise the keys are.
var _prompt: Label
var _prompt_box: PanelContainer
var _prompt_row: HBoxContainer
var _key_words := RegEx.create_from_string("\\[(\\{\\w+\\})\\]((?:(?!\\[\\{).)*)")
var _harvest_box: VBoxContainer
var _harvest_label: Label
var _harvest_bar: ProgressBar
var _hotbar: HBoxContainer
var _slots: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_keys: Array[Label] = []
var _slot_qty: Array[Label] = []
var _gather_overlay := false
var _hp_color := HEALTHY
var _crosshair: Control
var _hurt: ColorRect
var _hurt_left := 0.0
var _hp_seen := -1.0
var _quiet_for := 0.0
var _building := false
var _has_gun := false
var _waiting_toasts: Array[String] = []


func _ready() -> void:
	layer = 15
	_crosshair = Crosshair.new()
	_crosshair.visible = false
	add_child(_crosshair)
	# The level is only looked at now and then: a quiet line in the corner.
	_status = VBoxContainer.new()
	_status.position = Vector2(14, 10)
	_status.add_theme_constant_override("separation", 1)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)
	_level_label = Label.new()
	UiTheme.apply_title(_level_label, 13, UiTheme.ACCENT)
	_outline(_level_label)
	_status.add_child(_level_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(120, 4)
	_xp_bar.add_theme_font_size_override("font_size", 1)
	UiTheme.apply_bar(_xp_bar, UiTheme.ACCENT)
	_status.add_child(_xp_bar)

	_vitals = Control.new()
	_bottom(_vitals, -WIDE * 0.5, WIDE * 0.5, -VITALS_LOW - VITALS_TALL, -VITALS_LOW)
	add_child(_vitals)
	_shield_bar = _vital(0, 3, Color(0.36, 0.75, 1.0))
	_hp_bar = _vital(5, 8, HEALTHY)
	# The number has the width of the first slot, so the bars begin where the second one does.
	_hp_label = Label.new()
	_hp_label.position = Vector2(0, -1)
	_hp_label.size = Vector2(SLOT, 15)
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_label(_hp_label, 11, Color.WHITE)
	_outline(_hp_label)
	_vitals.add_child(_hp_label)

	_ammo_row = Panel.new()
	_bottom(_ammo_row, -WIDE * 0.5 - SIDE_GAP - AMMO_WIDE, -WIDE * 0.5 - SIDE_GAP, -LOW - SLOT, -LOW)
	var plate := UiTheme.slot_style()
	plate.border_color.a *= 0.6
	_ammo_row.add_theme_stylebox_override("panel", plate)
	add_child(_ammo_row)
	_weapon = Label.new()
	_weapon.position = Vector2(10, 4)
	_weapon.size = Vector2(AMMO_WIDE - 18, 14)
	_weapon.clip_text = true
	_weapon.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UiTheme.apply_label(_weapon, 11, UiTheme.MUTED)
	_ammo_row.add_child(_weapon)
	_ammo = Label.new()
	UiTheme.apply_title(_ammo, 26, UiTheme.TEXT)
	_ammo_row.add_child(_ammo)
	_reserve = Label.new()
	UiTheme.apply_label(_reserve, 14, UiTheme.MUTED)
	_ammo_row.add_child(_reserve)

	_hurt = ColorRect.new()
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt.visible = false
	var edge := ShaderMaterial.new()
	edge.shader = load("res://scenes/ui/hurt_edge.gdshader")
	_hurt.material = edge
	add_child(_hurt)
	move_child(_hurt, 0)

	_toast_panel = PanelContainer.new()
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.anchor_left = 0.5
	_toast_panel.anchor_right = 0.5
	_toast_panel.offset_left = -180
	_toast_panel.offset_right = 180
	_toast_panel.offset_top = 12
	_toast_panel.offset_bottom = 44
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.add_theme_stylebox_override("panel", UiTheme.notification_style())
	add_child(_toast_panel)
	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_label(_toast, 14, UiTheme.ACCENT)
	_toast_panel.add_child(_toast)

	_prompt_box = PanelContainer.new()
	_bottom(_prompt_box, 0.0, 0.0, 0.0, 0.0)
	_prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var glass := UiTheme.glass_panel_style(0.8)
	glass.set_content_margin_all(6)
	glass.content_margin_left = 12
	glass.content_margin_right = 12
	_prompt_box.add_theme_stylebox_override("panel", glass)
	_prompt_box.visible = false
	add_child(_prompt_box)
	_prompt_row = HBoxContainer.new()
	_prompt_row.add_theme_constant_override("separation", 7)
	_prompt_box.add_child(_prompt_row)
	_prompt = Label.new()
	UiTheme.apply_label(_prompt, 14)
	_prompt_row.add_child(_prompt)

	_hotbar = HBoxContainer.new()
	_bottom(_hotbar, -WIDE * 0.5, WIDE * 0.5, -LOW - SLOT, -LOW)
	_hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	_hotbar.add_theme_constant_override("separation", int(GAP))
	add_child(_hotbar)
	for i in 5:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(SLOT, SLOT)
		slot.add_theme_stylebox_override("panel", _slot_look(false))
		_hotbar.add_child(slot)
		# Free placing inside the slot: the picture fills it, key and amount sit in the corners.
		var room := Control.new()
		room.clip_contents = true
		room.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(room)
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		room.add_child(icon)
		var key := Label.new()
		key.text = "{hotbar_%d}" % (i + 1)
		key.position = Vector2(4, 0)
		UiTheme.apply_label(key, 11, UiTheme.MUTED)
		_outline(key)
		room.add_child(key)
		var qty := Label.new()
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty.position = Vector2(2, SLOT - 19)
		qty.size = Vector2(SLOT - 9, 16)
		UiTheme.apply_label(qty, 12, UiTheme.TEXT)
		_outline(qty)
		room.add_child(qty)
		_slots.append(slot)
		_slot_icons.append(icon)
		_slot_keys.append(key)
		_slot_qty.append(qty)

	_harvest_box = VBoxContainer.new()
	_harvest_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_harvest_box.anchor_left = 0.5
	_harvest_box.anchor_right = 0.5
	_harvest_box.anchor_top = 1.0
	_harvest_box.anchor_bottom = 1.0
	_harvest_box.offset_left = -140
	_harvest_box.offset_right = 140
	_harvest_box.set_meta("center_left", -140)
	_harvest_box.set_meta("center_right", 140)
	_harvest_box.offset_top = -212
	_harvest_box.offset_bottom = -174
	_harvest_box.visible = false
	add_child(_harvest_box)
	_harvest_label = Label.new()
	_harvest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_label(_harvest_label, 12, UiTheme.ACCENT)
	_harvest_box.add_child(_harvest_label)
	_harvest_bar = ProgressBar.new()
	_harvest_bar.min_value = 0.0
	_harvest_bar.max_value = 1.0
	_harvest_bar.custom_minimum_size = Vector2(280, 14)
	UiTheme.apply_bar(_harvest_bar, UiTheme.ACCENT)
	_harvest_box.add_child(_harvest_bar)
	_refresh(100, 100, 1, 0, 100, "", 0, 0)
	_place()


func _outline(label: Label) -> void:
	label.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.03, 0.8))
	label.add_theme_constant_override("outline_size", 4)


func _vital(top: float, tall: float, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100
	bar.add_theme_font_size_override("font_size", 1)
	UiTheme.apply_bar(bar, color)
	bar.position = Vector2(SLOT + GAP, top)
	bar.size = Vector2(WIDE - SLOT - GAP, tall)
	_vitals.add_child(bar)
	return bar


func _slot_look(selected: bool) -> StyleBoxFlat:
	var style := UiTheme.slot_style(selected)
	style.set_content_margin_all(1)
	return style


func set_shield(value: float, most: float) -> void:
	if absf(value - _shield_bar.value) > 0.2:
		stir()
	_shield_bar.visible = most > 0.0
	_shield_bar.max_value = maxf(1.0, most)
	_shield_bar.value = value


## Something happened in a fight: health and shield are at full strength again at once.
func stir() -> void:
	_quiet_for = 0.0
	calm = 1.0


## True while a window covers the view, so that whatever is drawn on the view has to go.
## A conversation counts as one unless talking is false.
static func covered(player: Node, talking := true) -> bool:
	if player == null:
		return false
	var ui: Node = player.get("_ui")
	if ui != null and bool(ui.is_blocking()):
		return true
	var menu: Node = player.get("_menu")
	if menu != null and bool(menu.get("open")):
		return true
	var control := player.get_node_or_null("CombatControl")
	for panel: Variant in [player.get("_systems"), player.get("_quest_reward"), player.get("_dialogue") if talking else null, control.get("panel") if control != null else null]:
		if panel != null and bool(panel.get("visible")):
			return true
	for place: String in ["/root/Fleet", "/root/Vehicles"]:
		var keeper := player.get_node_or_null(place)
		if keeper != null and bool(keeper.blocks_input()):
			return true
	var scanner := player.get_tree().get_first_node_in_group("scanner_hud") if player.is_inside_tree() else null
	var list: Variant = scanner.get("_list") if scanner != null else null
	return list != null and bool(list.visible)


## Long tools lie across the slot and may stick out of it, so that their head can be made out.
func _lay_icon(icon: TextureRect, texture: Texture2D) -> void:
	icon.texture = texture
	if texture == null:
		return
	var shape := texture.get_size()
	var long := maxf(shape.x, shape.y) / maxf(1.0, minf(shape.x, shape.y))
	var side := SLOT * (1.04 if long > 2.0 and shape.y > shape.x else 0.84)
	icon.size = Vector2(side, side)
	icon.pivot_offset = icon.size * 0.5
	icon.position = (Vector2(SLOT, SLOT) - icon.size) * 0.5
	icon.rotation = PI * 0.25 if long > 2.0 and shape.y > shape.x else 0.0


## Everything along the bottom is placed from the middle, so that it fits every window.
func _bottom(part: Control, left: float, right: float, top: float, low: float) -> void:
	part.anchor_left = 0.5
	part.anchor_right = 0.5
	part.anchor_top = 1.0
	part.anchor_bottom = 1.0
	part.offset_left = left
	part.offset_right = right
	part.offset_top = top
	part.offset_bottom = low
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Health and the prompt stand above the slots, or above the strip while building.
func _place() -> void:
	var low := BUILD_LOW if _building else VITALS_LOW
	_vitals.offset_top = -low - VITALS_TALL
	_vitals.offset_bottom = -low
	_prompt_box.offset_top = -low - VITALS_TALL - 10.0
	_prompt_box.offset_bottom = _prompt_box.offset_top


## Both numbers stand on one line, whatever their size.
func _lay_ammo() -> void:
	_ammo.position = Vector2(10, 44.0 - _ammo.get_theme_font("font").get_ascent(26))
	_reserve.position = Vector2(18.0 + _ammo.get_minimum_size().x, 44.0 - _reserve.get_theme_font("font").get_ascent(14))


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""
			if _toast_panel:
				_toast_panel.visible = false
			if not _waiting_toasts.is_empty():
				_show_toast(_waiting_toasts.pop_front())
	_hurt_left = maxf(0.0, _hurt_left - delta * 1.6)
	var low := clampf(1.0 - _hp_bar.value / maxf(1.0, _hp_bar.max_value * 0.35), 0.0, 1.0)
	var glow := maxf(_hurt_left, low * (0.45 + 0.15 * sin(Time.get_ticks_msec() * 0.005)))
	_hurt.visible = glow > 0.01
	if _hurt.visible:
		(_hurt.material as ShaderMaterial).set_shader_parameter("strength", glow)
	_quiet_for += delta
	if _hp_bar.value < _hp_bar.max_value - 0.5 or _shield_bar.visible and _shield_bar.value < _shield_bar.max_value - 0.5:
		stir()
	elif _quiet_for > REST_AFTER:
		calm = move_toward(calm, REST, delta * 0.6)
	seen = move_toward(seen, 0.0 if not _gather_overlay and covered(get_parent()) else 1.0, delta * 6.0)
	_vitals.modulate.a = seen * calm
	for part: Control in [_status, _hotbar, _ammo_row, _prompt_box, _crosshair]:
		part.modulate.a = seen


func _refresh(hp: float, max_hp: float, level: int, xp: int, need: int, equip_name: String, ammo: int, mag: int, reserve := -1) -> void:
	if absf(hp - _hp_seen) > 0.01 or max_hp != _hp_bar.max_value:
		stir()
	_hp_bar.max_value = maxf(1.0, max_hp)
	_hp_bar.value = clampf(hp, 0.0, max_hp)
	_hp_label.text = "%d / %d" % [ceili(hp), int(max_hp)]
	if hp < _hp_seen - 0.5:
		_hurt_left = 0.8
	_hp_seen = hp
	var part := hp / maxf(1.0, max_hp)
	var color := UiTheme.DANGER if part < 0.35 else (UiTheme.ACCENT if part < 0.65 else HEALTHY)
	if color != _hp_color:
		_hp_color = color
		UiTheme.apply_bar(_hp_bar, color)
	_level_label.text = "Level %d" % level
	var shown_xp := xp
	var shown_need := need
	if GameData:
		shown_xp = GameData.xp_into_level(level, xp)
		shown_need = GameData.xp_need_for_level(level)
	_xp_bar.max_value = maxf(1.0, float(shown_need))
	_xp_bar.value = clampf(float(shown_xp), 0.0, float(shown_need))
	if mag > 0:
		if _ammo.text != str(ammo):
			stir()
		_ammo.text = str(ammo)
		_weapon.text = equip_name
		_ammo.add_theme_color_override("font_color", UiTheme.DANGER if ammo == 0 else (UiTheme.ACCENT if ammo * 4 <= mag else UiTheme.TEXT))
		_reserve.visible = reserve >= 0
		if reserve >= 0:
			_reserve.text = str(reserve)
			_reserve.add_theme_color_override("font_color", UiTheme.DANGER if reserve == 0 else UiTheme.MUTED)
		_lay_ammo()
	_has_gun = mag > 0
	_ammo_row.visible = _has_gun and not _gather_overlay and _hotbar.visible


func apply(stats: Dictionary) -> void:
	_refresh(
		float(stats.get("hp", 100)),
		float(stats.get("max_hp", 100)),
		int(stats.get("level", 1)),
		int(stats.get("xp", 0)),
		int(stats.get("xp_need", 100)),
		str(stats.get("equip", "")),
		int(stats.get("ammo", 0)),
		int(stats.get("mag", 0)),
		int(stats.get("reserve", -1))
	)
	if stats.has("hotbar"):
		set_hotbar(stats.get("hotbar", []), str(stats.get("equipped_uid", "")))


func set_hotbar(slots: Array, equipped_uid: String = "") -> void:
	for i in _slots.size():
		var entry: Dictionary = slots[i] if i < slots.size() and slots[i] is Dictionary else {}
		var uid := str(entry.get("uid", ""))
		var def_id := str(entry.get("def_id", ""))
		var quantity := int(entry.get("quantity", 0))
		var selected := not uid.is_empty() and uid == equipped_uid
		_slots[i].add_theme_stylebox_override("panel", _slot_look(selected))
		_slot_keys[i].add_theme_color_override("font_color", UiTheme.ACCENT if selected else UiTheme.MUTED)
		_slot_icons[i].texture = null
		_slot_qty[i].text = ""
		if def_id.is_empty():
			continue
		var def: ItemDef = Items.catalog().get_def(def_id)
		var icons := get_node_or_null("/root/IconRegistry")
		if icons != null and def != null and icons.has_method("texture_for_item"):
			_lay_icon(_slot_icons[i], ItemIconRenderer.display_texture(icons.texture_for_item(def)))
		if quantity > 1:
			_slot_qty[i].text = str(quantity)
		_slots[i].tooltip_text = def.display_name if def else def_id


func set_prompt(text: String, shown: bool) -> void:
	if _prompt == null:
		return
	if _prompt.text != text:
		_prompt.text = text
		_lay_prompt(text)
	# The use key changes the kind of piece while building, so what it does otherwise is not offered.
	_prompt_box.visible = shown and not text.is_empty() and not (_building and text.begins_with("["))


## "[{interact}] Open    [{pickup_object}] Pick up" becomes keys with words. Any other text stays as it is.
func _lay_prompt(text: String) -> void:
	for child in _prompt_row.get_children():
		if child != _prompt:
			child.free()
	var pairs: Array[RegExMatch] = []
	if text.begins_with("["):
		pairs = _key_words.search_all(text)
	_prompt.visible = pairs.is_empty()
	for i in pairs.size():
		var cap := UiTheme.key_cap(_prompt_row, pairs[i].get_string(1), 13)
		cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var word := Label.new()
		word.text = pairs[i].get_string(2).strip_edges()
		UiTheme.apply_label(word, 14)
		_prompt_row.add_child(word)
		if i < pairs.size() - 1:
			word.custom_minimum_size.x = word.get_minimum_size().x + 10.0


## The number keys choose what to build while building, so the hotbar gives way.
func set_hotbar_shown(shown: bool) -> void:
	_hotbar.visible = shown and not _gather_overlay
	# While building, health stays in sight above the strip.
	_vitals.visible = not _gather_overlay
	if _building == shown:
		_building = not shown
		_place()
	if not shown:
		_ammo_row.visible = false
	else:
		_ammo_row.visible = not _gather_overlay and not _ammo.text.is_empty() and _has_gun


func set_crosshair(shown: bool) -> void:
	if _crosshair:
		_crosshair.visible = shown


## Short messages wait for each other, so that a reward is not hidden by the next line.
func toast(message: String) -> void:
	if message.is_empty() or message == _toast.text or _waiting_toasts.has(message):
		return
	if _toast_time > 0.0 and _toast_panel.visible:
		if _waiting_toasts.size() < 4:
			_waiting_toasts.append(message)
		_toast_time = minf(_toast_time, 1.1)
		return
	_show_toast(message)


func _show_toast(message: String) -> void:
	_toast.text = message
	_toast_time = 2.2 + message.length() * 0.02
	if _toast_panel:
		_toast_panel.visible = not message.is_empty()


func set_gather_overlay(overlay: bool) -> void:
	_gather_overlay = overlay
	layer = 21 if overlay else 15
	if _harvest_box:
		if overlay:
			_harvest_box.anchor_left = 0.0
			_harvest_box.anchor_right = 0.0
			_harvest_box.offset_left = 24
			_harvest_box.offset_right = 304
		else:
			_harvest_box.anchor_left = 0.5
			_harvest_box.anchor_right = 0.5
			_harvest_box.offset_left = -140
			_harvest_box.offset_right = 140
	if _status:
		_status.visible = not overlay
	if _hotbar:
		_hotbar.visible = not overlay
	if _prompt_box and overlay:
		_prompt_box.visible = false
	if _toast_panel and overlay:
		_toast_panel.visible = false
	if _vitals:
		_vitals.visible = not overlay
	if _ammo_row and overlay:
		_ammo_row.visible = false


func set_harvest_progress(progress: float, active: bool) -> void:
	if _harvest_box == null:
		return
	_harvest_box.visible = active
	if not active:
		return
	_harvest_bar.value = clampf(progress, 0.0, 1.0)
	_harvest_label.text = "HARVESTING  %d%%" % int(round(clampf(progress, 0.0, 1.0) * 100.0))
