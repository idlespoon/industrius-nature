extends Node

## Thin facade used by gameplay code. Routes to AudioManager for real playback.

signal played(event_id: String, at: Vector3)

var enabled := true


func play(event_id: String, at: Vector3 = Vector3.ZERO) -> void:
	if not enabled:
		return
	played.emit(event_id, at)
	if has_node("/root/AudioManager"):
		AudioManager.play_event(event_id, at)


func play_ui(event_id: String) -> void:
	play(event_id, Vector3.ZERO)


func play_footstep(running: bool = false, at: Vector3 = Vector3.ZERO) -> void:
	if not enabled:
		return
	if has_node("/root/AudioManager"):
		AudioManager.play_footstep(running, at)
