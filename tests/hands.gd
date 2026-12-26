extends Node

## Flies a ship for a test that has no window: the same stick, throttle and trigger that the space view sends.

var _stick := Vector2.ZERO
var _throttle := 0.0
var chase := false
var _left := 0.0


func _process(delta: float) -> void:
	var fleet: Node = get_tree().root.get_node("Fleet")
	var data: Dictionary = fleet.ships.get(slot, {}) if fleet.ships is Dictionary else {}
	if data.is_empty() or str(data.mode) != "flying" or int(data.pilot) != multiplayer.get_unique_id():
		return
	_stick = _stick.move_toward(Vector2.ZERO, delta * 0.35)
	_left -= delta
	if _left <= 0.0:
		_left = 0.033
		fleet.pilot_input.rpc_id(1, Vector3(-_stick.y, -_stick.x, 0.0), _throttle, false, Input.is_action_pressed("attack"))


var slot := 0


func order(what: String, target := "") -> void:
	get_tree().root.get_node("Fleet").request_flight.rpc_id(1, what, target)
