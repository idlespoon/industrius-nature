extends CanvasLayer

const UiTheme = preload("res://scenes/ui/ui_theme.gd")
const Crosshair = preload("res://scenes/ui/crosshair.gd")
const ItemIconRenderer = preload("res://scenes/ui/item_icon_renderer.gd")

var _status: PanelContainer
var _hp_bar: ProgressBar
var _hp_label: Label
var _xp_bar: ProgressBar
var _level_label: Label
var _ammo: Label
var _toast_panel: PanelContainer
var _toast: Label
var _toast_time := 0.0
var _prompt: Label
var _harvest_box: VBoxContainer
var _harvest_label: Label
var _harvest_bar: ProgressBar
var _hotbar: HBoxContainer
var _slots: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_keys: Array[Label] = []
var _slot_qty: Array[Label] = []
var _gather_overlay := false
var _crosshair: Control


func _ready() -> void:
	layer = 15
	_crosshair = Crosshair.new()
	_crosshair.visible = false
	add_child(_crosshair)
	_status = PanelContainer.new()
	_status.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_status.position = Vector2(12, 12)
	_status.custom_minimum_size = Vector2(240, 0)
	_status.add_theme_stylebox_override("panel", UiTheme.glass_panel_style(0.52))
	add_child(_status)
	var status_box := VBoxContainer.new()
	status_box.add_theme_constant_override("separation", 4)
	_status.add_child(status_box)
	_level_label = Label.new()
	UiTheme.apply_label(_level_label, 13, UiTheme.ACCENT)
	status_box.add_child(_level_label)
	_hp_label = Label.new()
	UiTheme.apply_label(_hp_label, 12)
	status_box.add_child(_hp_label)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(220, 14)
	_hp_bar.max_value = 100
	UiTheme.apply_bar(_hp_bar, UiTheme.DANGER)
	status_box.add_child(_hp_bar)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(220, 10)
	_xp_bar.max_value = 100
	UiTheme.apply_bar(_xp_bar, UiTheme.CYAN)
	status_box.add_child(_xp_bar)
	_ammo = Label.new()
	UiTheme.apply_label(_ammo, 12, UiTheme.MUTED)
	status_box.add_child(_ammo)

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

	_prompt = Label.new()
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -180
	_prompt.offset_right = 180
	_prompt.offset_top = -148
	_prompt.offset_bottom = -124
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.visible = false
	UiTheme.apply_label(_prompt, 14, UiTheme.TEXT)
	add_child(_prompt)

	_hotbar = HBoxContainer.new()
	_hotbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar.anchor_left = 0.5
	_hotbar.anchor_right = 0.5
	_hotbar.anchor_top = 1.0
	_hotbar.anchor_bottom = 1.0
	_hotbar.offset_left = -170
	_hotbar.offset_right = 170
	_hotbar.offset_top = -116
	_hotbar.offset_bottom = -16
	_hotbar.alignment = BoxContainer.ALIGNMENT_CENTER
	_hotbar.add_theme_constant_override("separation", 6)
	add_child(_hotbar)
	for i in 5:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(60, 72)
		slot.add_theme_stylebox_override("panel", UiTheme.slot_style(false))
		_hotbar.add_child(slot)
		var box := VBoxContainer.new()
		slot.add_child(box)
		var key := Label.new()
		key.text = str(i + 1)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_label(key, 11, UiTheme.MUTED)
		box.add_child(key)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(40, 40)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(icon)
		var qty := Label.new()
		qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_label(qty, 10, UiTheme.TEXT)
		box.add_child(qty)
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
	_harvest_box.offset_top = -188
	_harvest_box.offset_bottom = -152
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
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var compact := view.x < 1100.0 or view.y < 640.0
	var slot_w := 52.0 if compact else 60.0
	var slot_h := 64.0 if compact else 72.0
	var bar_w := 180.0 if compact else 220.0
	if _status:
		_status.custom_minimum_size = Vector2(bar_w + 20.0, 0)
	if _hp_bar:
		_hp_bar.custom_minimum_size = Vector2(bar_w, 14)
	if _xp_bar:
		_xp_bar.custom_minimum_size = Vector2(bar_w, 10)
	for slot in _slots:
		slot.custom_minimum_size = Vector2(slot_w, slot_h)
	if _hotbar:
		var half := (slot_w * 5.0 + 24.0) * 0.5
		_hotbar.offset_left = -half
		_hotbar.offset_right = half
		_hotbar.offset_top = -(slot_h + 44.0)
		_hotbar.offset_bottom = -12.0
	if _prompt:
		_prompt.offset_top = -148.0 if not compact else -136.0
		_prompt.offset_bottom = -124.0 if not compact else -114.0


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""
			if _toast_panel:
				_toast_panel.visible = false


func _refresh(hp: float, max_hp: float, level: int, xp: int, need: int, _equip_name: String, ammo: int, mag: int) -> void:
	_hp_bar.max_value = maxf(1.0, max_hp)
	_hp_bar.value = clampf(hp, 0.0, max_hp)
	_hp_label.text = "Health %d / %d" % [int(hp), int(max_hp)]
	_level_label.text = "Level %d" % level
	var shown_xp := xp
	var shown_need := need
	if GameData:
		shown_xp = GameData.xp_into_level(level, xp)
		shown_need = GameData.xp_need_for_level(level)
	_xp_bar.max_value = maxf(1.0, float(shown_need))
	_xp_bar.value = clampf(float(shown_xp), 0.0, float(shown_need))
	if mag > 0:
		_ammo.text = "Ammo %d / %d" % [ammo, mag]
		_ammo.visible = true
	else:
		_ammo.text = ""
		_ammo.visible = false


func apply(stats: Dictionary) -> void:
	_refresh(
		float(stats.get("hp", 100)),
		float(stats.get("max_hp", 100)),
		int(stats.get("level", 1)),
		int(stats.get("xp", 0)),
		int(stats.get("xp_need", 100)),
		str(stats.get("equip", "")),
		int(stats.get("ammo", 0)),
		int(stats.get("mag", 0))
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
		_slots[i].add_theme_stylebox_override("panel", UiTheme.slot_style(selected))
		_slot_keys[i].add_theme_color_override("font_color", UiTheme.ACCENT if selected else UiTheme.MUTED)
		_slot_icons[i].texture = null
		_slot_qty[i].text = ""
		if def_id.is_empty():
			continue
		var def: ItemDef = Items.catalog().get_def(def_id)
		var icons := get_node_or_null("/root/IconRegistry")
		if icons != null and def != null and icons.has_method("texture_for_item"):
			_slot_icons[i].texture = ItemIconRenderer.display_texture(icons.texture_for_item(def))
		if quantity > 1:
			_slot_qty[i].text = "x%d" % quantity
		_slots[i].tooltip_text = def.display_name if def else def_id


func set_prompt(text: String, shown: bool) -> void:
	if _prompt == null:
		return
	_prompt.text = text
	_prompt.visible = shown and not text.is_empty()


func set_crosshair(shown: bool) -> void:
	if _crosshair:
		_crosshair.visible = shown


func toast(message: String) -> void:
	_toast.text = message
	_toast_time = 2.2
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
	if _prompt and overlay:
		_prompt.visible = false
	if _toast_panel and overlay:
		_toast_panel.visible = false
	if _ammo and overlay:
		_ammo.visible = false


func set_harvest_progress(progress: float, active: bool) -> void:
	if _harvest_box == null:
		return
	_harvest_box.visible = active
	if not active:
		return
	_harvest_bar.value = clampf(progress, 0.0, 1.0)
	_harvest_label.text = "Harvesting  %d%%" % int(round(clampf(progress, 0.0, 1.0) * 100.0))
