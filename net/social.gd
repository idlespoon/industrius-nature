extends Node

## In-game chat and push-to-talk voice relay.

signal chat_received(peer_id: int, text: String)

var _capture: AudioEffectCapture
var _mic: AudioStreamPlayer
var _talking := false
var _voices := {}


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ensure_record_bus()
	Session.left_game.connect(_on_left_game)


func _process(_delta: float) -> void:
	if not _talking or _capture == null:
		return
	var available := _capture.get_frames_available()
	if available < 256:
		return
	var frames := _capture.get_buffer(mini(available, 1024))
	if frames.is_empty():
		return
	var packed := PackedByteArray()
	packed.resize(frames.size() * 2)
	for i in frames.size():
		var sample := int(clampf(frames[i].x, -1.0, 1.0) * 32767.0)
		packed.encode_s16(i * 2, sample)
	submit_voice.rpc_id(1, packed)


func send_chat(text: String) -> void:
	var cleaned := text.strip_edges()
	if cleaned.is_empty():
		return
	if cleaned.length() > 180:
		cleaned = cleaned.substr(0, 180)
	var peer := multiplayer.multiplayer_peer
	if peer == null or peer is OfflineMultiplayerPeer or multiplayer.is_server():
		_deliver_chat(multiplayer.get_unique_id(), cleaned)
		return
	submit_chat.rpc_id(1, cleaned)


func set_talking(active: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if active == _talking:
		return
	_talking = active
	if active:
		_start_mic()
	else:
		_stop_mic()


@rpc("any_peer", "reliable", "call_remote")
func submit_chat(text: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1:
		return
	var cleaned := text.strip_edges()
	if cleaned.is_empty():
		return
	if cleaned.length() > 180:
		cleaned = cleaned.substr(0, 180)
	relay_chat.rpc(sender, cleaned)
	_deliver_chat(sender, cleaned)


@rpc("authority", "reliable", "call_remote")
func relay_chat(peer_id: int, text: String) -> void:
	_deliver_chat(peer_id, text)


@rpc("any_peer", "unreliable", "call_remote")
func submit_voice(packet: PackedByteArray) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or packet.size() < 2 or packet.size() > 4096:
		return
	relay_voice.rpc(sender, packet)


@rpc("authority", "unreliable", "call_remote")
func relay_voice(peer_id: int, packet: PackedByteArray) -> void:
	if peer_id == multiplayer.get_unique_id():
		return
	_play_voice(peer_id, packet)


func _deliver_chat(peer_id: int, text: String) -> void:
	chat_received.emit(peer_id, text)


func _ensure_record_bus() -> void:
	if AudioServer.get_bus_index("Record") >= 0:
		return
	AudioServer.add_bus()
	var idx := AudioServer.bus_count - 1
	AudioServer.set_bus_name(idx, "Record")
	AudioServer.set_bus_mute(idx, true)
	var capture := AudioEffectCapture.new()
	AudioServer.add_bus_effect(idx, capture)
	_capture = capture


func _start_mic() -> void:
	_ensure_record_bus()
	if _mic == null:
		_mic = AudioStreamPlayer.new()
		_mic.name = "MicCapture"
		_mic.stream = AudioStreamMicrophone.new()
		_mic.bus = "Record"
		add_child(_mic)
	if not _mic.playing:
		_mic.play()
	if _capture:
		_capture.clear_buffer()


func _on_left_game() -> void:
	_stop_mic()
	_voices.clear()


func _stop_mic() -> void:
	if _mic and _mic.playing:
		_mic.stop()


func _play_voice(peer_id: int, packet: PackedByteArray) -> void:
	var speaker := _voice_player(peer_id)
	if speaker == null:
		return
	var playback := speaker.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var frames := packet.size() / 2
	for i in frames:
		if not playback.can_push_buffer(1):
			break
		var sample := float(packet.decode_s16(i * 2)) / 32767.0
		playback.push_frame(Vector2(sample, sample))


func _voice_player(peer_id: int) -> AudioStreamPlayer3D:
	if _voices.has(peer_id) and is_instance_valid(_voices[peer_id]):
		return _voices[peer_id]
	var host: Node3D = null
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			host = node as Node3D
			break
	if host == null:
		return null
	var speaker := AudioStreamPlayer3D.new()
	speaker.name = "Voice_%d" % peer_id
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 16000.0
	generator.buffer_length = 0.2
	speaker.stream = generator
	speaker.max_distance = 28.0
	host.add_child(speaker)
	speaker.play()
	_voices[peer_id] = speaker
	return speaker
