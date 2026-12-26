extends CharacterBody3D

## The server's side of a companion: follows its owner, fights whatever its owner fights, and rests when beaten.
## Nothing collides with it, so it can never block a door or push anybody. When it is left behind or stuck it
## comes back beside its owner. Players see it through scenes/combat/companion_view.gd.

const Companions = preload("res://game/combat/companions.gd")
const Bestiary = preload("res://game/combat/bestiary.gd")
const CombatRays = preload("res://game/combat_rays.gd")

const LOST_M := 22.0
const STUCK_SEC := 2.5
const HELP_M := 20.0

var kit: Node
var player: CharacterBody3D
var one := {} # its entry in kit.companions
var health: Health
var state := "idle"
## What happened since the last update that players should see: "windup", "shot" and where it went.
var shown: Array = []

var _def := {}
var _target: Node3D
var _look := 0.0
var _wait := 0.0
var _windup := -1.0
var _stuck := 0.0
var _seek := 0.0
var _side := 1.0
var _side_left := 0.0


func _ready() -> void:
	add_to_group("companion")
	_def = Bestiary.kind(str(one.kind))
	health = Health.new()
	health.name = "Health"
	add_child(health)
	health.setup(Companions.max_health(one))
	health.died.connect(func() -> void: kit.companion_down())
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 0.7
	shape.shape = cap
	shape.position.y = 0.36
	add_child(shape)
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.3
	come_back()


func is_alive() -> bool:
	return health != null and health.alive


func server_receive_damage(amount: float, _source: int) -> void:
	if is_alive():
		health.apply_damage(amount, 0)


func yaw() -> float:
	return _look


## Beside its owner, where there is room and ground.
func come_back() -> void:
	var middle := player.global_position + Vector3.UP * 0.9
	var space := player.get_world_3d().direct_space_state
	var back := CombatRays.forward(player._yaw) * -1.6
	var spot := player.global_position
	for i in 6:
		var way := back.rotated(Vector3.UP, i * TAU / 6.0)
		if CombatRays.clear_line(space, middle, middle + way * 1.25) and not CombatRays.clear_line(space, middle + way, middle + way + Vector3.DOWN * 2.5):
			spot = player.global_position + way
			break
	global_position = spot + Vector3.UP * 0.1
	velocity = Vector3.ZERO
	_stuck = 0.0


func _physics_process(delta: float) -> void:
	if not is_alive():
		return
	_wait = maxf(0.0, _wait - delta)
	_seek -= delta
	if _seek <= 0.0:
		_seek = 0.3
		_target = _pick_target()
	var gap := global_position.distance_to(player.global_position)
	if gap > LOST_M:
		come_back()
	if _target != null and (not is_instance_valid(_target) or not CombatRays.is_living(_target)):
		_target = null
	var wish := _fight(delta) if _target != null else _follow(gap)
	_side_left -= delta
	if _side_left > 0.0:
		wish = wish.rotated(Vector3.UP, 1.2 * _side)
	velocity = Vector3(wish.x, velocity.y - 22.0 * delta, wish.z)
	var before := global_position
	move_and_slide()
	if is_on_wall() and wish.length() > 1.0 and is_on_floor():
		velocity.y = 6.0
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	if wish.length() > 1.0 and moved < wish.length() * delta * 0.25:
		_stuck += delta
		if _stuck > 0.6 and _side_left <= 0.0:
			_side = -_side
			_side_left = 0.7
		if _stuck > STUCK_SEC:
			_target = null
			_seek = 2.0
			come_back()
	else:
		_stuck = maxf(0.0, _stuck - delta * 0.5)
	if wish.length() > 0.3 and _windup < 0.0:
		_look = lerp_angle(_look, atan2(-wish.x, -wish.z), 1.0 - exp(-12.0 * delta))
	if state != "attack":
		state = "run" if wish.length() > 3.5 else ("walk" if wish.length() > 0.3 else "idle")


func _follow(gap: float) -> Vector3:
	state = "idle"
	_windup = -1.0
	health.current = minf(health.max_health, health.current + health.max_health * 0.04 * get_physics_process_delta_time())
	var way := player.global_position - global_position
	way.y = 0.0
	if way.length() < 2.6:
		return Vector3.ZERO
	return way.normalized() * clampf(gap * 1.6, 2.0, maxf(float(_def.speed) * 1.5, 9.5))


func _fight(delta: float) -> Vector3:
	var body := CombatRays.body_of(_target)
	var way: Vector3 = _target.global_position - global_position
	way.y = 0.0
	var reach := float(_def.range) + float(body.radius)
	if _windup >= 0.0:
		_windup -= delta
		_look = lerp_angle(_look, atan2(-way.x, -way.z), 1.0 - exp(-16.0 * delta))
		if _windup < 0.0:
			state = "idle"
			_hit(way.length(), reach, body)
		return Vector3.ZERO
	state = "idle"
	var close := way.length() <= reach and _sees(body)
	if close and _wait <= 0.0:
		state = "attack"
		_windup = 0.25
		_wait = float(_def.cooldown) * randf_range(0.95, 1.15)
		shown.append(["windup"])
		return Vector3.ZERO
	if close and (str(_def.style) == "melee" or way.length() > reach * 0.35):
		return Vector3.ZERO
	return way.normalized() * float(_def.speed) * (1.15 if not close else -0.7)


func _hit(dist: float, reach: float, body: Dictionary) -> void:
	if dist > reach * 1.25 or not _sees(body):
		return
	var at: Vector3 = (body.low + body.high) * 0.5
	shown.append(["shot", at])
	kit.companion_hit(_target, Companions.damage(one), at)


func _sees(body: Dictionary) -> bool:
	return CombatRays.clear_line_to(get_world_3d().direct_space_state, global_position + Vector3.UP * (0.7 + float(_def.get("hover", 0.0)) * 0.5), (body.low + body.high) * 0.5, _target)


## Only joins fights its owner is in, so it never wakes a camp by itself.
func _pick_target() -> Node3D:
	if not player.is_alive():
		return null
	var best: Node3D = null
	var best_gap := HELP_M
	for node in get_tree().get_nodes_in_group("enemy"):
		if not CombatRays.is_living(node) or node.get("_target") == null and int(node.get("_last_source")) <= 1:
			continue
		if not node.get("_target") in [player, self] and int(node.get("_last_source")) != int(player.owner_peer_id):
			continue
		if (node as Node3D).global_position.distance_to(player.global_position) > HELP_M:
			continue
		var gap := global_position.distance_to((node as Node3D).global_position)
		if gap < best_gap:
			best_gap = gap
			best = node
	return best
