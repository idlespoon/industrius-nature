extends RefCounted

## A player's close combat on the server: light chains, heavy attacks, guard, parry and poise.
## The kit calls it, game/combat/tempo.gd has the numbers, and the player's Motion node (if there is one) has stamina,
## dodges and the slowdown while attacking.

const Tempo = preload("res://game/combat/tempo.gd")
const Poise = preload("res://game/combat/poise.gd")
const Movement = preload("res://net/movement.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")

var kit: Node
var poise := Poise.new(Tempo.PLAYER_POISE)
var phase := "" # "", "wind" or "rest"
var heavy := false
var step := 0

## For tests and tuning: what happened so far.
var tally := {"swings": 0, "heavies": 0, "hits": 0, "staggers": 0, "blocks": 0, "parries": 0, "breaks": 0, "cut": 0}

var _left := 0.0
var _age := 0.0
var _beat := 0.4
var _def: ItemDef
var _w := {}
var _uid := ""
var _crit := false
var _tired := false
var _pose := ""
var _pose_left := 0.0
## The player's computer says when the button has been down long enough. Measured here, a slow connection could make a
## heavy blow out of a click.
var told := true
var _held := false # still the same press
var _chain_until := -100000
var _guard_at := -100000
var _guard_down_at := -100000
var _parry_ready := false
var _guard_lock_until := -100000


func motion() -> Node:
	return kit.player.get_node_or_null("Motion")


func spend(amount: float) -> bool:
	var body := motion()
	return body == null or body.spend(amount)


func busy() -> bool:
	return phase == "wind"


# --- Attacks -------------------------------------------------------------------------------------

## The button went down. The movement starts now, the blow lands later.
func press(def: ItemDef, w: Dictionary) -> bool:
	var body := motion()
	if phase == "wind" or (body != null and not body.can_act("attack")):
		return false
	var now := Time.get_ticks_msec()
	step = (step + 1) % Tempo.LIGHT.size() if now < _chain_until else 0
	_def = def
	_w = w
	_uid = str(kit.player.equipped_uid)
	_crit = kit.has_buff("cloak")
	_beat = float(w.cooldown) / kit.attack_rate()
	_age = 0.0
	heavy = false
	_tired = not spend(float(Tempo.LIGHT[step].stamina) * Tempo.heft(w))
	_held = true
	var wind := Tempo.wind_left(_beat * float(Tempo.LIGHT[step].wind), kit.player_delay())
	if kit.lunge_at(w):
		# Arrive first, then hit.
		wind = maxf(wind, 0.2)
	_begin(Tempo.LIGHT[step], step, wind, Tempo.LIGHT_MOVE)
	return true


func _begin(move: Dictionary, clip: int, wind: float, share: float) -> void:
	phase = "wind"
	tally["heavies" if heavy else "swings"] += 1
	_left = wind
	kit.player._attack_cd = 1.0
	kit.player._play_action(Tempo.clip(_w, clip, wind, CharacterVisual.stance_of(_def.id), kit.player._anim))
	var body := motion()
	if body != null:
		var rest := _beat * float(move.rest)
		body.commit(wind + rest, share, (wind + rest * Tempo.FREE_REST) / (wind + rest))


func released() -> void:
	_held = false


## A dodge ends whatever the arms were doing.
func dodged() -> void:
	if phase == "wind":
		tally.cut += 1
		phase = ""
		heavy = false
		kit.player._attack_cd = 0.2
	elif phase == "rest":
		phase = ""
		kit.player._attack_cd = minf(kit.player._attack_cd, 0.2)


func tick(delta: float) -> void:
	if not _pose.is_empty():
		_pose_left -= delta
		if not kit.has_buff("guard"):
			_drop_pose()
		elif _pose_left <= 0.0:
			_show_pose("_Loop")
	if phase.is_empty():
		return
	if not kit.player.is_alive() or (phase == "wind" and str(kit.player.equipped_uid) != _uid):
		cancel(0.0)
		return
	_left -= delta
	_age += delta
	_held = _held and kit.trigger_held()
	if phase == "wind":
		kit.player._attack_cd = 1.0
		if _left <= 0.0:
			_land()
		return
	if not heavy and _held and told and _age >= Tempo.HOLD_SEC and str(kit.player.equipped_uid) == _uid:
		_held = false
		if not _tired and spend(float(Tempo.HEAVY.stamina) * Tempo.heft(_w)):
			heavy = true
			_begin(Tempo.HEAVY, 3, _beat * float(Tempo.HEAVY.wind), Tempo.HEAVY_MOVE)
			kit.fx_swing.rpc(_def.id)
			return
	if _left <= 0.0:
		phase = ""


func _land() -> void:
	var move: Dictionary = Tempo.HEAVY if heavy else Tempo.LIGHT[step]
	phase = "rest"
	_left = _beat * float(move.rest)
	kit.player._attack_cd = _left
	_chain_until = Time.get_ticks_msec() + int((_left + Tempo.CHAIN_SEC) * 1000.0)
	if heavy:
		_chain_until = 0
	tally.hits += kit.blade_hits(_def, _w, {
		"damage": float(move.damage) * (Tempo.TIRED_DAMAGE if _tired and not heavy else 1.0), "poise": float(move.poise) * Tempo.heft(_w),
		"knock": float(move.get("knock", 0.0)), "reach": float(move.get("reach", 0.0)), "crit": _crit,
	})


## Ends an attack that has not landed yet. pause is how long before the next one.
func cancel(pause: float) -> void:
	phase = ""
	heavy = false
	_chain_until = 0
	kit.player._attack_cd = pause
	var body := motion()
	if body != null and body.has_method("cancel_commit"):
		body.cancel_commit()


# --- Guard ---------------------------------------------------------------------------------------

func may_guard() -> bool:
	var body := motion()
	return Time.get_ticks_msec() >= _guard_lock_until and phase != "wind" and (body == null or body.can_act("block"))


func guard_changed(on: bool) -> void:
	var now := Time.get_ticks_msec()
	if on:
		phase = ""
		_show_pose("_Loop")
		var body := motion()
		if body != null and body.committed():
			body.cancel_commit()
		_parry_ready = now - _guard_down_at >= int(Tempo.PARRY_REST * 1000.0)
		_guard_at = now
	else:
		_guard_down_at = now


## The guard for the weapon in hand, and how it takes a blow.
func _show_pose(what: String) -> void:
	var def: ItemDef = kit.player._equipped_def()
	var clip := str(Tempo.GUARDS.get(CharacterVisual.stance_of(def.id) if def != null else "", "")) + what
	var anim: AnimationPlayer = kit.player._anim
	if anim == null or not anim.has_animation(clip):
		clip = "Sword_Block"
	_pose = clip
	_pose_left = 0.6 if what == "_Hit" else Tempo.GUARD_LOOP
	kit.player._play_action(clip)


func _drop_pose() -> void:
	if str(kit.player._action_clip) == _pose:
		kit.player.sync_action.rpc("")
	_pose = ""


## The button is still down after an attack or a broken guard. This one is too late to parry with.
func resume_guard() -> void:
	if phase.is_empty() and may_guard():
		kit._set_guard(true)
		_parry_ready = false


## An enemy's blow arrives. Returns what is left of it, before armor and shield.
func meet(attacker: Node3D, amount: float) -> float:
	var player: CharacterBody3D = kit.player
	var now := Time.get_ticks_msec()
	var from := attacker.global_position - player.global_position
	from.y = 0.0
	var way := from.normalized()
	if kit.has_buff("guard") and player._aim_forward().dot(way) > Tempo.GUARD_FACING:
		var fresh := (now - _guard_at) / 1000.0 - minf(kit.player_delay(), Tempo.LAG_MAX)
		if _parry_ready and fresh <= Tempo.PARRY_SEC:
			_parry_ready = false
			tally.parries += 1
			_show_pose("_Hit")
			kit.flux = minf(kit.max_flux, kit.flux + Tempo.PARRY_FLUX)
			kit.show_guard("parry", attacker)
			if attacker.has_method("server_stagger"):
				attacker.server_stagger(Tempo.PARRY_STAGGER)
			return 0.0
		if spend(amount * Tempo.GUARD_COST):
			tally.blocks += 1
			_show_pose("_Hit")
			return amount
		kit._set_guard(false)
		_guard_lock_until = now + int(Tempo.BREAK_LOCK * 1000.0)
		kit.show_guard("broken", attacker)
		tally.breaks += 1
		stagger(Tempo.BREAK_STAGGER, -way)
		return amount
	if poise.wear(amount * (Tempo.HEAVY_STANDS if phase == "wind" and heavy else 1.0), now):
		stagger(Tempo.PLAYER_STAGGER, -way)
	return amount


func stagger(sec: float, push: Vector3) -> void:
	tally.staggers += 1
	poise.steady(Time.get_ticks_msec(), sec)
	cancel(sec)
	kit.player._play_action(_hit_clip(sec, push))
	var body := motion()
	if body != null:
		body.stagger(sec, push * 3.0)


## Which part of the body shows the hit depends on where it came from.
func _hit_clip(sec: float, push: Vector3) -> String:
	if sec >= Tempo.BREAK_STAGGER:
		return "Idle_Shield_Break"
	var side: float = push.dot(kit.player._aim_forward().cross(Vector3.UP))
	if side > 0.6:
		return "Hit_Shoulder_L"
	if side < -0.6:
		return "Hit_Shoulder_R"
	return ["Hit_Chest", "Hit_Stomach", "Hit_Head"].pick_random()
