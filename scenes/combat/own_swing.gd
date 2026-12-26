extends RefCounted

## The player's own computer starts a light swing the moment the button goes down, without waiting for the server. The
## server still decides whether anything is hit. What it reports about the same swing is then left out, so that the
## movement does not start twice. See scenes/combat/blade_fight.gd for the real attack.

const Tempo = preload("res://game/combat/tempo.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")

const ECHO_MSEC := 700 # the server's word about a swing comes within this time, or it is about another one

var kit: Node

var _step := 0
var _chain_until := -100000
var _clip := "" # the swing that was shown early
var _clip_until := -100000
var _sound_until := -100000
var _slow_until := -100000
var _contact_until := -100000
var _swing := 0
var _shown := ""


func press(def: ItemDef, w: Dictionary) -> void:
	var player: CharacterBody3D = kit.player
	var body: Node = kit.fight.motion()
	if player.multiplayer.is_server() or def == null or str(w.get("kind", "")) != "blade" or body == null:
		return
	if not player.is_alive() or player.harvest_left > 0.0 or player.riding != null or body.stamina <= 0.5 or not body.can_act("attack"):
		return
	# Next to something to gather, a blade gathers. Only the server knows which of the two it will be.
	for node in player.get_tree().get_nodes_in_group("resource_node"):
		if node.has_method("can_reach") and node.can_reach(player.global_position):
			return
	var now := Time.get_ticks_msec()
	_step = (_step + 1) % Tempo.LIGHT.size() if now < _chain_until else 0
	var move: Dictionary = Tempo.LIGHT[_step]
	var beat: float = float(w.cooldown) / kit.attack_rate()
	var wind := beat * float(move.wind)
	var rest := beat * float(move.rest)
	var clip := Tempo.clip(w, _step, wind, CharacterVisual.stance_of(def.id), player._anim)
	player.sync_action(clip)
	kit.fx_swing(def.id)
	body.spend(float(move.stamina) * Tempo.heft(w))
	body._begin_commit(wind + rest, Tempo.LIGHT_MOVE, (wind + rest * Tempo.FREE_REST) / (wind + rest))
	_clip = clip.get_slice("@", 0)
	_shown = _clip
	_clip_until = now + ECHO_MSEC
	_sound_until = now + ECHO_MSEC
	_slow_until = now + ECHO_MSEC
	_chain_until = now + int((wind + rest + Tempo.CHAIN_SEC) * 1000.0)
	_swing += 1
	player.get_tree().create_timer(wind).timeout.connect(_contact.bind(_swing, def.id, w))


## The blow stops for a moment on the enemy in front, when it gets there on this screen.
func _contact(swing: int, def_id: String, w: Dictionary) -> void:
	if swing != _swing or not is_instance_valid(kit) or kit.player.held_def != def_id or not str(kit.player._action_clip).begins_with(_shown):
		return
	var struck: Array[Node3D] = kit._in_reach(w)
	if struck.is_empty():
		return
	kit.fx_contact(struck.slice(0, struck.size() if w.has("sweep") else 2).map(func(enemy: Node3D) -> NodePath: return enemy.get_path()), false)
	_contact_until = Time.get_ticks_msec() + ECHO_MSEC


## The server's word about the swing that is already on the screen. Each is left out once.
func knows_clip(clip: String) -> bool:
	if _clip.is_empty() or clip.get_slice("@", 0) != _clip or Time.get_ticks_msec() > _clip_until:
		return false
	_clip = ""
	return true


func knows_sound() -> bool:
	var known := Time.get_ticks_msec() < _sound_until
	_sound_until = -100000
	return known


func knows_contact() -> bool:
	var known := Time.get_ticks_msec() < _contact_until
	_contact_until = -100000
	return known


func knows_slowdown(seconds: float) -> bool:
	if seconds <= 0.0 or Time.get_ticks_msec() > _slow_until:
		return false
	_slow_until = -100000
	return true
