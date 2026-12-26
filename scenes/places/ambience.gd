extends Node

## The recorded sound of a world, under the hum of life.gd: one recording for the day and one for the night, which
## fade into each other, and rain or surf that comes with the weather. Quieter under a roof and behind a window.
## The recordings are not in the repository; without them a world only has its hum.

const DIR := "res://assets/scifi_runtime/ambience/"
const QUIET := -60.0
## [day, night, pitch, loudness in dB, what a storm adds]
const WORLDS := {
	"rustfall": ["wind_calm", "cicadas", 0.92, -2.0, ""], "frosthollow": ["wind_calm", "wind_tonal", 0.8, 0.0, ""],
	"glowmire": ["jungle_night", "night", 0.82, 0.0, ""], "nocturne": ["city", "city", 0.94, -3.0, "rain"],
	"zephyr": ["wind_forest", "wind_calm", 1.0, -2.0, ""],
	"meridian": ["reactor", "reactor", 0.9, -12.0, ""],
}
const KINDS := {
	"verdant": ["forest_birds", "night", 1.0, -2.0, "rain"], "scorched": ["cave_deep", "cave_dark", 0.8, 0.0, ""],
	"glacial": ["wind_calm", "wind_tonal", 0.85, -1.0, ""], "toxic": ["jungle_night", "night", 0.7, -1.0, ""],
	"dunes": ["wind_calm", "cicadas", 1.0, -2.0, ""], "shard": ["shimmer", "shimmer", 0.75, -10.0, ""],
	"fungal": ["cave_drips", "jungle_night", 0.75, -1.0, "rain"],
}

static var _loaded := {}

var _voices := {} # recording -> AudioStreamPlayer
var _choice := []


func setup(site_id: String, site: Dictionary) -> void:
	_choice = WORLDS.get(site_id, KINDS.get(str(site.get("wild", "")), []))


static func _fetch(recording: String) -> AudioStream:
	if not _loaded.has(recording):
		var path := DIR + recording + ".ogg"
		var stream: AudioStream = load(path) if ResourceLoader.exists(path) else null
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		_loaded[recording] = stream
	return _loaded[recording]


## night runs from 0 to 1, storm from 0 to 1, muffled is 1 under a roof. here is false when the player is elsewhere.
func play(here: bool, night: float, storm: float, muffled: float, volume_db: float, delta: float) -> void:
	if _choice.is_empty():
		return
	var wanted := {} # recording -> loudness from 0 to 1
	if here:
		wanted[_choice[0]] = cos(night * PI * 0.5)
		wanted[_choice[1]] = maxf(float(wanted.get(_choice[1], 0.0)), sin(night * PI * 0.5))
		if not str(_choice[4]).is_empty() and storm > 0.02:
			wanted[_choice[4]] = storm
	for recording: String in wanted:
		if not _voices.has(recording) and float(wanted[recording]) > 0.02:
			var player := AudioStreamPlayer.new()
			player.stream = _fetch(recording)
			player.volume_db = QUIET
			player.pitch_scale = float(_choice[2]) if recording != _choice[4] else 1.0
			add_child(player)
			_voices[recording] = player
	for recording: String in _voices:
		var player: AudioStreamPlayer = _voices[recording]
		if player.stream == null:
			continue
		var share := float(wanted.get(recording, 0.0))
		var goal := volume_db + float(_choice[3]) - 11.0 * muffled + linear_to_db(share) if share > 0.02 else QUIET
		player.volume_db = move_toward(player.volume_db, goal, delta * (30.0 if goal > player.volume_db else 14.0))
		if player.volume_db > QUIET + 4.0 and not player.playing:
			player.play(randf() * player.stream.get_length()) # not everybody at the same place in it
		elif player.volume_db <= QUIET + 1.0 and player.playing:
			player.stop()
