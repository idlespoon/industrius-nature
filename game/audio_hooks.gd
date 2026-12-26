extends Node

## Thin facade used by gameplay code. Routes to AudioManager for real playback.

const Water = preload("res://game/water.gd")

signal played(event_id: String, at: Vector3)

var enabled := true


func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		get_tree().node_added.connect(_wire_button)


## Every button in the game clicks, without each panel having to ask for it.
func _wire_button(node: Node) -> void:
	var button := node as BaseButton
	if button == null or button.pressed.is_connected(_on_button_pressed):
		return
	button.pressed.connect(_on_button_pressed)
	button.mouse_entered.connect(_on_button_hover.bind(button))


func _on_button_pressed() -> void:
	play_ui("ui_click")


func _on_button_hover(button: BaseButton) -> void:
	if not button.disabled and button.is_visible_in_tree():
		play_ui("ui_hover")


func play(event_id: String, at: Vector3 = Vector3.ZERO) -> void:
	if not enabled:
		return
	played.emit(event_id, at)
	if has_node("/root/AudioManager"):
		AudioManager.play_event(event_id, at)


func play_ui(event_id: String) -> void:
	play(event_id, Vector3.ZERO)


## A foot comes down on this ground. Force goes from 0 to 1. See game/footsteps.gd.
func play_step(side: int, at: Vector3, ground: Object, force: float, lands: bool = false) -> void:
	if enabled and has_node("/root/AudioManager"):
		AudioManager.play_step(ground, side, at, force, Water.depth(get_tree(), at) > 0.04, lands)


func play_voice(who: String, kind: String, at: Vector3, quieter: float = 0.0) -> void:
	if enabled and has_node("/root/AudioManager"):
		AudioManager.play_voice(who, kind, at, quieter)
