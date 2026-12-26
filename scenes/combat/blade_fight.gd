extends RefCounted

## A player's close combat on the server: light chains, heavy attacks, guard, parry and poise.
## The kit calls it, game/combat/tempo.gd has the numbers, and the player's Motion node (if there is one) has stamina,
## dodges and the slowdown while attacking.

const Tempo = preload("res://game/combat/tempo.gd")
const Poise = preload("res://game/combat/poise.gd")
const Movement = preload("res://net/movement.gd")

var kit: Node
var poise := Poise.new(Tempo.PLAYER_POISE)
var phase := "" # "", "wind" or "rest"
var heavy := false
var step := 0

var _left := 0.0
var _age := 0.0
var _beat := 0.4
var _def: ItemDef
var _w := {}
var _uid := ""
var _crit := false
var _tired := false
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
	_begin(Tempo.LIGHT[step], Tempo.LIGHT_MOVE)
	_left = Tempo.wind_left(_left, kit.player_delay())
	if kit.lunge_at(w):
		# Arrive first, then hit.
		_left = maxf(_left, 0.2)
	return true


func _begin(move: Dictionary, share: float) -> void:
	phase = "wind"
	_left = _beat * float(move.wind)
	kit.player._attack_cd = 1.0
	kit.player._play_action(str(move.clip))
	var body := motion()
	if body != null:
		body.commit(_beat * (float(move.wind) + float(move.rest)), share)


func tick(delta: float) -> void:
	if phase.is_empty():
		return
	if not kit.player.is_alive() or (phase == "wind" and str(kit.player.equipped_uid) != _uid):
		cancel(0.0)
		return
	_left -= delta
	_age += delta
	if phase == "rest":
		if _left <= 0.0:
			phase = ""
		return
	kit.player._attack_cd = 1.0
	if _left > 0.0:
		return
	if not heavy and kit.trigger_held():
		if _age < Tempo.HOLD_SEC:
			return
		if spend(float(Tempo.HEAVY.stamina) * Tempo.heft(_w)):
			heavy = true
			_begin(Tempo.HEAVY, Tempo.HEAVY_MOVE)
			return
	_land()


func _land() -> void:
	var move: Dictionary = Tempo.HEAVY if heavy else Tempo.LIGHT[step]
	phase = "rest"
	_left = _beat * float(move.rest)
	kit.player._attack_cd = _left
	_chain_until = Time.get_ticks_msec() + int((_left + Tempo.CHAIN_SEC) * 1000.0)
	if heavy:
		_chain_until = 0
	kit.blade_hits(_def, _w, {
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
	return Time.get_ticks_msec() >= _guard_lock_until and phase != "wind"


func guard_changed(on: bool) -> void:
	var now := Time.get_ticks_msec()
	if on:
		_parry_ready = now - _guard_down_at >= int(Tempo.PARRY_REST * 1000.0)
		_guard_at = now
	else:
		_guard_down_at = now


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
			kit.flux = minf(kit.max_flux, kit.flux + Tempo.PARRY_FLUX)
			kit.show_guard("parry", attacker)
			if attacker.has_method("server_stagger"):
				attacker.server_stagger(Tempo.PARRY_STAGGER)
			return 0.0
		if spend(amount * Tempo.GUARD_COST):
			return amount
		kit._set_guard(false)
		_guard_lock_until = now + int(Tempo.BREAK_LOCK * 1000.0)
		kit.show_guard("broken", attacker)
		stagger(Tempo.BREAK_STAGGER, -way)
		return amount
	if poise.wear(amount * (Tempo.HEAVY_STANDS if phase == "wind" and heavy else 1.0), now):
		stagger(Tempo.PLAYER_STAGGER, -way)
	return amount


func stagger(sec: float, push: Vector3) -> void:
	poise.steady(Time.get_ticks_msec(), sec)
	cancel(sec)
	kit.player._play_action("hit")
	var body := motion()
	if body != null:
		body.stagger(sec, push * 3.0)
