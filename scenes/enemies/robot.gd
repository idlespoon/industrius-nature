extends "res://scenes/enemies/enemy.gd"

## A machine, alien or raider from the bestiary. Uses the same health, sync and status code as other enemies.

const ALIEN_SKIN := preload("res://scenes/enemies/alien_skin.gdshader")
const Bestiary = preload("res://game/combat/bestiary.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")
const WINDUP := 0.45
const LOB_SEC := 1.1
const STOMP_SEC := 0.95
const STOMP_M := 6.5

var kind_id := "watcher"
var rank_id := "normal"
var level := 1
## Leaves everyone alone until it is hit, and again once the fight is over.
var calm := false

var _def := {}
var _size := 1.0
var _hover := 0.0
var _windup := -1.0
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
	var rank := Bestiary.rank(rank_id)
	_origin = global_position
	_size = float(rank.size)
	_hover = float(_def.get("hover", 0.0)) * (1.0 + (_size - 1.0) * 0.5)
	health = Health.new()
	health.name = "Health"
	add_child(health)
	health.setup(float(_def.hp) * Bestiary.rank_health(kind_id, rank_id) * Bestiary.level_scale(level))
	health.died.connect(_on_died)
	move_speed = float(_def.speed)
	attack_damage = float(_def.damage) * float(rank.damage) * Bestiary.damage_scale(level)
	attack_range = float(_def.range) + (_size - 1.0) * 1.2
	attack_cooldown = float(_def.cooldown)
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
	return "%s%s   Level %d" % [Bestiary.rank(rank_id).prefix, _def.name, level]


func combat_body() -> Dictionary:
	var tall := float(_def.height) * _size
	var wide := float(_def.radius) * _size
	var base := global_position + Vector3.UP * _hover
	return {"low": base + Vector3.UP * minf(wide, tall * 0.5), "high": base + Vector3.UP * maxf(tall - wide, tall * 0.5), "radius": wide}


func knock_share() -> float:
	return float(_def.get("knock", 1.0)) / _size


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
	if rank_id != "normal":
		var glow := OmniLight3D.new()
		glow.light_color = _def.color
		glow.light_energy = 2.0
		glow.omni_range = 3.5 * _size
		glow.position.y = _hover + float(_def.height) * _size * 0.6
		_visual.add_child(glow)
	_play(["Idle", "Flying_Idle", "Fast_Flying"], true)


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
		gun.global_transform = Transform3D(facing * (Basis(Vector3.RIGHT, -0.9) if blade else Basis(Vector3.UP, -PI * 0.5)), hand + facing * Vector3(0, 0.02, -0.06))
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
		_wander(delta, home)
		_fall(delta)
		return
	var to_target := _target.global_position - global_position
	var flat := Vector3(to_target.x, 0, to_target.z)
	var dist := flat.length()
	var style := str(_def.style)
	var sees := _can_strike(_target)
	_face(flat)
	if _windup >= 0.0:
		velocity = Vector3(0, velocity.y, 0)
		_windup -= delta
		if _windup < 0.0:
			_strike(style)
	elif dist <= attack_range and sees and _attack_cd <= 0.0:
		state = "attack"
		_attack_cd = attack_cooldown * randf_range(0.85, 1.2)
		_windup = WINDUP if style != "melee" else 0.28
		_tell(show_windup)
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
			wish += flat.normalized()
		elif dist < attack_range * 0.4:
			wish -= flat.normalized()
		velocity = wish.limit_length(1.0) * move_speed
	if rank_id == "boss" and _summoned < 2 and health.current < health.max_health * (0.66 - 0.33 * _summoned):
		_summoned += 1
		var camp := get_parent()
		if camp != null and camp.has_method("reinforce"):
			camp.reinforce(self)
	_fall(delta)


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
	velocity.y = -1.0 if is_on_floor() else velocity.y - 19.6 * delta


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
			if Vector2(to_target.x, to_target.z).length() <= attack_range * 1.25 and absf(to_target.y) < 3.0:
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
	if target.has_method("server_receive_damage"):
		target.server_receive_damage(amount, 0)


func _land(at: Vector3, size: float, sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	if not is_inside_tree() or not health.alive:
		return
	for node in get_tree().get_nodes_in_group("player"):
		var spot := node as Node3D
		if node.has_method("is_alive") and node.is_alive() and spot.global_position.distance_to(at) < size:
			_hurt(spot, attack_damage * lerpf(1.0, 0.4, spot.global_position.distance_to(at) / size))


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
	if killer and has_node("/root/Journal"):
		get_node("/root/Journal").note_kill(self, killer)
	sync_enemy_death(global_position)
	_tell(sync_enemy_death.bind(global_position))
	_tell(show_death)
	var camp := get_parent()
	if camp != null and camp.has_method("member_died"):
		camp.member_died(self)
	await get_tree().create_timer(2.4).timeout
	queue_free()


@rpc("authority", "unreliable", "call_remote")
func show_windup() -> void:
	_play(["Attack", "Bite_Front", "Headbutt", "Punch", "Shoot", "Gun_Shoot", "Sword_Slash", "Idle_Gun_Shoot", "Punch_Right"], false)
	if str(_def.style) != "melee":
		Fx.flash(self, _muzzle() - _visual.global_basis.z * float(_def.radius), _def.color, 0.16)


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


func _warn(at: Vector3, size: float, sec: float) -> void:
	rings = rings.filter(func(ring: Dictionary) -> bool: return ring.lands > Time.get_ticks_msec())
	rings.append({"at": at, "size": size, "shown": Time.get_ticks_msec(), "lands": Time.get_ticks_msec() + int(sec * 1000.0)})
	Fx.ring(self, at + Vector3.UP * 0.08, Color(1.0, 0.25, 0.1), size, sec)


@rpc("authority", "reliable", "call_remote")
func show_death() -> void:
	var at := _muzzle()
	Fx.burst(self, at, _def.color, 1.2 + float(_def.radius) * _size)
	Fx.sound("explosionCrunch_003", at, 0.0)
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
