extends CharacterBody3D

const Tempo = preload("res://game/combat/tempo.gd")
const Poise = preload("res://game/combat/poise.gd")
const CharacterVisual = preload("res://scenes/player/character_visual.gd")

const CombatRays = preload("res://game/combat_rays.gd")
const SYNC_INTERVAL := 0.05
const TELEPORT_M := 4.0
const CLOAK_FLAG := 8

enum Kind { WILDLIFE, SCAVENGER }

@export var kind := Kind.WILDLIFE
@export var move_speed := 3.2
@export var attack_damage := 8.0
@export var attack_range := 1.7
@export var attack_cooldown := 1.0
@export var aggro_range := 10.0
@export var leash_range := 18.0
@export var loot_table_id := "wildlife"
@export var locomotion := 0

var health: Health
var state := "idle"
var _target: Node3D
var _origin := Vector3.ZERO
var _attack_cd := 0.0
var _patrol_t := 0.0
var _patrol_dir := Vector3.FORWARD
var _anim: AnimationPlayer
var _visual: Node3D
var known_by := {} # peer ids whose game has this enemy
var _sync_left := 0.0
var _net_ready := false
var _net_from := Vector3.ZERO
var _net_to := Vector3.ZERO
var _net_yaw := 0.0
var _net_t := 1.0
var _net_quiet := 0.0 # since the last update
var _net_wait := SYNC_INTERVAL # usual time between updates
var _net_uneven := 0.0
var _net_glide := SYNC_INTERVAL # how long one glide takes
var _status := {}
var _knock := Vector3.ZERO
var _poise: Poise
var _last_source := 0
var reacts_at := 0 # when two effects may meet on it again


func _ready() -> void:
	add_to_group("enemy")
	_origin = global_position
	health = Health.new()
	health.name = "Health"
	add_child(health)
	if kind == Kind.SCAVENGER:
		health.setup(70.0, 0.05)
		move_speed = 3.6
		attack_damage = 10.0
		loot_table_id = "scavenger"
	else:
		health.setup(45.0, 0.0)
		loot_table_id = "wildlife"
	health.died.connect(_on_died)
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	if kind == Kind.WILDLIFE:
		CharacterVisual.rebuild_wildlife(self)
		_anim = _visual.find_child("AnimationPlayer", true, false) as AnimationPlayer
	else:
		_anim = CharacterVisual.rebuild(self, "regular_male", "dark", "none", "scavenger")
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.4
	shape.shape = cap
	shape.position.y = 0.7
	add_child(shape)
	collision_layer = 2
	collision_mask = 1


## False once the connection has closed, when asking who the server is only logs errors.
func _online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED


func _physics_process(delta: float) -> void:
	if not _online():
		return
	if multiplayer.is_server() and health.alive:
		_attack_cd = maxf(0.0, _attack_cd - delta)
		_run_status(delta)
		if not health.alive:
			return
		if is_stunned():
			velocity = Vector3(0.0, velocity.y - 19.6 * delta, 0.0)
		else:
			_update_ai(delta)
		_apply_forces(delta)
		move_and_slide()
		var moving := Vector2(velocity.x, velocity.z).length() > 0.3
		locomotion = 3 if state == "chase" else (1 if moving else 0)
		if state == "attack":
			locomotion = 0
		_sync_left -= delta
		if _sync_left <= 0.0:
			_sync_left += SYNC_INTERVAL
			_tell_position(global_position, state, health.current, health.alive, locomotion, _visual.rotation.y if _visual else 0.0)
	_animate()


## Camp enemies appear while people play. A position that arrives before the enemy itself is an error on
## that computer, and slow ones drown in them, so only players who said they have this enemy get it.
func _tell_position(pos: Vector3, now_state: String, hp: float, is_alive: bool, loco: int, yaw: float) -> void:
	_tell(sync_enemy.bind(pos, now_state, hp, is_alive, loco, yaw))


## Sends a call with its bound arguments to every player who has this enemy.
func _tell(message: Callable) -> void:
	if not get_parent().is_in_group("encounter"):
		message.rpc()
		return
	var here := multiplayer.get_peers()
	for peer: int in known_by:
		if here.has(peer):
			message.rpc_id(peer)


func _process(delta: float) -> void:
	if not _online():
		return
	if not _net_ready or multiplayer.is_server() or state == "dead":
		return
	_net_quiet += delta
	_net_t = minf(1.0, _net_t + delta / _net_glide)
	global_position = _net_from.lerp(_net_to, _net_t)
	if _visual:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _net_yaw, 1.0 - exp(-18.0 * delta))


func _update_ai(delta: float) -> void:
	_target = _nearest_player()
	var dist_home := global_position.distance_to(_origin)
	if _target == null:
		state = "patrol" if kind == Kind.SCAVENGER else "idle"
	else:
		var dist := global_position.distance_to(_target.global_position)
		if dist_home > leash_range:
			state = "idle"
			_target = null
		elif dist <= attack_range and _can_strike(_target):
			state = "attack"
		elif dist <= aggro_range:
			state = "chase"
		elif kind == Kind.SCAVENGER:
			state = "patrol"
		else:
			state = "idle"
	match state:
		"idle":
			velocity = Vector3(0, velocity.y, 0)
		"patrol":
			_patrol_t -= delta
			if _patrol_t <= 0.0:
				_patrol_t = randf_range(1.5, 3.0)
				_patrol_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
			velocity = _patrol_dir * move_speed * 0.6
			if global_position.distance_to(_origin) > 6.0:
				_patrol_dir = (_origin - global_position).normalized()
			_face(velocity)
		"chase":
			var to_t := (_target.global_position - global_position)
			to_t.y = 0.0
			velocity = to_t.normalized() * move_speed
			_face(velocity)
		"attack":
			velocity = Vector3.ZERO
			if _target:
				_face(_target.global_position - global_position)
			if _attack_cd <= 0.0 and _target:
				_attack_cd = attack_cooldown
				if _target.has_method("server_receive_damage"):
					_bite(_target)
		_:
			velocity = Vector3.ZERO
	if not is_on_floor():
		velocity.y -= 19.6 * delta
	else:
		velocity.y = -1.0


## A dodge avoids it, and a guard can meet it.
func _bite(target: Node3D) -> void:
	var body := target.get_node_or_null("Motion")
	if body != null and body.invulnerable():
		return
	var amount := attack_damage
	var kit := target.get_node_or_null("Kit")
	if kit != null and target.get("riding") == null:
		amount = kit.fight.meet(self, amount)
	if amount > 0.0:
		target.server_receive_damage(amount, 0)


func _can_strike(target: Node3D) -> bool:
	var chest := Vector3(0.0, 0.9, 0.0)
	return CombatRays.clear_line_to(get_world_3d().direct_space_state, global_position + chest, target.global_position + chest, target)


func server_receive_damage(amount: float, source_peer: int) -> void:
	if not multiplayer.is_server() or not health.alive:
		return
	if source_peer > 1:
		_last_source = source_peer
	health.apply_damage(amount, source_peer)
	if health.alive and _anim:
		CharacterVisual.play_locomotion(_anim, locomotion, "hit")


## Effects that weapons and powers leave behind. Times are in seconds.
func server_apply_status(effects: Dictionary, source_peer: int) -> void:
	if not multiplayer.is_server() or not health.alive:
		return
	for key: String in ["stun", "slow", "mark", "lift"]:
		if float(effects.get(key, 0.0)) > 0.0:
			_status[key] = maxf(float(_status.get(key, 0.0)), float(effects[key]))
	if float(effects.get("burn", 0.0)) > 0.0:
		_status["burn"] = 3.0
		_status["burn_dps"] = float(effects.burn)
		_last_source = source_peer
	var push := float(effects.get("knock", 0.0))
	if push != 0.0 and effects.has("dir"):
		var dir: Vector3 = effects.dir
		_knock = Vector3(dir.x, 0.0, dir.z).normalized() * push * knock_share()
		velocity.y = absf(push) * 0.35 * knock_share()


## Hits wear an enemy down until it staggers. Heavy ones stand longer.
func server_wear(amount: float) -> void:
	if not multiplayer.is_server() or not health.alive:
		return
	if _poise == null:
		_poise = Poise.new(poise_size())
	if _poise.wear(amount, Time.get_ticks_msec()):
		server_stagger(Tempo.STAGGER_SEC)


func poise_size() -> float:
	return Tempo.enemy_poise(health.max_health, "normal")


func server_stagger(sec: float) -> void:
	if not multiplayer.is_server() or not health.alive:
		return
	if _poise == null:
		_poise = Poise.new(poise_size())
	_poise.steady(Time.get_ticks_msec(), sec)
	_status["stun"] = maxf(float(_status.get("stun", 0.0)), sec)
	_attack_cd = maxf(_attack_cd, sec)


## Heavy enemies move less when something throws them.
func knock_share() -> float:
	return 1.0


func is_marked() -> bool:
	return float(_status.get("mark", 0.0)) > 0.0


func is_stunned() -> bool:
	return float(_status.get("stun", 0.0)) > 0.0 or float(_status.get("lift", 0.0)) > 0.0


func _run_status(delta: float) -> void:
	for key: String in ["stun", "slow", "mark", "lift", "burn"]:
		if _status.has(key):
			_status[key] = float(_status[key]) - delta
			if _status[key] <= 0.0:
				_status.erase(key)
	if _status.has("burn"):
		health.apply_damage(float(_status.burn_dps) * delta, _last_source)


func _apply_forces(delta: float) -> void:
	if _status.has("slow"):
		velocity.x *= 0.45
		velocity.z *= 0.45
	if _status.has("lift"):
		velocity = Vector3(0.0, 1.6 if float(_status.lift) > 1.2 else 0.0, 0.0)
	if _knock.length() > 0.3:
		velocity.x += _knock.x
		velocity.z += _knock.z
		_knock = _knock.move_toward(Vector3.ZERO, 26.0 * delta)


func _killer() -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if _last_source > 1 and int(node.get("owner_peer_id")) == _last_source:
			return node
	return _nearest_player()


func _on_died() -> void:
	state = "dead"
	velocity = Vector3.ZERO
	locomotion = 0
	AudioHooks.play("weapon_hit", global_position)
	var table: LootTable = GameData.get_loot(loot_table_id)
	if table:
		var spawner := get_tree().get_first_node_in_group("world_item_spawner")
		for drop in table.roll():
			if spawner and spawner.has_method("spawn_loot"):
				spawner.spawn_loot(Items.catalog().make_instance(str(drop.def_id), int(drop.quantity)), global_position + Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5)))
	var killer := _killer()
	if killer and killer.has_method("server_add_xp"):
		killer.server_add_xp(20 if kind == Kind.SCAVENGER else 12)
	if killer and has_node("/root/Journal"):
		get_node("/root/Journal").note_kill(self, killer)
	sync_enemy_death.rpc(global_position)
	if _anim:
		CharacterVisual.play_locomotion(_anim, 0, "death")
	await get_tree().create_timer(1.2).timeout
	queue_free()


func _nearest_player() -> Node3D:
	var best: Node3D = null
	var best_d := aggro_range
	for node in get_tree().get_nodes_in_group("player"):
		if not (node is Node3D):
			continue
		if node.has_method("is_alive") and not node.is_alive():
			continue
		if (int(node.get("combat_flags")) & CLOAK_FLAG) != 0:
			continue
		var d := global_position.distance_to((node as Node3D).global_position)
		if d <= best_d:
			best_d = d
			best = node
	if best != null:
		# A companion that is clearly closer than its owner draws the attack.
		for node in get_tree().get_nodes_in_group("companion"):
			var gap := global_position.distance_to((node as Node3D).global_position)
			if gap < best_d * 0.6 and node.is_alive():
				best_d = gap / 0.6
				best = node
	return best


func _face(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.05 or _visual == null:
		return
	_visual.rotation.y = atan2(-flat.x, -flat.z)


func _animate() -> void:
	if _anim == null:
		return
	if kind == Kind.WILDLIFE:
		var moving := locomotion == 1 or locomotion == 3
		var clip := "run" if locomotion == 3 else "walk"
		if state == "dead":
			_anim.stop()
		elif moving and _anim.has_animation(clip):
			if _anim.current_animation != clip:
				_anim.play(clip)
		elif _anim.has_animation("up"):
			if _anim.current_animation != "up":
				_anim.play("up")
		elif _anim.is_playing():
			_anim.stop()
		return
	if state == "dead":
		CharacterVisual.play_locomotion(_anim, 0, "death")
		return
	if state == "attack":
		CharacterVisual.play_locomotion(_anim, 0, "zombie_attack")
		return
	CharacterVisual.play_locomotion(_anim, locomotion)


@rpc("authority", "unreliable_ordered", "call_local")
func sync_enemy(pos: Vector3, new_state: String, hp: float, is_alive: bool, loco: int = 0, yaw: float = 0.0) -> void:
	if not multiplayer.is_server():
		if state == "dead":
			return
		_receive_pose(pos, yaw)
	state = new_state
	locomotion = loco
	if health:
		health.current = hp
		health.alive = is_alive
	_animate()


@rpc("authority", "reliable", "call_local")
func sync_enemy_death(pos: Vector3) -> void:
	state = "dead"
	locomotion = 0
	if health:
		health.current = 0.0
		health.alive = false
	_animate()
	if multiplayer.is_server():
		return
	global_position = pos
	collision_layer = 0
	await get_tree().create_timer(1.2).timeout
	visible = false


## Glide between server updates. Large jumps are placed directly.
func _receive_pose(pos: Vector3, yaw: float) -> void:
	# Updates never come evenly. Gliding a little longer than the usual wait keeps an enemy moving through a late one.
	if _net_ready and _net_quiet < 0.5:
		_net_wait = lerpf(_net_wait, _net_quiet, 0.1)
		_net_uneven = lerpf(_net_uneven, absf(_net_quiet - _net_wait), 0.1)
		_net_glide = clampf(_net_wait + 2.0 * _net_uneven, SYNC_INTERVAL, 0.16)
	_net_quiet = 0.0
	var jumped := not _net_ready or global_position.distance_to(pos) > TELEPORT_M
	_net_from = pos if jumped else global_position
	_net_to = pos
	_net_yaw = yaw
	_net_t = 0.0
	_net_ready = true
	if jumped:
		global_position = pos
		if _visual:
			_visual.rotation.y = yaw
