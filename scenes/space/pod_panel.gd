extends "res://scenes/space/service_panel.gd"

## The list of a pod terminal, shown when there is more than one ship to go to.

const RANKS := ["Your ship", "Friends", "Open to visitors"]


func open(state_now: Dictionary, _more := {}) -> void:
	state = state_now
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	view.play("computerNoise_000", -16.0)
	_refresh()


func _refresh() -> void:
	_title.text = "PODS TO ORBIT" + ("   " + str(state.place).to_upper() if not str(state.place).is_empty() else "")
	_money.text = ""
	_said.text = "Pods leave one after another. There is always one for you."
	for child in _tabs.get_children() + _list.get_children():
		child.free()
	var rank := -1
	for one: Dictionary in state.ships:
		if int(one.rank) != rank:
			rank = int(one.rank)
			_text(_list, RANKS[rank], 14, GOLD)
		var row := _row(str(one.name), "%s.  %s" % [Galaxy.HULLS.get(str(one.hull), Galaxy.HULLS.wayfarer).name, one.where], GREEN if rank == 0 else Color(0.88, 0.96, 1.0))
		_button(row, "Ride up", func() -> void:
			close()
			Fleet.pods.request_ride.rpc_id(1, int(one.slot)))
