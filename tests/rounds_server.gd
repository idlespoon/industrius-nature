extends SceneTree

## The server for tools/arms/rounds.sh. Plays the one connected player by itself, class after class, against camps,
## the way a careful person would: walks in from outside, keeps moving, leaves warning rings a third of a second late,
## aims with a wandering error, uses every power and heals when hurt. Prints one ROUND line per fight. Needs no window.
## CLASSES and CAMPS are lists with commas, LEVEL is the player's level (default: the camp's), TRIES repeats each fight.

const Abilities = preload("res://game/combat/abilities.gd")
const CombatRays = preload("res://game/combat_rays.gd")

const REACT_MSEC := 330
const FAR := 26.0
const AIM_ERROR := 0.55 # metres off the middle at 15 m

## How often it holds on for a heavy attack, and how often it answers a blow it could see coming.
const HEAVY_SHARE := 0.3
var SKILL := float(OS.get_environment("SKILL")) if OS.get_environment("SKILL") != "" else 0.5
var _guard_until := 0.0
var _dodges := 0
var _hide_until := 0.0
var _seen_blows := {}
var answers := [0, 0]

var _player: Node3D
var _kit: Node


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _list(key: String, other: Array) -> Array:
	return Array(OS.get_environment(key).split(",")) if OS.get_environment(key) != "" else other


func _run() -> void:
	while get_nodes_in_group("player").is_empty():
		await create_timer(0.2).timeout
	await create_timer(4.0).timeout
	_player = get_first_node_in_group("player")
	_kit = _player._kit
	# The idle player behind this character sends "stand still, look north" all the time. The fighter here decides instead.
	physics_frame.connect(func() -> void:
		if is_instance_valid(_player):
			_player._inputs.clear())
	for part: String in _list("CAMPS", ["DawnRaiders"]):
		for camp: Node3D in get_nodes_in_group("encounter"):
			if not str(camp.name).contains(part):
				continue
			for id: String in _list("CLASSES", Abilities.CLASSES.keys()):
				for i in maxi(1, int(OS.get_environment("TRIES"))):
					await _fight(id, camp)
	print("ROUNDS DONE")


func _become(id: String, level: int) -> void:
	_player._health.heal_full()
	for uid: String in _player.inventory.items.keys():
		_player.inventory.remove(uid)
	_kit.worn.clear()
	_kit.granted.erase(id)
	_kit.buffs.clear()
	_kit.power_ranks.clear()
	_player.class_id = id
	# Fights give experience, so every one starts again from the same level.
	_player.strength += level - int(_player.level)
	_player.endurance += level - int(_player.level)
	_player.level = level
	_player._health.max_health = 100.0 + float(_player.endurance) * 10.0 + _kit.hp_bonus
	_player.xp = root.get_node("GameData").xp_to_reach(level)
	_player.skill_ranks.clear()
	_kit.mastery[id] = 0
	_kit.class_changed()
	_kit.cooldowns = [0.0, 0.0, 0.0, 0.0]


func _slot(slot: int) -> void:
	var uid: String = _player.hotbar[slot]
	if uid.is_empty() or _player.inventory.get_item(uid) == null or _player.equipped_uid == uid:
		return
	_player.equipped_uid = uid
	_player.magazine = 0
	_player._autoload_magazine()
	_player._push_stats()


## Uses one med gel, which costs the time it takes to change to it and back.
func _heal() -> void:
	_kit._trigger = false
	for uid: String in _player.inventory.items.keys():
		var item: ItemInstance = _player.inventory.get_item(uid)
		if item.def_id == "med_gel":
			var back: String = _player.equipped_uid
			await create_timer(0.35).timeout
			_player.equipped_uid = item.uid
			while _player._attack_cd > 0.0 and _player.is_alive():
				await physics_frame
			_kit.use(Items.catalog().get_def("med_gel"), Vector3.ZERO)
			await create_timer(0.5).timeout
			_player.equipped_uid = back
			_player._autoload_magazine()
			return


func _fight(id: String, camp: Node3D) -> void:
	var level := int(OS.get_environment("LEVEL")) if OS.get_environment("LEVEL") != "" else int(camp.level)
	while not _player.is_alive():
		await create_timer(0.5).timeout
	for foe in camp._alive.values():
		if is_instance_valid(foe):
			foe.queue_free()
	camp._alive.clear()
	camp._wait = 9999.0
	await create_timer(0.3).timeout
	_become(id, level)
	var spot := _doorstep(camp)
	root.get_node("Fleet").move_player(_player, spot, 0.0)
	await create_timer(1.0).timeout
	camp._wait = 0.0
	while camp._alive.is_empty():
		await create_timer(0.2).timeout
	_slot(int(OS.get_environment("SLOT"))) # SLOT=1 fights with the second weapon
	var foes: Array = camp._alive.values()
	var pool := 0.0
	var kinds := PackedStringArray()
	for foe in foes:
		pool += foe.health.max_health
		kinds.append(str(foe.trait_id) + " " + str(foe.kind_id) if not foe.trait_id.is_empty() else str(foe.kind_id))
	var health: Health = _player._health
	health.current = health.max_health
	_kit.shield = _kit.max_shield
	var gels: int = _player.inventory.count_def("med_gel")
	var start := Time.get_ticks_msec()
	var first := -1.0 # when the fighting starts
	var lowest := 1.0
	var next_power := 0.0
	var press_until := 0.0
	var trace_at := 0.0
	answers = [0, 0]
	for key: String in _kit.fight.tally:
		_kit.fight.tally[key] = 0
	_guard_until = 0.0
	_hide_until = 0.0
	var next_heal := 0.0
	var turn_at := 0.0
	var side := 1.0
	var power := 0
	var used := [0, 0, 0, 0]
	var drift := Vector3.ZERO
	var stuck := 0.0
	var detour := Vector3.ZERO
	var detour_until := 0.0
	var now := 0.0
	while _player.is_alive() and not camp._alive.is_empty() and now < 150.0:
		await physics_frame
		now = (Time.get_ticks_msec() - start) / 1000.0
		lowest = minf(lowest, health.current / health.max_health)
		var foe := _pick(camp)
		if foe == null:
			continue
		if first < 0.0 and (health.current < health.max_health or _kit.shield < _kit.max_shield or foe.health.current < foe.health.max_health):
			first = now
		var body: Dictionary = foe.combat_body()
		var away: Vector3 = foe.global_position - _player.global_position
		away.y = 0.0
		var ahead := away.normalized()
		var gap := away.length() - float(body.radius)
		var held: Dictionary = _kit.held()
		var blade := str(held.get("kind", "")) == "blade"
		var reach := 1.2 if blade else minf(15.0, float(held.get("range", 30.0)) * 0.7)
		if now > turn_at:
			turn_at = now + randf_range(1.2, 2.6)
			side = -side
			drift = Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * AIM_ERROR * gap / 15.0
		var sees: bool = _kit._sees(foe)
		var wish := ahead.cross(Vector3.UP) * side * (0.4 if blade else 1.0)
		if gap > reach or not sees:
			wish = ahead * 1.5 + wish * 0.5
		elif gap < (0.3 if blade else 7.0):
			wish -= ahead
		var flee := false
		for node in get_nodes_in_group("enemy"):
			for ring: Dictionary in node.get("rings") if node.get("rings") != null else []:
				if Time.get_ticks_msec() > ring.lands or Time.get_ticks_msec() < ring.shown + REACT_MSEC:
					continue
				var off: Vector3 = _player.global_position - ring.at
				off.y = 0.0
				if off.length() < ring.size + 0.6:
					wish = off.normalized() if off.length() > 0.3 else ahead.cross(Vector3.UP)
					flee = true
		if now < _hide_until and not flee:
			wish = -ahead
		if now < detour_until and not flee:
			wish = detour
		var yaw := atan2(-ahead.x, -ahead.z)
		var local := Basis(Vector3.UP, -yaw) * wish.limit_length(1.0)
		# A step that goes nowhere: jump.
		stuck = stuck + 1.0 / 60.0 if Vector2(_player.velocity.x, _player.velocity.z).length() < 0.6 else 0.0
		_player._wish = Vector2(local.x, local.z)
		_player._yaw = yaw
		_player._sprint = flee or gap > 24.0
		_player._stance = 0
		_player._gait = 1
		if stuck > 0.4:
			stuck = 0.0
			_player._jump = true
			detour = ahead.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0) - ahead * 0.2
			detour_until = now + 1.3
		if not blade and _player.magazine <= 0 and _player._equipped_def() != null and _player.inventory.count_def(_player._equipped_def().ammo_def) <= 0:
			_slot(1)
		_kit._aim = (body.low + body.high) * 0.5 + drift
		if blade:
			# Taps for light attacks, and now and then holds on for a heavy one.
			if now > press_until and gap < float(held.get("range", 2.4)) and _kit.fight.phase.is_empty():
				press_until = now + (0.5 if randf() < HEAVY_SHARE else 0.1)
			_kit._trigger = now < press_until and _guard_until < now
			if not _kit._trigger:
				_kit.fight.released()
		else:
			_kit._trigger = gap < float(held.get("range", 40.0))
		if now < _hide_until: # unseen: no shot until there is room again
			_kit._trigger = false
		_react(now, blade)
		if OS.has_environment("TRACE") and now > trace_at:
			trace_at = now + 2.0
			var body_node: Node = _player.get_node("Motion")
			print("TRACE at %s vel %s wish %s climb %s floor %s wall %s stance %s foe %s | %.0f %s held %s kind %s gap %.1f sees %s cd %.2f phase '%s' act %s committed %.2f can %s stamina %.0f trigger %s guard %s" % [_player.global_position.snapped(Vector3.ONE * 0.1), _player.velocity.snapped(Vector3.ONE * 0.1), _player._wish.snapped(Vector2.ONE * 0.1), _player._climb, _player.is_on_floor(), _player.get_slide_collision(0).get_collider() if _player.get_slide_collision_count() > 0 else null, _player._stance, foe.global_position.snapped(Vector3.ONE * 0.1), now, id, _player.held_def, held.get("kind", "none"), gap, sees, _player._attack_cd, _kit.fight.phase, body_node.act, body_node._committed, body_node.can_act("attack"), body_node.stamina, _kit._trigger, _kit.has_buff("guard")])
		_kit._trigger_age = 0.0
		if now > next_power and gap < 20.0 and sees:
			next_power = now + 1.3
			power = power % 4 + 1
			if _play_power(power - 1, gap, away, health.current / health.max_health, now):
				used[power - 1] += 1
		if health.current < health.max_health * 0.5 and now > next_heal and _player.inventory.count_def("med_gel") > 0:
			next_heal = now + 8.0
			await _heal()
	if now >= 150.0:
		for foe in camp._alive.values():
			print("ROUND STUCK %s %s at %s from the camp, player %s from the camp, home %.1f of %.1f, seen %s, held %s with %d loaded" % [foe.kind_id, foe.state, (foe.global_position - camp.global_position).round(), (_player.global_position - camp.global_position).round(), foe.global_position.distance_to(foe._origin), foe.leash_range, _kit._sees(foe), _player.held_def, _player.magazine])
	_kit._trigger = false
	_player._wish = Vector2.ZERO
	var left := 0.0
	for foe in foes:
		if is_instance_valid(foe) and foe.health.alive:
			left += foe.health.current
	print("ROUND %-11s L%d at %-12s %s in %3.0f s, lowest %3d%%, gels used %d, enemy health left %3d%%, powers %s, blocks and dodges %s %s, start %d+%d  [%s]" % [id, _player.level, str(camp.name).trim_prefix("Camp_"),
		"WON " if camp._alive.is_empty() else ("DIED" if not _player.is_alive() else "SLOW"), now - maxf(0.0, first), roundi(lowest * 100.0), gels - _player.inventory.count_def("med_gel"), roundi(left / pool * 100.0), used, answers, _kit.fight.tally, health.max_health, _kit.max_shield, ", ".join(kinds)])


## Movement powers of the fragile classes get out of a corner, and cloak is for walking away, as a player would do it.
func _play_power(slot: int, gap: float, away: Vector3, share: float, now: float) -> bool:
	var id := str(Abilities.power_of(str(_player.class_id), slot).get("id", ""))
	if id in ["phase_dash", "jet_leap"]:
		if gap > 6.0:
			return false
		var aim: Vector3 = _kit._aim
		var yaw: float = _player._yaw
		_player._yaw = atan2(away.x, away.z)
		_player._wish = Vector2(0, -1)
		_kit._aim = _player.global_position - away.normalized() * 20.0 + Vector3.UP
		var done: bool = _kit.use_power(slot)
		_kit._aim = aim
		_player._yaw = yaw
		return done
	if id == "cloak":
		if gap > 6.0 and share > 0.7 or not _kit.use_power(slot):
			return false
		_hide_until = now + 3.0
		return true
	return _kit.use_power(slot)


## Sees a blow coming, or not, as often as SKILL says. A blade blocks half of the time, everything else dodges.
func _react(now: float, blade: bool) -> void:
	if _guard_until > 0.0 and now > _guard_until:
		_guard_until = 0.0
		_kit._set_guard(false)
	for node in get_nodes_in_group("enemy"):
		var foe := node as Node3D
		if foe.get("_windup") == null or float(foe._windup) < 0.0:
			_seen_blows.erase(foe.get_instance_id())
			continue
		if str(foe._def.style) != "melee" or foe._target != _player or foe.global_position.distance_to(_player.global_position) > foe.attack_range * 1.4 or float(foe._windup) > 0.16:
			continue
		if _seen_blows.has(foe.get_instance_id()):
			continue
		_seen_blows[foe.get_instance_id()] = true
		if randf() > SKILL:
			continue
		if blade and randf() < 0.5:
			_kit._set_guard(true)
			_guard_until = now + 0.35
			answers[0] += int(_kit.has_buff("guard"))
		else:
			var body: Node = _player.get_node("Motion")
			var away: Vector3 = (_player.global_position - foe.global_position).cross(Vector3.UP)
			_dodges = _dodges % 7 + 1
			var kind: int = body.act
			body.take_wish(_dodges | (1 << 3) | ((roundi(fposmod(atan2(away.x, away.z), TAU) / TAU * 32.0) % 32) << 6))
			answers[1] += int(body.act != kind)


## Nearest enemy, but the one that can be seen comes first.
func _pick(camp: Node3D) -> Node3D:
	var best: Node3D = null
	var best_gap := INF
	for foe in camp._alive.values():
		if not is_instance_valid(foe) or not foe.health.alive:
			continue
		var gap: float = foe.global_position.distance_to(_player.global_position) + (0.0 if _kit._sees(foe) else 15.0)
		if gap < best_gap:
			best_gap = gap
			best = foe
	return best


## A place outside the camp, on open ground at about its height, with a clear way in.
func _doorstep(camp: Node3D) -> Vector3:
	var space := camp.get_world_3d().direct_space_state
	for far: float in [FAR, 20.0, 14.0, 9.0, 5.0]:
		for i in 12:
			var at := camp.global_position + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 12.0) * far
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5.0, at + Vector3.DOWN * 6.0, 1))
			if not hit.is_empty() and CombatRays.clear_line(space, hit.position + Vector3.UP * 1.5, camp.global_position + Vector3.UP * 1.5):
				return hit.position + Vector3.UP * 0.3
	return camp.global_position + Vector3.UP
