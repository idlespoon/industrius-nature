extends Node

## Sci-fi combat for one player: weapons, shield, flux, class powers and armor.
## The server decides everything. Clients send wishes and draw what they are told.

const Arsenal = preload("res://game/combat/arsenal.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const CombatRays = preload("res://game/combat_rays.gd")
const Movement = preload("res://net/movement.gd")
const Talents = preload("res://game/combat/talents.gd")
const Quality = preload("res://game/combat/quality.gd")
const Forms = preload("res://game/combat/forms.gd")
const Reactions = preload("res://game/combat/reactions.gd")
const Relics = preload("res://game/combat/relics.gd")
const Rigs = preload("res://game/combat/rigs.gd")
const Companions = preload("res://game/combat/companions.gd")
const Modules = preload("res://game/combat/modules.gd")
const BladeLight = preload("res://scenes/combat/blade_light.gd")
const Flinch = preload("res://scenes/combat/flinch.gd")
const HitPause = preload("res://scenes/combat/hit_pause.gd")
const FightVoice = preload("res://scenes/combat/fight_voice.gd")
const BladeTrail = preload("res://scenes/combat/blade_trail.gd")
## How long an energy blade stays lit after the last swing, guard or hit.
const LIT_SEC := 15.0
const Bestiary = preload("res://game/combat/bestiary.gd")
const Companion = preload("res://scenes/combat/companion.gd")
const CompanionView = preload("res://scenes/combat/companion_view.gd")
const Motion = preload("res://scenes/player/motion.gd")
const Tempo = preload("res://game/combat/tempo.gd")
const BladeFight = preload("res://scenes/combat/blade_fight.gd")
const OwnSwing = preload("res://scenes/combat/own_swing.gd")
const RigMotion = preload("res://scenes/combat/rig_motion.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")
const Projectile = preload("res://scenes/combat/projectile.gd")
const Deployable = preload("res://scenes/combat/deployable.gd")

const BASE_FLUX := 100.0
const FLUX_REGEN := 7.0
const SHIELD_REGEN := 22.0
const SHIELD_DELAY := 4.0
const BASE_CRIT := 0.05
const CRIT_DAMAGE := 1.75
const RELOAD_SECONDS := 1.0
## A click still counts if the weapon was cooling down when it came in.
const CLICK_MEMORY := 0.22
const TRIGGER_TIMEOUT := 0.6
const STATE_INTERVAL := 0.1
const GUARD_FLAG := 64
const CLOAK_FLAG := 8

## How far a blade carries its user to an enemy, how often, and the share of shots a swinging arc blade turns.
const LUNGE_M := 4.8
const LUNGE_WAIT_MSEC := 1400
const SWING_TURNS := 0.4

var player: CharacterBody3D

var worn := {}
var granted: Array = []
var hp_bonus := 0.0
var shield := 0.0
var max_shield := 0.0
var flux := BASE_FLUX
## Sleeping in a bunk brings more experience until this time.
const RESTED_MS := 1200000
var rested_until := 0
var max_flux := BASE_FLUX
var cooldowns := [0.0, 0.0, 0.0, 0.0]
## Experience in each class, trained power ranks by "class/power", and talent points from rewards.
var mastery := {}
var power_ranks := {}
## What this player has done, which movement gear that earned, and what is worn: {"legs": id, "thrust": id}.
var deeds := {}
var rigs: Array = []
var rig_on := {}
var motion := RigMotion.new()
var _lit_left := 0.0
var _lit_uid := ""
## Suit modules: how far each is built, and which are fitted.
var modules := {}
var modules_on: Array = []
## Caught creatures, and which of them is out (-1 for none).
var companions: Array = []
var companion_out := -1
var _companion: CharacterBody3D
var _companion_view: Node3D
var _companion_rest := 0.0
var _companion_sync := 0.0
var _relic := {} # the special effect of the weapon in hand
var _relic_hits := 0
var _traits_met: Array[String] = []
var power_forms := {} # the form chosen for each trained power, by "class/power"
var bonus_points := 0
## True on the owner's side once the server has sent the first state.
var synced := false
var buffs := {}
var aiming := false

var _totals := {}
var _bonus := {}
var _weapon_bonus := {}
var _last_stand_wait := 0.0
var _look_level := -1
var _trigger := false
var _trigger_age := 0.0
var _trigger_lost := false # ended by silence and not by the player
var _click := 0.0
var _aim := Vector3.INF
var _shield_wait := 0.0
var _boost := Vector3.ZERO
var _boost_left := 0.0
var _boost_hit := {}
var _hits := {}
var _state_left := 0.0
var _last_state := []
var _next_shot := 0
var _shots := {}
var fight := BladeFight.new() # close combat: chains, heavy attacks, guard, parry
var own_swing := OwnSwing.new()
var _swung_msec := -10000 # the last swing of an arc blade
var _next_lunge := 0

var voice: Node # only where there is a screen


func _ready() -> void:
	player = get_parent() as CharacterBody3D
	fight.kit = self
	own_swing.kit = self
	_join_motion.call_deferred()
	refresh_totals()
	if Fx.shown():
		var light := BladeLight.new()
		light.player = player
		add_child(light)
		var trail := BladeTrail.new()
		trail.player = player
		add_child(trail)
		voice = FightVoice.new()
		voice.player = player
		add_child(voice)


func _join_motion() -> void:
	var body := fight.motion()
	if body != null:
		body.acted.connect(_on_acted)


## Dodging ends an attack and lowers the guard.
func _on_acted(kind: int) -> void:
	if multiplayer.is_server() and Motion.DODGES.has(kind):
		fight.dodged()
		_set_guard(false)


# --- Numbers -------------------------------------------------------------------------------------

func mods() -> Dictionary:
	return Abilities.class_def(str(player.class_id)).mods


## A bonus from class, talents, worn armor and the held weapon together.
func mod(key: String) -> float:
	return float(mods().get(key, 0.0)) + float(_bonus.get(key, 0.0)) + float(_weapon_bonus.get(key, 0.0))


func mastery_rank() -> int:
	return Talents.mastery_rank(int(mastery.get(str(player.class_id), 0)))


## One point for each mastery rank, spent on this class's powers.
func free_power_points() -> int:
	var used := 0
	for key: String in power_ranks:
		if key.begins_with(str(player.class_id) + "/"):
			used += int(power_ranks[key])
	return mastery_rank() - used


func free_talent_points() -> int:
	return maxi(0, int(player.level) - 1 + bonus_points - Talents.spent(player.skill_ranks))


func power_rank(id: String) -> int:
	return int(power_ranks.get("%s/%s" % [player.class_id, id], 0))


func power(index: int) -> Dictionary:
	var base := Abilities.power_of(str(player.class_id), index)
	return Forms.apply(Abilities.ranked(base, power_rank(str(base.id))), power_form(str(base.id))) if not base.is_empty() else {}


## 0 is the plain power, 1 and 2 are its forms.
func power_form(id: String) -> int:
	return int(power_forms.get("%s/%s" % [player.class_id, id], 0)) if power_rank(id) >= Forms.RANK else 0


func power_unlocked(index: int) -> bool:
	return index < 3 or mastery_rank() >= Talents.ULTIMATE_AT


func has_buff(id: String) -> bool:
	return float(buffs.get(id, 0.0)) > 0.0


func _buff_sum(key: String) -> float:
	var total := 0.0
	for id: String in buffs:
		total += float(Abilities.BUFFS[id].get(key, 0.0))
	return total


## Recomputes everything that depends on class and armor. Server only, apart from the first call.
func refresh_totals() -> void:
	_totals = Arsenal.armor_totals(worn)
	_bonus = Talents.bonuses(player.skill_ranks) if player else {}
	for slot: String in worn:
		if worn[slot] is Dictionary:
			_add_bonus(_bonus, worn[slot].get("traits", {}))
	if player:
		_add_bonus(_bonus, {"bonus": Journal.homestead.bonus_for(player)})
	_add_bonus(_bonus, {"bonus": Relics.set_bonus(Arsenal.set_pieces(worn))})
	for id: String in modules_on:
		for i in int(modules.get(id, 0)):
			_add_bonus(_bonus, Modules.MODULES[id])
	refresh_weapon()
	max_shield = float(_totals.shield) + mod("shield")
	max_flux = BASE_FLUX + float(_totals.flux) + mod("flux")
	shield = minf(shield, max_shield)
	flux = minf(flux, max_flux)
	if player == null or not multiplayer.is_server():
		return
	var health: Health = player._health
	var bonus := mod("health")
	if health and not is_equal_approx(bonus, hp_bonus):
		health.max_health = maxf(1.0, health.max_health + bonus - hp_bonus)
		health.current = clampf(health.current + maxf(0.0, bonus - hp_bonus), 0.0, health.max_health)
	hp_bonus = bonus
	var look := PackedStringArray()
	for slot: String in Arsenal.SLOTS:
		look.append(str(Arsenal.armor_info(Arsenal.worn_id(worn, slot)).get("set", "")))
	player.gear_look = ",".join(look)
	_refresh_speed()


func _add_bonus(into: Dictionary, traits: Dictionary) -> void:
	var extra: Dictionary = traits.get("bonus", {})
	for key: String in extra:
		into[key] = float(into.get(key, 0.0)) + float(extra[key])


## Bonuses that only count while this weapon is in hand.
func refresh_weapon() -> void:
	_weapon_bonus = {}
	_relic = {}
	var item: ItemInstance = player.inventory.get_item(player.equipped_uid) if player and not str(player.equipped_uid).is_empty() else null
	if item != null and Arsenal.WEAPONS.has(item.def_id):
		_add_bonus(_weapon_bonus, item.traits)
		_relic = Relics.relic(item.traits)
		_weapon_bonus["base"] = Quality.strength(item.traits) - 1.0


func _refresh_speed() -> void:
	var flags := 0
	for id: String in buffs:
		flags |= int(Abilities.BUFFS[id].flag)
	if _lit_left > 0.0:
		flags |= BladeLight.LIT
	player.combat_flags = flags
	var scale := 1.0 + float(_totals.get("speed", 0.0)) + mod("speed") + _buff_sum("speed")
	if has_buff("guard"):
		scale *= 0.6
	player.move_scale = clampf(scale, 0.4, 2.2)


func to_dict() -> Dictionary:
	return {"worn": worn.duplicate(true), "mastery": mastery.duplicate(), "power_ranks": power_ranks.duplicate(), "power_forms": power_forms.duplicate(), "deeds": deeds.duplicate(true), "rigs": rigs.duplicate(), "rig_on": rig_on.duplicate(), "companions": companions.duplicate(true), "companion_out": companion_out, "modules": modules.duplicate(), "modules_on": modules_on.duplicate(), "bonus_points": bonus_points, "granted": granted.duplicate(), "hp_bonus": hp_bonus, "flux": flux, "shield": shield}


func from_dict(data: Dictionary) -> void:
	worn = {}
	var saved: Dictionary = data.get("worn", {})
	for slot: String in Arsenal.SLOTS:
		var info := Arsenal.armor_info(Arsenal.worn_id(saved, slot))
		if not info.is_empty() and info.slot == slot:
			worn[slot] = ItemInstance.from_dict(saved[slot]).to_dict() if saved[slot] is Dictionary else _new_piece(str(saved[slot]))
	mastery = (data.get("mastery", {}) as Dictionary).duplicate()
	power_ranks = (data.get("power_ranks", {}) as Dictionary).duplicate()
	power_forms = (data.get("power_forms", {}) as Dictionary).duplicate()
	deeds = (data.get("deeds", {}) as Dictionary).duplicate(true)
	rigs = (data.get("rigs", []) as Array).filter(func(id: Variant) -> bool: return Rigs.RIGS.has(str(id)))
	modules = {}
	modules_on = []
	var built: Dictionary = data.get("modules", {})
	for id: String in Modules.MODULES:
		if int(built.get(id, 0)) > 0:
			modules[id] = clampi(int(built[id]), 1, Modules.TOP)
			if id in data.get("modules_on", []) and modules_on.size() < 3:
				modules_on.append(id)
	companions = Companions.from_save(data.get("companions", []))
	companion_out = clampi(int(data.get("companion_out", -1)), -1, companions.size() - 1)
	_put_companion_away()
	rig_on = {}
	var wore: Dictionary = data.get("rig_on", {})
	for slot: String in wore:
		if Rigs.SLOTS.has(slot) and wore[slot] in rigs and str(Rigs.rig(wore[slot]).slot) == slot:
			rig_on[slot] = wore[slot]
	bonus_points = int(data.get("bonus_points", 0))
	granted = (data.get("granted", []) as Array).duplicate()
	hp_bonus = float(data.get("hp_bonus", 0.0))
	flux = float(data.get("flux", BASE_FLUX))
	shield = float(data.get("shield", 0.0))
	refresh_totals()


func _new_piece(def_id: String) -> Dictionary:
	return Items.catalog().make_instance(def_id, 1).to_dict()


func heal(amount: float) -> void:
	var health: Health = player._health
	if health == null or not health.alive or amount <= 0.0:
		return
	health.current = minf(health.max_health, health.current + amount)
	player._push_stats()


# --- Every tick ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var link := multiplayer.multiplayer_peer
	if link == null or link.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
		return
	if not multiplayer.is_server():
		return
	var living: bool = player.is_alive()
	for i in cooldowns.size():
		cooldowns[i] = maxf(0.0, float(cooldowns[i]) - delta)
	var changed := false
	for id: String in buffs.keys():
		if id == "guard":
			continue
		buffs[id] = float(buffs[id]) - delta
		if buffs[id] <= 0.0 or not living:
			buffs.erase(id)
			changed = true
	if not living and has_buff("guard"):
		buffs.erase("guard")
		changed = true
	if changed:
		_refresh_speed()
	if has_buff("guard") and held().has("guard"):
		flux = maxf(0.0, flux - 6.0 * (1.0 - minf(0.8, mod("guard"))) * delta)
		if flux <= 0.0:
			_set_guard(false)
	else:
		flux = minf(max_flux, flux + FLUX_REGEN * (1.0 + mod("flux_regen")) * delta)
	_shield_wait = maxf(0.0, _shield_wait - delta)
	_last_stand_wait = maxf(0.0, _last_stand_wait - delta)
	if int(player.level) != _look_level:
		_look_level = int(player.level)
		_push_state(true)
	if living and _shield_wait <= 0.0:
		shield = minf(max_shield, shield + SHIELD_REGEN * (1.0 + mod("shield_regen")) * delta)
	var regen := float(_totals.get("regen", 0.0)) + mod("regen")
	if mod("wander") > 0.0 and _shield_wait <= 0.0:
		regen += player._health.max_health * mod("wander")
	if living and regen > 0.0 and player._health.current < player._health.max_health:
		player._health.current = minf(player._health.max_health, player._health.current + regen * delta)
	fight.tick(delta)
	if aiming and living and not has_buff("guard") and str(held().get("kind", "")) == "blade" and (flux > 10.0 or not held().has("guard")):
		fight.resume_guard()
	_run_trigger(delta)
	if _lit_left > 0.0:
		_lit_left -= delta
		if _lit_left <= 0.0 or not living or str(player.equipped_uid) != _lit_uid:
			light_blade(false)
	_boost_contacts()
	_run_companion(delta)
	_flush_hits()
	_state_left -= delta
	if _state_left <= 0.0:
		_state_left = STATE_INTERVAL
		_push_state()


func _owner_online() -> bool:
	return int(player.owner_peer_id) > 1 and multiplayer.get_peers().has(int(player.owner_peer_id))


func _push_state(force: bool = false) -> void:
	if not _owner_online():
		return
	var state := [
		snappedf(shield, 0.1), max_shield, snappedf(flux, 0.1), max_flux,
		cooldowns.map(func(left: float) -> float: return snappedf(left, 0.1)),
		buffs.duplicate(), worn.duplicate(true), granted.duplicate(), snappedf(player._health.current, 0.1),
		mastery.duplicate(), power_ranks.duplicate(), bonus_points, power_forms.duplicate(),
		deeds.duplicate(true), rigs.duplicate(), rig_on.duplicate(), companions.duplicate(true), companion_out,
		modules.duplicate(), modules_on.duplicate(),
	]
	if state == _last_state and not force:
		return
	_last_state = state
	receive_state.rpc_id(int(player.owner_peer_id), state)


@rpc("authority", "reliable", "call_remote")
func receive_state(state: Array) -> void:
	shield = state[0]
	max_shield = state[1]
	flux = state[2]
	max_flux = state[3]
	cooldowns = state[4]
	buffs = state[5]
	worn = state[6]
	granted = state[7]
	synced = true
	mastery = state[9]
	power_ranks = state[10]
	bonus_points = state[11]
	power_forms = state[12]
	deeds = state[13]
	rigs = state[14]
	rig_on = state[15]
	companions = state[16]
	companion_out = state[17]
	modules = state[18]
	modules_on = state[19]
	if player._health and player._health.alive and state[8] > 0.0 and not is_equal_approx(player._health.current, state[8]):
		player._health.current = state[8]
		player._refresh_hud()


## A dash or leap replaces normal movement until it runs out. Server and owner both run this.
func steer(velocity: Vector3, delta: float) -> Vector3:
	if _boost_left <= 0.0:
		var moved := motion.step(player, velocity, delta, rig_on)
		if not motion.event.is_empty() or motion.gliding:
			_show_rig(motion.event)
		return moved
	_boost_left -= delta
	if player.is_on_floor() and _boost.y <= 0.0 and _boost_left < 0.1:
		_boost_left = 0.0
	_boost.y = maxf(_boost.y - Movement.GRAVITY * delta, -30.0)
	if player.is_on_wall():
		_boost.x *= 0.5
		_boost.z *= 0.5
	return _boost


## The wearer sees it at once. Everybody else hears of it from the server.
func _show_rig(what: String) -> void:
	if multiplayer.is_server():
		if not what.is_empty():
			for peer in multiplayer.get_peers():
				if peer != int(player.owner_peer_id):
					fx_rig.rpc_id(peer, what)
		return
	fx_rig(what)


@rpc("authority", "unreliable", "call_remote")
func fx_rig(what: String) -> void:
	var feet: Vector3 = player.global_position + Vector3.UP * 0.15
	var tint: Color = Abilities.class_def(str(player.class_id)).color
	match what:
		"":
			# Gliding: a thin trail, a few times a second.
			if Time.get_ticks_msec() > _trail_at:
				_trail_at = Time.get_ticks_msec() + 90
				Fx.sparks(self, feet, tint, 2, 0.35)
		"burst":
			Fx.flash(self, feet + Vector3.UP * 0.8, tint, 0.3)
			Fx.sparks(self, feet + Vector3.UP * 0.6, tint, 9, 0.9)
			Fx.cue("power_dash", feet, -5.0, 40.0)
		_:
			Fx.ring(self, feet, tint, 0.9, 0.25)
			Fx.sparks(self, feet, tint, 6, 0.6)
			Fx.cue("rig_jump", feet, -7.0, 30.0)


var _trail_at := 0


## Counts something this player did. Movement gear comes from it. camp is only given for a cleared camp.
func note_deed(what: String, camp: String = "") -> void:
	if not multiplayer.is_server():
		return
	if camp.is_empty():
		deeds[what] = int(deeds.get(what, 0)) + 1
	else:
		var seen: Array = deeds.get(what, [])
		if camp in seen:
			return
		seen.append(camp)
		deeds[what] = seen
	if what == "defeats" and is_instance_valid(_companion):
		var one: Dictionary = companions[companion_out]
		if Companions.win(one, int(player.level)):
			_companion.health.setup(Companions.max_health(one))
			_tell("%s is now level %d" % [one.name, one.level])
	for id: String in Rigs.RIGS:
		if not id in rigs and Rigs.earned(deeds, id):
			unlock_rig(id)
	player._mark_persist_dirty()


## Also used by quests, through grant({"rigs": [id]}).
func unlock_rig(id: String) -> void:
	if id in rigs or Rigs.rig(id).is_empty():
		return
	rigs.append(id)
	var slot := str(Rigs.rig(id).slot)
	if not rig_on.has(slot):
		rig_on[slot] = id
	_tell("New movement gear: %s. %s (N, Suit)" % [Rigs.rig(id).name, Rigs.rig(id).text])
	player._mark_persist_dirty()
	_push_state(true)


@rpc("any_peer", "reliable", "call_remote")
func request_rig(slot: String, id: String) -> void:
	if _from_owner():
		wear_rig(slot, id)


func wear_rig(slot: String, id: String) -> bool:
	if not Rigs.SLOTS.has(slot) or (not id.is_empty() and (not id in rigs or str(Rigs.rig(id).slot) != slot)):
		return false
	if id.is_empty():
		rig_on.erase(slot)
	else:
		rig_on[slot] = id
	player._mark_persist_dirty()
	_push_state(true)
	return true


func launch(push: Vector3) -> void:
	_boost = push
	# Long enough to pass the top of the jump, because normal movement would cut the climb short.
	_boost_left = maxf(0.22, push.y / Movement.GRAVITY * 1.5)


@rpc("authority", "reliable", "call_remote")
func client_launch(push: Vector3) -> void:
	launch(push)


# --- Weapons -------------------------------------------------------------------------------------

func handles(def: ItemDef) -> bool:
	return def != null and Arsenal.WEAPONS.has(def.id)


func held() -> Dictionary:
	var def: ItemDef = player._equipped_def()
	return Arsenal.weapon(def.id) if def else {}


func _from_owner() -> bool:
	return multiplayer.is_server() and multiplayer.get_remote_sender_id() == int(player.owner_peer_id)


@rpc("any_peer", "reliable", "call_remote")
func set_trigger(down: bool, aim: Vector3) -> void:
	if not _from_owner():
		return
	_trigger = down and str(player.held_by).is_empty()
	_trigger_lost = false
	_trigger_age = 0.0
	_aim = aim
	fight.told = false
	if down:
		_click = CLICK_MEMORY
	else:
		fight.released()


## The attack button has been down long enough for a heavy blow.
@rpc("any_peer", "reliable", "call_remote")
func hold_trigger() -> void:
	if _from_owner():
		fight.told = true


@rpc("any_peer", "unreliable_ordered", "call_remote")
func update_aim(aim: Vector3) -> void:
	if _from_owner():
		_aim = aim
		_trigger_age = 0.0
		# These only come while the button is down, so a hitch in the game must not end a held attack for good.
		if _trigger_lost and str(player.held_by).is_empty():
			_trigger = true
			_trigger_lost = false


@rpc("any_peer", "reliable", "call_remote")
func set_aiming(on: bool) -> void:
	if not _from_owner():
		return
	aiming = on
	var w := held()
	# Every blade can block. Only energy blades turn shots, and those need flux.
	_set_guard(on and str(w.get("kind", "")) == "blade" and (flux > 10.0 or not w.has("guard")))


func blade_lit() -> bool:
	return _lit_left > 0.0


## Energy blades are only a hilt until they are used. Fighting keeps them lit.
func light_blade(on: bool) -> void:
	var def: ItemDef = player._equipped_def()
	on = on and def != null and BladeLight.is_light(def.id)
	var was := (int(player.combat_flags) & BladeLight.LIT) != 0
	_lit_left = LIT_SEC if on else 0.0
	_lit_uid = str(player.equipped_uid) if on else ""
	if on != was:
		_refresh_speed()


func _set_guard(on: bool) -> void:
	if on:
		light_blade(true)
	on = on and fight.may_guard()
	if on == has_buff("guard"):
		return
	fight.guard_changed(on)
	if on:
		buffs["guard"] = 1.0
	else:
		buffs.erase("guard")
	_refresh_speed()


func _run_trigger(delta: float) -> void:
	_click = maxf(0.0, _click - delta)
	_trigger_age += delta
	if _trigger and _trigger_age > TRIGGER_TIMEOUT:
		_trigger = false
		_trigger_lost = true
	if not _trigger and _click <= 0.0:
		return
	var def: ItemDef = player._equipped_def()
	if handles(def) and use(def, _aim):
		_click = 0.0


## Fires, swings, throws or uses the held item once. Returns false while it is not ready.
func use(def: ItemDef, aim: Vector3) -> bool:
	if not multiplayer.is_server() or not player.is_alive() or player._attack_cd > 0.0 or player.harvest_left > 0.0:
		return false
	var w := Arsenal.weapon(def.id)
	refresh_weapon()
	if str(w.kind) == "blade":
		return _use_blade(def, w)
	if fight.motion() != null and not fight.motion().can_act("shoot"):
		return false
	player._attack_cd = float(w.cooldown) / attack_rate()
	match str(w.kind):
		"gun":
			_shoot(def, w, aim)
		"throw":
			if not _spend_one():
				return true
			player._play_action("throw")
			_throw(def.id, w, aim, 0.0)
		"heal":
			_use_supply(w)
		"snare":
			_throw_snare(w, aim)
	return true


func _spend_one() -> bool:
	var item: ItemInstance = player.inventory.get_item(player.equipped_uid)
	if item == null:
		return false
	item.quantity -= 1
	if item.quantity <= 0:
		player.inventory.remove(player.equipped_uid)
		player.equipped_uid = ""
		player.magazine = 0
	player._push_inventory()
	player._push_stats()
	player._mark_persist_dirty()
	return true


func _throw_snare(w: Dictionary, aim: Vector3) -> void:
	var from: Vector3 = player._muzzle()
	var dir := CombatRays.direction(from, player._yaw, aim)
	var enemy := CombatRays.shot_target(player.get_world_3d().direct_space_state, from, dir, float(w.range), get_tree().get_nodes_in_group("enemy"))
	if enemy == null:
		_tell("Aim at a weakened creature or drone")
		return
	var why := Companions.refusal(enemy, int(player.level), companions.size())
	if not why.is_empty():
		_tell(why)
		return
	var id := str(enemy.kind_id)
	var luck := Companions.chance(id, Companions.share(enemy), enemy.is_stunned())
	if not _spend_one():
		return
	player._play_action("throw")
	fx_line.rpc(from, _middle(enemy), w.color)
	if randf() > luck:
		_tell("The %s shook the snare off" % Bestiary.kind(id).name)
		return
	bond(enemy)


## The wild one is gone and joins this player. It comes out at once when nobody else is out.
func bond(enemy: Node3D) -> void:
	var id := str(enemy.kind_id)
	fx_power.rpc("supply", enemy.global_position, Vector3.ZERO, PackedVector3Array(), Bestiary.kind(id).color)
	enemy.leave_with_player()
	companions.append(Companions.make(id))
	if companion_out < 0:
		call_companion(companions.size() - 1)
	_tell("%s joined you. Name it on the Companions page ({class_menu})" % Bestiary.kind(id).name)
	player._mark_persist_dirty()
	_push_state(true)


@rpc("any_peer", "reliable", "call_remote")
func request_companion(index: int) -> void:
	if _from_owner():
		call_companion(index)


@rpc("any_peer", "reliable", "call_remote")
func request_companion_name(index: int, text: String) -> void:
	if _from_owner() and index >= 0 and index < companions.size():
		companions[index].name = Companions.clean_name(text, companions[index].kind)
		player._mark_persist_dirty()
		_push_state(true)


@rpc("any_peer", "reliable", "call_remote")
func request_companion_release(index: int) -> void:
	if not _from_owner() or index < 0 or index >= companions.size():
		return
	release_companion(index)


func release_companion(index: int) -> void:
	if companion_out == index:
		call_companion(-1)
	elif companion_out > index:
		companion_out -= 1
	companions.remove_at(index)
	player._mark_persist_dirty()
	_push_state(true)


## Calls one, or sends the present one away with -1. A beaten one still needs its rest.
func call_companion(index: int) -> void:
	if index >= companions.size():
		return
	_put_companion_away()
	companion_out = maxi(-1, index)
	player._mark_persist_dirty()
	_push_state(true)


func companion_down() -> void:
	_companion_rest = Companions.REST_SEC
	_tell("%s is hurt and rests for %d seconds" % [companions[companion_out].name, int(Companions.REST_SEC)])
	_put_companion_away.call_deferred()


func _put_companion_away() -> void:
	if is_instance_valid(_companion):
		_companion.queue_free()
	_companion = null


## Riders, swimmers and the dead have no companion beside them. It returns by itself.
func _run_companion(delta: float) -> void:
	_companion_rest = maxf(0.0, _companion_rest - delta)
	var wanted: bool = companion_out >= 0 and _companion_rest <= 0.0 and player.is_alive() and player.riding == null and int(player.locomotion) not in [8, 9]
	if not wanted:
		if _companion != null:
			_put_companion_away()
		return
	if not is_instance_valid(_companion):
		_companion = Companion.new()
		_companion.name = "Companion"
		_companion.kit = self
		_companion.player = player
		_companion.one = companions[companion_out]
		_companion.top_level = true
		add_child(_companion)
	_companion_sync -= delta
	if _companion_sync > 0.0 or not _companion.is_alive():
		return
	_companion_sync = 0.08
	var one: Dictionary = companions[companion_out]
	var state := [one.kind, one.name, one.level, _companion.global_position, _companion.yaw(), _companion.state, _companion.health.current / _companion.health.max_health, _companion.shown]
	# Only players who are in the world already have this node.
	var here := multiplayer.get_peers()
	for node in get_tree().get_nodes_in_group("player"):
		var peer := int(node.owner_peer_id)
		if here.has(peer) and (node as Node3D).global_position.distance_to(_companion.global_position) < 90.0:
			show_companion.rpc_id(peer, state)
	_companion.shown = []


@rpc("authority", "unreliable_ordered", "call_remote")
func show_companion(state: Array) -> void:
	if is_instance_valid(_companion_view) and _companion_view.kind_id != str(state[0]):
		_companion_view.leave()
		_companion_view = null
	if not is_instance_valid(_companion_view) or _companion_view.is_queued_for_deletion():
		_companion_view = CompanionView.new()
		_companion_view.kind_id = str(state[0])
		add_child(_companion_view)
	_companion_view.show_state(state)


func companion_hit(enemy: Node3D, amount: float, at: Vector3) -> void:
	var before := float(enemy.health.current)
	enemy.server_receive_damage(amount, int(player.owner_peer_id))
	var after := float(enemy.health.current)
	var id := enemy.get_instance_id()
	var entry: Dictionary = _hits.get(id, {"at": at, "amount": 0.0, "crit": false, "dead": false})
	entry.amount += maxf(before - after, 0.0)
	entry.dead = after <= 0.0
	_hits[id] = entry


func _use_supply(w: Dictionary) -> void:
	var health: Health = player._health
	var full: bool = (not w.has("heal") or health.current >= health.max_health) and (not w.has("flux") or flux >= max_flux)
	if full:
		if _owner_online():
			player.client_harvest_message.rpc_id(int(player.owner_peer_id), "Already full")
		return
	if not _spend_one():
		return
	player._play_action("throw")
	heal(float(w.get("heal", 0.0)) * (1.0 + mod("heal")))
	flux = minf(max_flux, flux + float(w.get("flux", 0.0)))
	fx_power.rpc("supply", player.global_position, Vector3.ZERO, PackedVector3Array(), w.color)


func reload() -> bool:
	var def: ItemDef = player._equipped_def()
	if def != null and BladeLight.is_light(def.id):
		# A blade has nothing to load, so the same key lights it or puts it out.
		if has_buff("guard"):
			_set_guard(false)
		light_blade(not blade_lit())
		return true
	if not handles(def) or not player._autoload_magazine():
		return false
	player._attack_cd = RELOAD_SECONDS / (1.0 + _buff_sum("rate") + mod("reload"))
	player._play_action("reload")
	fx_cue.rpc("reload_" + Arsenal.handling(Arsenal.weapon(def.id)), player._muzzle(), -5.0, 30.0)
	player._push_inventory()
	player._push_stats()
	return true


var _dry_told := 0 # when to say again that the gun is empty


func _shoot(def: ItemDef, w: Dictionary, aim: Vector3) -> void:
	if player.magazine <= 0:
		if not reload():
			player._attack_cd = 0.4
			if Time.get_ticks_msec() > _dry_told and player.inventory.count_def(def.ammo_def) <= 0:
				_dry_told = Time.get_ticks_msec() + 15000
				_tell("Out of ammo: %s. Any market sells it, and you can make it in your bag." % Items.catalog().get_def(def.ammo_def).display_name)
			fx_cue.rpc("empty_" + Arsenal.handling(w), player._muzzle(), -6.0, 20.0)
			player._push_stats()
		return
	_drop_cloak()
	var burst := mini(int(w.get("burst", 1)), player.magazine)
	player.magazine -= burst
	player._push_stats()
	for i in burst:
		if i > 0:
			await get_tree().create_timer(0.065).timeout
			if not is_inside_tree() or not player.is_alive():
				return
		player._play_action("shoot")
		_discharge(def, w, _aim if _trigger else aim)


func _discharge(def: ItemDef, w: Dictionary, aim: Vector3) -> void:
	var from: Vector3 = player._muzzle()
	var straight := CombatRays.direction(from, player._yaw, aim)
	var style := str(w.get("style", "bolt"))
	if style == "orb":
		_launch_shot({
			"kind": "orb", "item": def.id, "from": from + straight * 0.8, "velocity": straight * float(w.speed), "color": w.color,
			"splash": float(w.splash), "damage": _gun_damage(w), "knock": float(w.get("knock", 0.0)), "life": 5.0,
			"slow": float(w.get("slow", 0.0)), "stun": float(w.get("stun", 0.0)), "burn": float(w.get("burn", 0.0)),
		})
		fx_shot.rpc(def.id, PackedVector3Array(), PackedByteArray())
		return
	var spread := float(w.get("spread", 0.25)) * (0.45 if aiming else 1.0)
	var ends := PackedVector3Array()
	var landed := PackedByteArray()
	var space := player.get_world_3d().direct_space_state
	for i in int(w.get("pellets", 1)):
		var dir := _scatter(straight, spread)
		var end := from + dir * float(w.range)
		var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, CombatRays.WORLD_MASK))
		if not wall.is_empty():
			end = wall.position
		var struck := CombatRays.shot_targets(space, from, end, get_tree().get_nodes_in_group("enemy"))
		if style != "rail" and struck.size() > 1:
			struck.resize(1)
		for hit: Dictionary in struck:
			deal(hit.enemy, _gun_damage(w), _effects(w, dir))
			_extra_hits(w, hit.enemy, hit.point)
		if not struck.is_empty() and style != "rail":
			end = struck[0].point
		ends.append(end)
		landed.append(1 if not struck.is_empty() else (2 if not wall.is_empty() else 0))
	fx_shot.rpc(def.id, ends, landed)


func _gun_damage(w: Dictionary) -> float:
	return (float(w.damage) + float(player.strength) * (0.5 if not w.has("pellets") else 0.1)) * _weapon_strength("gun")


func _weapon_strength(kind: String) -> float:
	return (1.0 + float(_weapon_bonus.get("base", 0.0))) * (1.0 + mod(kind) + mod("damage") + _buff_sum("damage"))


func _effects(w: Dictionary, dir: Vector3) -> Dictionary:
	var out := {"dir": dir}
	for key: String in ["burn", "slow", "stun", "knock", "drain"]:
		if w.has(key):
			out[key] = w[key]
	if mod("burn_hit") > 0.0:
		out.burn = float(out.get("burn", 0.0)) + mod("burn_hit")
	return out


## Chain lightning and small blasts that some weapons add to a hit.
func _extra_hits(w: Dictionary, enemy: Node3D, at: Vector3) -> void:
	if w.has("splash"):
		blast(at, float(w.splash), float(w.damage) * 0.5, {"burn": w.get("burn", 0.0)}, w.color, enemy)
	var taken: Array = [enemy]
	for i in int(w.get("chain", 0)):
		var next := _nearest_enemy(at, 7.0, taken)
		if next == null:
			return
		taken.append(next)
		var spot := _middle(next)
		deal(next, float(w.damage) * 0.6, {"stun": 0.4})
		fx_power.rpc("arc", at, Vector3.ZERO, PackedVector3Array([spot]), w.color)
		at = spot


func _scatter(dir: Vector3, degrees: float) -> Vector3:
	if degrees <= 0.0:
		return dir
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	var side := dir.cross(up).normalized()
	var lift := side.cross(dir)
	var amount := tan(deg_to_rad(degrees)) * sqrt(randf())
	var turn := randf() * TAU
	return (dir + side * cos(turn) * amount + lift * sin(turn) * amount).normalized()


func attack_rate() -> float:
	return 1.0 + _buff_sum("rate") + mod("rate")


func trigger_held() -> bool:
	return _trigger


## Seconds an order from this player takes to be answered.
func player_delay() -> float:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null or not multiplayer.is_server() or not _owner_online():
		return 0.0
	var link := peer.get_peer(int(player.owner_peer_id))
	return 0.0 if link == null else link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) / 1000.0


func _use_blade(def: ItemDef, w: Dictionary) -> bool:
	if _in_reach(w, LUNGE_M).is_empty():
		for node in get_tree().get_nodes_in_group("resource_node"):
			if node.has_method("can_reach") and node.can_reach(player.global_position):
				player._attack_cd = float(w.cooldown)
				player._begin_harvest(node)
				return true
	if not fight.press(def, w):
		return false
	light_blade(true)
	_set_guard(false)
	_drop_cloak()
	fx_swing.rpc(def.id)
	if w.has("guard"):
		_swung_msec = Time.get_ticks_msec()
	return true


## Everyone a blade touches now, nearest first. Fast enemies get the way they came while the order was under way.
func _in_reach(w: Dictionary, extra: float = 0.0) -> Array[Node3D]:
	var forward: Vector3 = player._aim_forward()
	var struck: Array[Node3D] = []
	var late := minf(player_delay() * 0.5, Tempo.LAG_MAX)
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or not CombatRays.is_living(enemy):
			continue
		var to_enemy := enemy.global_position - player.global_position
		if absf(to_enemy.y) > 2.6:
			continue
		to_enemy.y = 0.0
		var pace: Vector3 = enemy.get("velocity") if enemy is CharacterBody3D else Vector3.ZERO
		var reach := float(w.range) + float(CombatRays.body_of(enemy).radius) - 0.35 + extra + Vector2(pace.x, pace.z).length() * late
		if to_enemy.length() > reach or not _sees(enemy):
			continue
		if not w.has("sweep") and to_enemy.length() > 0.4 and forward.dot(to_enemy.normalized()) < 0.2:
			continue
		struck.append(enemy)
	struck.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(player.global_position) < b.global_position.distance_squared_to(player.global_position))
	return struck


## The moment an attack lands. move says how hard: damage, poise, knock, reach and crit. Returns how many it hit.
func blade_hits(def: ItemDef, w: Dictionary, move: Dictionary) -> int:
	var struck := _in_reach(w, float(move.reach))
	if struck.is_empty():
		return 0
	fx_cue.rpc(Arsenal.landing(def.id), _middle(struck[0]), -3.0, 45.0)
	var most := struck.size() if w.has("sweep") else 2
	var names: Array[NodePath] = []
	for enemy in struck.slice(0, most):
		names.append(enemy.get_path())
	fx_contact.rpc(names, fight.heavy)
	for i in mini(most, struck.size()):
		var opts := _effects(w, (struck[i].global_position - player.global_position).normalized())
		opts.crit = move.crit
		opts.at = _middle(struck[i])
		opts.poise = move.poise
		opts.knock = maxf(float(opts.get("knock", 0.0)), float(move.knock))
		deal(struck[i], (float(w.damage) + float(player.strength)) * _weapon_strength("melee") * float(move.damage), opts)
	return mini(most, struck.size())


## Starts a lunge when nobody is in reach but somebody is close. True if it did.
func lunge_at(w: Dictionary) -> bool:
	if not _in_reach(w).is_empty():
		return false
	var before := _next_lunge
	_lunge(player._aim_forward(), float(w.range))
	return _next_lunge != before


func show_guard(what: String, attacker: Node3D) -> void:
	fx_guard.rpc(what, player._muzzle() + player._aim_forward() * 0.5)
	if what == "parry" and is_instance_valid(attacker):
		fx_line.rpc(player._muzzle() + player._aim_forward() * 0.5, _middle(attacker), Color(1.0, 0.95, 0.7))


## This player was struck by an enemy: the body gives way, and a blow throws sparks.
@rpc("authority", "unreliable", "call_remote")
func fx_struck(from: Vector3, amount: float) -> void:
	var power := clampf(amount / maxf(player._health.max_health, 1.0) * 4.0, 0.25, 0.7)
	Flinch.hit(player, from, power)
	var chest: Vector3 = player.global_position + Vector3.UP * 1.15
	if from.distance_to(player.global_position) < 5.0:
		Fx.sparks(self, chest + (from - player.global_position).normalized() * 0.3, Color(1.0, 0.7, 0.35), 6, 0.5)


@rpc("authority", "unreliable", "call_remote")
func fx_guard(what: String, at: Vector3) -> void:
	var color := Color(1.0, 0.95, 0.7) if what == "parry" else Color(1.0, 0.3, 0.15)
	Fx.flash(self, at, color, 0.35)
	Fx.sparks(self, at, color, 18, 1.4)
	Fx.word(self, at + Vector3.UP * 0.5, "Parry" if what == "parry" else "Guard broken", color)
	Fx.cue("blade_turn" if what == "parry" else "shield_break", at, 2.0)


## A swing that falls just short carries the player to the enemy they face.
func _lunge(forward: Vector3, reach: float) -> void:
	if Time.get_ticks_msec() < _next_lunge or _boost_left > 0.0:
		return
	var best: Node3D = null
	var best_gap := LUNGE_M
	var way := Vector3.ZERO
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy == null or not CombatRays.is_living(enemy):
			continue
		var to_enemy := enemy.global_position - player.global_position
		if absf(to_enemy.y) > 2.6:
			continue
		to_enemy.y = 0.0
		var gap := to_enemy.length() - float(CombatRays.body_of(enemy).radius) - reach * 0.6
		if gap < best_gap and forward.dot(to_enemy.normalized()) > 0.8 and _sees(enemy):
			best = enemy
			best_gap = gap
			way = to_enemy.normalized()
	if best == null or best_gap <= 0.0:
		return
	_next_lunge = Time.get_ticks_msec() + LUNGE_WAIT_MSEC
	var push := way * clampf(best_gap / 0.2, 5.0, 24.0)
	launch(push)
	_boost_hit = {}
	if _owner_online():
		client_launch.rpc_id(int(player.owner_peer_id), push)
	fx_power.rpc("dash", player.global_position, way, PackedVector3Array(), held().get("color", Color.WHITE))


func _throw(item: String, w: Dictionary, aim: Vector3, turn: float) -> void:
	_drop_cloak()
	var from: Vector3 = player._muzzle() + Vector3.UP * 0.4
	var dir := CombatRays.direction(from, player._yaw, aim)
	dir = Basis(Vector3.UP, turn) * dir
	var shot := {
		"kind": "grenade", "item": item, "from": from + dir * 0.5, "velocity": dir * 15.0 + Vector3.UP * 4.5, "gravity": 16.0, "color": w.color,
		"splash": float(w.splash), "damage": float(w.damage), "knock": float(w.get("knock", 0.0)), "life": float(w.get("fuse", 1.6)),
	}
	for key: String in ["slow", "stun"]:
		if w.has(key):
			shot[key] = w[key]
	if w.has("mine"):
		shot.mine = true
		shot.life = 90.0
		shot.velocity = dir * 6.0 + Vector3.UP * 2.0
	fx_cue.rpc("mine_arm" if w.has("mine") else "throw", from, -5.0, 30.0)
	_launch_shot(shot)


func _launch_shot(shot: Dictionary) -> void:
	_next_shot += 1
	spawn_shot.rpc(_next_shot, shot)


@rpc("authority", "reliable", "call_local")
func spawn_shot(id: int, shot: Dictionary) -> void:
	var node := Projectile.new()
	node.name = "Shot%d" % id
	node.kit = self
	node.shot_id = id
	node.data = shot
	_shots[id] = node
	add_child(node)


## Called by the server's copy of a projectile when it goes off.
func detonate(shot: Node3D) -> void:
	if not _shots.has(shot.shot_id):
		return
	var data: Dictionary = shot.data
	var opts := {}
	for key: String in ["slow", "stun", "knock", "burn"]:
		if data.has(key):
			opts[key] = data[key]
	var at := shot.global_position
	end_shot.rpc(shot.shot_id)
	blast(at, float(data.splash) * (1.0 + mod("blast")), float(data.damage) * (1.0 + mod("blast")), opts, data.color)


@rpc("authority", "reliable", "call_local")
func end_shot(id: int) -> void:
	var node: Node = _shots.get(id)
	_shots.erase(id)
	if node != null and is_instance_valid(node):
		node.queue_free()


# --- Damage --------------------------------------------------------------------------------------

func deal(enemy: Node3D, amount: float, opts: Dictionary = {}) -> void:
	if enemy == null or not is_instance_valid(enemy) or not CombatRays.is_living(enemy):
		return
	var crit: bool = bool(opts.get("crit", false)) or has_buff("deadeye") or randf() < BASE_CRIT + mod("crit_chance")
	var total := amount
	if crit:
		total *= CRIT_DAMAGE + mod("crit")
	if not _relic.is_empty() and not opts.has("plain"):
		opts = _relic_hit(enemy, total, opts)
	if enemy.has_method("server_apply_status"):
		total *= 1.25 if enemy.is_marked() else 1.0
		var reaction := Reactions.find(enemy._status, opts) if not opts.has("plain") and Time.get_ticks_msec() > enemy.reacts_at else ""
		if not reaction.is_empty():
			opts = opts.duplicate()
			total *= _react(enemy, reaction, total, opts)
		enemy.server_apply_status(opts, int(player.owner_peer_id))
		enemy.server_wear(float(opts.get("poise", total * Tempo.SHOT_POISE)))
	var before := float(enemy.health.current) if enemy.get("health") != null else 0.0
	enemy.server_receive_damage(total, int(player.owner_peer_id))
	var after := float(enemy.health.current) if enemy.get("health") != null else 0.0
	var drain := float(opts.get("drain", 0.0)) + mod("lifesteal")
	if drain > 0.0:
		heal((before - after) * drain)
	if before > 0.0 and after <= 0.0:
		flux = minf(max_flux, flux + mod("kill_flux"))
		if _relic.get("name", "") == Relics.RELICS.hunger.name:
			heal(player._health.max_health * 0.12)
		elif _relic.get("name", "") == Relics.RELICS.pyre.name and not opts.has("plain"):
			blast.call_deferred(_middle(enemy), 4.5, 30.0 + 5.0 * float(player.level), {"plain": true, "knock": 5.0}, Color(1.0, 0.5, 0.15))
		if mod("overkill") > 0.0:
			add_buff("overkill", 5.0)
	var id := enemy.get_instance_id()
	var spot: Vector3 = opts.get("at", _middle(enemy))
	var entry: Dictionary = _hits.get(id, {"at": spot, "amount": 0.0, "crit": false, "dead": false})
	entry.amount += maxf(before - after, 0.0)
	entry.crit = entry.crit or crit
	entry.dead = after <= 0.0
	_hits[id] = entry


## Counts hits for relic weapons and adds their effect when it is due.
func _relic_hit(enemy: Node3D, amount: float, opts: Dictionary) -> Dictionary:
	if not _relic.has("every"):
		return opts
	_relic_hits += 1
	if _relic_hits < int(_relic.every):
		return opts
	_relic_hits = 0
	opts = opts.duplicate()
	match str(_relic.name):
		Relics.RELICS.winter.name:
			opts["slow"] = maxf(3.0, float(opts.get("slow", 0.0)))
		Relics.RELICS.static.name:
			opts["stun"] = maxf(0.8, float(opts.get("stun", 0.0)))
		Relics.RELICS.arc.name:
			var from := _middle(enemy)
			var left := 2
			for other in _enemies_near(from, 8.0):
				if other != enemy and left > 0:
					left -= 1
					deal(other, amount * 0.5, {"plain": true})
					fx_line.rpc(from, _middle(other), Color(0.6, 0.8, 1.0))
	return opts


## Two effects meet on one enemy. Returns how much stronger the hit gets.
func _react(enemy: Node3D, id: String, amount: float, opts: Dictionary) -> float:
	var kind: Dictionary = Reactions.KINDS[id]
	var bonus := 1.0 + mod("react")
	enemy.reacts_at = Time.get_ticks_msec() + Reactions.PAUSE_MSEC
	for used: String in ["slow", "burn"] if str(kind.uses).is_empty() else [str(kind.uses)]:
		enemy._status.erase(used)
		opts.erase(used)
	if kind.has("stun"):
		opts["stun"] = maxf(float(opts.get("stun", 0.0)), float(kind.stun))
	var spot := _middle(enemy)
	fx_reaction.rpc(id, spot)
	if kind.has("blast"):
		var around := (amount * float(kind.blast[1]) + float(kind.blast[2]) + float(player.level)) * bonus
		blast.call_deferred(spot, float(kind.blast[0]), around, {"plain": true, "knock": 4.0}, kind.color)
	return 1.0 + (float(kind.mul) - 1.0) * bonus


@rpc("authority", "unreliable", "call_remote")
func fx_reaction(id: String, at: Vector3) -> void:
	var kind: Dictionary = Reactions.KINDS.get(id, {})
	if kind.is_empty():
		return
	Fx.burst(self, at, kind.color, 1.3)
	Fx.word(self, at + Vector3.UP * 0.9, str(kind.name), kind.color)
	Fx.sound("impactMetal_003" if id == "shatter" else "explosionCrunch_002", at, 2.0)


func _flush_hits() -> void:
	if _hits.is_empty():
		return
	if _owner_online():
		for entry: Dictionary in _hits.values():
			client_hit.rpc_id(int(player.owner_peer_id), entry.at, entry.amount, entry.crit, entry.dead)
	_hits.clear()


func blast(at: Vector3, radius: float, damage: float, opts: Dictionary, color: Color, skip: Node3D = null) -> void:
	fx_blast.rpc(at, color, radius)
	for enemy in _enemies_near(at, radius):
		if enemy == skip:
			continue
		var spot := _middle(enemy)
		if not CombatRays.clear_line(player.get_world_3d().direct_space_state, at + Vector3.UP * 0.25, spot):
			continue
		var push := opts.duplicate()
		push.dir = (spot - at).normalized()
		var falloff := lerpf(1.0, 0.45, clampf(at.distance_to(spot) / maxf(radius, 0.1), 0.0, 1.0))
		deal(enemy, damage * falloff, push)


func turret_fire(turret: Node3D, from: Vector3, target: Node3D, at: Vector3) -> void:
	deal(target, 9.0 * (1.0 + mod("gun")), {"at": at})
	fx_line.rpc(from, at, turret.color)


## Takes incoming damage before it reaches health and returns what is left.
func absorb(amount: float) -> float:
	var left := amount
	if left <= 0.0:
		return left
	_shield_wait = maxf(1.0, SHIELD_DELAY - mod("shield_delay"))
	if blade_lit():
		light_blade(true)
	if has_buff("bulwark"):
		left *= 0.25
	elif has_buff("juggernaut"):
		left *= 0.4
	if has_buff("guard"):
		left *= 0.25 if held().has("guard") else 0.45
		if held().has("guard"):
			flux = maxf(0.0, flux - amount * 0.4)
		fx_power.rpc("guard", player._muzzle() + player._aim_forward() * 0.5, Vector3.ZERO, PackedVector3Array(), held().get("color", Color.WHITE))
	for dome in get_tree().get_nodes_in_group("shield_dome"):
		if (dome as Node3D).global_position.distance_to(player.global_position) < Deployable.DOME_RADIUS:
			left *= 0.3
			break
	left *= 1.0 - clampf(float(_totals.get("resist", 0.0)) + mod("resist"), 0.0, 0.75)
	if shield > 0.0:
		var taken := minf(shield, left)
		shield -= taken
		left -= taken
		fx_shield.rpc(shield <= 0.0)
	if left >= player._health.current and mod("last_stand") > 0.0 and _last_stand_wait <= 0.0:
		_last_stand_wait = 90.0
		shield = max_shield
		fx_power.rpc("wave", player.global_position, Vector3(4, 0, 0), PackedVector3Array(), Color(0.4, 0.8, 1.0))
		_tell("Last Stand")
		return maxf(0.0, player._health.current - 1.0)
	return left


## An arc blade held on guard sends a shot back where it came from.
func turn_shot(shooter: Node3D, amount: float) -> bool:
	var guarded := has_buff("guard") and held().has("guard")
	var lucky := Time.get_ticks_msec() - _swung_msec < 600 and randf() < SWING_TURNS and held().has("guard")
	if shooter == null or not (guarded or lucky):
		return false
	var to_shooter := shooter.global_position - player.global_position
	to_shooter.y = 0.0
	if player._aim_forward().dot(to_shooter.normalized()) < 0.3:
		return false
	if guarded:
		flux = maxf(0.0, flux - 4.0)
	var at := _middle(shooter)
	fx_line.rpc(player._muzzle() + player._aim_forward() * 0.5, at, Color(1.0, 0.3, 0.2))
	fx_power.rpc("guard", player._muzzle() + player._aim_forward() * 0.5, Vector3.ZERO, PackedVector3Array(), held().get("color", Color.WHITE))
	deal(shooter, amount * 2.5, {"at": at})
	return true


func _middle(enemy: Node3D) -> Vector3:
	var body := CombatRays.body_of(enemy)
	return (body.low + body.high) * 0.5


## Any open part of the enemy counts, because big ones often stand half behind something.
func _sees(enemy: Node3D) -> bool:
	var space := player.get_world_3d().direct_space_state
	var from: Vector3 = player._muzzle()
	var middle := _middle(enemy)
	if CombatRays.clear_line(space, from, middle):
		return true
	var radius := float(CombatRays.body_of(enemy).radius)
	if radius < 0.7:
		return false
	var near := Vector3(from.x - middle.x, 0.0, from.z - middle.z)
	var side := near.normalized() * minf(radius * 0.9, near.length())
	return CombatRays.clear_line(space, from, Vector3(middle.x, from.y, middle.z) + side) or CombatRays.clear_line(space, from, middle + side)


func _enemies_near(at: Vector3, radius: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("enemy"):
		if node is Node3D and CombatRays.is_living(node) and _middle(node).distance_to(at) <= radius:
			out.append(node)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _middle(a).distance_squared_to(at) < _middle(b).distance_squared_to(at))
	return out


func _nearest_enemy(at: Vector3, radius: float, skip: Array) -> Node3D:
	for enemy in _enemies_near(at, radius):
		if not enemy in skip:
			return enemy
	return null


func _enemies_ahead(radius: float, facing: float) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var from: Vector3 = player._muzzle()
	var dir := CombatRays.direction(from, player._yaw, _aim)
	for enemy in _enemies_near(from, radius):
		if dir.dot((_middle(enemy) - from).normalized()) >= facing and _sees(enemy):
			out.append(enemy)
	return out


func _allies_near(radius: float) -> Array[Node]:
	return get_tree().get_nodes_in_group("player").filter(func(ally: Node) -> bool:
		return (ally as Node3D).global_position.distance_to(player.global_position) <= radius and ally.is_alive())


func _drop_cloak() -> void:
	if has_buff("cloak"):
		buffs.erase("cloak")
		_refresh_speed()


func add_buff(id: String, time: float) -> void:
	buffs[id] = maxf(float(buffs.get(id, 0.0)), time)
	_refresh_speed()


# --- Powers --------------------------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request_power(index: int, aim: Vector3) -> void:
	if _from_owner():
		_aim = aim
		use_power(index)


func use_power(index: int) -> bool:
	var power := self.power(index)
	if not power_unlocked(index):
		_tell("Reach mastery %d with this class to unlock %s" % [Talents.ULTIMATE_AT, power.name])
		return false
	if power.is_empty() or not player.is_alive() or player.harvest_left > 0.0 or cooldowns[index] > 0.0 or not str(player.held_by).is_empty():
		return false
	# A blow under way comes first. Its recovery may be cut short by a power, as by a dodge.
	if fight.busy() or (fight.motion() != null and fight.motion().act != Motion.NONE):
		return false
	if flux < float(power.cost):
		_tell("Not enough flux")
		return false
	if not _run_power(power):
		return false
	if power.has("also"):
		_run_also(power.also)
	if randf() >= mod("echo"):
		flux -= float(power.cost)
	cooldowns[index] = float(power.cool) * (1.0 - minf(0.5, mod("cooldown")))
	_push_state(true)
	return true


## Explains each elite trait the first time this player meets it.
func learn_trait(id: String) -> void:
	if not id in _traits_met:
		_traits_met.append(id)
		_tell(str(load("res://game/combat/bestiary.gd").trait_def(id).tip))


## What the chosen form of a power adds to it.
func _run_also(extra: Dictionary) -> void:
	var color: Color = Abilities.class_def(str(player.class_id)).color
	if extra.has("heal"):
		heal(float(extra.heal) * (1.0 + mod("heal")))
	if extra.has("shield"):
		shield = minf(max_shield, shield + float(extra.shield))
	if extra.has("heal") or extra.has("shield"):
		fx_power.rpc("heal", player.global_position, Vector3.ZERO, PackedVector3Array(), color)
	if extra.has("flux"):
		flux = minf(max_flux, flux + float(extra.flux))
	if extra.has("buff"):
		add_buff(str(extra.buff[0]), float(extra.buff[1]))
	if extra.has("blast"):
		var at: Vector3 = player.global_position
		var amount := (float(extra.blast[1]) + float(player.level)) * (1.0 + mod("power"))
		for enemy in _enemies_near(player._muzzle(), float(extra.blast[0])):
			deal(enemy, amount, {"dir": (enemy.global_position - at).normalized(), "stun": extra.blast[2], "knock": extra.blast[3]})
		fx_power.rpc("wave", at, Vector3(float(extra.blast[0]), 0, 0), PackedVector3Array(), color)


func _tell(text: String) -> void:
	if _owner_online():
		player.client_harvest_message.rpc_id(int(player.owner_peer_id), text)


func _run_power(p: Dictionary) -> bool:
	var color: Color = Abilities.class_def(str(player.class_id)).color
	var strength := 1.0 + mod("power")
	var at: Vector3 = player.global_position
	var chest: Vector3 = player._muzzle()
	var aim_dir := CombatRays.direction(chest, player._yaw, _aim)
	var damage := (float(p.get("damage", 0.0)) + float(player.level)) * strength
	if str(p.do) in ["wave", "cone", "lightning", "grip", "missiles", "blade_throw", "orbital", "cyclone", "singularity"]:
		_drop_cloak()
	match str(p.do):
		"heal_self":
			if player._health.current >= player._health.max_health:
				_tell("Already at full health")
				return false
			heal(float(p.amount))
			fx_power.rpc("heal", at, Vector3.ZERO, PackedVector3Array(), color)
		"heal_area":
			var spots := PackedVector3Array()
			for ally in _allies_near(float(p.radius)):
				var other: Node = ally.get_node("Kit")
				other.heal(float(p.amount) * (1.0 + mod("heal")))
				if p.has("shields"):
					other.shield = other.max_shield
				spots.append(ally.global_position)
			fx_power.rpc("heal_area", at, Vector3(float(p.radius), 0, 0), spots, color)
		"buff":
			add_buff(str(p.buff), float(p.time))
			fx_power.rpc("buff", at, Vector3.ZERO, PackedVector3Array(), Abilities.BUFFS[p.buff].color)
		"buff_area":
			for ally in _allies_near(float(p.radius)):
				ally.get_node("Kit").add_buff(str(p.buff), float(p.time))
			fx_power.rpc("heal_area", at, Vector3(float(p.radius), 0, 0), PackedVector3Array(), Abilities.BUFFS[p.buff].color)
		"throw":
			player._play_action("throw")
			var count := int(p.count)
			for i in count:
				_throw(str(p.item), Arsenal.weapon(str(p.item)), _aim, (i - (count - 1) * 0.5) * 0.2)
		"wave":
			player._play_action("slam" if p.id == "ground_slam" else "power_push")
			for enemy in _enemies_near(chest, float(p.radius)):
				var out := (enemy.global_position - at).normalized()
				deal(enemy, damage, _power_effects(p, out))
			fx_power.rpc("wave", at, Vector3(float(p.radius), 0, 0), PackedVector3Array(), color)
		"cone":
			player._play_action("power_push")
			if p.has("mend"):
				shield = minf(max_shield, shield + float(p.mend))
			for enemy in _enemies_ahead(float(p.radius), 0.55):
				deal(enemy, damage, _power_effects(p, (_middle(enemy) - chest).normalized()))
			fx_power.rpc("pull" if float(p.knock) < 0.0 else "push", chest, aim_dir * float(p.radius), PackedVector3Array(), color)
		"lightning":
			player._play_action("power_cast")
			var chain := PackedVector3Array()
			var struck: Array = []
			var ahead := _enemies_ahead(float(p.radius), 0.75)
			if ahead.is_empty():
				chain.append(chest + aim_dir * float(p.radius) * 0.6)
			else:
				var link: Node3D = ahead[0]
				while link != null and struck.size() < int(p.count):
					struck.append(link)
					chain.append(_middle(link))
					deal(link, damage * pow(0.85, struck.size() - 1), _power_effects(p, aim_dir))
					link = _nearest_enemy(chain[-1], 9.0, struck)
			fx_power.rpc("lightning", chest, aim_dir, chain, color)
		"grip":
			var ahead := _enemies_ahead(float(p.radius), 0.8)
			if ahead.is_empty():
				_tell("No target")
				return false
			player._play_action("power_cast")
			var victim := ahead[0]
			if victim.has_method("server_apply_status"):
				victim.server_apply_status({"lift": float(p.time)}, int(player.owner_peer_id))
			fx_power.rpc("grip", chest, aim_dir, PackedVector3Array([_middle(victim) + Vector3.UP * 1.2]), color)
			_crush(victim, damage, float(p.time), float(p.drain))
		"dash":
			player._play_action("leap" if float(p.lift) > 5.0 else "dash")
			var flat := Vector3(aim_dir.x, 0, aim_dir.z).normalized()
			var wish: Vector2 = player._wish
			if wish.length() > 0.2 and float(p.lift) < 5.0:
				flat = (Basis(Vector3.UP, player._yaw) * Vector3(wish.x, 0, wish.y)).normalized()
			var push := flat * float(p.speed) + Vector3.UP * float(p.lift)
			launch(push)
			_boost_hit = {}
			if _owner_online():
				client_launch.rpc_id(int(player.owner_peer_id), push)
			fx_power.rpc("dash", at, flat, PackedVector3Array(), color)
			if p.id == "rocket_jump":
				blast(at + Vector3.UP * 0.2, 5.0 * (1.0 + mod("blast")), damage, {"knock": p.knock}, color)
			elif p.has("damage"):
				_boost_hit = {"damage": damage, "knock": p.knock, "done": []}
		"missiles":
			player._play_action("power_cast")
			var targets := _enemies_ahead(35.0, 0.3)
			for i in int(p.count):
				var side := (float(i) - (int(p.count) - 1) * 0.5) * 0.35
				var shot := {
					"kind": "missile", "item": "", "from": chest + Vector3.UP * 0.7, "color": color, "life": 3.0, "splash": 2.4, "damage": damage, "knock": 2.0,
					"velocity": (aim_dir + Vector3.UP * 0.9 + aim_dir.cross(Vector3.UP).normalized() * side).normalized() * 16.0,
				}
				if not targets.is_empty():
					shot.target = targets[i % targets.size()].get_path()
				_launch_shot(shot)
			fx_sound.rpc("thrusterFire_001", chest, 0.0)
		"deploy":
			player._play_action("interact")
			var spot: Vector3 = at
			if p.item == "sentry":
				spot = _floor_spot(at + player._aim_forward() * 1.6)
			_next_shot += 1
			spawn_deployable.rpc(_next_shot, str(p.item), spot, float(p.time), color)
		"fortress":
			player._play_action("slam")
			_next_shot += 4
			spawn_deployable.rpc(_next_shot, "dome", at, float(p.time), color)
			for i in 3:
				spawn_deployable.rpc(_next_shot - 3 + i, "sentry", _floor_spot(at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 3.0) * 2.8), float(p.time), color, i > 0)
		"orbital":
			player._play_action("power_cast")
			_orbital(p, damage, color)
		"cyclone":
			player._play_action("slam")
			_cyclone(p, damage, color)
		"singularity":
			player._play_action("power_push")
			_singularity(p, damage, color)
		"scan":
			var found := PackedVector3Array()
			for enemy in _enemies_near(at, float(p.radius)):
				if enemy.has_method("server_apply_status"):
					enemy.server_apply_status({"mark": float(p.time)}, int(player.owner_peer_id))
				found.append(_middle(enemy))
			fx_power.rpc("scan", at, Vector3(float(p.radius), 0, 0), found, color)
			_tell("%d contacts found" % found.size())
		"blade_throw":
			player._play_action("throw")
			_throw_blade(damage, float(p.reach), aim_dir)
	return true


func _power_effects(p: Dictionary, dir: Vector3) -> Dictionary:
	var out := {"dir": dir}
	for key: String in ["knock", "stun", "burn", "drain"]:
		if p.has(key):
			out[key] = p[key]
	return out


func _crush(victim: Node3D, damage: float, time: float, drain: float) -> void:
	for i in 5:
		await get_tree().create_timer(time / 5.0).timeout
		if not is_inside_tree() or not is_instance_valid(victim):
			return
		deal(victim, damage / 5.0, {"drain": drain})


## The blade flies out to the first wall and back. Whatever it passes is cut once on each leg.
func _throw_blade(damage: float, reach: float, dir: Vector3) -> void:
	var from: Vector3 = player._muzzle()
	var end := from + dir * reach
	var wall := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, CombatRays.WORLD_MASK))
	if not wall.is_empty():
		end = wall.position - dir * 0.3
	var item := str(player.held_def) if str(player.held_def).begins_with("arc_") and str(player.held_def) != "arc_revolver" else "arc_blade_azure"
	var time := maxf(0.12, from.distance_to(end) / 26.0)
	fx_blade.rpc(item, end, time)
	for leg in 2:
		await get_tree().create_timer(time * (0.6 if leg == 0 else 0.9)).timeout
		if not is_inside_tree():
			return
		for hit: Dictionary in CombatRays.shot_targets(null, from, end, get_tree().get_nodes_in_group("enemy"), 1.0):
			deal(hit.enemy, damage * (1.0 + mod("melee")) * (1.0 if leg == 0 else 0.6), {"at": hit.point})


## Where the crosshair rests, no further than reach, dropped to the ground.
func _aim_ground(reach: float) -> Vector3:
	var from: Vector3 = player._muzzle()
	var dir := CombatRays.direction(from, player._yaw, _aim)
	var length := minf(reach, from.distance_to(_aim)) if _aim.is_finite() else reach
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * length, CombatRays.WORLD_MASK))
	var at: Vector3 = hit.position if not hit.is_empty() else from + dir * length
	var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.3, at + Vector3.DOWN * 40.0, CombatRays.WORLD_MASK))
	return floor_hit.position if not floor_hit.is_empty() else at


func _orbital(p: Dictionary, damage: float, color: Color) -> void:
	var target := _aim_ground(45.0)
	var dir: Vector3 = player._aim_forward()
	fx_power.rpc("mark", target, Vector3(float(p.radius) + float(p.spread), 0, 0), PackedVector3Array(), color)
	await get_tree().create_timer(0.9).timeout
	for i in int(p.count):
		if not is_inside_tree():
			return
		var at := target + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * float(p.spread)
		if p.has("line"):
			at += dir * (float(i) / float(p.count) - 0.35) * float(p.line)
		fx_power.rpc("beam", at, Vector3.ZERO, PackedVector3Array(), color)
		blast(at + Vector3.UP * 0.4, float(p.radius) * (1.0 + mod("blast") * 0.5), damage * (1.0 + mod("blast")), {"knock": 5.0, "stun": 0.4}, color)
		await get_tree().create_timer(0.24 if not p.has("line") else 0.12).timeout


func _cyclone(p: Dictionary, damage: float, color: Color) -> void:
	for i in int(p.count):
		if not is_inside_tree() or not player.is_alive():
			return
		for enemy in _enemies_near(player._muzzle(), float(p.radius)):
			deal(enemy, damage * (1.0 + mod("melee")), {"stun": 0.3})
		fx_power.rpc("cyclone", player._muzzle(), Vector3(float(p.radius), 0, 0), PackedVector3Array(), color)
		await get_tree().create_timer(0.5).timeout


func _singularity(p: Dictionary, damage: float, color: Color) -> void:
	var at := _aim_ground(24.0) + Vector3.UP * 1.6
	fx_power.rpc("singularity", at, Vector3(float(p.radius), 0, 0), PackedVector3Array(), color)
	for i in int(p.count):
		await get_tree().create_timer(0.45).timeout
		if not is_inside_tree():
			return
		for enemy in _enemies_near(at, float(p.radius)):
			var pull := at - enemy.global_position
			deal(enemy, damage, {"knock": clampf(pull.length() * 1.6, 0.0, 12.0), "dir": pull.normalized(), "stun": 0.5, "drain": 0.1})
	blast(at, 7.0, damage * 3.0, {"knock": 8.0}, color)


func _boost_contacts() -> void:
	if _boost_hit.is_empty():
		return
	if _boost_left <= 0.0:
		_boost_hit = {}
		return
	for enemy in _enemies_near(player._muzzle(), 2.4):
		if not enemy in _boost_hit.done:
			_boost_hit.done.append(enemy)
			deal(enemy, float(_boost_hit.damage), {"knock": _boost_hit.knock, "stun": 0.8, "dir": _boost.normalized()})


func _floor_spot(at: Vector3) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.2, at + Vector3.DOWN * 4.0, CombatRays.WORLD_MASK))
	return hit.position if not hit.is_empty() else player.global_position


@rpc("authority", "reliable", "call_local")
func spawn_deployable(id: int, kind: String, at: Vector3, time: float, color: Color, keep: bool = false) -> void:
	for old in get_children():
		if old is Deployable and old.kind == kind and not keep:
			old.queue_free()
	var node := Deployable.new()
	node.name = "Deploy%d" % id
	node.kit = self
	node.kind = kind
	node.time_left = time
	node.color = color
	node.top_level = true
	add_child(node)
	node.global_position = at
	Fx.cue("dome_up" if kind == "dome" else "sentry_up", at, -2.0)


# --- Armor and class -----------------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request_wear(uid: String) -> void:
	if _from_owner():
		wear(uid)


func wear(uid: String) -> bool:
	var item: ItemInstance = player.inventory.get_item(uid)
	var info := Arsenal.armor_info(item.def_id) if item else {}
	if info.is_empty():
		return false
	var backup: Dictionary = player.inventory.to_dict()
	player.inventory.remove(uid)
	if worn.has(info.slot) and player.inventory.add_or_stack(ItemInstance.from_dict(worn[info.slot])) != null:
		player.inventory.from_dict(backup)
		_tell("No room for the armor you take off")
		return false
	worn[info.slot] = item.to_dict()
	_gear_changed()
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_unwear(slot: String) -> void:
	if not _from_owner() or not worn.has(slot):
		return
	if player.inventory.add_or_stack(ItemInstance.from_dict(worn[slot])) != null:
		_tell("No room in your bag")
		return
	worn.erase(slot)
	_gear_changed()


func _gear_changed() -> void:
	refresh_totals()
	AudioHooks.play_ui("equip")
	player._push_inventory()
	player._push_stats()
	player._mark_persist_dirty()
	_push_state(true)


## Applies a class change. The first time a class is chosen it comes with its gear.
func class_changed() -> void:
	var id := str(player.class_id)
	if not id in granted:
		granted.append(id)
		_grant_loadout(id)
	cooldowns = [2.0, 2.0, 2.0, 2.0]
	refresh_totals()
	shield = max_shield
	flux = max_flux
	player._push_inventory()
	player._push_stats()
	player._mark_persist_dirty()
	_push_state(true)


## What a new character wakes up in. The first class they choose replaces it.
func wear_starter() -> void:
	for slot: String in ["chest", "arms", "legs"]:
		worn[slot] = _new_piece(Arsenal.armor_id("nomad", slot))
	refresh_totals()


## For trying a class from scratch on a test server: empties the bag and armor first.
@rpc("any_peer", "reliable", "call_remote")
func request_dev_class(id: String) -> void:
	if not _from_owner() or not Session.cheat_sender_allowed(int(player.owner_peer_id)) or not Abilities.CLASSES.has(id):
		return
	for uid: String in player.inventory.items.keys():
		player.inventory.remove(uid)
	worn.clear()
	granted.erase(id)
	mastery[id] = Talents.mastery_xp(Talents.ULTIMATE_AT)
	player.class_id = id
	class_changed()
	_ranks_changed()


## For trying one weapon on a test server: empties the bag and puts the weapon in hand, loaded.
@rpc("any_peer", "reliable", "call_remote")
func request_dev_weapon(id: String) -> void:
	if not _from_owner() or not Session.cheat_sender_allowed(int(player.owner_peer_id)) or not Items.catalog().has_def(id):
		return
	for uid: String in player.inventory.items.keys():
		player.inventory.remove(uid)
	var made: ItemInstance = Items.catalog().make_instance(id, 1)
	player.inventory.add_or_stack(made)
	var ammo := str(Arsenal.weapon(id).get("ammo", ""))
	if not ammo.is_empty():
		player.inventory.add_or_stack(Items.catalog().make_instance(ammo, int(Items.catalog().get_def(ammo).max_stack)))
	var bar: Array[String] = [made.uid, "", "", "", ""]
	player.hotbar = bar
	player.equipped_uid = made.uid
	player.magazine = 0
	player._autoload_magazine()
	player._push_inventory()
	player.sync_equipment.rpc(made.uid)
	player._push_stats()


func _grant_loadout(id: String) -> void:
	var def := Abilities.class_def(id)
	var weapons: Array[String] = []
	var left_out := 0
	if granted.size() == 1:
		_swap_starter_weapons(def.loadout)
	for item_id: String in def.loadout:
		var amount := int(def.loadout[item_id])
		var stack: int = Items.catalog().get_def(item_id).max_stack
		while amount > 0:
			var made: ItemInstance = Items.catalog().make_instance(item_id, mini(stack, amount))
			amount -= stack
			var rest: ItemInstance = player.inventory.add_or_stack(made)
			if rest != null:
				_drop(rest)
				left_out += 1
			elif Arsenal.WEAPONS.has(item_id):
				weapons.append(made.uid)
	for slot: String in Arsenal.SLOTS:
		var piece := Arsenal.armor_id(str(def.armor), slot)
		var spare: Variant = worn.get(slot)
		if granted.size() == 1 and spare != null and Arsenal.armor_info(str(spare.def_id)).get("set", "") == "nomad" and (spare.get("traits", {}) as Dictionary).is_empty():
			spare = null
		if spare != null:
			var rest: ItemInstance = player.inventory.add_or_stack(ItemInstance.from_dict(spare))
			if rest != null:
				_drop(rest)
				left_out += 1
		worn[slot] = _new_piece(piece)
	# The axe and pickaxe stay where they are, since the first quests need them. New weapons take the
	# first slots left, and whatever was there moves along.
	var bar: Array[String] = ["", "", "", "", ""]
	var queue: Array[String] = []
	for uid in weapons:
		if player.inventory.get_item(uid) != null:
			queue.append(uid)
	# Newcomers must find a gel in a fight without opening the bag.
	if granted.size() == 1:
		for uid: String in player.inventory.items.keys():
			if player.inventory.get_item(uid).def_id == "med_gel":
				queue.append(uid)
				break
	for i in player.hotbar.size():
		var uid: String = player.hotbar[i]
		if uid.is_empty() or uid in queue:
			continue
		var held: ItemInstance = player.inventory.get_item(uid)
		if held != null and i < bar.size() and not Items.catalog().get_def(held.def_id).tool_type.is_empty():
			bar[i] = uid
		else:
			queue.append(uid)
	for i in bar.size():
		if bar[i].is_empty() and not queue.is_empty():
			bar[i] = queue.pop_front()
	player.hotbar = bar
	if not weapons.is_empty() and not bar[0].is_empty():
		player.equipped_uid = bar[0]
		player.magazine = 0
		player._autoload_magazine()
	if left_out > 0:
		_tell("Your bag is full. The rest is on the ground")


## The first class takes back the free pistol and blade when its own gear does the same job, which leaves
## bag space for quest rewards. Improved items and everything else stay.
func _swap_starter_weapons(loadout: Dictionary) -> void:
	for pair: Array in [["pulse_pistol", "gun"], ["arc_blade_azure", "blade"]]:
		var same_job := false
		for id: String in loadout:
			same_job = same_job or str(Arsenal.weapon(id).get("kind", "")) == pair[1]
		if not same_job:
			continue
		for uid: String in player.inventory.items.keys():
			var item: ItemInstance = player.inventory.get_item(uid)
			if item.def_id == pair[0] and item.traits.is_empty():
				player.inventory.remove(uid)
				break


## Puts an item on the ground beside the player.
func _drop(item: ItemInstance) -> void:
	var spawner := get_tree().get_first_node_in_group("world_item_spawner")
	if spawner and spawner.has_method("spawn_instance"):
		spawner.spawn_instance(item, player.global_position + Vector3(randf_range(-0.8, 0.8), 0.1, randf_range(-0.8, 0.8)))


# --- Growth --------------------------------------------------------------------------------------

## Experience for the class being played. Returns the experience with bonuses, for the player's own level.
func gain_xp(amount: int) -> int:
	var total := roundi(amount * (1.0 + mod("xp")) * (1.25 if Time.get_ticks_msec() < rested_until else 1.0))
	var before := mastery_rank()
	mastery[str(player.class_id)] = int(mastery.get(str(player.class_id), 0)) + total
	if mastery_rank() > before:
		_tell("%s mastery %d. You can improve a power ({class_menu})" % [Abilities.class_def(str(player.class_id)).title, mastery_rank()])
		if mastery_rank() == Talents.ULTIMATE_AT:
			_tell("Ultimate unlocked: %s ({power_4})" % power(3).name)
		fx_power.rpc("buff", player.global_position, Vector3.ZERO, PackedVector3Array(), Color(1.0, 0.85, 0.4))
	return total


@rpc("any_peer", "reliable", "call_remote")
func request_talent(id: String) -> void:
	if _from_owner():
		spend_talent(id)


func spend_talent(id: String) -> bool:
	if not Talents.block_reason(player.skill_ranks, id, free_talent_points()).is_empty():
		return false
	player.skill_ranks[id] = int(player.skill_ranks.get(id, 0)) + 1
	_ranks_changed()
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_reset_talents() -> void:
	if not _from_owner():
		return
	if _shield_wait > 0.0:
		_tell("Get out of danger first")
		return
	for id: String in player.skill_ranks.keys():
		if not Talents.find(id).is_empty():
			player.skill_ranks.erase(id)
	_ranks_changed()


@rpc("any_peer", "reliable", "call_remote")
func request_train_power(index: int) -> void:
	if _from_owner():
		train_power(index)


func train_power(index: int) -> bool:
	var id := str(Abilities.power_of(str(player.class_id), index).get("id", ""))
	if id.is_empty() or free_power_points() <= 0 or power_rank(id) >= Talents.POWER_RANK_MAX or not power_unlocked(index):
		return false
	power_ranks["%s/%s" % [player.class_id, id]] = power_rank(id) + 1
	_ranks_changed()
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_power_form(index: int, choice: int) -> void:
	if _from_owner():
		choose_form(index, choice)


## Forms are free to change, but not in a fight.
func choose_form(index: int, choice: int) -> bool:
	var id := str(Abilities.power_of(str(player.class_id), index).get("id", ""))
	if id.is_empty() or choice < 1 or choice > Forms.of(id).size() or power_rank(id) < Forms.RANK:
		return false
	if _shield_wait > 0.0:
		_tell("Get out of danger first")
		return false
	power_forms["%s/%s" % [player.class_id, id]] = choice
	_ranks_changed()
	return true


func _ranks_changed() -> void:
	refresh_totals()
	player._push_stats()
	player._mark_persist_dirty()
	if _owner_online():
		player.client_sync_progress.rpc_id(int(player.owner_peer_id), player.class_id, player.skill_ranks)
	_push_state(true)


@rpc("any_peer", "reliable", "call_remote")
func request_upgrade(uid: String) -> void:
	if _from_owner():
		upgrade(uid)


@rpc("any_peer", "reliable", "call_remote")
func request_module(id: String) -> void:
	if _from_owner():
		build_module(id)


## Builds a suit module or improves it by one rank. A new one is fitted when there is room.
func build_module(id: String) -> bool:
	var rank := int(modules.get(id, 0))
	var cost := Modules.cost(id, rank)
	if cost.is_empty():
		return false
	for need: String in cost:
		if player.inventory.count_def(need) < int(cost[need]):
			_tell("You need more %s" % Items.catalog().get_def(need).display_name)
			return false
	for need: String in cost:
		player._consume_ammo(need, int(cost[need]))
	modules[id] = rank + 1
	if not id in modules_on and modules_on.size() < Modules.room(int(player.level)):
		modules_on.append(id)
	_gear_changed()
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_module_fit(id: String, on: bool) -> void:
	if _from_owner():
		fit_module(id, on)


func fit_module(id: String, on: bool) -> bool:
	if on == (id in modules_on) or int(modules.get(id, 0)) <= 0:
		return false
	if on and modules_on.size() >= Modules.room(int(player.level)):
		_tell("Your suit has no room. Take another module out first")
		return false
	if on:
		modules_on.append(id)
	else:
		modules_on.erase(id)
	_gear_changed()
	return true


## Finds an item in the bag or among worn armor.
func find_gear(uid: String) -> ItemInstance:
	for slot: String in worn:
		if str(worn[slot].get("uid", "")) == uid:
			return ItemInstance.from_dict(worn[slot])
	return player.inventory.get_item(uid)


func upgrade(uid: String) -> bool:
	var item := find_gear(uid)
	if item == null or not Quality.applies(item.def_id) or int(item.traits.get("up", 0)) >= Quality.MAX_UPGRADE:
		return false
	var cost := Quality.upgrade_cost(item)
	var price := Quality.upgrade_credits(item)
	if Economy.credits_of(player.owner_peer_id) < price:
		_tell("You need %d credits" % price)
		return false
	for id: String in cost:
		if player.inventory.count_def(id) < int(cost[id]):
			_tell("You need more %s" % Items.catalog().get_def(id).display_name)
			return false
	for id: String in cost:
		player._consume_ammo(id, int(cost[id]))
	Economy.set_credits(player.owner_peer_id, Economy.credits_of(player.owner_peer_id) - price)
	item.traits["up"] = int(item.traits.get("up", 0)) + 1
	for slot: String in worn:
		if str(worn[slot].get("uid", "")) == uid:
			worn[slot] = item.to_dict()
	player._push_credits()
	_gear_changed()
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_salvage(uid: String) -> void:
	if _from_owner():
		salvage(uid)


func salvage(uid: String) -> bool:
	var item: ItemInstance = player.inventory.get_item(uid)
	if item == null or not Quality.applies(item.def_id) or uid == player.equipped_uid:
		return false
	var backup: Dictionary = player.inventory.to_dict()
	player.inventory.remove(uid)
	var parts := Quality.salvage_yield(item)
	for id: String in parts:
		if player.inventory.add_or_stack(Items.catalog().make_instance(id, int(parts[id]))) != null:
			player.inventory.from_dict(backup)
			_tell("No room for the parts")
			return false
	_gear_changed()
	return true


## Rewards for quests and events, on the server. Every key is optional:
## xp, credits, talent_points, mastery (experience for the current class),
## items ({def_id: amount}), gear ([{"id": def_id, "quality": 0-4}]). What does not fit lands at the player's feet.
func grant(reward: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var dropped := 0
	var made: Array[ItemInstance] = []
	var goods: Dictionary = reward.get("items", {})
	for id: String in goods:
		var def: ItemDef = Items.catalog().get_def(id)
		var left := int(goods[id])
		while def != null and left > 0:
			made.append(Items.catalog().make_instance(id, mini(left, def.max_stack)))
			left -= def.max_stack
	for entry: Dictionary in reward.get("gear", []):
		if Items.catalog().has_def(str(entry.id)):
			made.append(Quality.make(str(entry.id), int(entry.get("quality", 0)), int(player.level)))
	for item in made:
		var rest: ItemInstance = player.inventory.add_or_stack(item)
		if rest != null:
			dropped += 1
			_drop(rest)
	if int(reward.get("credits", 0)) > 0:
		Economy.set_credits(player.owner_peer_id, Economy.credits_of(player.owner_peer_id) + int(reward.credits))
		player._push_credits()
	bonus_points += maxi(0, int(reward.get("talent_points", 0)))
	for id: String in reward.get("rigs", []):
		unlock_rig(id)
	if int(reward.get("mastery", 0)) > 0:
		gain_xp(int(reward.mastery))
	if int(reward.get("xp", 0)) > 0:
		player.server_add_xp(int(reward.xp))
	if dropped > 0:
		_tell("Your bag is full. The rest is on the ground")
	_gear_changed()


# --- Effects on every client ---------------------------------------------------------------------

func _held_muzzle(def_id: String) -> Vector3:
	var hold := player.find_child("HeldItem", true, false) as Node3D
	var w := Arsenal.weapon(def_id)
	# The body's own direction: other players' aim is not known here.
	var ahead := CombatRays.forward((player.get_node("Visual") as Node3D).rotation.y)
	if hold == null or not w.has("muzzle") or str(hold.get_meta("held_id", "")) != def_id:
		return player._muzzle() + ahead * 0.6
	# The first shot can leave before the arms are up. It must not start at the knees.
	var barrel := hold.global_basis.x.normalized() * signf((w.muzzle as Vector3).x)
	if barrel.dot(ahead) < 0.8:
		return player._muzzle() + ahead * 0.6
	return hold.global_transform * (w.muzzle as Vector3)


@rpc("authority", "unreliable", "call_remote")
func fx_shot(def_id: String, ends: PackedVector3Array, landed: PackedByteArray) -> void:
	var w := Arsenal.weapon(def_id)
	var from := _held_muzzle(def_id)
	Fx.flash(self, from, w.color, 0.1 if not w.has("pellets") else 0.2)
	if Fx.takes("shot_" + def_id) > 0:
		Fx.cue("shot_" + def_id, from, -5.0 if w.has("auto") else -1.0, 90.0 if float(w.damage) < 40.0 else 140.0)
	else:
		Fx.sound(str(w.sound), from, -3.0 if w.has("auto") else 1.0)
	var hits := landed.find(1)
	if hits >= 0:
		Fx.cue(Arsenal.landing(def_id), ends[hits], -8.0, 40.0)
	for i in ends.size():
		if str(w.get("style", "")) == "rail":
			Fx.line(self, from, ends[i], w.color, 0.045, 0.55)
			Fx.line(self, from, ends[i], Color.WHITE, 0.015, 0.25)
		else:
			Fx.bolt(self, from, ends[i], w.color, 0.045 if float(w.damage) > 25.0 else 0.032)
		if landed[i] > 0:
			Fx.impact(self, ends[i], w.color)
	var hud := player.get_node_or_null("CombatHud")
	if hud:
		hud.kick(1.6 if w.has("pellets") or w.has("style") else 0.5)


@rpc("authority", "unreliable", "call_remote")
func fx_swing(def_id: String) -> void:
	if multiplayer.get_remote_sender_id() != 0 and own_swing.knows_sound():
		return
	Fx.WaterFx.swing(player)
	var name := "blade_swing" if BladeLight.is_light(def_id) else ("swing_heavy" if float(Arsenal.weapon(def_id).get("cooldown", 0.0)) > 0.7 else "swing_light")
	Fx.cue(name, player._muzzle(), -5.0, 35.0)


@rpc("authority", "unreliable", "call_remote")
func fx_contact(struck: Array, heavy: bool) -> void:
	if multiplayer.get_remote_sender_id() != 0 and not heavy and own_swing.knows_contact():
		return
	await get_tree().create_timer(HitPause.REACH_SEC).timeout
	if not is_inside_tree():
		return
	var seconds := HitPause.HEAVY_SEC if heavy else HitPause.LIGHT_SEC
	HitPause.hold(player, seconds)
	for path: NodePath in struck:
		var enemy := get_node_or_null(path) as Node3D
		HitPause.hold(enemy, seconds)
		HitPause.jolt(enemy, player.global_position, heavy)
	if player.is_local_owner():
		var hud := player.get_node_or_null("CombatHud")
		if hud:
			hud.kick(2.2 if heavy else 0.7)


@rpc("authority", "unreliable", "call_remote")
func fx_line(from: Vector3, to: Vector3, color: Color) -> void:
	Fx.bolt(self, from, to, color)
	Fx.impact(self, to, color)
	Fx.cue("sentry_shot", from, -8.0, 50.0)


@rpc("authority", "reliable", "call_remote")
func fx_blast(at: Vector3, color: Color, radius: float) -> void:
	Fx.burst(self, at, color, radius)
	Fx.cue("blast_ice" if color.b > 0.9 and color.r > 0.55 and color.g > 0.8 else "blast", at, 3.0, 160.0)


@rpc("authority", "unreliable", "call_remote")
func fx_sound(file: String, at: Vector3, loud: float) -> void:
	Fx.sound(file, at, loud)


@rpc("authority", "unreliable", "call_remote")
func fx_cue(name: String, at: Vector3, loud: float, reach: float) -> void:
	Fx.cue(name, at, loud, reach)


## The server has no speakers. Whatever it wants heard goes to everybody who is near enough.
func hear(event: String, at: Vector3) -> void:
	AudioHooks.play(event, at)
	if not multiplayer.is_server():
		return
	for node in get_tree().get_nodes_in_group("player"):
		var peer := int(node.owner_peer_id)
		if multiplayer.get_peers().has(peer) and (node as Node3D).global_position.distance_to(at) < 90.0:
			fx_event.rpc_id(peer, event, at)


@rpc("authority", "unreliable", "call_remote")
func fx_event(event: String, at: Vector3) -> void:
	AudioHooks.play(event, at)


@rpc("authority", "unreliable", "call_remote")
func fx_shield(broken: bool) -> void:
	var at: Vector3 = player.global_position + Vector3.UP * 0.95
	var ball := Fx._place(self, Fx._unit_ball(), Deployable.shield_material(Color(0.35, 0.8, 1.0)))
	ball.global_transform = Transform3D(Basis.from_scale(Vector3(0.75, 1.1, 0.75)), at)
	var tween := ball.create_tween()
	tween.tween_property(ball, "scale", Vector3(0.8, 1.15, 0.8) * (1.4 if broken else 1.0), 0.18)
	tween.tween_callback(ball.queue_free)
	if broken:
		Fx.sparks(self, at, Color(0.35, 0.8, 1.0), 14, 1.2)
	Fx.cue("shield_break" if broken else "shield_hit", at, 0.0 if broken else -7.0, 45.0)


@rpc("authority", "reliable", "call_remote")
func fx_blade(def_id: String, end: Vector3, time: float) -> void:
	var packed := load(Arsenal.model_path(def_id)) as PackedScene
	if packed == null:
		return
	var blade := packed.instantiate() as Node3D
	blade.top_level = true
	add_child(blade)
	var from := _held_muzzle(def_id)
	blade.global_position = from
	var hold := player.find_child("HeldItem", true, false) as Node3D
	if hold:
		hold.visible = false
	Fx.cue("blade_swing", from, 0.0)
	var spin := blade.create_tween().set_loops()
	spin.tween_method(func(turn: float) -> void: blade.global_basis = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI * 0.5), 0.0, TAU, 0.18)
	var path := blade.create_tween()
	path.tween_property(blade, "global_position", end, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	path.tween_method(func(t: float) -> void: blade.global_position = end.lerp(player._muzzle(), t), 0.0, 1.0, time)
	path.tween_callback(func() -> void:
		if hold != null and is_instance_valid(hold):
			hold.visible = true
		blade.queue_free())


@rpc("authority", "reliable", "call_remote")
func fx_power(kind: String, at: Vector3, along: Vector3, spots: PackedVector3Array, color: Color) -> void:
	var hand := player.find_child("AttachLeft", true, false) as Node3D
	var from := hand.global_position if hand else at
	match kind:
		"arc":
			Fx.lightning(self, at, spots[0], color, 0.18)
			Fx.cue("power_arc", at, -4.0)
		"lightning":
			var last := from
			for spot in spots:
				Fx.lightning(self, last, spot, color)
				last = spot
			Fx.light(self, from, color, 6.0, 12.0, 0.35)
			Fx.cue("power_lightning", at, 2.0, 120.0)
		"grip":
			Fx.lightning(self, from, spots[0], color, 0.5)
			Fx.ring(self, spots[0], color, 1.3, 2.0)
			Fx.cue("power_grip", at)
		"push", "pull":
			Fx.cone(self, at, along.normalized(), color, along.length(), kind == "pull")
			Fx.cue("power_" + kind, at, 2.0, 80.0)
		"wave":
			Fx.ring(self, at + Vector3.UP * 0.15, color, along.x, 0.45)
			Fx.ring(self, at + Vector3.UP * 0.6, color, along.x * 0.8, 0.55)
			Fx.sparks(self, at + Vector3.UP * 0.3, color, 24, along.x * 0.7)
			Fx.light(self, at + Vector3.UP, color, 7.0, along.x * 1.8, 0.4)
			Fx.cue("power_wave", at, 1.0, 100.0)
		"heal":
			Fx.motes(self, at, color, 0.7)
			Fx.cue("power_heal", at, -4.0, 40.0)
		"heal_area":
			Fx.ring(self, at + Vector3.UP * 0.1, color, along.x, 0.7)
			Fx.motes(self, at, color, along.x * 0.8, 50)
			for spot in spots:
				Fx.motes(self, spot, color, 0.6, 16)
			Fx.cue("power_heal", at, -1.0)
		"buff":
			Fx.ring(self, at + Vector3.UP * 0.1, color, 1.6, 0.4)
			Fx.motes(self, at, color, 0.6, 18)
			Fx.cue("power_buff", at, -2.0)
		"dash":
			for i in 5:
				Fx.line(self, at + Vector3(0, 0.3 + i * 0.3, 0), at + Vector3(0, 0.3 + i * 0.3, 0) + along * 4.0, color, 0.02, 0.3)
			Fx.ring(self, at + Vector3.UP * 0.1, color, 1.8, 0.35)
			Fx.cue("power_dash", at, -2.0)
		"scan":
			Fx.ring(self, at + Vector3.UP * 0.4, color, along.x, 1.1)
			Fx.cue("power_scan", at, -4.0)
		"guard":
			Fx.flash(self, at, color, 0.25)
			Fx.sparks(self, at, color, 10, 0.8)
			Fx.cue("blade_turn", at, -2.0)
		"mark":
			Fx.ring(self, at + Vector3.UP * 0.1, color, along.x, 0.9)
			Fx.cue("power_mark", at, -3.0)
		"beam":
			Fx.line(self, at + Vector3.UP * 60.0, at, color, 0.5, 0.4)
			Fx.cue("power_beam", at, 5.0, 200.0)
		"cyclone":
			for i in 4:
				var turn := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 4.0 + randf())
				Fx.line(self, at + turn * 1.0, at + turn.rotated(Vector3.UP, 0.9) * along.x, color, 0.05, 0.4)
			Fx.ring(self, at, color, along.x, 0.4)
			Fx.cue("power_cyclone", at)
		"singularity":
			var core := Fx._place(self, Fx._unit_ball(), Fx.glow(Color(0.02, 0.0, 0.01), 1.0))
			(core.material_override as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_MIX
			core.global_position = at
			core.scale = Vector3.ONE * 0.1
			var grow := core.create_tween()
			grow.tween_property(core, "scale", Vector3.ONE * 1.1, 0.4)
			for i in 7:
				grow.tween_callback(func() -> void:
					Fx.ring(self, at, color, 2.6, 0.45)
					Fx.sparks(self, at, color, 14, 3.0))
				grow.tween_interval(0.45)
			grow.tween_callback(core.queue_free)
			Fx.light(self, at, color, 9.0, along.x * 1.5, 3.6)
			Fx.cue("power_singularity", at, 4.0, 160.0)
		"supply":
			Fx.motes(self, at, color, 0.5, 14)
			Fx.cue("power_supply", at, -6.0, 30.0)


@rpc("authority", "unreliable", "call_remote")
func client_hit(at: Vector3, amount: float, crit: bool, dead: bool) -> void:
	Fx.number(self, at, amount, crit)
	var hud := player.get_node_or_null("CombatHud")
	if hud:
		hud.hit(crit, dead)
