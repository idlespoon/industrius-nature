extends Node

## Configurable audio hooks without shipping unapproved assets.

signal played(event_id: String, at: Vector3)

var enabled := true


func play(event_id: String, at: Vector3 = Vector3.ZERO) -> void:
	if not enabled:
		return
	played.emit(event_id, at)
	# Placeholder: print only in verbose/debug. No invented audio files.
	if OS.is_debug_build() and DisplayServer.get_name() != "headless":
		pass


func play_ui(event_id: String) -> void:
	play(event_id, Vector3.ZERO)
