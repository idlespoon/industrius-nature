extends "res://tests/run_arms_tests.gd"

## Close combat: light chains, heavy attacks, stamina, poise, blocks, parries, and enemy blows that can be stepped out of.

const Tempo = preload("res://game/combat/tempo.gd")
const PoiseBar = preload("res://game/combat/poise.gd")


var _body: Node # the player's real Motion node


func _checks() -> void:
	_poise_alone()
	_body = _player.get_node("Motion")
	await _light_chain()
	await _heavy()
	await _poise()
	await _guard()
	await _enemy_blow()
	await _dodge_out()
	await _moves()


func _poise_alone() -> void:
	var poise := PoiseBar.new(30.0)
	_check(not poise.wear(20.0, 0) and poise.wear(20.0, 100), "poise breaks when it is used up")
	_check(not poise.wear(500.0, 1000), "nobody staggers twice in a row")
	_check(not poise.wear(20.0, 5000) and is_equal_approx(poise.left(5100), 10.0) and is_equal_approx(poise.left(12000), 30.0), "poise comes back after a rest")


func _land() -> int:
	var ticks := 0
	while _kit.fight.busy() and ticks < 180:
		await _ticks(1)
		ticks += 1
	return ticks


## The heavy attack follows the light one while the button stays down.
func _land_heavy() -> int:
	var ticks := 0
	while not _kit.fight.phase.is_empty() and ticks < 240 and not (_kit.fight.heavy and not _kit.fight.busy()):
		await _ticks(1)
		ticks += 1
	return ticks


func _ready_again() -> void:
	for i in 180:
		if _player._attack_cd <= 0.0 and _kit.fight.phase.is_empty() and not _body.committed():
			return
		await _ticks(1)


func _light_chain() -> void:
	await _clear()
	_equip("arc_blade_azure")
	var foe := _foe(Vector3(0, 0, -1.6))
	await _ticks(1)
	var steps := []
	for i in 3:
		await _ready_again()
		_kit.use(_player._equipped_def(), Vector3.INF)
		steps.append(_kit.fight.step)
		var before: float = foe.health.current
		var waited := await _land()
		_check(waited >= 4 and waited <= 16 and foe.health.current < before, "light attack %d lands after %d steps" % [i + 1, waited])
	_check(steps == [0, 1, 2], "light attacks chain %s" % [steps])
	_check(_body.stamina < 80.0 and _body.committed() and _body._commit_share == Tempo.LIGHT_MOVE, "attacks cost stamina and hold the player")
	await _ticks(90)
	_kit.use(_player._equipped_def(), Vector3.INF)
	_check(_kit.fight.step == 0, "the chain starts over after a pause")
	await _land()
	_check(Tempo.wind_left(0.13, 0.4) >= 0.13 * Tempo.LAG_WIND_LEFT - 0.0001 and is_equal_approx(Tempo.wind_left(0.5, 9.0), 0.4), "a slow connection gains a little time and never more")
	_check(Tempo.wind_left(0.5, -1.0) <= 0.5, "nobody gets extra wind-up")


func _heavy() -> void:
	await _clear()
	_body.stamina = 100.0
	_equip("plasma_axe")
	var foe := _foe(Vector3(0, 0, -1.6))
	await _ticks(1)
	await _ready_again()
	_kit.use(_player._equipped_def(), Vector3.INF)
	await _land()
	var light: float = 5000.0 - foe.health.current
	await _ready_again()
	await _ticks(60)
	foe._status = {"stun": 999.0}
	foe._knock = Vector3.ZERO
	foe.global_position = Vector3(0, 0, -1.6)
	foe.health.current = 5000.0
	_kit._trigger = true
	_kit._trigger_age = -9.0
	_kit.use(_player._equipped_def(), Vector3.INF)
	var steps := await _land_heavy()
	_kit._trigger = false
	var heavy: float = 5000.0 - foe.health.current
	_check(_kit.fight.heavy and steps > 40, "holding the button makes it heavy, %d steps" % steps)
	_check(heavy > light * 1.8, "a heavy attack hits harder, %.0f against %.0f" % [heavy, light])
	await _ready_again()
	_body.stamina = 0.0
	foe.health.current = 5000.0
	foe._status = {"stun": 999.0}
	foe._knock = Vector3.ZERO
	foe._knock = Vector3.ZERO
	foe.global_position = Vector3(0, 0, -1.6)
	_kit._trigger = true
	_kit._trigger_age = -9.0
	_kit.use(_player._equipped_def(), Vector3.INF)
	await _land()
	await _ticks(20) # still holding, and one light attack takes longer than this
	_kit._trigger = false
	_check(not _kit.fight.heavy and foe.health.current < 5000.0, "without stamina only a weak light attack is left")


func _poise() -> void:
	await _clear()
	_body.stamina = 1000.0
	_equip("gravity_maul")
	var foe := _foe(Vector3(0, 0, -1.6), "raptor")
	await _ticks(1)
	foe._windup = 0.5
	foe.server_wear(5.0)
	_check(foe._windup > 0.0, "a scratch interrupts nobody")
	foe.server_wear(500.0)
	_check(foe.is_stunned() and foe._windup < 0.0, "a broken poise staggers and stops the blow")
	_check(Tempo.enemy_poise(460.0, "boss") > 2.0 * Tempo.enemy_poise(460.0, "normal"), "bosses stand firmer")


func _guard() -> void:
	await _clear()
	_equip("arc_blade_azure")
	_kit.flux = 50.0
	_body.stamina = 100.0
	_kit.aiming = false
	var foe := _foe(Vector3(0, 0, -1.6), "raptor")
	await _ticks(1)
	await _ready_again()
	_kit._set_guard(false)
	_kit.fight._guard_down_at = -100000
	_kit._set_guard(true)
	_check(_kit.fight.meet(foe, 20.0) == 0.0 and foe.is_stunned() and _kit.flux > 50.0, "a fresh guard parries, staggers and gives flux")
	_check(_kit.fight.meet(foe, 20.0) == 20.0 and _body.stamina < 90.0, "the next blow is only blocked, for stamina")
	_kit._set_guard(false)
	_kit._set_guard(true)
	_check(_kit.fight.meet(foe, 20.0) == 20.0, "tapping the guard quickly does not parry")
	_body.stamina = 0.0
	_kit.fight.meet(foe, 20.0)
	_check(not _kit.has_buff("guard") and _body.act == _body.STAGGER, "a block without stamina breaks")
	_kit._set_guard(true)
	_check(not _kit.has_buff("guard"), "a broken guard needs a moment")
	_body.act = 0
	_body.stamina = 100.0
	_kit.fight._guard_lock_until = -100000
	_kit._set_guard(true)
	foe.position = Vector3(0, 0, 1.6)
	await _ticks(1)
	_kit.fight.meet(foe, 20.0)
	_check(_body.stamina == 100.0, "nobody blocks what comes from behind")
	_kit._set_guard(false)


func _enemy_blow() -> void:
	for way: String in ["stay", "aside", "dodge"]:
		await _clear()
		_player._health.heal_full()
		_kit.shield = 0.0
		_kit._shield_wait = 99.0
		_body.act = _body.STEP if way == "dodge" else 0
		_body.act_age = 0.1
		_body.act_time = 0.44
		var foe := _foe(Vector3(0, 0, -2.0), "raptor")
		await _ticks(1)
		foe._target = _player
		foe._blow_way = Vector3(0, 0, 1)
		if way == "aside":
			_player.global_position = Vector3(1.9, 0.05, -2.2)
		var before: float = _player._health.current
		foe._strike("melee")
		var hurt: bool = _player._health.current < before
		_check(hurt == (way == "stay"), "an enemy blow %s a player who %s" % ["hits" if hurt else "misses", {"stay": "stays", "aside": "steps aside", "dodge": "dodges"}[way]])
		_player.global_position = Vector3(0, 0.05, 0)
	for dodging: bool in [false, true]:
		await _clear()
		var foe := _foe(Vector3(0, 0, -1.5), "raptor")
		for way: String in ["bite", "blast"]:
			_player._health.heal_full()
			_kit.shield = 0.0
			_kit._shield_wait = 99.0
			var before: float = _player._health.current
			if way == "blast":
				foe._go_off(foe.global_position)
			for i in (110 if way == "blast" else 1):
				_body.act = _body.STEP if dodging else 0
				_body.act_age = 0.1
				_body.act_time = 0.44
				if way == "bite":
					foe._bite(_player)
				await _ticks(1)
			_check((_player._health.current < before) != dodging, "a %s %s a player who %s" % [way, "misses" if dodging else "hits", "dodges" if dodging else "stays"])
	_body.act = 0
	_check(Tempo.enemy_wind(28.0) >= 0.4 and Tempo.enemy_wind(900.0) >= 0.8, "blows can be seen coming")


func _dodge_out() -> void:
	await _clear()
	_player._health.heal_full()
	_body.stamina = 100.0
	_equip("plasma_axe")
	var foe := _foe(Vector3(0, 0, -1.6))
	await _ready_again()
	await _ticks(60)
	_kit.use(_player._equipped_def(), Vector3.INF)
	_check(not _body.can_act("dodge"), "an attack that has begun cannot be left at once")
	await _land()
	await _ticks(20)
	_check(_body.can_act("dodge") and not _body.can_act("attack"), "after the blow a dodge can cut the recovery short")
	_kit.use(_player._equipped_def(), Vector3.INF)
	await _ready_again()
	await _ticks(60)
	foe._status = {"stun": 999.0} # no longer burning
	var before: float = foe.health.current
	_kit.use(_player._equipped_def(), Vector3.INF)
	_body._begin(_body.STEP, Vector3.BACK, 0.44)
	await _ticks(40)
	_check(foe.health.current == before and _kit.fight.phase.is_empty(), "a blow that was broken off hits nobody")


## Each kind of weapon has its own moves, and the strike of the clip meets the blow.
func _moves() -> void:
	await _clear()
	_body.act = 0
	_body.stamina = 100.0
	var made: int = _body._act_count
	var order: int = 5 | (_body.STEP << 3)
	_body.take_wish(order)
	await _ticks(60)
	_body.take_wish(0)
	_body.take_wish(order)
	_check(_body._act_count == made + 1, "closing a menu does not repeat the last dodge")
	await _ticks(60)
	var anim: AnimationPlayer = _player._anim
	_check(Tempo.clip({"weight": 0.9}, 0, 0.12, "1H", anim).begins_with("Sword_Light_A"), "quick blades keep the light clips")
	if anim.has_animation("Attack2H02"):
		_check(Tempo.clip({"weight": 4.0}, 3, 0.9, "2H", anim) == "Attack2H02@0.92", "a heavy maul has its own move")
	_check(Tempo.clip({"weight": 4.0}, 1, 0.1, "2H", anim).begins_with("Sword_"), "a move that would be a blur is not used")
	_check(Tempo.clip({"weight": 4.0}, 3, 0.9, "2H", null).begins_with("Sword_"), "without the files the older clips play")
	await _clear()
	_equip("gravity_maul")
	await _ready_again()
	_kit._set_guard(true)
	_check(_kit.has_buff("guard") and str(_player._action_clip) == str(_kit.fight._pose), "a maul guards with its own pose: %s" % _player._action_clip)
	await _ticks(2)
	_kit._set_guard(false)
	await _ticks(2)
	_check(str(_player._action_clip).is_empty(), "lowering the guard ends the pose")
