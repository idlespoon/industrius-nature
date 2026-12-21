extends CanvasLayer

var _hp: Label
var _xp: Label
var _equip: Label
var _ammo: Label
var _toast: Label
var _toast_time := 0.0
var _harvest_box: VBoxContainer
var _harvest_label: Label
var _harvest_bar: ProgressBar


func _ready() -> void:
	layer = 15
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	box.position = Vector2(12, 128)
	add_child(box)
	_hp = Label.new()
	box.add_child(_hp)
	_xp = Label.new()
	box.add_child(_xp)
	_equip = Label.new()
	box.add_child(_equip)
	_ammo = Label.new()
	box.add_child(_ammo)
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_toast.position = Vector2(12, 230)
	add_child(_toast)
	_harvest_box = VBoxContainer.new()
	_harvest_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_harvest_box.anchor_left = 0.5
	_harvest_box.anchor_right = 0.5
	_harvest_box.anchor_top = 1.0
	_harvest_box.anchor_bottom = 1.0
	_harvest_box.offset_left = -140
	_harvest_box.offset_right = 140
	_harvest_box.offset_top = -78
	_harvest_box.offset_bottom = -28
	_harvest_box.visible = false
	add_child(_harvest_box)
	_harvest_label = Label.new()
	_harvest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_harvest_label.text = "Harvesting"
	_harvest_box.add_child(_harvest_label)
	_harvest_bar = ProgressBar.new()
	_harvest_bar.min_value = 0.0
	_harvest_bar.max_value = 1.0
	_harvest_bar.show_percentage = false
	_harvest_bar.custom_minimum_size = Vector2(280, 16)
	_harvest_box.add_child(_harvest_bar)
	_refresh(100, 100, 1, 0, 100, "", 0, 0)


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""


func _refresh(hp: float, max_hp: float, level: int, xp: int, need: int, equip_name: String, ammo: int, mag: int) -> void:
	_hp.text = "HP %d / %d" % [int(hp), int(max_hp)]
	_xp.text = "Lv %d   XP %d / %d" % [level, xp, need]
	_equip.text = "Equipped: %s" % (equip_name if not equip_name.is_empty() else "none")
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


func toast(message: String) -> void:
	_toast.text = message
	_toast_time = 2.2


func set_harvest_progress(progress: float, active: bool) -> void:
	if _harvest_box == null:
		return
	_harvest_box.visible = active
	if not active:
		return
	_harvest_bar.value = clampf(progress, 0.0, 1.0)
	_harvest_label.text = "Harvesting  %d%%" % int(round(clampf(progress, 0.0, 1.0) * 100.0))
