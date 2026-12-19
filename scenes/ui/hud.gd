extends CanvasLayer

var _hp: Label
var _xp: Label
var _equip: Label
var _ammo: Label
var _toast: Label
var _toast_time := 0.0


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
	_refresh(100, 100, 1, 0, 100, "", 0, 0)


func _process(delta: float) -> void:
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.text = ""


func _refresh(hp: float, max_hp: float, level: int, xp: int, need: int, equip_name: String, ammo: int, mag: int) -> void:
	_hp.text = "HP %d / %d" % [int(hp), int(max_hp)]
	_xp.text = "Lv %d   XP %d / %d" % [level, xp, need]
	_equip.text = "Equipped: %s   [1 blade  2 gun  3 axe  4 pick]" % (equip_name if not equip_name.is_empty() else "none")
	if mag > 0:
		_ammo.text = "Ammo %d / %d   (R reload · LMB fire)" % [ammo, mag]
		_ammo.visible = true
	else:
		_ammo.text = "LMB attack · 1-5 equip · R reload"
		_ammo.visible = true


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
