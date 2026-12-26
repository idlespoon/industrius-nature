extends "res://scenes/enemies/enemy.gd"

## A machine, alien or raider from the bestiary. Uses the same health, sync and status code as other enemies.

const ALIEN_SKIN := preload("res://scenes/enemies/alien_skin.gdshader")
const Bestiary = preload("res://game/combat/bestiary.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")
const Lunge = preload("res://scenes/combat/lunge.gd")
const WINDUP := 0.45
const LOB_SEC := 1.1
const STOMP_SEC := 0.95
const STOMP_M := 6.5
const FUSE_M := 5.5
## How many enemies may bite or slash at one player at once. Small ones count half. The others circle until it is their turn.
const STRIKERS := 2.0
## Enemies with a "leap" in the bestiary jump at players who keep their distance. A stun during the leap breaks it.
const BLINK_SEC := 0.6
const BLINK_REST := 6.0

var kind_id := "watcher"
var rank_id := "normal"
var trait_id := ""
var level := 1
## Leaves everyone alone until it is hit, and again once the fight is over.
var calm := false

var _def := {}
var _trait := {}
var _striking := false # has a place among those who strike the same player
var _turn_wait := 0.0
var _told := false # its target knows what its trait does
var _pushing := 0.0 # how long it has walked against something
var _detour := Vector3.ZERO
var _detour_left := 0.0
var _progress_at := Vector3.INF
var _progress_left := 1.6
var _jump := {} # the numbers of its leap: near, far, size, sec, rest, high
var _blink_rest := 2.0
var _leap_left := 0.0
var _leap_rest := 3.0
var _leap_way := Vector3.ZERO
var _size := 1.0
var _hover := 0.0
var _float_at := INF # the height a flyer keeps its feet at
var _float_wait := 0
var _windup := -1.0
var _blow_way := Vector3.FORWARD
var _strafe := 1.0
var _strafe_left := 0.0
var _clip_left := 0.0
var _stun_shown := false
var _summoned := 0
## Warning rings on this computer: where, how wide, and when it lands.
var rings: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("enemy")
	_def = Bestiary.kind(kind_id)
	_trait = Bestiary.trait_def(trait_id)
	_jump = _def.get("leap", {})
	var rank := Bestiary.rank(rank_id)
	_origin = global_position
	_size = float(rank.size)
	_hover = float(_def.get("hover", 0.0)) * (1.0 + (_size - 1.0) * 0.5)
	health = Health.new()
	health.name = "Health"
	add_child(health)
	health.setup(float(_def.hp) * Bestiary.rank_health(kind_id, rank_id) * Bestiary.level_scale(level) * float(_trait.get("hp", 1.0)))
	health.died.connect(_on_died)
	move_speed = float(_def.speed) * float(_trait.get("speed", 1.0))
	attack_damage = float(_def.damage) * float(rank.damage) * Bestiary.damage_scale(level)
	attack_range = float(_def.range) + (_size - 1.0) * 1.2
	attack_cooldown = float(_def.cooldown) * float(_trait.get("cooldown", 1.0))
	aggro_range = float(_def.aggro)
	leash_range = aggro_range * 2.0
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_build_model()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = float(_def.radius) * _size
	cap.height = maxf(float(_def.height) * _size, cap.radius * 2.0 + 0.02)
	shape.shape = cap
	shape.position.y = cap.height * 0.5 + _hover
	add_child(shape)
	collision_layer = 2
	collision_mask = 1


func title() -> String:
	return "%s%s%s   Level %d" % [_trait.get("prefix", ""), Bestiary.rank(rank_id).prefix, _def.name, level]


func combat_body() -> Dictionary:
	var tall := float(_def.height) * _size
	var wide := float(_def.radius) * _size
	var base := global_position + Vector3.UP * _hover
	return {"low": base + Vector3.UP * minf(wide, tall * 0.5), "high": base + Vector3.UP * maxf(tall - wide, tall * 0.5), "radius": wide}


func knock_share() -> float:
	return float(_def.get("knock", 1.0)) * float(_trait.get("knock", 1.0)) / _size


func poise_size() -> float:
	return Tempo.enemy_poise(float(_def.hp), rank_id)


## A stagger breaks off whatever it was about to do.
func server_stagger(sec: float) -> void:
	super(sec * float(Tempo.RANK_STAGGER.get(rank_id, 1.0)))
	_windup = -1.0
	_striking = false
	_leap_left = 0.0
	_tell(show_stagger)


@rpc("authority", "unreliable", "call_remote")
func show_stagger() -> void:
	_play(["HitRecieve", "HitReact", "Hit", "HitRecieve_2", "RecieveHit"], false)
	Fx.sparks(self, _muzzle(), Color(1.0, 0.95, 0.7), 14, 1.2)


## A warding elite protects everyone around it but not itself, so it should fall first.
func server_receive_damage(amount: float, source_peer: int) -> void:
	for other in get_parent().get_children():
		if other != self and other.get("trait_id") == "warding" and other.health.alive and other.global_position.distance_to(global_position) < Bestiary.WARD_M:
			amount *= 1.0 - Bestiary.WARD_SHARE
			break
	super(amount, source_peer)


func _build_model() -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(str(_def.model)):
		return
	var model := (load(str(_def.model)) as PackedScene).instantiate() as Node3D
	model.name = "Model"
	model.rotation.y = PI
	_visual.add_child(model)
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_hide_props(model)
	_paint(model)
	var box := _pose_box(model)
	var factor := float(_def.height) * _size / maxf(box.size.y, 0.01)
	model.scale = Vector3.ONE * factor
	model.position.y = _hover - box.position.y * factor
	if _def.has("gun"):
		_give_weapon(model, factor)
	# Everybody carries a little light, so that they can be made out at night.
	var glow := OmniLight3D.new()
	glow.light_color = _trait.get("color", _def.color)
	glow.light_energy = 2.0 if rank_id != "normal" else (0.9 if str(_def.model).contains("/creatures/") else 0.7)
	glow.omni_range = 3.5 * _size
	glow.position.y = _hover + float(_def.height) * _size * 0.6
	_visual.add_child(glow)
	if not _trait.is_empty():
		_mark_trait()
	_play(["Idle", "Flying_Idle", "Fast_Flying"], true)


## A lit ring on the ground tells the elites apart. A warding one shows how far it protects.
func _mark_trait() -> void:
	var mesh := TorusMesh.new()
	mesh.outer_radius = Bestiary.WARD_M if trait_id == "warding" else float(_def.radius) * _size + 0.45
	mesh.inner_radius = mesh.outer_radius - (0.12 if trait_id == "warding" else 0.08)
	mesh.rings = 64
	mesh.ring_segments = 6
	mesh.material = Fx.glow(_trait.color, 0.75)
	var ring := MeshInstance3D.new()
	ring.name = "Trait"
	ring.mesh = mesh
	ring.scale.y = 0.3
	ring.position.y = 0.08
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


## Creatures get a dark skin with lit eyes, and big walkers get their own livery.
func _paint(model: Node) -> void:
	var alien := str(_def.model).contains("/creatures/")
	if not alien and not _def.has("paint"):
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var inst := node as MeshInstance3D
		for i in inst.mesh.get_surface_count():
			var base := inst.mesh.surface_get_material(i) as BaseMaterial3D
			if base == null:
				continue
			if alien:
				var skin := ShaderMaterial.new()
				skin.shader = ALIEN_SKIN
				skin.set_shader_parameter("atlas", base.albedo_texture)
				skin.set_shader_parameter("glow", _def.color)
				inst.set_surface_override_material(i, skin)
			else:
				var livery := base.duplicate() as BaseMaterial3D
				livery.albedo_color = (_def.paint as Color) * 2.2
				inst.set_surface_override_material(i, livery)


## The outfit packs carry every prop at once, so hide what this enemy should not hold.
func _hide_props(model: Node) -> void:
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var parent := node.get_parent()
		if parent is BoneAttachment3D and str(node.name).to_lower().contains("pistol"):
			(node as Node3D).visible = false


func _pose_box(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.visible or mesh.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var step: Node = mesh
		while step != model and step is Node3D:
			if not (step is Skeleton3D and mesh.skin != null and step != mesh):
				xf = (step as Node3D).transform * xf
			step = step.get_parent()
		var part := xf * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


func _give_weapon(model: Node3D, factor: float) -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var bone := -1
	for wanted: String in ["Wrist.R", "Wrist_R", "Fist.R", "Fist_R", "Hand.R", "Hand_R", "LowerArm.R", "LowerArm_R"]:
		bone = skeleton.find_bone(wanted)
		if bone >= 0:
			break
	var path := Arsenal.model_path(str(_def.gun))
	if bone < 0 or not ResourceLoader.exists(path):
		return
	var attach := BoneAttachment3D.new()
	attach.bone_name = skeleton.get_bone_name(bone)
	skeleton.add_child(attach)
	var gun := (load(path) as PackedScene).instantiate() as Node3D
	gun.name = "Gun"
	attach.add_child(gun)
	gun.set_meta("factor", factor)
	gun.top_level = true


func _process(delta: float) -> void:
	super(delta)
	if _visual == null or not Fx.shown():
		return
	_clip_left = maxf(0.0, _clip_left - delta)
	if _hover > 0.0 and state != "dead":
		_visual.position.y = sin(Time.get_ticks_msec() * 0.002 + float(get_instance_id() % 100)) * 0.12
	var gun := _visual.find_child("Gun", true, false) as Node3D
	if gun:
		# The packs use many hand poses, so the weapon follows the hand and points where the enemy faces.
		var hand := (gun.get_parent() as Node3D).global_position
		var facing := _visual.global_basis.orthonormalized()
		var blade: bool = str(Arsenal.weapon(str(_def.gun)).kind) == "blade"
		gun.global_transform = Transform3D(facing * (Basis(Vector3.RIGHT, Lunge.blade_angle(_visual)) if blade else Basis(Vector3.UP, -PI * 0.5)), hand + facing * Vector3(0, 0.02, -0.06))
		gun.visible = state != "dead"


func _update_ai(delta: float) -> void:
	_target = null if calm and _last_source <= 1 else _nearest_player()
	if _last_source > 1 and _target == null:
		# Being shot from far away wakes it up.
		var shooter := _killer() as Node3D
		if shooter != null and shooter.global_position.distance_to(global_position) < aggro_range * 2.5 and (int(shooter.get("combat_flags")) & CLOAK_FLAG) == 0:
			_target = shooter
	var home := global_position.distance_to(_origin)
	if _target == null or home > leash_range:
		_last_source = 0
		_windup = -1.0
		_striking = false
		_wander(delta, home)
		_fall(delta)
		return
	if not _told and not _trait.is_empty() and _target.has_node("Kit"):
		_told = true
		_target.get_node("Kit").learn_trait(trait_id)
	var to_target := _target.global_position - global_position
	var flat := Vector3(to_target.x, 0, to_target.z)
	var dist := flat.length()
	var style := str(_def.style)
	var sees := _can_strike(_target)
	_leap_rest -= delta
	_blink_rest -= delta
	if _def.has("blink") and _blink_rest <= 0.0 and _windup < 0.0 and sees and (dist < 5.0 if style != "melee" else dist > 4.5 and dist < 15.0):
		_blink(style == "melee")
	if _leap_left > 0.0:
		_leap_left -= delta
		# It crouches for a moment, then jumps.
		velocity = _leap_way if _leap_left < float(_jump.sec) * 0.6 else Vector3(0, velocity.y, 0)
		_fall(delta)
		return
	# Just before a blow it stops turning, so that a step aside works.
	if _windup < 0.0 or style != "melee" or _windup > Tempo.ENEMY_AIM_LOCK:
		_face(flat)
		_blow_way = flat.normalized()
	if style == "melee" and not _jump.is_empty() and _leap_rest <= 0.0 and _windup < 0.0 and sees and dist > float(_jump.near) and dist < float(_jump.far) and absf(to_target.y) < 3.0:
		_leap()
		return
	if _windup >= 0.0:
		velocity = Vector3(0, velocity.y, 0)
		_windup -= delta
		if _windup < 0.0:
			_strike(style)
			_striking = false
			_turn_wait = 0.9
	elif style == "melee" and _holds_back(dist):
		# Waits just out of reach, moving around the target.
		state = "chase"
		_turn_wait -= delta
		var ahead := flat.normalized()
		var gap := dist - attack_range * 1.8
		velocity = (ahead.cross(Vector3.UP) * (1.0 if get_instance_id() % 2 == 0 else -1.0) * 0.6 + ahead * clampf(gap, -1.0, 1.0)).limit_length(1.0) * move_speed * 0.7
	elif dist <= attack_range and sees and _attack_cd <= 0.0:
		state = "attack"
		_attack_cd = attack_cooldown * randf_range(0.85, 1.2)
		_windup = WINDUP if style != "melee" else Tempo.enemy_wind(float(_def.hp) * (2.0 if rank_id == "boss" else 1.0))
		_tell(show_windup.bind(_windup))
	elif style == "melee":
		state = "chase"
		velocity = flat.normalized() * move_speed if dist > attack_range * 0.7 else Vector3.ZERO
	else:
		# Shooters circle at a comfortable distance instead of standing still.
		state = "chase"
		_strafe_left -= delta
		if _strafe_left <= 0.0:
			_strafe_left = randf_range(1.2, 2.8)
			_strafe = -_strafe if randf() < 0.7 else 0.0
		var wish := flat.normalized().cross(Vector3.UP) * _strafe * 0.6
		if dist > attack_range * 0.8 or not sees:
			wish = flat.normalized() # straight on, or it never finds the middle of a door
		elif dist < attack_range * 0.4:
			wish -= flat.normalized()
		velocity = wish.limit_length(1.0) * move_speed
	if state == "chase":
		velocity = _around(velocity, delta)
	if rank_id == "boss" and _summoned < 2 and health.current < health.max_health * (0.66 - 0.33 * _summoned):
		_summoned += 1
		var camp := get_parent()
		if camp != null and camp.has_method("reinforce"):
			camp.reinforce(self)
	_fall(delta)


## Walks along whatever is in the way for a moment instead of pushing against it. Tries the other side next time.
func _around(wish: Vector3, delta: float) -> Vector3:
	if _detour_left > 0.0:
		_detour_left -= delta
		return _detour * move_speed
	var way := Vector3(wish.x, 0, wish.z)
	_progress_left -= delta
	if _progress_left <= 0.0:
		_progress_left = 1.6
		var still := global_position.distance_to(_progress_at) < 0.8
		_progress_at = global_position
		if still and way.length() > 0.5 and not _can_strike(_target):
			_detour = way.normalized().rotated(Vector3.UP, randf_range(1.2, 2.2) * (1.0 if randf() < 0.5 else -1.0))
			_detour_left = randf_range(1.0, 2.0)
			return wish
	if way.length() < 0.5 or not is_on_wall():
		_pushing = maxf(0.0, _pushing - delta)
		return wish
	_pushing += delta
	if _pushing > 0.35:
		_pushing = 0.0
		var out := get_wall_normal()
		out.y = 0.0
		out = out.normalized()
		var along := out.cross(Vector3.UP)
		if absf(along.dot(way.normalized())) > 0.35:
			along *= signf(along.dot(way))
		elif along.dot(_detour) > 0.0:
			along = -along
		_detour = (along + out * 0.2).normalized()
		_detour_left = randf_range(0.9, 1.9)
	return wish


func _leap() -> void:
	state = "attack"
	_leap_rest = float(_jump.rest) * randf_range(0.85, 1.25)
	_leap_left = float(_jump.sec)
	_striking = false
	var way := _target.global_position - global_position
	var reach := Vector3(way.x, 0, way.z)
	reach = reach.normalized() * maxf(0.0, reach.length() - 1.0)
	_leap_way = reach / (float(_jump.sec) * 0.6)
	var at := global_position + reach + Vector3.UP * way.y
	_tell(show_leap.bind(at))
	_note_ring(at, float(_jump.size), float(_jump.sec))
	await get_tree().create_timer(float(_jump.sec)).timeout
	if not is_inside_tree() or not health.alive or _leap_way == Vector3.ZERO:
		return
	_leap_way = Vector3.ZERO
	_tell(show_landing.bind(global_position))
	for node in get_tree().get_nodes_in_group("player"):
		var gap := (node as Node3D).global_position.distance_to(global_position)
		if node.is_alive() and gap < float(_jump.size):
			_hurt(node, attack_damage * 1.2 * lerpf(1.0, 0.5, gap / float(_jump.size)))


func server_apply_status(effects: Dictionary, source_peer: int) -> void:
	super(effects, source_peer)
	if _leap_left > 0.0 and is_stunned():
		_leap_left = 0.0
		_leap_way = Vector3.ZERO
		_tell(show_broken)


@rpc("authority", "reliable", "call_remote")
func show_leap(at: Vector3) -> void:
	_warn(at, float(_jump.size), float(_jump.sec))
	Fx.sound("lowFrequency_explosion_000", global_position, -4.0)
	_play(["Jump", "Attack", "Bite_Front", "Headbutt", "Punch"], false)
	var tween := _visual.create_tween()
	tween.tween_property(_visual, "position:y", -0.25, float(_jump.sec) * 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "position:y", float(_jump.get("high", 2.6)), float(_jump.sec) * 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "position:y", 0.0, float(_jump.sec) * 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


@rpc("authority", "reliable", "call_remote")
func show_landing(at: Vector3) -> void:
	Fx.burst(self, at + Vector3.UP * 0.3, _def.color, float(_jump.size) * 0.5)
	Fx.ring(self, at + Vector3.UP * 0.2, _def.color, float(_jump.size), 0.3)
	Fx.sound("explosionCrunch_000", at, 1.0, 100.0)


@rpc("authority", "reliable", "call_remote")
func show_broken() -> void:
	Lunge.stop(_visual)
	rings.clear()
	Fx.word(self, _muzzle() + Vector3.UP * 0.8, "INTERRUPTED", Color(0.6, 0.9, 1.0))


## Vanishes and comes out behind its target, or farther away if it likes to shoot. Players see where in time.
func _blink(close: bool) -> void:
	_blink_rest = BLINK_REST * randf_range(0.8, 1.3) * (1.0 if close else 1.7)
	var chest := Vector3.UP * 1.0
	var middle := _target.global_position
	var space := get_world_3d().direct_space_state
	var spot := Vector3.INF
	for i in 6:
		var way: Vector3
		if close:
			var face: Vector3 = _target._aim_forward() if _target.has_method("_aim_forward") else Vector3.FORWARD
			way = Vector3(-face.x, 0, -face.z).normalized().rotated(Vector3.UP, i * 0.9 * (1.0 if i % 2 == 0 else -1.0)) * 1.9
		else:
			way = Vector3(global_position.x - middle.x, 0, global_position.z - middle.z).normalized().rotated(Vector3.UP, i * 0.6 * (1.0 if i % 2 == 0 else -1.0)) * 12.0
		if not CombatRays.clear_line(space, middle + chest, middle + chest + way * 1.1):
			continue
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle + chest + way, middle + chest + way + Vector3.DOWN * 2.6, 1))
		if not ground.is_empty():
			spot = ground.position + Vector3.UP * 0.05
			break
	if spot == Vector3.INF:
		return
	_tell(show_blink.bind(global_position, spot))
	await get_tree().create_timer(BLINK_SEC).timeout
	if is_inside_tree() and health.alive and not is_stunned():
		global_position = spot
		velocity = Vector3.ZERO
		_attack_cd = maxf(_attack_cd, 0.35)


@rpc("authority", "reliable", "call_remote")
func show_blink(from: Vector3, to: Vector3) -> void:
	var tint: Color = _def.color
	Fx.burst(self, from + Vector3.UP * 0.9, tint, 0.9)
	Fx.ring(self, to + Vector3.UP * 0.08, tint, 1.0, BLINK_SEC)
	Fx.sound("forceField_001", from, 0.0, 50.0)
	await get_tree().create_timer(BLINK_SEC).timeout
	if is_inside_tree() and health.alive:
		Fx.burst(self, to + Vector3.UP * 0.9, tint, 1.1)
		Fx.sound("forceField_003", to, 2.0, 50.0)


func _striker_weight() -> float:
	return 1.0 if float(_def.hp) >= 150.0 else 0.5


## Close, but not its turn. Whoever falls behind gives its place to somebody nearer.
func _holds_back(dist: float) -> bool:
	if dist > attack_range * 2.4:
		_striking = false
		return false
	return not _my_turn()


## Takes a place among those who may strike the same player, if one is free.
func _my_turn() -> bool:
	if _striking:
		return true
	if _turn_wait > 0.0 and _busy_strikers() > 0.0:
		return false
	_striking = _busy_strikers() + _striker_weight() <= STRIKERS
	return _striking


func _busy_strikers() -> float:
	var busy := 0.0
	for other in get_tree().get_nodes_in_group("enemy"):
		if other != self and other.get("_striking") == true and other._target == _target and other.health.alive:
			busy += other._striker_weight()
	return busy


func _wander(delta: float, home: float) -> void:
	state = "patrol"
	_patrol_t -= delta
	if _patrol_t <= 0.0:
		_patrol_t = randf_range(2.0, 4.5)
		_patrol_dir = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() if randf() < 0.6 else Vector3.ZERO
	if home > 9.0:
		_patrol_dir = _origin - global_position
		_patrol_dir.y = 0.0
		_patrol_dir = _patrol_dir.normalized()
		if home > leash_range:
			health.current = minf(health.max_health, health.current + health.max_health * 0.1 * delta)
	velocity = _patrol_dir * move_speed * (0.45 if home < leash_range else 1.0)
	_face(velocity)


func _fall(delta: float) -> void:
	if _hover > 0.0:
		_float_wait -= 1
		if _float_wait <= 0:
			_float_wait = 6
			_float_at = _float_height()
		velocity.y = clampf((_float_at - global_position.y) * 4.0, -5.0, 4.0) if _float_at < INF else maxf(velocity.y - 19.6 * delta, -8.0)
		return
	velocity.y = -1.0 if is_on_floor() else velocity.y - 19.6 * delta


## A flyer keeps its distance to the ground, and comes down for doors and low ceilings. INF where there is no ground.
func _float_height() -> float:
	var space := get_world_3d().direct_space_state
	var wide := float(_def.radius) * _size
	var tall := maxf(float(_def.height) * _size, wide * 2.0)
	var middle := global_position + Vector3.UP * (_hover + tall * 0.5)
	var ahead := Vector3(velocity.x, 0.0, velocity.z).limit_length(1.0) * (wide + 0.8)
	# One that bites comes down to its prey.
	var near := str(_def.style) == "melee" and is_instance_valid(_target) and global_position.distance_to(_target.global_position) < attack_range * 1.6 + _hover
	var high := _hover * (0.35 if near else 1.0)
	var free := -INF
	var under := INF
	var spots: Array[Vector3] = [Vector3.ZERO, ahead]
	# The beam over a door is thin and easy to miss, so it feels for one at the height of its own top, before and behind.
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(middle, middle + Vector3.DOWN * (_hover + 12.0), 1))
	if not below.is_empty() and ahead.length() > 0.1:
		var top := Vector3(global_position.x, below.position.y + high + tall, global_position.z)
		for way: Vector3 in [ahead * 1.2, -ahead.normalized() * (wide + 0.25)]:
			var beam := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + way, 1))
			if not beam.is_empty():
				var spot: Vector3 = beam.position - top + way.normalized() * 0.04
				spots.append(Vector3(spot.x, 0.0, spot.z))
	for spot: Vector3 in spots:
		# Looks from low down, where a door is open, if something stands in the way up there.
		var from := middle + spot
		if spot != Vector3.ZERO and not CombatRays.clear_line(space, middle, from):
			from.y = global_position.y + maxf(0.6, tall * 0.5)
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (_hover + 12.0), 1))
		if down.is_empty():
			continue
		var ground: float = down.position.y
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(down.position + Vector3.UP * 0.05, down.position + Vector3.UP * (_hover + tall + 0.3), 1))
		var room: float = INF if up.is_empty() else up.position.y - ground
		if room < high + tall + 0.25:
			under = minf(under, ground - _hover + maxf(0.15, room - tall - 0.25))
		else:
			free = maxf(free, ground - _hover + high)
	if under < INF:
		return under
	return free if free > -INF else INF


func _face(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.05 or _visual == null:
		return
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-flat.x, -flat.z), 0.16)


func _can_strike(target: Node3D) -> bool:
	return CombatRays.clear_line_to(get_world_3d().direct_space_state, _muzzle(), target.global_position + Vector3.UP * 1.0, target)


func _muzzle() -> Vector3:
	return global_position + Vector3.UP * (_hover + float(_def.height) * _size * 0.62)


func _strike(style: String) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	match style:
		"melee":
			var to_target := _target.global_position - global_position
			if Vector2(to_target.x, to_target.z).length() <= attack_range * 1.25 and absf(to_target.y) < 3.0 and _blow_way.dot(Vector3(to_target.x, 0.0, to_target.z).normalized()) > Tempo.ENEMY_FACING:
				_hurt(_target, attack_damage)
			_tell(show_shot.bind(PackedVector3Array(), "melee"))
		"lob":
			# Sometimes it aims far ahead and sometimes not at all, so watching the ring beats running straight on.
			var at := _target.global_position + Vector3(_target.velocity.x, 0, _target.velocity.z) * randf_range(0.0, 0.7)
			var near := Vector2(_target.global_position.x - global_position.x, _target.global_position.z - global_position.z).length()
			if rank_id == "boss" and near < float(_def.radius) * _size + 4.0 and randf() < 0.65:
				_tell(show_stomp)
				_land(global_position, STOMP_M, STOMP_SEC)
				return
			var spots := [at]
			if rank_id == "boss" and _summoned > 0:
				# Once it is damaged it throws three, with room to stand between them.
				var side := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * _blast_size() * 1.9
				spots.append_array([at + side, at - side])
			for spot: Vector3 in spots:
				_tell(show_lob.bind(_muzzle(), spot))
				_land(spot, _blast_size(), LOB_SEC)
		_:
			for i in (3 if style == "burst" else 1):
				if i > 0:
					await get_tree().create_timer(0.13).timeout
				if not is_inside_tree() or not health.alive or not is_instance_valid(_target):
					return
				_shoot_at(_target)


## A bolt takes a moment to arrive, so strafing players can slip past it.
func _shoot_at(target: Node3D) -> void:
	var from := _muzzle()
	var chest := target.global_position + Vector3.UP * 1.0
	var miss := 0.35 + 0.02 * from.distance_to(chest)
	var speed: float = Vector2(target.velocity.x, target.velocity.z).length() if target is CharacterBody3D else 0.0
	var hits := randf() > clampf(0.12 + speed * 0.055, 0.1, 0.62) and _can_strike(target)
	var end := chest if hits else chest + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.8), randf_range(-1, 1)).normalized() * (miss + 0.5) + (chest - from).normalized() * 4.0
	_tell(show_shot.bind(PackedVector3Array([from, end]), "bolt"))
	if hits:
		await get_tree().create_timer(from.distance_to(chest) / 220.0).timeout
		if is_instance_valid(target):
			_hurt(target, attack_damage)


func _hurt(target: Node3D, amount: float) -> void:
	var kit := target.get_node_or_null("Kit")
	if kit and str(_def.style) != "melee" and kit.turn_shot(self, amount):
		return
	var body := target.get_node_or_null("Motion")
	if body != null and body.invulnerable():
		return
	if kit and str(_def.style) == "melee" and target.get("riding") == null:
		amount = kit.fight.meet(self, amount)
		if amount <= 0.0:
			return
	if target.has_method("server_receive_damage"):
		target.server_receive_damage(amount, 0)
		if kit and target.get("riding") == null:
			kit.fx_struck.rpc(global_position, amount)
		if trait_id == "leeching" and health.alive:
			health.current = minf(health.max_health, health.current + health.max_health * 0.05)


func _land(at: Vector3, size: float, sec: float) -> void:
	_note_ring(at, size, sec)
	await get_tree().create_timer(sec).timeout
	if not is_inside_tree() or not health.alive:
		return
	for node in get_tree().get_nodes_in_group("player"):
		var spot := node as Node3D
		if node.has_method("is_alive") and node.is_alive() and spot.global_position.distance_to(at) < size:
			_hurt(spot, attack_damage * lerpf(1.0, 0.4, spot.global_position.distance_to(at) / size))


## Caught by a player: it leaves its camp like a beaten one, but drops nothing and hurts nobody.
func leave_with_player() -> void:
	sync_enemy_death(global_position)
	_tell(sync_enemy_death.bind(global_position))
	_tell(show_leaving)
	var camp := get_parent()
	if camp != null and camp.has_method("member_died"):
		camp.member_died(self)
	await get_tree().create_timer(1.0).timeout
	queue_free()


@rpc("authority", "unreliable", "call_remote")
func show_leaving() -> void:
	Fx.burst(self, global_position + Vector3.UP * (_hover + 0.5), Color(0.3, 0.95, 1.0), 1.1)
	visible = false


func _on_died() -> void:
	state = "dead"
	velocity = Vector3.ZERO
	locomotion = 0
	var rank := Bestiary.rank(rank_id)
	var spawner := get_tree().get_first_node_in_group("world_item_spawner")
	if spawner and spawner.has_method("spawn_loot"):
		var luck := 0.0
		var hunter := _killer()
		if hunter and hunter.has_node("Kit"):
			luck = float(hunter.get_node("Kit").mod("luck"))
			if randf() < float(hunter.get_node("Kit").mod("loot")):
				spawner.spawn_loot(Items.catalog().make_instance("energy_cell", 20), global_position)
		for item in Bestiary.roll_gear(kind_id, rank_id, level, luck):
			spawner.spawn_loot(item, global_position + Vector3(randf_range(-0.7, 0.7), 0.2, randf_range(-0.7, 0.7)))
		for drop in Bestiary.roll_loot(str(_def.loot), int(rank.loot)):
			spawner.spawn_loot(Items.catalog().make_instance(str(drop.def_id), int(drop.quantity)), global_position + Vector3(randf_range(-0.9, 0.9), 0.1, randf_range(-0.9, 0.9)))
	var xp := int(float(_def.xp) * float(rank.xp) * (1.0 + 0.1 * (level - 1)))
	# Everyone close to the fight learns from it. The killer always does.
	var killer := _killer()
	for node in get_tree().get_nodes_in_group("player"):
		if node == killer or (node as Node3D).global_position.distance_to(global_position) < 30.0 or Journal.company.together(node, killer):
			if node.has_method("server_add_xp"):
				node.server_add_xp(xp)
			if node.has_node("Kit"):
				node.get_node("Kit").note_deed("defeats")
				if rank_id == "elite":
					node.get_node("Kit").note_deed("elites")
				elif rank_id in ["chief", "boss"]:
					node.get_node("Kit").note_deed("bosses")
	if killer and has_node("/root/Journal"):
		get_node("/root/Journal").note_kill(self, killer)
	if trait_id == "volatile":
		_tell(show_fuse)
		_go_off(global_position)
	sync_enemy_death(global_position)
	_tell(sync_enemy_death.bind(global_position))
	_tell(show_death)
	var camp := get_parent()
	if camp != null and camp.has_method("member_died"):
		camp.member_died(self)
	await get_tree().create_timer(2.4).timeout
	queue_free()


@rpc("authority", "unreliable", "call_remote")
func show_windup(sec: float = 0.4) -> void:
	_play(["Sword_Slash"] if str(_def.style) == "melee" and _has_any(["Sword_Slash"]) else ["Attack", "Bite_Front", "Headbutt", "Punch", "Shoot", "Gun_Shoot", "Sword_Slash", "Idle_Gun_Shoot", "Punch_Right"], false)
	if str(_def.style) != "melee":
		Fx.flash(self, _muzzle() - _visual.global_basis.z * float(_def.radius), _def.color, 0.16)
		return
	# People have a swing of their own and only lean into it. Machines throw the whole body.
	var person := _has_any(["Sword_Slash", "Punch"])
	var wide := float(_def.radius) * _size
	_visual.set_meta("flies", _hover > 0.0)
	Lunge.play(_visual, sec, wide, 0.8 if person else 1.0, _gap_ahead() - (0.95 if person else wide * 1.45 + 0.35))
	# The swing is stretched so that it lands with the blow, and a glint warns when it is about to.
	if _anim != null and _anim.is_playing():
		_anim.speed_scale = clampf(_anim.current_animation_length * 0.5 / maxf(sec, 0.1), 0.4, 1.6)
		_clip_left = sec + 0.3
	await get_tree().create_timer(maxf(0.05, sec - Tempo.ENEMY_AIM_LOCK - 0.12)).timeout
	if is_inside_tree() and state != "dead":
		Fx.sprite(self, "star_08", _striking_part(), Color(1.0, 0.62, 0.2), clampf(0.25 + 0.3 * wide, 0.35, 0.8), 0.2)


## How far away the player is whom it faces.
func _gap_ahead() -> float:
	var best := attack_range
	var ahead := -_visual.global_basis.z
	for node in get_tree().get_nodes_in_group("player"):
		var way := (node as Node3D).global_position - global_position
		way.y = 0.0
		if way.length() < best and (way.length() < 0.6 or ahead.dot(way.normalized()) > 0.3 or way.length() < attack_range * 0.8):
			best = way.length()
	return best


## The tip of its weapon, or the front of its body.
func _striking_part() -> Vector3:
	var gun := _visual.find_child("Gun", true, false) as Node3D
	if gun != null and str(_def.style) == "melee":
		return gun.global_position + gun.global_basis.y.normalized() * 0.55
	return _muzzle() - _visual.global_basis.z * float(_def.radius) * _size * 0.95 + Vector3.UP * _visual.position.y


@rpc("authority", "unreliable", "call_remote")
func show_shot(path: PackedVector3Array, style: String) -> void:
	if style == "melee":
		Fx.sound("impactMetal_002", _muzzle(), -4.0, 40.0)
		return
	var from := _muzzle() - _visual.global_basis.z * float(_def.radius) * _size
	Fx.flash(self, from, _def.color, 0.14)
	Fx.bolt(self, from, path[1], _def.color, 0.05)
	Fx.impact(self, path[1], _def.color)
	Fx.sound("laserSmall_003" if _size < 1.3 else "laserLarge_001", from, -5.0, 60.0)


@rpc("authority", "unreliable", "call_remote")
func show_lob(from: Vector3, at: Vector3) -> void:
	_warn(at, _blast_size(), LOB_SEC)
	Fx.sound("laserLarge_002", from, 0.0)
	var ball := Fx._place(self, Fx._unit_ball(), Fx.glow(_def.color, 3.0))
	ball.scale = Vector3.ONE * 0.22
	var tween := ball.create_tween()
	tween.tween_method(func(t: float) -> void: ball.global_position = from.lerp(at, t) + Vector3.UP * sin(t * PI) * 5.0, 0.0, 1.0, LOB_SEC)
	tween.tween_callback(func() -> void:
		Fx.burst(self, at, _def.color, _blast_size())
		Fx.sound("explosionCrunch_001", at, 2.0, 120.0)
		ball.queue_free())


## A big machine rears up over players who stand under it.
@rpc("authority", "unreliable", "call_remote")
func show_stomp() -> void:
	var at := global_position
	_warn(at, STOMP_M, STOMP_SEC)
	Fx.sound("laserLarge_004", at, 0.0)
	var tween := _visual.create_tween()
	tween.tween_property(_visual, "position:y", 0.9, STOMP_SEC * 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "position:y", 0.0, STOMP_SEC * 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func() -> void:
		Fx.burst(self, at + Vector3.UP * 0.3, Color(1.0, 0.45, 0.2), STOMP_M * 0.6)
		Fx.ring(self, at + Vector3.UP * 0.2, Color(1.0, 0.6, 0.3), STOMP_M, 0.3)
		Fx.sound("explosionCrunch_000", at, 3.0, 120.0))


func _note_ring(at: Vector3, size: float, sec: float) -> void:
	rings = rings.filter(func(ring: Dictionary) -> bool: return ring.lands > Time.get_ticks_msec())
	rings.append({"at": at, "size": size, "shown": Time.get_ticks_msec(), "lands": Time.get_ticks_msec() + int(sec * 1000.0)})


## A volatile elite goes off a moment after it falls.
func _go_off(at: Vector3) -> void:
	await get_tree().create_timer(LOB_SEC).timeout
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("player"):
		var gap := (node as Node3D).global_position.distance_to(at)
		var body := node.get_node_or_null("Motion")
		if gap < FUSE_M and node.is_alive() and (body == null or not body.invulnerable()):
			node.server_receive_damage(attack_damage * 2.0 * lerpf(1.0, 0.4, gap / FUSE_M), 0)
	for other in get_tree().get_nodes_in_group("enemy"):
		if other != self and other.health.alive and other.global_position.distance_to(at) < FUSE_M:
			other.server_receive_damage(attack_damage * 4.0, _last_source)


@rpc("authority", "reliable", "call_remote")
func show_fuse() -> void:
	var at := global_position
	_warn(at, FUSE_M, LOB_SEC)
	await get_tree().create_timer(LOB_SEC).timeout
	if is_inside_tree():
		Fx.burst(self, at + Vector3.UP * 0.6, _trait.get("color", Color.ORANGE), FUSE_M * 0.8)
		Fx.sound("explosionCrunch_002", at, 2.0, 100.0)


func _warn(at: Vector3, size: float, sec: float) -> void:
	_note_ring(at, size, sec)
	Fx.ring(self, at + Vector3.UP * 0.08, Color(1.0, 0.25, 0.1), size, sec)


@rpc("authority", "reliable", "call_remote")
func show_death() -> void:
	if has_node("Trait"):
		$Trait.hide()
	var at := _muzzle()
	Fx.burst(self, at, _def.color, 1.2 + float(_def.radius) * _size)
	Fx.sound("explosionCrunch_003", at, 0.0)
	Lunge.stop(_visual)
	_play(["Death", "TurnOff", "Idle_Hit_Backwards"], false, true)
	if _anim == null or not _has_any(["Death", "TurnOff"]):
		_visual.create_tween().tween_property(_visual, "scale", Vector3.ONE * 0.01, 0.35)
	elif _hover > 0.0:
		_visual.create_tween().tween_property(_visual, "position:y", -_hover, 0.5).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


@rpc("authority", "reliable", "call_remote")
func sync_enemy_death(pos: Vector3) -> void:
	state = "dead"
	locomotion = 0
	health.current = 0.0
	health.alive = false
	collision_layer = 0
	if not multiplayer.is_server():
		global_position = pos


func _find_clip(names: Array) -> String:
	if _anim == null:
		return ""
	for wanted: String in names:
		for clip in _anim.get_animation_list():
			if clip == wanted or clip.get_slice("|", clip.get_slice_count("|") - 1) == wanted:
				return clip
	return ""


func _has_any(names: Array) -> bool:
	return not _find_clip(names).is_empty()


func _play(names: Array, loop: bool, force: bool = false) -> void:
	var clip := _find_clip(names)
	if clip.is_empty() or (loop and _clip_left > 0.0 and not force):
		return
	if loop and _anim.current_animation == clip:
		return
	var animation := _anim.get_animation(clip)
	animation.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	_anim.speed_scale = 1.0
	if not loop:
		_anim.stop(true)
		_clip_left = minf(animation.length, 1.2)
	_anim.play(clip, 0.15)


func _animate() -> void:
	if _anim == null or state == "dead":
		return
	var gun: bool = _def.has("gun")
	if locomotion == 3:
		_play(["Run_Gun", "Run"] if gun else ["Run", "Fast_Flying", "Walk", "Idle"], true)
	elif locomotion == 1:
		_play(["Walk", "Flying_Idle", "Run", "Idle"], true)
	else:
		_play(["Idle_Gun_Pointing", "Idle_Gun", "Idle"] if gun else ["Idle", "Flying_Idle"], true)


## How far a lobbed shell reaches. Bigger machines throw bigger shells, but a player who runs from the
## ring on the ground must be able to get out of it in time.
func _blast_size() -> float:
	return 3.4 * lerpf(1.0, _size, 0.4)
