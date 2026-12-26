extends Node

## How one player moves and holds the body: which way it faces, whether it is ready to fight, and what slows it down.
## The server decides. The player's own computer works out the same for itself, so nothing waits for the network.
## Everybody else sees the result through motion_flags and the turn of the body.

const Movement = preload("res://net/movement.gd")
const CombatRays = preload("res://game/combat_rays.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const Climbing = preload("res://scenes/player/climbing.gd")

## Bits of player.motion_flags.
const STEADY := 1
const TIRED := 2
const WOUNDED := 4
const LOADED := 8

## Somebody ready to fight moves with guarded steps and faces the crosshair for this long after the last reason.
const STEADY_SEC := 3.0
const ENEMY_NEAR := 16.0
const SENSE_SEC := 0.2
const WOUNDED_SHARE := 0.3
## A bag heavier than this bends the back.
const HEAVY_BAG := 160.0

## What the body can be doing instead of plain walking. See act.
const NONE := 0
const STEP := 1 ## a quick step aside, eyes on the enemy
const ROLL := 2
const HARD_LAND := 3
const STAGGER := 4
const VAULT := 5 ## over a low wall in a run
const MANTLE := 6 ## up onto an edge
const LADDER := 7
const CLIMBS := [VAULT, MANTLE, LADDER]
const VAULT_COST := 8.0
const EAGER_SEC := 0.45
const LADDER_PACE := 1.7
const LADDER_FAST := 2.7
const LADDER_SLIDE := 5.5
## Seconds, metres per second at the start, stamina, and the part of the time in which nothing hits.
const DODGES := {
	STEP: {"time": 0.44, "speed": 9.6, "cost": 18.0, "safe": Vector2(0.02, 0.24), "free": 0.3},
	ROLL: {"time": 0.78, "speed": 8.4, "cost": 26.0, "safe": Vector2(0.04, 0.42), "free": 0.6},
}
## Leaving the ground faster than this ends in a roll, or on the knees for whoever does not keep moving.
const HARD_FALL := 13.5
const HARD_LAND_SEC := 0.6
const MAX_STAMINA := 100.0
const REGEN := 30.0
const REGEN_WAIT := 0.7
const SPRINT_COST := 5.0
const SPRINT_COST_FIGHT := 9.0
## Out of breath below the first, and well again above the second.
const TIRED_AT := 12.0
const RESTED_AT := 45.0
## A hit that lands on the server just before a dodge from a slow connection arrives is forgiven up to here.
const LAG_GRACE := 0.1

## A dodge, a landing, a stagger or a commitment has begun.
signal acted(kind: int)

var player: CharacterBody3D
var stamina := MAX_STAMINA
var act := NONE
## The way it goes, in world space, and the time since it began.
var act_way := Vector3.FORWARD
var act_age := 0.0
var act_time := 0.0
## The last request taken from the player's input.
var taken := 0
var _wish_code := 0
var _wish_count := 0
var _act_count := 0
var _wait := 0.0
var _committed := 0.0
var _commit_time := 0.0
var _commit_share := 1.0
var _commit_free := 1.0
var _push := Vector3.ZERO
var _last_dodge := 10.0
var _fall := 0.0
var _airborne := false
var _tell := 0.0
var _told := -1.0
var _target: Node3D
var _sense := 0.0
var _ready_left := 0.0
var _load := 0.0
## What is being climbed right now. See climbing.gd.
var plan := {}
var ladder: Node3D
var _no_ladder := 0.0
var _rolled_at := -100000
var _seen_at := 0
var _seen_share := 0.0
## Somebody else's movement is shown when their place gets there, not when the message comes: [time, code] still to be shown.
var _coming: Array[Array] = []
var _code := 0
var _newest_code := -1
## The same for standing, running and falling: [time, posture].
var _postures: Array[Array] = []
var _posture := -1
var _newest_posture := -1
var _air := 0.0
var _eager := 0.0
## When the last vault was seen, on every computer.
var vaulted_msec := -1000
var _owed_climb := [] # kind, way, seconds left
## Server: by how many seconds a climb began too late. It goes a little faster until that is made up for.
var _late := 0.0


func _ready() -> void:
	player = get_parent() as CharacterBody3D


func has(flag: int) -> bool:
	return (int(player.motion_flags) & flag) != 0


## True while the player aims, fights or guards: quick changes of speed, and the body faces the crosshair.
func steady() -> bool:
	if not Movement.weighty:
		return true
	return has(STEADY) or _aims() or lock_target() != null


## What the ground and the load leave of the speed.
func speed_scale() -> float:
	if not Movement.weighty:
		return 1.0
	var scale := 1.0
	if act in [HARD_LAND, STAGGER]:
		return 0.12
	if _committed > 0.0:
		scale *= _commit_share
	if player._sprint and has(TIRED):
		scale *= 0.84
	var wish: Vector2 = player._wish
	if player.is_on_floor() and wish.length() > 0.05:
		scale *= Movement.slope_scale(player.get_floor_normal(), Basis(Vector3.UP, player._yaw) * Vector3(wish.x, 0.0, wish.y))
	if has(LOADED):
		scale *= 0.93
	return scale


## The server looks around now and then for the reasons to be ready.
func sense(delta: float) -> void:
	_ready_left = maxf(0.0, _ready_left - delta)
	_sense -= delta
	if _sense > 0.0:
		return
	_sense = SENSE_SEC
	if _aims() or player._attack_cd > 0.0 or lock_target() != null or _enemy_near():
		_ready_left = STEADY_SEC
	var flags := STEADY if _ready_left > 0.0 else 0
	var health: Health = player._health
	if stamina <= TIRED_AT or (has(TIRED) and stamina < RESTED_AT):
		flags |= TIRED
	if health != null and health.alive and health.current < health.max_health * WOUNDED_SHARE:
		flags |= WOUNDED
	# Weighing the bag is slow and it changes seldom.
	_load -= SENSE_SEC
	if _load <= 0.0:
		_load = 2.0
		if player.inventory.total_weight() > HEAVY_BAG:
			flags |= LOADED
	else:
		flags |= int(player.motion_flags) & LOADED
	player.motion_flags = flags


# --- For the fighting --------------------------------------------------------------------------------

## Whether the body is free for "attack", "shoot", "block", "power", "dodge", "jump" or "climb".
func can_act(kind: String) -> bool:
	if not player.is_alive() or not str(player.held_by).is_empty() or player.riding != null:
		return false
	if act in CLIMBS:
		return false
	if act == STAGGER or act == HARD_LAND:
		return act_age > act_time * 0.75 and kind == "dodge"
	if DODGES.has(act):
		if kind == "shoot":
			return act == STEP or act_age > float(DODGES[act].free)
		return act_age > float(DODGES[act].free)
	if _committed > 0.0 and kind != "shoot":
		return kind in ["dodge", "block"] and _committed < _commit_time * (1.0 - _commit_free)
	return true


## Takes stamina if there is any left. The last bit of strength is enough for one more, as long as it is not zero.
func spend(amount: float) -> bool:
	if stamina <= 0.5:
		return false
	stamina = maxf(0.0, stamina - amount)
	_wait = REGEN_WAIT
	return true


## Server: nothing hits right now.
func invulnerable() -> bool:
	return DODGES.has(act) and act_age >= float(DODGES[act].safe.x) and act_age <= float(DODGES[act].safe.y) + _grace()


## Server: an attack holds the body for this long, with this share of the normal speed. From the given part of the
## time on, a dodge or a block may end it early.
func commit(seconds: float, move_share: float = 0.35, free_after: float = 0.6) -> void:
	_begin_commit(seconds, move_share, free_after)
	if _owner_online():
		client_commit.rpc_id(int(player.owner_peer_id), seconds, move_share, free_after)


func cancel_commit() -> void:
	_committed = 0.0
	if player.multiplayer.is_server() and _owner_online():
		client_commit.rpc_id(int(player.owner_peer_id), 0.0, 1.0, 1.0)


## Server: a heavy hit throws the player off balance, and a push moves the body.
func stagger(seconds: float, push: Vector3 = Vector3.ZERO) -> void:
	_begin_stagger(seconds, push)
	if _owner_online():
		client_stagger.rpc_id(int(player.owner_peer_id), seconds, push)


## The enemy the player keeps in view, or null.
func lock_target() -> Node3D:
	if _target != null and (not is_instance_valid(_target) or not CombatRays.is_living(_target)):
		_target = null
	return _target


func committed() -> bool:
	return _committed > 0.0


@rpc("authority", "reliable", "call_remote")
func client_commit(seconds: float, move_share: float, free_after: float) -> void:
	if player._kit.own_swing.knows_slowdown(seconds):
		return # it began here when the button went down
	_begin_commit(seconds, move_share, free_after)


@rpc("authority", "reliable", "call_remote")
func client_stagger(seconds: float, push: Vector3) -> void:
	_begin_stagger(seconds, push)


@rpc("authority", "unreliable_ordered", "call_remote")
func client_stamina(value: float) -> void:
	# Both sides count alike. Only a real difference is taken over.
	if absf(value - stamina) > 9.0:
		stamina = value


## The player's own computer: keep this enemy in view, or none.
func choose_target(enemy: Node3D) -> void:
	_target = enemy
	if not player.multiplayer.is_server():
		request_target.rpc_id(1, get_path_to(enemy) if enemy != null else NodePath(""))


@rpc("any_peer", "reliable", "call_remote")
func request_target(path: NodePath) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id() != int(player.owner_peer_id):
		return
	var node := get_node_or_null(path) if not path.is_empty() else null
	_target = node as Node3D if node != null and node.is_in_group("enemy") else null


func _begin_commit(seconds: float, move_share: float, free_after: float) -> void:
	_committed = clampf(seconds, 0.0, 4.0)
	_commit_time = _committed
	_commit_share = clampf(move_share, 0.0, 1.0)
	_commit_free = clampf(free_after, 0.0, 1.0)


func _begin_stagger(seconds: float, push: Vector3) -> void:
	_committed = 0.0
	_begin(STAGGER, Vector3(push.x, 0.0, push.z).normalized() if push.length() > 0.1 else Vector3.ZERO, clampf(seconds, 0.1, 3.0))
	_push = push.limit_length(20.0)


func _owner_online() -> bool:
	return int(player.owner_peer_id) > 1 and multiplayer.has_multiplayer_peer() and multiplayer.get_peers().has(int(player.owner_peer_id))


func _grace() -> float:
	var link := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if link == null or not _owner_online():
		return 0.0
	var line := link.get_peer(int(player.owner_peer_id))
	return minf(line.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME) * 0.0005, LAG_GRACE) if line != null else 0.0


# --- Dodging, falling, breath ------------------------------------------------------------------------

## The player's own computer: asks for a dodge. It begins with the next step, here and on the server.
## False if the body is not free for one.
func want_dodge() -> bool:
	if not can_act("dodge") or player.harvest_left > 0.0 or stamina <= 0.5 or not player.is_on_floor() or int(player._stance) == Movement.STANCE_PRONE:
		return false
	var wish: Vector2 = player._wish
	var away := Vector3(wish.x, 0.0, wish.y) if wish.length() > 0.1 else Vector3(0.0, 0.0, 1.0)
	away = Basis(Vector3.UP, player._sample_yaw()) * away
	var kind := STEP if steady() and _last_dodge > 0.75 else ROLL
	if wish.length() <= 0.1:
		kind = STEP
	_wish_count = _wish_count % 7 + 1
	var turn := roundi(fposmod(atan2(away.x, away.z), TAU) / TAU * 32.0) % 32
	_wish_code = _wish_count | (kind << 3) | (turn << 6)
	take_wish(_wish_code)
	return true


## Goes along with every input, so that a lost packet does not lose the dodge.
func wish_code() -> int:
	return _wish_code


func take_wish(code: int) -> void:
	# A menu or an open chat sends 0, and afterwards the last wish again. That is not a new one.
	if code == 0 or code == taken:
		return
	taken = code
	if not can_act("dodge") or player.harvest_left > 0.0:
		return
	var kind := (code >> 3) & 7
	if kind in CLIMBS:
		var angle := float((code >> 6) & 31) / 32.0 * TAU
		_follow_climb(kind, Vector3(sin(angle), 0.0, cos(angle)))
		return
	if not DODGES.has(kind) or not spend(float(DODGES[kind].cost)):
		return
	var turn := float((code >> 6) & 31) / 32.0 * TAU
	_committed = 0.0
	_last_dodge = 0.0
	_begin(kind, Vector3(sin(turn), 0.0, cos(turn)), float(DODGES[kind].time))


func _end() -> void:
	act = NONE
	ladder = null
	if player.multiplayer.is_server():
		player.motion_act = _act_count << 3


# --- Climbing ----------------------------------------------------------------------------------------

## Jumping at a wall climbs it, if it has an edge within reach. In the air it is enough to hold the key.
## Walking into a ladder takes hold of it. The player's own computer decides this and tells the server with the input, so
## that both begin at the same step. The server looks for the edge itself.
func reach(yaw: float) -> void:
	var wish: Vector2 = player._wish
	if not Movement.weighty or act != NONE or wish.length() < 0.1 or int(player._stance) != Movement.STANCE_STAND or player.harvest_left > 0.0 or not can_act("climb"):
		return
	var way := (Basis(Vector3.UP, yaw) * Vector3(wish.x, 0.0, wish.y)).normalized()
	if _no_ladder <= 0.0:
		ladder = Climbing.ladder_for(player, way)
		if ladder != null:
			_tell_climb(LADDER, way)
			_begin(LADDER, Climbing.inward(ladder), INF)
			return
	# A jump pressed a step too early still means the wall.
	if player._jump:
		_eager = EAGER_SEC
	if _eager <= 0.0 and not (player._jump_held and not player.is_on_floor() and player.velocity.y < 3.0):
		return
	var found := Climbing.find(player, way)
	if not found.is_empty() and spend(_climb_cost(found)):
		_tell_climb(VAULT if found.kind == "vault" else MANTLE, way)
		_climb(found)


func _climb_cost(found: Dictionary) -> float:
	return VAULT_COST * (1.0 if found.kind == "vault" else maxf(1.0, found.high))


func _tell_climb(kind: int, way: Vector3) -> void:
	_wish_count = _wish_count % 7 + 1
	_wish_code = _wish_count | (kind << 3) | (roundi(fposmod(atan2(way.x, way.z), TAU) / TAU * 32.0) % 32 << 6)
	taken = _wish_code


## Server: the player's computer began to climb. A step behind, the wall may still be a little further away, or the
## last movement not quite over, so it tries again for a moment.
func _follow_climb(kind: int, way: Vector3) -> void:
	if _tried_climb(kind, way):
		if not _owed_climb.is_empty() and act in [VAULT, MANTLE]:
			_late = 0.35 - float(_owed_climb[2])
		_owed_climb = []
	elif _owed_climb.is_empty():
		_owed_climb = [kind, way, 0.35]


func _tried_climb(kind: int, way: Vector3) -> bool:
	if not can_act("climb"):
		return false
	if kind == LADDER:
		ladder = Climbing.ladder_for(player, way, 0.5)
		if ladder != null:
			_begin(LADDER, Climbing.inward(ladder), INF)
		return ladder != null
	var found := Climbing.find(player, way, 0.5, _air < 0.4, kind == VAULT)
	if found.is_empty() or not spend(_climb_cost(found)):
		return false
	if kind == MANTLE:
		found.kind = "mantle"
	_climb(found)
	return true


func _climb(found: Dictionary) -> void:
	plan = found
	_begin(VAULT if found.kind == "vault" else MANTLE, found.inward, Climbing.seconds(found))
	act_age = float(found.skip) * act_time


func _on_ladder(delta: float) -> Vector3:
	if not is_instance_valid(ladder):
		_end()
		return Vector3.ZERO
	var frame := ladder.global_transform.orthonormalized()
	var at := frame.affine_inverse() * player.global_position
	var high := float(ladder.get_meta("high"))
	var wish: float = -player._wish.y
	if player._jump and act_age > 0.25:
		_no_ladder = 0.6
		_end()
		return frame.basis.z * 3.2 + Vector3.UP * 3.0
	var aside := Vector2(at.x, at.z - Climbing.LADDER_GAP)
	var pace := 0.0
	if wish > 0.1:
		pace = LADDER_FAST if player._sprint and not has(TIRED) else LADDER_PACE
		if at.y >= high - 1.0:
			var found := Climbing.find(player, act_way)
			pace = 0.0
			if not found.is_empty():
				found.kind = "mantle"
				found.skip = 0.0
				_climb(found)
				return Vector3.ZERO
	elif wish < -0.1:
		pace = -(LADDER_SLIDE if player._sprint else LADDER_PACE)
		if at.y < 0.12 or (player.is_on_floor() and at.y < high - 0.5):
			_no_ladder = 0.3
			_end()
			return Vector3.ZERO
	# From the top it goes out over the edge first, and then down.
	if aside.length() > 0.2 and at.y > high - 1.1:
		pace = 0.0
	var pull := (-aside / delta).limit_length(3.0)
	return frame.basis * Vector3(pull.x, 0.0, pull.y) + Vector3.UP * pace


## How the rest of the body sees it: hanging on a ladder is its own way of moving.
func gait(locomotion: int) -> int:
	if str(player.held_by) == "ship": # the pilot's seat
		return Movement.LOCO_SEAT
	if act == LADDER:
		return Movement.LOCO_CLIMB
	return Movement.LOCO_IDLE if act in CLIMBS else locomotion


## For the body on every computer: the share of a climb that is over, or -1. Others work out the edge for themselves.
func climbed() -> float:
	if shown()[0] == VAULT:
		vaulted_msec = Time.get_ticks_msec()
	if plan.is_empty():
		return -1.0
	if not player.is_local_owner() and not player.multiplayer.is_server():
		var share := float(Time.get_ticks_msec() - _seen_at) * 0.001 / act_time + float(plan.skip)
		if share > 1.3:
			return -1.0
		_seen_share = maxf(_seen_share, _share_there(share))
		return _seen_share if _seen_share < 0.99 else -1.0
	return clampf(act_age / act_time, 0.0, 1.0) if act in [VAULT, MANTLE] else -1.0


## How far a climb is that brings the feet to the place shown now. The time only decides where the place stands still.
func _share_there(by_time: float) -> float:
	var best := by_time
	var least := INF
	for step in 41:
		var share := step / 40.0
		var off := Climbing.place(plan, share).distance_squared_to(player.global_position) + 0.05 * (share - by_time) * (share - by_time)
		if off < least:
			least = off
			best = share
	return best


## For the body on every computer: the share of a roll that is over, or -1.
func rolled() -> float:
	if player.is_local_owner() or player.multiplayer.is_server():
		return clampf(act_age / act_time, 0.0, 1.0) if act == ROLL else -1.0
	var share := (Time.get_ticks_msec() - _rolled_at) * 0.001 / float(DODGES[ROLL].time)
	return share if share < 1.0 and shown()[0] == ROLL else -1.0


func watch(kind: int, way: Vector3) -> void:
	if player.is_local_owner() or player.multiplayer.is_server():
		return
	if kind == ROLL:
		_rolled_at = Time.get_ticks_msec()
	if kind in [VAULT, MANTLE]:
		_seen_at = Time.get_ticks_msec()
		# Nobody knows here whether somebody else stands on the ground, but the server has already allowed the climb.
		plan = Climbing.find(player, way, 0.5, true, kind == VAULT)
		if kind == MANTLE and not plan.is_empty():
			plan.kind = "mantle"
			# As in find(): out of a run or in the air there is no crouch before it.
			plan.skip = 0.2 if float(plan.high) >= 1.0 and player._playback.pace() > Climbing.VAULT_PACE else 0.0
		_seen_share = 0.0
		act_time = Climbing.seconds(plan) if not plan.is_empty() else 0.8


func _begin(kind: int, way: Vector3, seconds: float) -> void:
	act = kind
	act_way = way
	act_age = 0.0
	act_time = seconds
	_late = 0.0
	_push = Vector3.ZERO
	_act_count = (_act_count + 1) % 64
	if player.multiplayer.is_server():
		player.motion_act = kind | (_act_count << 3) | (roundi(fposmod(atan2(way.x, way.z), TAU) / TAU * 32.0) % 32 << 9)
	acted.emit(kind)


## What others see: the kind, a number that changes with each new one, and the way.
## The place has been changing since the message before the one that says why.
const BEFORE := 0.1
const POSTURE_BEFORE := 0.03


func follow(newest: float, clock: float) -> void:
	var code := int(player.motion_act)
	if _newest_code < 0:
		_code = code
	elif code != _newest_code:
		_coming.append([newest - BEFORE, code])
	_newest_code = code
	while not _coming.is_empty() and (_coming[0][0] <= clock or _coming[0][0] > clock + 1.0):
		_code = _coming.pop_front()[1]
	_follow_posture(newest, clock)


## Whoever lands is shown on the ground only when the shown place is there, too.
func _follow_posture(newest: float, clock: float) -> void:
	var now := int(player.locomotion)
	if _newest_posture < 0 or Movement.LOCO_SEAT in [now, _newest_posture]:
		_postures.clear()
		_posture = now
	elif now != _newest_posture:
		_postures.append([newest - POSTURE_BEFORE, now])
	_newest_posture = now
	while not _postures.is_empty() and (_postures[0][0] <= clock or _postures[0][0] > clock + 1.0):
		_posture = _postures.pop_front()[1]


## The posture that fits the place where this player is shown.
func posture() -> int:
	if _posture < 0 or player.is_local_owner() or player.multiplayer.is_server():
		return int(player.locomotion)
	return _posture


func shown() -> Array:
	if player.is_local_owner() or player.multiplayer.is_server():
		return [act, _act_count, act_way]
	var code := _code if _newest_code >= 0 else int(player.motion_act)
	var turn := float(code >> 9) / 32.0 * TAU
	return [code & 7, (code >> 3) & 63, Vector3(sin(turn), 0.0, cos(turn))]


func may_jump(wanted: bool) -> bool:
	return wanted and (not Movement.weighty or can_act("jump"))


func may_sprint(wanted: bool) -> bool:
	return wanted and (not Movement.weighty or (act == NONE and _committed <= 0.0))


## One step of time, before the player moves. Runs on the server and on the player's own computer.
func tick(delta: float) -> void:
	_last_dodge += delta
	_no_ladder = maxf(0.0, _no_ladder - delta)
	_eager = maxf(0.0, _eager - delta)
	if not _owed_climb.is_empty():
		_owed_climb[2] -= delta
		_follow_climb(_owed_climb[0], _owed_climb[1])
		if not _owed_climb.is_empty() and _owed_climb[2] <= 0.0:
			_owed_climb = []
	_air = 0.0 if player.is_on_floor() else _air + delta
	_committed = maxf(0.0, _committed - delta)
	if act != NONE:
		act_age += delta
		if _late > 0.0 and act in [VAULT, MANTLE]:
			act_age += minf(_late, delta * 0.7)
			_late -= minf(_late, delta * 0.7)
		if act_age >= act_time:
			_end()
	_watch_fall()
	var speed := Vector2(player.velocity.x, player.velocity.z).length()
	_wait = maxf(0.0, _wait - delta)
	if Movement.weighty and player._sprint and speed > Movement.JOG_SPEED + 0.5 and player.is_on_floor():
		stamina = maxf(0.0, stamina - (SPRINT_COST_FIGHT if has(STEADY) else SPRINT_COST) * delta)
		_wait = maxf(_wait, 0.35)
	elif _wait <= 0.0:
		stamina = minf(MAX_STAMINA, stamina + REGEN * (0.6 if speed > 1.0 else 1.0) * delta)
	if player.multiplayer.is_server():
		_tell -= delta
		if _tell <= 0.0 and not is_equal_approx(stamina, _told) and _owner_online():
			_tell = 0.25
			_told = stamina
			client_stamina.rpc_id(int(player.owner_peer_id), stamina)


func _watch_fall() -> void:
	if not Movement.weighty:
		return
	if act in CLIMBS:
		_airborne = false
		_fall = 0.0
		return
	if not player.is_on_floor():
		_airborne = true
		_fall = maxf(_fall, -player.velocity.y) if player.locomotion != Movement.LOCO_SWIM else 0.0
		return
	if _airborne and _fall > HARD_FALL and act == NONE and player.is_alive():
		var wish: Vector2 = player._wish
		if wish.length() > 0.3:
			_begin(ROLL, Basis(Vector3.UP, player._yaw) * Vector3(wish.x, 0.0, wish.y).normalized(), float(DODGES[ROLL].time))
		else:
			_begin(HARD_LAND, Vector3.ZERO, HARD_LAND_SEC)
	_airborne = false
	_fall = 0.0


## Dodges and pushes carry the body in place of walking.
func steer(velocity: Vector3, delta: float) -> Vector3:
	if DODGES.has(act):
		var share := act_age / act_time
		var pace := float(DODGES[act].speed) * (1.0 - share * share * 0.75) * float(player.move_scale)
		if act == STEP:
			pace = float(DODGES[act].speed) * (1.0 - share) * clampf(share * 8.0, 0.35, 1.0)
		velocity.x = act_way.x * pace
		velocity.z = act_way.z * pace
	elif act == STAGGER and _push != Vector3.ZERO:
		velocity.x += _push.x
		velocity.z += _push.z
		_push = _push.move_toward(Vector3.ZERO, 30.0 * delta)
	elif act == VAULT or act == MANTLE:
		var off := Climbing.place(plan, minf(1.0, act_age / act_time)) - player.global_position
		if off.length() > 0.6:
			# Something is in the way, or somebody else pushed.
			_end()
			return Vector3.ZERO
		velocity = (off / delta).limit_length(14.0)
	elif act == LADDER:
		velocity = _on_ladder(delta)
	return velocity


# --- Reasons to be ready ------------------------------------------------------------------------------

func _aims() -> bool:
	if player.multiplayer.is_server():
		return player._kit != null and (player._kit.aiming or player._kit._trigger)
	var control := player.get_node_or_null("CombatControl")
	return control != null and (bool(control._aiming) or bool(control._down))


func armed() -> bool:
	var held := str(player.held_def)
	return not held.is_empty() and (Arsenal.WEAPONS.has(held) or held in ["basic_melee", "iron_blade", "combat_knife", "basic_firearm", "hunting_rifle", "pump_shotgun", "hunting_bow"])


func _enemy_near() -> bool:
	if not armed():
		return false
	for node in get_tree().get_nodes_in_group("enemy"):
		var enemy := node as Node3D
		if enemy != null and enemy.global_position.distance_squared_to(player.global_position) < ENEMY_NEAR * ENEMY_NEAR and CombatRays.is_living(enemy):
			return true
	return false


## Turns the body. Ready to fight it faces the crosshair, otherwise it goes where the feet go, and it takes a moment
## to come round. Standing still it stays as it is, and the camera can go around it.
func turn(delta: float) -> void:
	var visual := player.get_node("Visual") as Node3D
	var now := visual.rotation.y
	if not Movement.weighty:
		visual.rotation.y = player._yaw
		return
	var flat := Vector2(player.velocity.x, player.velocity.z)
	var speed := flat.length()
	var wanted := now
	var quick := 9.0
	var most := lerpf(13.0, 6.5, clampf(speed / Movement.SPRINT_SPEED, 0.0, 1.0))
	var acts: bool = not str(player._action_clip).is_empty() or player.harvest_left > 0.0
	var runs: bool = player._sprint and speed > Movement.JOG_SPEED and not _aims() and not acts
	if (steady() or acts) and not runs:
		wanted = player._yaw
		quick = 22.0
		most = 18.0
	elif int(player._applied_stance) == Movement.STANCE_PRONE:
		wanted = player._yaw
		most = 3.0
	elif speed > 0.4 and player._wish.length() > 0.05:
		wanted = atan2(-flat.x, -flat.y)
		var goal := Basis(Vector3.UP, player._yaw) * Vector3(player._wish.x, 0.0, player._wish.y)
		if flat.dot(Vector2(goal.x, goal.z)) < 0.0 and speed < 2.6:
			# Going back the other way: the feet brake, and the body comes round over them before it stands still.
			wanted = atan2(-goal.x, -goal.z)
	if act in CLIMBS:
		wanted = atan2(-act_way.x, -act_way.z)
		quick = 30.0
		most = 14.0
	elif act == ROLL:
		wanted = atan2(-act_way.x, -act_way.z)
		quick = 30.0
		most = 20.0
	elif _committed > 0.0:
		# A swing goes where it was aimed.
		most = 3.5
	var off := wrapf(wanted - now, -PI, PI)
	visual.rotation.y = wrapf(now + clampf(off * minf(1.0, quick * delta), -most * delta, most * delta), -PI, PI)
