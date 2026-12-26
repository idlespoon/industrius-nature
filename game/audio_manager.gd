extends Node

## Foundational audio playback with spatial SFX (Build 0.0.4b).
## UI/music stay 2D; world events use AudioStreamPlayer3D pools.

const Footsteps = preload("res://game/footsteps.gd")
const MANIFEST_PATH := "res://assets/audio/audio_manifest.json"
const PRIVATE_MANIFEST_PATH := "res://assets/audio_private/audio_manifest_private.json"
const SCENE_MUSIC := "res://assets/scifi_runtime/music/%s.mp3"
## The sci-fi tracks are mastered 20 to 30 dB quieter than the valley ones, each by a different amount.
## These bring them to about the same loudness without clipping.
const SCENE_MUSIC_DB := {"Title": 19.0, "Airy": 22.0, "Pulse": 12.0, "Sector": 20.0, "Transmission": 15.0, "Urgent": 23.0, "Victory": 15.0}
const VALLEY_MUSIC_DB := -4.0
const SFX_POOL_SIZE := 10
const SPATIAL_POOL_SIZE := 32
const SPATIAL_MAX_DISTANCE := 42.0
const SPATIAL_UNIT_SIZE := 8.0

## Public defaults: verified CC0 only (build 0.0.4c redistribution policy).
## Optional private overlay (gitignored Sonniss/VD library) may replace some events when present.
const EVENT_BINDINGS := {
	"ui_click": "ui_click1",
	"ui_hover": "ui_rollover1",
	"ui_open": "ui_switch1",
	"ui_close": "ui_cancel",
	"ui_confirm": "ui_click5",
	"ui_error": "ui_switch10",
	"inventory_open": "ui_switch2",
	"inventory_close": "ui_cancel",
	"item_pickup": "ui_item",
	"level_up": "ui_switch20",
	"interact": "ui_click3",
	"footstep": "player_fantozzi_sandl1",
	"footstep_stone": "player_fantozzi_stonel1",
	"weapon_attack": "combat_punch",
	"chop": "action_chop_1",
	"mine": "action_mine_1",
	"shot_pistol": "action_shot_pistol",
	"shot_rifle": "action_shot_rifle",
	"shot_shotgun": "action_shot_shotgun",
	"shot_bow": "action_shot_bow",
	"dry_fire": "action_dry_fire",
	"weapon_melee": "combat_baseballbat",
	"weapon_hit": "ind_hammer_on_metal",
	"player_hurt": "combat_hurt",
	"player_die": "combat_explosion",
	"harvest": "ind_hammer_on_metal",
	"reload": "ui_switch5",
	"equip": "ui_switch8",
	"trade_open": "ui_switch3",
	"door": "player_door",
	"music_morning": "music_post_apocalyptic_morning_bpm80",
	"music_afternoon": "music_post_apocalyptic_afternoon_bpm85",
	"music_night": "music_post_apocalyptic_night_bpm80",
	"ambience_factory": "ind_conveyor_belt_loop",
	"ambience_hum": "ind_air_compressor_running",
	# fire/wind: no verified PUBLIC_OK beds; private overlay supplies these when present
	"vehicle_horn": "ind_factory_alarm",
	"industrial_hit": "ind_hammer_on_metal",
}

## Repeated actions pick one of these at random.
const EVENT_VARIANTS := {
	"chop": ["action_chop_1", "action_chop_2", "action_chop_3"],
	"mine": ["action_mine_1", "action_mine_2", "action_mine_3"],
}

## Loud events carry further than SPATIAL_MAX_DISTANCE. Value is [max distance, extra dB].
const LOUD_EVENTS := {
	"shot_pistol": [120.0, 3.0],
	"shot_rifle": [180.0, 5.0],
	"shot_shotgun": [160.0, 5.0],
	"chop": [60.0, 2.0],
	"mine": [60.0, 2.0],
}

## Used only when assets/audio_private is present locally (not shipped in public git).
const PRIVATE_EVENT_OVERLAY := {
	"weapon_melee": "priv_metlfric_swing_scrape_swift_melee_weapon_swing_with_a_long_blade_14_ddum",
	"weapon_hit": "priv_metlimpt_metal_swing_hit_weapon_swing_to_metallic_body_impact_and_resona",
	"harvest": "priv_metal_beam_hit_01",
	"industrial_hit": "priv_metal_beam_hit_01",
	"ambience_factory": "priv_factory_floor_loop_01",
	"ambience_hum": "priv_transformer_hum_loop_01",
	"ambience_fire": "priv_fireburn_loop_elements_fire_crackling_crunchy_flame_burn_03_esm_snls",
	"ambience_wind": "priv_windint_loop_weather_wind_whipping_constricted_flow_turbulent_01_esm_snl",
	"vehicle_horn": "priv_forklift_horn_01",
}

## The recordings differ by up to 45 dB. This brings each to the loudness its event should have: measured with
## ffmpeg volumedetect, 0 leaves a file alone. Seven of them were so quiet that nobody could hear them.
const TRIM_DB := {
	"ui_click1": -7.0,
	"ui_rollover1": -17.0,
	"ui_switch1": -8.0,
	"ui_switch2": -8.0,
	"ui_switch3": -8.0,
	"ui_switch5": -4.0,
	"ui_click3": -5.0,
	"ui_click5": -7.0,
	"ui_switch10": -5.0,
	"ui_cancel": 25.0,
	"ui_item": 27.0,
	"combat_punch": 30.0,
	"combat_baseballbat": 30.0,
	"combat_hurt": 28.0,
	"combat_explosion": 33.0,
	"player_door": 28.0,
	"action_shot_pistol": -5.0,
	"action_shot_rifle": -5.0,
	"action_shot_shotgun": -4.0,
	"ind_hammer_on_metal": -5.0,
}

## Events that should play in world space when a position is provided.
const SPATIAL_EVENTS := {
	"footstep": true,
	"footstep_stone": true,
	"weapon_attack": true,
	"chop": true,
	"mine": true,
	"shot_pistol": true,
	"shot_rifle": true,
	"shot_shotgun": true,
	"shot_bow": true,
	"dry_fire": true,
	"reload": true,
	"weapon_melee": true,
	"weapon_hit": true,
	"player_hurt": true,
	"player_die": true,
	"harvest": true,
	"item_pickup": true,
	"door": true,
	"interact": true,
	"industrial_hit": true,
	"vehicle_horn": true,
}

var enabled := true
var music_enabled := true
var ambience_enabled := true
var spatial_enabled := true
var sfx_volume_db := -6.0
var music_volume_db := -14.0
var ambience_volume_db := -18.0
var spatial_volume_db := -4.0

var _by_id: Dictionary = {}
var _streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index := 0
var _spatial_players: Array[AudioStreamPlayer3D] = []
var _spatial_index := 0
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _spatial_root: Node3D
var _world_emitters: Array[AudioStreamPlayer3D] = []
var _music_track := ""
## Track asked for by the place the player is in. Empty means the valley's own rotation.
var _scene_track := ""
var _fade_tween: Tween
var _started := false


func _ready() -> void:
	_load_manifest()
	_build_players()
	var session := get_node_or_null("/root/Session")
	if session != null:
		apply_volumes(float(session.get("sfx_volume")), float(session.get("music_volume")), float(session.get("ambience_volume")))
		session.left_game.connect(leave_world)
	if _can_audibly_play():
		call_deferred("_start_world_audio")


func apply_volumes(sfx: float, music: float, ambience: float) -> void:
	sfx_volume_db = linear_to_db(clampf(sfx, 0.0001, 1.0)) if sfx > 0.0 else -80.0
	music_volume_db = linear_to_db(clampf(music, 0.0001, 1.0)) if music > 0.0 else -80.0
	ambience_volume_db = linear_to_db(clampf(ambience, 0.0001, 1.0)) if ambience > 0.0 else -80.0
	spatial_volume_db = sfx_volume_db
	if _music:
		if _fade_tween != null:
			_fade_tween.kill()
		_music.volume_db = _music_level()
	if _ambience:
		_ambience.volume_db = ambience_volume_db


func play_event(event_id: String, at: Vector3 = Vector3.ZERO) -> void:
	if not enabled:
		return
	if multiplayer.multiplayer_peer != null and multiplayer.is_server() and _is_dedicated():
		_play_event_rpc.rpc(event_id, at)
		return
	_play_event_local(event_id, at)


func play_ui(event_id: String) -> void:
	play_event(event_id, Vector3.ZERO)


## One foot comes down. Force goes from 0 for a careful step to 1 for a sprint or a landing.
func play_step(ground: Object, side: int, at: Vector3, force: float, wet: bool = false, lands: bool = false) -> void:
	if not _can_audibly_play():
		return
	var surface := "water" if wet else Footsteps.surface_of(ground, at)
	for one: Array in Footsteps.sounds(surface, side, "land" if lands else ("run" if force > 0.42 else "walk")):
		var player := _play_spatial_id(str(one[0]), at, sfx_volume_db + float(one[2]) + lerpf(-13.0, 0.0, sqrt(clampf(force, 0.0, 1.0))), 22.0)
		if player != null:
			player.pitch_scale = float(one[1]) * randf_range(0.95, 1.05)


## Breath, effort, a jump or a landing, from one of four people. Which one stays the same for each character.
func play_voice(who: String, kind: String, at: Vector3, quieter: float = 0.0) -> void:
	if not _can_audibly_play():
		return
	var file := Footsteps.pick("res://assets/scifi_runtime/voices/" + who, kind)
	if not file.is_empty():
		var player := _play_spatial_id(file, at, sfx_volume_db - 7.0 - quieter, 18.0)
		if player != null:
			player.pitch_scale = randf_range(0.97, 1.03)


## Plays one of the sci-fi tracks in place of the valley music, such as "Title" or "Pulse". An empty name
## goes back to the valley music. Only one track is ever heard, at the player's music volume.
func set_scene_music(track: String) -> void:
	if track == _scene_track or not _can_audibly_play():
		return
	_scene_track = track
	if track.is_empty():
		_music_track = ""
		set_music_period("morning")
		return
	var path := SCENE_MUSIC % track
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	_music_track = path
	_swap_music(stream)


func _music_level() -> float:
	return music_volume_db + float(SCENE_MUSIC_DB.get(_scene_track, VALLEY_MUSIC_DB))


func _swap_music(stream: AudioStream) -> void:
	if _music == null or stream == null:
		return
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_tween = create_tween()
	if _music.playing:
		_fade_tween.tween_property(_music, "volume_db", -60.0, 0.9)
	_fade_tween.tween_callback(func() -> void:
		_music.stream = stream
		_music.volume_db = -40.0
		_music.play())
	_fade_tween.tween_property(_music, "volume_db", _music_level(), 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func set_music_period(period: String) -> void:
	if not _scene_track.is_empty():
		return
	var event := "music_morning"
	match period:
		"afternoon":
			event = "music_afternoon"
		"night":
			event = "music_night"
		_:
			event = "music_morning"
	_play_music_event(event)


## Attach looping ambient beds at world positions (factory floor, campfire, wind, etc.).
func spawn_world_emitter(event_id: String, at: Vector3, volume_db: float = -16.0) -> AudioStreamPlayer3D:
	if not _can_audibly_play() or not spatial_enabled:
		return null
	var asset_id := _resolve_asset_id(event_id)
	var stream := _stream_for(asset_id)
	if stream == null:
		return null
	var emitter := AudioStreamPlayer3D.new()
	emitter.name = "WorldAmb_%s" % event_id
	emitter.stream = stream
	emitter.volume_db = volume_db
	emitter.max_distance = SPATIAL_MAX_DISTANCE * 1.4
	emitter.unit_size = SPATIAL_UNIT_SIZE
	emitter.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	emitter.bus = "Master"
	emitter.autoplay = false
	var host := get_tree().current_scene
	if host == null:
		host = self
	host.add_child(emitter)
	emitter.global_position = at
	emitter.play()
	_world_emitters.append(emitter)
	return emitter


## The world is gone, and with it everything that sounded in it. Music goes on, the menu picks its own.
func leave_world() -> void:
	clear_world_emitters()
	for player in _sfx_players:
		player.stop()
	for player in _spatial_players:
		player.stop()
	if _ambience != null:
		_ambience.stop()


func clear_world_emitters() -> void:
	for emitter in _world_emitters:
		if is_instance_valid(emitter):
			emitter.queue_free()
	_world_emitters.clear()


@rpc("authority", "reliable", "call_local")
func _play_event_rpc(event_id: String, at: Vector3) -> void:
	_play_event_local(event_id, at)


func _resolve_asset_id(event_id: String) -> String:
	if EVENT_VARIANTS.has(event_id):
		return str(EVENT_VARIANTS[event_id].pick_random())
	var public_id := str(EVENT_BINDINGS.get(event_id, event_id))
	if not PRIVATE_EVENT_OVERLAY.has(event_id):
		return public_id
	var private_id := str(PRIVATE_EVENT_OVERLAY[event_id])
	if _stream_for(private_id) != null:
		return private_id
	return public_id


func _play_event_local(event_id: String, at: Vector3) -> void:
	if not _can_audibly_play():
		return
	if event_id.begins_with("music_"):
		_play_music_event(event_id)
		return
	if event_id.begins_with("ambience_") and at == Vector3.ZERO:
		_play_ambience_event(event_id)
		return
	var asset_id := _resolve_asset_id(event_id)
	var use_spatial := spatial_enabled and bool(SPATIAL_EVENTS.get(event_id, false)) and at != Vector3.ZERO
	if use_spatial:
		var reach: Array = LOUD_EVENTS.get(event_id, [SPATIAL_MAX_DISTANCE, 0.0])
		_play_spatial_id(asset_id, at, spatial_volume_db + float(reach[1]), float(reach[0]))
	else:
		_play_id(asset_id, sfx_volume_db)


func _play_music_event(event_id: String) -> void:
	if not music_enabled or not _can_audibly_play():
		return
	var asset_id := _resolve_asset_id(event_id)
	if asset_id == _music_track and _music and _music.playing:
		return
	var stream := _stream_for(asset_id)
	if stream == null or _music == null:
		return
	_swap_music(stream)
	_music_track = asset_id


func _play_ambience_event(event_id: String) -> void:
	if not ambience_enabled or not _can_audibly_play():
		return
	var asset_id := _resolve_asset_id(event_id)
	var stream := _stream_for(asset_id)
	if stream == null or _ambience == null:
		return
	if _ambience.playing and _ambience.stream == stream:
		return
	_ambience.stream = stream
	_ambience.volume_db = ambience_volume_db
	_ambience.play()


func _play_id(asset_id: String, volume_db: float) -> void:
	var stream := _stream_for(asset_id)
	if stream == null:
		return
	var player := _next_sfx()
	if player == null:
		return
	player.stream = stream
	player.volume_db = volume_db + float(TRIM_DB.get(asset_id, 0.0))
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()


func _play_spatial_id(asset_id: String, at: Vector3, volume_db: float, reach: float = SPATIAL_MAX_DISTANCE) -> AudioStreamPlayer3D:
	var stream := _stream_for(asset_id)
	if stream == null:
		return null
	var player := _next_spatial()
	if player == null:
		return null
	var trim := float(TRIM_DB.get(asset_id, 0.0))
	player.stream = stream
	player.volume_db = volume_db + trim
	# Without this a quiet recording could never be raised above the usual limit.
	player.max_db = 3.0 + trim
	player.pitch_scale = randf_range(0.96, 1.04)
	player.global_position = at
	player.max_distance = reach
	player.play()
	return player


func _stream_for(asset_id: String) -> AudioStream:
	if asset_id.is_empty():
		return null
	if _streams.has(asset_id):
		return _streams[asset_id]
	var path := ""
	if _by_id.has(asset_id):
		path = "res://" + str(_by_id[asset_id].get("path", ""))
	elif asset_id.begins_with("assets/") or asset_id.begins_with("res://"):
		path = asset_id if asset_id.begins_with("res://") else ("res://" + asset_id)
	else:
		return null
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStream
	if stream == null:
		return null
	var want_loop := bool(_by_id.get(asset_id, {}).get("looping", false))
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = want_loop
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if want_loop else AudioStreamWAV.LOOP_DISABLED
	_streams[asset_id] = stream
	return stream


func _next_sfx() -> AudioStreamPlayer:
	if _sfx_players.is_empty():
		return null
	var player: AudioStreamPlayer = _sfx_players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _sfx_players.size()
	return player


func _next_spatial() -> AudioStreamPlayer3D:
	if _spatial_players.is_empty():
		return null
	var player: AudioStreamPlayer3D = _spatial_players[_spatial_index]
	_spatial_index = (_spatial_index + 1) % _spatial_players.size()
	return player


func _build_players() -> void:
	# Several shots and a blast at once would otherwise crackle.
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -0.6
	limiter.release = 0.12
	AudioServer.add_bus_effect(0, limiter)
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx_%d" % i
		p.bus = "Master"
		add_child(p)
		_sfx_players.append(p)
	# Fixed world root so spatial players keep absolute positions (camera is the listener).
	_spatial_root = Node3D.new()
	_spatial_root.name = "SpatialRoot"
	add_child(_spatial_root)
	for i in SPATIAL_POOL_SIZE:
		var p3 := AudioStreamPlayer3D.new()
		p3.name = "Spatial_%d" % i
		p3.bus = "Master"
		p3.max_distance = SPATIAL_MAX_DISTANCE
		p3.unit_size = SPATIAL_UNIT_SIZE
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		_spatial_root.add_child(p3)
		_spatial_players.append(p3)
	_music = AudioStreamPlayer.new()
	_music.name = "Music"
	_music.bus = "Master"
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.name = "Ambience"
	_ambience.bus = "Master"
	add_child(_ambience)


func _ingest_manifest_assets(assets: Array) -> void:
	for entry in assets:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var id := str(entry.get("id", ""))
		if id.is_empty():
			continue
		_by_id[id] = entry


func _load_manifest() -> void:
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_warning("AudioManager: missing %s" % MANIFEST_PATH)
		return
	var raw := FileAccess.get_file_as_string(MANIFEST_PATH)
	var data = JSON.parse_string(raw)
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("AudioManager: bad manifest JSON")
		return
	_ingest_manifest_assets(data.get("assets", []))
	# Optional local private library (gitignored). Enhances fidelity without shipping restricted sources.
	if FileAccess.file_exists(PRIVATE_MANIFEST_PATH):
		var private_raw := FileAccess.get_file_as_string(PRIVATE_MANIFEST_PATH)
		var private_data = JSON.parse_string(private_raw)
		if typeof(private_data) == TYPE_DICTIONARY:
			_ingest_manifest_assets(private_data.get("assets", []))


func _start_world_audio() -> void:
	if _started:
		return
	_started = true
	set_music_period("morning")
	# The looping compressor bed reads as a loud generator and stays off in game.
	var timer := Timer.new()
	timer.wait_time = 180.0
	timer.autostart = true
	timer.timeout.connect(_cycle_music)
	add_child(timer)
	call_deferred("_install_default_world_beds")


func _install_default_world_beds() -> void:
	clear_world_emitters()
	var scene := get_tree().current_scene
	if scene == null:
		return
	# Industrial machine cluster (PUBLIC_OK conveyor loop, or private factory floor)
	spawn_world_emitter("ambience_factory", Vector3(13, 1.2, -9), -15.0)
	# Campfire / wind beds require private library assets (Sonniss); skip silently if absent
	spawn_world_emitter("ambience_fire", Vector3(-7, 0.6, -7.5), -12.0)
	spawn_world_emitter("ambience_wind", Vector3(0, 2.0, 12), -20.0)


func _cycle_music() -> void:
	if not _scene_track.is_empty():
		return
	match _music_track:
		"music_post_apocalyptic_morning_bpm80":
			set_music_period("afternoon")
		"music_post_apocalyptic_afternoon_bpm85":
			set_music_period("night")
		_:
			set_music_period("morning")


func _listener_position() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam:
		return cam.global_position
	for node in get_tree().get_nodes_in_group("player"):
		if node.has_method("is_local_owner") and node.is_local_owner():
			return (node as Node3D).global_position + Vector3(0, 1.2, 0)
	return Vector3.ZERO


func _can_audibly_play() -> bool:
	return DisplayServer.get_name() != "headless"


func _is_dedicated() -> bool:
	return DisplayServer.get_name() == "headless"
