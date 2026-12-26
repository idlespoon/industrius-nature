extends RefCounted

## Presentation only. Gameplay authority stays on the CharacterBody3D.

const CharacterCatalog = preload("res://game/character_catalog.gd")
const Arsenal = preload("res://game/combat/arsenal.gd")
const AnimationRegistry = preload("res://game/animation_registry.gd")
const Movement = preload("res://net/movement.gd")
const FrontGrip = preload("res://scenes/player/front_grip.gd")
const BodyMotion = preload("res://scenes/player/body_motion.gd")
const Motion = preload("res://scenes/player/motion.gd")
const Climbing = preload("res://scenes/player/climbing.gd")
const SwimLook = preload("res://scenes/player/swim_look.gd")

const BONE_RIGHT_HAND := "hand_r"
const BONE_RIGHT_FOREARM := "lowerarm_r"
const BONE_LEFT_HAND := "hand_l"
const BONE_BACK := "spine_03"
const BONE_HIP := "pelvis"
const BONE_HEAD := "Head"

const CLIP_IDLE := "Idle"
const CLIP_TIRED := "Idle_Tired"
const CLIP_WALK := "Walk"
const CLIP_JOG := "Jog_Fwd"
const CLIP_SPRINT := "Sprint"
const CLIP_JUMP := "Jump_Start"
const CLIP_FALL := "Jump"
const CLIP_LAND := "Jump_Land"
const CLIP_CROUCH_ENTER := "Crouch_Enter"
const CLIP_CROUCH_IDLE := "Crouch_Idle"
const CLIP_CROUCH_WALK := "Crouch_Fwd"
const CLIP_CROUCH_BACK := "Crouch_Bwd"
const CLIP_CROUCH_LEFT := "Crouch_Left"
const CLIP_CROUCH_RIGHT := "Crouch_Right"
const CLIP_CROUCH_EXIT := "Crouch_Exit"
const CLIP_PRONE_ENTER := "Crawl_Enter"
const CLIP_PRONE_IDLE := "Crawl_Idle"
const CLIP_PRONE_CRAWL := "Crawl_Fwd"
const CLIP_PRONE_BACK := "Crawl_Bwd"
const CLIP_PRONE_LEFT := "Crawl_Left"
const CLIP_PRONE_RIGHT := "Crawl_Right"
const CLIP_PRONE_EXIT := "Crawl_Exit"
const WILDLIFE_MODEL := "res://assets/wildlife_runtime/animal-dog.glb"
const CLIP_CLIMB := "Climb_Up"
const CLIP_DRIVE := "Driving"
const CLIP_SWIM := "Swim_Fwd"
const CLIP_SWIM_IDLE := "Swim_Idle"
const CLIP_FIREARM_IDLE := "Pistol_Idle"
const CLIP_PUNCH := "Punch_Jab"
const CLIP_MELEE := "Sword_Regular_A"
const CLIP_MELEE_RECOVER := "Sword_Regular_A_Rec"
const CLIP_SHOOT := "Pistol_Shoot"
const CLIP_RELOAD := "Pistol_Reload"
const CLIP_MINE := "Mining"
const CLIP_CHOP := "TreeChopping"
const CLIP_HARVEST := "Farm_Harvest"
const CLIP_CRAFT := "Fixing_Kneeling"
const CLIP_INTERACT := "Interact"
const CLIP_HIT := "Hit_Chest"
const CLIP_DEATH := "Death01"
const CLIP_ZOMBIE_IDLE := "Zombie_Idle"
const CLIP_ZOMBIE_WALK := "Zombie_Walk_Fwd"
const CLIP_ZOMBIE_RUN := "Zombie_Run_Fwd"
const CLIP_ZOMBIE_ATTACK := "Zombie_Scratch"

## The closed fist in hand_r space. The clips share one fist, so these hold for every animation.
## The fingers wrap around FIST. A handle runs along FIST_AXIS, out past the thumb.
const FIST := Vector3(-0.032, 0.09, 0.006)
const FIST_AXIS := Vector3(-0.005, 0.2565, 0.9665)
const KNUCKLES := Vector3(0.0, 0.9665, -0.2565)
## hand_r space directions that point level and forward while the pistol idle clip plays.
const BARREL := Vector3(0.0, 0.9716, -0.2366)
const BARREL_UP := Vector3(0.0, 0.2366, 0.9716)

## Optional fine tuning per item, in hand_r space: position in meters, rotation around the fist.
const HOLD_OFFSETS := {
	"basic_melee": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"combat_knife": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"iron_blade": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"basic_firearm": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0, "secondary_hand": "hand_l"},
	"hunting_rifle": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0, "secondary_hand": "hand_l"},
	"pump_shotgun": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0, "secondary_hand": "hand_l"},
	"primitive_axe": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"iron_axe": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"steel_axe": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"primitive_pickaxe": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"iron_pickaxe": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
	"steel_pickaxe": {"bone": BONE_RIGHT_HAND, "position": Vector3.ZERO, "rotation_degrees": Vector3.ZERO, "scale": 1.0},
}
const FIREARMS := ["basic_firearm", "hunting_rifle", "pump_shotgun", "hunting_bow"]
const COMBAT_ACTIONS := {
	"attack_b": "Sword_Regular_B", "attack_c": "Sword_Regular_C", "throw": "OverhandThrow", "slam": "Sword_GroundPound",
	"power_push": "Spell_Double_Shoot", "power_cast": "Spell_Simple_Shoot", "dash": "Sword_Dash", "leap": "NinjaJump_Start",
}
const BLADES := ["basic_melee", "iron_blade", "combat_knife", "nail_bat", "hunting_bow"]

const FADE := 0.2
## Seconds of a one-time stance or landing clip that play before a moving character may leave it.
## Metres per second at which a landing needs more than bent knees.
const SOFT_LANDING := 10.5
const MOVING_EXIT := 0.2
## Shorter drops, such as steps and bumps, keep the running animation.
const AIR_CALLS := 6
const BLEND_RATE := 12.0
const GRIP_RATE := 14.0
## Ground speed at which each gait clip plays at its own pace, and its step cycles per second.
const GAIT_SPEED := [0.0, 1.05, 6.0, 9.4]
const GAIT_CADENCE := [0.4, 0.75, 1.07, 1.5]
const SCAVENGER_CADENCE := [0.4, 0.75, 1.36]
## Walking and jogging in eight directions, from straight ahead round to the right. Per direction: the clip, how far
## one cycle of steps carries the body, and the moment in the cycle at which the left foot comes down.
const RING := [
	[["Walk_Fwd", 1.35, 0.08], ["Walk_Fwd_R", 1.3, 0.08], ["Walk_R", 0.62, 0.92], ["Walk_Bwd_R", 1.35, 0.92], ["Walk_Bwd", 1.35, 0.92], ["Walk_Bwd_L", 1.35, 0.92], ["Walk_L", 0.62, 0.94], ["Walk_Fwd_L", 1.3, 0.08]],
	[["Jog_Fwd", 5.6, 0.04], ["Jog_Fwd_R", 5.6, 0.04], ["Jog_Right", 1.9, 0.92], ["Jog_Bwd_R", 4.1, 0.29], ["Jog_Bwd", 3.8, 0.29], ["Jog_Bwd_L", 4.3, 0.29], ["Jog_Left", 1.9, 0.92], ["Jog_Fwd_L", 5.6, 0.04]],
]
const RING_CADENCE := [0.4, 0.75, 1.07, 1.5]
## The same from the Human Basic Motions, measured on our body with tools/moves/stride.gd. Their steps are as long and as
## quick as those of real people: 1.9 m/s is about 140 steps a minute. The moment here is the left foot furthest ahead.
const RING_HUMAN := [
	[["Walk01_Forward", 1.74, 0.0], ["StrafeWalk01_ForwardRight", 1.75, 0.93], ["StrafeWalk01_Right", 1.77, 0.92], ["StrafeWalk01_BackwardRight", 1.75, 0.92], ["Walk01_Backward", 1.7, 0.4], ["StrafeWalk01_BackwardLeft", 1.75, 0.04], ["StrafeWalk01_Left", 1.77, 0.04], ["StrafeWalk01_ForwardLeft", 1.75, 0.08]],
	[["Run01_Forward", 2.6, 0.95], ["StrafeRun01_ForwardRight", 2.6, 0.03], ["StrafeRun01_Right", 2.62, 0.0], ["StrafeRun01_BackwardRight", 2.6, 0.99], ["Run01_Backward", 2.55, 0.46], ["StrafeRun01_BackwardLeft", 2.6, 0.0], ["StrafeRun01_Left", 2.62, 0.0], ["StrafeRun01_ForwardLeft", 2.6, 0.05]],
]
## Straight ahead only: the clip, its stride and its moment. The last one stretches the sprint for the highest speeds.
const SPRINTS := [["Sprint", 6.25, 0.08]]
const SPRINTS_HUMAN := [["Sprint01_Forward", 3.45, 0.0], ["Sprint", 6.25, 0.04]]
const RING_CADENCE_HUMAN := [0.4, 1.25, 1.667, 1.875, 1.5]
static var _human := false
## The legs turn this far towards the way of travel while the chest keeps facing the crosshair.
const HIP_TURN := 0.8
const ACTION_SLOTS := ["A", "B"]
const LOOPED_ACTIONS := ["chop", "mine", "harvest"]
## These play on the arms and chest, so the legs keep walking.
const UPPER_ACTIONS := ["shoot", "reload", "hit", "punch", "interact", "throw", "power_push", "power_cast"]
const UPPER_WHEN_MOVING := ["attack", "recover", "attack_b", "attack_c"]
const LOWER_BONES := ["root", "pelvis", "thigh_l", "calf_l", "foot_l", "ball_l", "ball_leaf_l", "thigh_r", "calf_r", "foot_r", "ball_r", "ball_leaf_r"]
const GRIP_FINGERS := ["index_0", "middle_0", "ring_0", "pinky_0", "thumb_0"]
const SOLE_BONES := ["foot_l", "ball_l", "foot_r", "ball_r"]
const BODY_BONES := ["calf_l", "calf_r", "thigh_l", "thigh_r", "pelvis", "spine_01", "spine_02", "spine_03", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]
const ROLL_BONES := ["Head", "neck_01", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r"]
const SOLE_CLEARANCE := 0.002
## How far a leap within a movement is brought down towards the ground.
const LEAP_DROP := 0.06
## How somebody stands who expects a fight. Guns have the pistol pose and keep their own feet.
const STANCES := {"none": "CombatIdle01", "1H": "CombatIdle1H01", "2H": "CombatIdle2H01", "Polearm": "CombatIdlePolearm01", "gun": CLIP_FIREARM_IDLE}
const TWO_HANDED := ["gravity_maul", "plasma_axe", "mono_katana", "primitive_pickaxe", "iron_pickaxe", "steel_pickaxe", "alloy_pickaxe"]
const POLEARMS := ["arc_staff"]
const CLIP_LADDER := "LadderLoop"
const CLIP_WOUNDED := "IdleWounded01"
const CLIP_GRIP_TOOL := "GripTool"
const CLIP_GRIP_GUN := "GripGun"


## A server that nobody looks at. Bodies there have clips and bones but no hair, no skin color and nothing in the hand.
static var unseen := false


static var _ready_made := []


## Reads every body and every clip, so that nobody has to wait for them later. For a server that is starting.
static func prepare() -> void:
	for id: String in CharacterCatalog.MODELS:
		var packed := load(CharacterCatalog.model_path(id)) as PackedScene
		if packed == null:
			continue
		_ready_made.append(packed)
		var model := packed.instantiate()
		_load_ual_library(model, null)
		model.free()


static func rebuild(host: Node3D, model_id: String, skin_id: String, hair_id: String = "none", role: String = "player") -> AnimationPlayer:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return null
	var old := visual.get_node_or_null("Model")
	if old:
		old.free()
	var packed := load(CharacterCatalog.model_path(model_id)) as PackedScene
	if packed == null:
		push_error("Quaternius body failed to load: %s" % CharacterCatalog.model_path(model_id))
		return null
	var model := packed.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE
	model.rotation.y = PI
	visual.add_child(model)
	var clean_model := CharacterCatalog.sanitize_model(model_id)
	var clean_tone := CharacterCatalog.sanitize_tone(skin_id)
	var clean_hair := CharacterCatalog.sanitize_hair(clean_model, hair_id)
	model.set_meta("model_id", clean_model)
	model.set_meta("role", role)
	if not unseen:
		_apply_tone(model, clean_model, clean_tone)
		_attach_hair(model, clean_hair)
	_ensure_attachments(model)
	var made := _build_animations(model, role)
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton != null and role != "scavenger" and Movement.weighty and _is_shown():
		BodyMotion.ensure(skeleton, host, visual)
	return made


## A server without a screen draws nobody.
static func _is_shown() -> bool:
	return DisplayServer.get_name() != "headless" or BodyMotion.force or OS.has_environment("HEADLESS_PLAY")


static func rebuild_wildlife(host: Node3D) -> void:
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	var old := visual.get_node_or_null("Model")
	if old:
		old.free()
	var model := Node3D.new()
	model.name = "Model"
	var packed := load(WILDLIFE_MODEL) as PackedScene if ResourceLoader.exists(WILDLIFE_MODEL) else null
	if packed:
		var body := packed.instantiate() as Node3D
		body.name = "WildlifeBody"
		body.scale = Vector3.ONE * 0.85
		# The dog mesh faces -X. Rotate it so the head points along Godot forward, -Z.
		body.rotation.y = -PI * 0.5
		var wildlife_anim := body.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if wildlife_anim:
			for clip_name in ["walk", "run", "up"]:
				if wildlife_anim.has_animation(clip_name):
					wildlife_anim.get_animation(clip_name).loop_mode = Animation.LOOP_LINEAR
		_ensure_wildlife_texture(body)
		model.add_child(body)
	else:
		var body := MeshInstance3D.new()
		body.name = "WildlifeBody"
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.28
		mesh.height = 0.9
		body.mesh = mesh
		body.position = Vector3(0, 0.45, 0)
		body.rotation_degrees.x = 90.0
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.36, 0.28, 0.18)
		body.material_override = material
		model.add_child(body)
	visual.add_child(model)


static func _ensure_wildlife_texture(body: Node) -> void:
	var texture := load("res://assets/wildlife_runtime/Textures/colormap.png") as Texture2D
	if texture == null:
		return
	var meshes: Array[Node] = body.find_children("*", "MeshInstance3D", true, false)
	if body is MeshInstance3D:
		meshes.append(body)
	for node in meshes:
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var active := mesh.get_active_material(surface)
			if active is BaseMaterial3D and (active as BaseMaterial3D).albedo_texture != null:
				continue
			var material: BaseMaterial3D
			if active is BaseMaterial3D:
				material = (active as BaseMaterial3D).duplicate() as BaseMaterial3D
			else:
				material = StandardMaterial3D.new()
			material.albedo_texture = texture
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mesh.set_surface_override_material(surface, material)


static func play_locomotion(anim: AnimationPlayer, locomotion: int, action: String = "", loop_action: bool = false) -> void:
	if anim == null:
		return
	var tree := _tree(anim)
	if tree == null:
		return
	if not tree.active:
		tree.active = true
	if anim.is_playing():
		anim.stop()
	var host := _host_body(anim)
	if action == "death" or _host_dead(host):
		_end_action(tree)
		_drive_death(tree)
		return
	var delta := _step_seconds(anim)
	var motion := _planar_motion(host, tree, delta)
	action = _drive_act(anim, tree, host, action, motion)
	_drive_action(anim, tree, host, action, loop_action, motion.length() > 0.5)
	_drive_grip(tree, delta)
	_drive_stance(anim, tree, host, locomotion, delta)
	_drive_locomotion(anim, tree, locomotion, motion, delta)
	_drive_body(anim, tree, host, locomotion, action, motion)
	SwimLook.pose(host, locomotion == Movement.LOCO_SWIM, motion.length() > 0.5, delta)
	_rest_soles(tree, host, locomotion, motion.length(), delta)


## Rolls, side steps, hard landings and staggers come from the movement and not from an attack.
const ROLL_OUT := 0.58


static func _drive_act(anim: AnimationPlayer, tree: AnimationTree, host: CharacterBody3D, action: String, _motion: Vector3) -> String:
	var body_motion: Node = host.get_node_or_null("Motion") if host != null else null
	if body_motion == null:
		return action
	var act: Array = body_motion.shown()
	if int(act[1]) != int(tree.get_meta("act_seen", 0)):
		tree.set_meta("act_seen", int(act[1]))
		var layer := anim.get_parent().find_child("BodyMotion", true, false)
		if layer != null and not int(act[0]) in [Motion.NONE, Motion.LADDER]:
			layer.speak("land" if int(act[0]) == Motion.HARD_LAND else "effort", 2.0)
		body_motion.watch(int(act[0]), act[2])
		var clip := ""
		match int(act[0]):
			Motion.VAULT:
				clip = "SafetyVault@%.2f" % (0.73 / body_motion.act_time)
			Motion.MANTLE:
				var high: bool = not body_motion.plan.is_empty() and body_motion.plan.high > 1.45
				clip = "ClimbUp_2m@%.2f" % (1.3 / body_motion.act_time) if high else "ClimbUp_1m@%.2f" % (0.67 / body_motion.act_time)
			Motion.ROLL:
				clip = "Roll01@1.7" if anim.has_animation("Roll01") and OS.get_environment("OLD_ROLL").is_empty() else "Roll@1.9"
			Motion.HARD_LAND:
				clip = "Jump_Land@1.5"
				if layer != null:
					layer._knees_speed = 0.0
			Motion.STEP:
				var visual := host.get_node("Visual") as Node3D
				var side := (act[2] as Vector3).dot(visual.global_basis.x)
				if absf(side) > 0.75:
					clip = "Dodge_Right@2.4" if side > 0.0 else "Dodge_Left@2.4"
				elif (act[2] as Vector3).dot(visual.global_basis.z) > 0.6 and anim.has_animation("Dodge01"):
					clip = "Dodge01@1.8"
		if not clip.is_empty() and clip_length(anim, clip) > 0.0:
			tree.set_meta("act_clip", clip)
			_fire_action(tree, clip, false, false)
			if int(act[0]) in Motion.CLIMBS:
				_action_node(tree, str(tree.get_meta("slot"))).start_offset = float(body_motion.plan.get("skip", 0.0)) * body_motion.act_time
	# Whoever keeps running comes out of the crouch straight into a stride, and does not stand up first.
	if int(act[0]) == Motion.ROLL and tree.has_meta("act_clip") and body_motion.rolled() > ROLL_OUT and _motion.length() > 2.0 and action.is_empty():
		_end_action(tree)
		tree.remove_meta("act_clip")
	if int(act[0]) == Motion.NONE:
		if tree.has_meta("act_clip") and action.is_empty():
			_end_action(tree)
		tree.remove_meta("act_clip") if tree.has_meta("act_clip") else null
	return action


static func clip_length(anim: AnimationPlayer, action: String) -> float:
	var clip := action_clip(action)
	if anim == null or clip.is_empty() or not anim.has_animation(clip):
		return 0.45
	return anim.get_animation(clip).length / action_speed(action)


static func action_clip(action: String) -> String:
	match action:
		"punch":
			return CLIP_PUNCH
		"attack":
			return CLIP_MELEE
		"recover":
			return CLIP_MELEE_RECOVER
		"shoot":
			return CLIP_SHOOT
		"reload":
			return CLIP_RELOAD
		"mine":
			return CLIP_MINE
		"chop":
			return CLIP_CHOP
		"harvest":
			return CLIP_HARVEST
		"craft":
			return CLIP_CRAFT
		"interact":
			return CLIP_INTERACT
		"hit":
			return CLIP_HIT
		"death":
			return CLIP_DEATH
		"zombie_attack":
			return CLIP_ZOMBIE_ATTACK
		_ when COMBAT_ACTIONS.has(action):
			return COMBAT_ACTIONS[action]
		_:
			# Any clip of the library also goes by its own name, and "Sword_Heavy_A@1.3" plays it faster.
			return action.get_slice("@", 0) if AnimationRegistry.has_clip(action.get_slice("@", 0)) else ""


static func action_speed(action: String) -> float:
	return clampf(action.get_slice("@", 1).to_float(), 0.2, 5.0) if "@" in action else 1.0


static func attach_held(host: Node3D, def: ItemDef) -> void:
	if unseen:
		return
	_clear_held(host)
	var tree := host.find_child("LocomotionTree", true, false) as AnimationTree
	if tree:
		tree.set_meta("held_id", "")
	if def == null:
		return
	if not def.equip_slot in ["firearm", "tool", "melee", "throwable", "usable"]:
		return
	var attach := host.find_child("AttachRight", true, false) as BoneAttachment3D
	if attach == null:
		return
	var WorldModels = load("res://game/world_models.gd")
	var packed := load(WorldModels.item_path(def.id)) as PackedScene
	if packed == null:
		return
	var hold := packed.instantiate() as Node3D
	hold.name = "HeldItem"
	hold.set_meta("held_id", def.id)
	attach.add_child(hold)
	_place_held(hold, def.id)
	load("res://scenes/combat/carry_pose.gd").ensure(attach.get_parent() as Skeleton3D, host)
	if tree:
		tree.set_meta("held_id", def.id)


static func align_held(host: Node3D) -> void:
	# The item is a fixed child of the hand bone, so it only needs placing once.
	var hold := host.find_child("HeldItem", true, false) as Node3D
	if hold == null or bool(hold.get_meta("placed", false)):
		return
	_place_held(hold, str(hold.get_meta("held_id", "")))


static func missing_clips() -> PackedStringArray:
	return AnimationRegistry.missing_clips()


static func registry_clip(anim_id: String) -> String:
	return AnimationRegistry.clip_name(anim_id)


static func _apply_tone(model: Node, model_id: String, tone_id: String) -> void:
	var texture := load(CharacterCatalog.tone_texture_path(model_id, tone_id)) as Texture2D
	if texture == null:
		return
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		if mesh.name in ["Eyes", "Eyebrows"] or str(mesh.name).begins_with("Hair"):
			continue
		var source := mesh.get_active_material(0)
		var toned: StandardMaterial3D
		if source is StandardMaterial3D:
			toned = (source as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			toned = StandardMaterial3D.new()
		toned.albedo_texture = texture
		toned.albedo_color = CharacterCatalog.tone_tint(tone_id)
		mesh.set_surface_override_material(0, toned)


## Hair and eyebrows share one color.
static func _tint(mesh: MeshInstance3D, color: Color) -> void:
	for i in mesh.mesh.get_surface_count():
		var source := mesh.get_active_material(i) as StandardMaterial3D
		if source == null:
			continue
		var tinted := source.duplicate() as StandardMaterial3D
		tinted.albedo_color = color
		mesh.set_surface_override_material(i, tinted)


static func _attach_hair(model: Node, hair_id: String) -> void:
	var brows := model.find_child("Eyebrows", true, false) as MeshInstance3D
	if brows != null and brows.mesh != null:
		_tint(brows, CharacterCatalog.hair_color(hair_id).darkened(0.25))
	var path := CharacterCatalog.hair_path(hair_id)
	if path.is_empty():
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	var hair_root := packed.instantiate()
	var source := hair_root as MeshInstance3D
	if source == null:
		var meshes := hair_root.find_children("*", "MeshInstance3D", true, false)
		if not meshes.is_empty():
			source = meshes[0] as MeshInstance3D
	if source == null or source.mesh == null:
		hair_root.free()
		return
	var hair := source.duplicate() as MeshInstance3D
	hair.name = "Hair"
	_tint(hair, CharacterCatalog.hair_color(hair_id))
	skeleton.add_child(hair)
	hair.skeleton = hair.get_path_to(skeleton)
	hair_root.free()


static func _ensure_attachments(model: Node) -> void:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return
	_add_attachment(skeleton, "AttachRight", BONE_RIGHT_HAND)
	_add_attachment(skeleton, "AttachLeft", BONE_LEFT_HAND)
	_add_attachment(skeleton, "AttachBack", BONE_BACK)
	_add_attachment(skeleton, "AttachHip", BONE_HIP)
	_add_attachment(skeleton, "AttachHead", BONE_HEAD)


static func _add_attachment(skeleton: Skeleton3D, node_name: String, bone_name: String) -> void:
	if skeleton.find_bone(bone_name) < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.name = node_name
	attach.bone_name = bone_name
	skeleton.add_child(attach)


static func _clear_held(host: Node3D) -> void:
	for node in host.find_children("HeldItem", "", true, false):
		node.free()


static func attachment_profile(def_id: String) -> Dictionary:
	return HOLD_OFFSETS.get(def_id, {})


static func _bone_world(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


static func arm_axis(skeleton: Skeleton3D) -> Vector3:
	var elbow := _bone_world(skeleton, BONE_RIGHT_FOREARM)
	var wrist := _bone_world(skeleton, BONE_RIGHT_HAND)
	var axis := wrist - elbow
	if axis.length() < 0.001:
		return Vector3.DOWN
	return axis.normalized()


## Seats the handle in the closed fist once. The result is a constant transform under hand_r.
static func _place_held(hold: Node3D, def_id: String) -> void:
	var look := Arsenal.look(def_id)
	if not look.is_empty():
		hold.transform = Arsenal.hold_transform(def_id, FIST, FIST_AXIS, KNUCKLES, BARREL, BARREL_UP)
		if look.has("fore"):
			_use_front_grip(hold, Vector3.ZERO, look.fore)
		hold.set_meta("placed", true)
		return
	hold.transform = Transform3D.IDENTITY
	var points := _hold_points(hold)
	if points.is_empty():
		return
	var WorldModels = load("res://game/world_models.gd")
	var gun := def_id in FIREARMS
	var info := _grip_info(points, gun, def_id in BLADES, def_id.contains("axe"))
	var grip: Vector3 = info.grip
	var along: Vector3 = info.tip - grip
	var length := float(info.length)
	if along.length() < 0.0001 or length < 0.0001:
		return
	var from: Basis
	var to: Basis
	if gun:
		# The barrel runs along the model, not from the low handle up to the muzzle.
		along.y = 0.0
		from = _frame(along, Vector3.UP)
		to = _frame(BARREL, BARREL_UP)
	else:
		from = _frame(along, _edge_direction(points, info))
		to = _frame(FIST_AXIS, KNUCKLES)
	var profile := attachment_profile(def_id)
	var turn: Vector3 = profile.get("rotation_degrees", Vector3.ZERO)
	var size: float = WorldModels.item_length(def_id) / length * float(profile.get("scale", 1.0))
	var basis := Basis.from_euler(turn * (PI / 180.0)) * to * from.inverse()
	basis = basis.scaled(Vector3.ONE * size)
	var seat: Vector3 = FIST + (profile.get("position", Vector3.ZERO) as Vector3)
	hold.transform = Transform3D(basis, seat - basis * grip)
	hold.set_meta("placed", true)


## Marks where the left hand belongs, in the model's own space.
static func _use_front_grip(hold: Node3D, grip: Vector3, fore: Vector3) -> void:
	hold.set_meta("grip", grip)
	hold.set_meta("fore", fore)
	var skeleton := hold.get_parent().get_parent() as Skeleton3D
	if skeleton != null:
		FrontGrip.ensure(skeleton)


static func _frame(forward: Vector3, up_hint: Vector3) -> Basis:
	var z := forward.normalized()
	var hint := up_hint
	if hint.cross(z).length() < 0.05:
		hint = Vector3.RIGHT if absf(z.x) < 0.9 else Vector3.UP
	var x := hint.cross(z).normalized()
	return Basis(x, z.cross(x), z)


## The side of the tool that does the work: the heavier side of the head, or the wide side of a blade.
static func _edge_direction(points: PackedVector3Array, info: Dictionary) -> Vector3:
	var grip: Vector3 = info.grip
	var axis: Vector3 = (info.tip - grip).normalized()
	var length := float(info.length)
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	for point in points:
		var offset := point - grip
		var height := offset.dot(axis)
		if height < length * 0.4:
			continue
		offset -= axis * height
		lo = lo.min(offset)
		hi = hi.max(offset)
	var size := hi - lo
	var wide := size.max_axis_index()
	var edge := Vector3.ZERO
	edge[wide] = 1.0 if hi[wide] >= -lo[wide] else -1.0
	return edge


static func _build_animations(model: Node, role: String) -> AnimationPlayer:
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	model.add_child(player)
	player.root_node = NodePath("..")
	var library := _load_ual_library(model, player)
	if library == null:
		return player
	player.add_animation_library("", library)
	_attach_tree(model, player, role, library)
	var tree := model.get_node_or_null("LocomotionTree") as AnimationTree
	if tree:
		tree.active = true
		var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
		if playback:
			playback.start("Locomotion")
		tree.advance(0.0)
	return player


## Retargeting every clip takes a third of a second, so characters with the same bones share one set.
## Nothing may change a clip after this.
static var _libraries := {} # path of the skeleton -> AnimationLibrary


static func _load_ual_library(model: Node, _player: AnimationPlayer) -> AnimationLibrary:
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var skeleton_path := "Skeleton3D"
	if skeleton:
		skeleton_path = str(model.get_path_to(skeleton))
	if _libraries.has(skeleton_path):
		return _libraries[skeleton_path]
	var library := AnimationLibrary.new()
	var loaded_any := false
	for source_id in [AnimationRegistry.UAL1, AnimationRegistry.UAL2]:
		var path := str(AnimationRegistry.PATHS[source_id])
		var packed := load(path) as PackedScene
		if packed == null:
			push_error("%s failed to load" % source_id)
			continue
		var donor := packed.instantiate()
		var source := _find_player(donor)
		if source == null:
			donor.free()
			continue
		for clip_name in AnimationRegistry.clips_for_source(source_id):
			if library.has_animation(clip_name) or not source.has_animation(clip_name):
				continue
			var animation := source.get_animation(clip_name).duplicate()
			_retarget_tracks(animation, skeleton_path)
			_apply_loop_flag(animation, clip_name)
			library.add_animation(clip_name, animation)
			loaded_any = true
		donor.free()
	for clip_name: String in AnimationRegistry.MOVES:
		var file := AnimationRegistry.MOVES_AT % clip_name
		if ResourceLoader.exists(file):
			var animation: Animation = load(file).duplicate()
			_retarget_tracks(animation, skeleton_path)
			animation.loop_mode = Animation.LOOP_LINEAR if AnimationRegistry.MOVES[clip_name] else Animation.LOOP_NONE
			library.add_animation(clip_name, animation)
	if not loaded_any:
		return null
	_add_ladder(library)
	_human = library.has_animation(RING_HUMAN[1][0][0]) and OS.get_environment("OLD_RING").is_empty()
	_add_grip_pose(library, CLIP_GRIP_TOOL, CLIP_MELEE)
	_add_grip_pose(library, CLIP_GRIP_GUN, CLIP_FIREARM_IDLE)
	_libraries[skeleton_path] = library
	return library


## One full turn on a ladder, left and right, without the way up: the player moves up, and the clip follows the rungs.
static func _add_ladder(library: AnimationLibrary) -> void:
	if not library.has_animation("ClimbLadder01_90_MoveUp_L") or not library.has_animation("ClimbLadder01_90_MoveUp_R"):
		return
	var halves := [library.get_animation("ClimbLadder01_90_MoveUp_L"), library.get_animation("ClimbLadder01_90_MoveUp_R")]
	var loop: Animation = halves[0].duplicate()
	var half: float = loop.length
	loop.length = half * 2.0
	loop.loop_mode = Animation.LOOP_LINEAR
	for track in loop.get_track_count():
		var type := loop.track_get_type(track)
		var from: int = halves[1].find_track(loop.track_get_path(track), type)
		var rise := Vector3.ZERO
		if type == Animation.TYPE_POSITION_3D and str(loop.track_get_path(track)).ends_with(":pelvis"):
			rise = loop.position_track_interpolate(track, half) - loop.position_track_interpolate(track, 0.0)
			for key in loop.track_get_key_count(track):
				loop.track_set_key_value(track, key, loop.track_get_key_value(track, key) - rise * loop.track_get_key_time(track, key) / half)
		if from < 0:
			continue
		for key in halves[1].track_get_key_count(from):
			var at: float = halves[1].track_get_key_time(from, key)
			var value: Variant = halves[1].track_get_key_value(from, key)
			if rise != Vector3.ZERO:
				value -= rise * at / half
			loop.track_insert_key(track, half + at + 0.0005, value)
	library.add_animation(CLIP_LADDER, loop)


## Copies the closed right-hand fingers from a clip, for clips that leave the hand open.
static func _add_grip_pose(library: AnimationLibrary, pose_name: String, from_clip: String) -> void:
	if not library.has_animation(from_clip):
		return
	var source := library.get_animation(from_clip)
	var pose := Animation.new()
	pose.length = 1.0
	pose.loop_mode = Animation.LOOP_LINEAR
	for track in source.get_track_count():
		if source.track_get_type(track) != Animation.TYPE_ROTATION_3D or source.track_get_key_count(track) == 0:
			continue
		if not _is_grip_finger(str(source.track_get_path(track)).get_slice(":", 1)):
			continue
		var copy := pose.add_track(Animation.TYPE_ROTATION_3D)
		pose.track_set_path(copy, source.track_get_path(track))
		pose.rotation_track_insert_key(copy, 0.0, source.track_get_key_value(track, 0))
	library.add_animation(pose_name, pose)


static func _is_grip_finger(bone: String) -> bool:
	if not bone.ends_with("_r"):
		return false
	for prefix in GRIP_FINGERS:
		if bone.begins_with(prefix):
			return true
	return false


static func _apply_loop_flag(animation: Animation, clip_name: String) -> void:
	for anim_id in AnimationRegistry.ids():
		if AnimationRegistry.clip_name(anim_id) != clip_name:
			continue
		animation.loop_mode = Animation.LOOP_LINEAR if AnimationRegistry.should_loop(anim_id) else Animation.LOOP_NONE
		return


static func _retarget_tracks(animation: Animation, skeleton_path: String) -> void:
	for track in animation.get_track_count():
		var path := str(animation.track_get_path(track))
		var bone := path.get_slice(":", 1)
		if bone.is_empty():
			continue
		animation.track_set_path(track, NodePath("%s:%s" % [skeleton_path, bone]))
		if bone == "root" and animation.track_get_type(track) == Animation.TYPE_POSITION_3D:
			animation.track_set_enabled(track, false)


static func _attach_tree(model: Node, player: AnimationPlayer, role: String, library: AnimationLibrary) -> void:
	var tree := AnimationTree.new()
	tree.name = "LocomotionTree"
	model.add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.tree_root = _build_tree(role, library, _bone_paths(model))
	tree.active = true


static func _bone_paths(model: Node) -> Dictionary:
	var out := {}
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return out
	var base := str(model.get_path_to(skeleton))
	for bone in skeleton.get_bone_count():
		var bone_name := skeleton.get_bone_name(bone)
		out[bone_name] = NodePath("%s:%s" % [base, bone_name])
	return out


static func _build_tree(role: String, library: AnimationLibrary, bones: Dictionary) -> AnimationNodeBlendTree:
	var blend := AnimationNodeBlendTree.new()
	var machine := AnimationNodeStateMachine.new()
	# Every gait is stretched to one shared cycle, so the feet stay in step while gaits blend.
	# The Pace node then plays that cycle at the right speed.
	var gaits := [CLIP_ZOMBIE_IDLE, CLIP_ZOMBIE_WALK, CLIP_ZOMBIE_RUN] if role == "scavenger" else [CLIP_IDLE, CLIP_WALK, CLIP_JOG, CLIP_SPRINT]
	var gait := AnimationNodeBlendSpace1D.new()
	gait.min_space = 0.0
	gait.max_space = float(gaits.size() - 1)
	gait.sync = true
	for index in gaits.size():
		var clip: String = gaits[index] if library.has_animation(gaits[index]) else gaits[1]
		gait.add_blend_point(_cycle_node(clip), float(index), -1, str(index))
	var locomotion := AnimationNodeBlendTree.new()
	if role != "scavenger" and library.has_animation(RING[1][0][0]):
		# All clips are set to one moment of the cycle each frame, so feet keep step in every direction.
		locomotion.add_node("Gait", _ring_space(library))
		locomotion.add_node("Pace", AnimationNodeTimeSeek.new())
	else:
		locomotion.add_node("Gait", gait)
		locomotion.add_node("Pace", AnimationNodeTimeScale.new())
	locomotion.connect_node("Pace", 0, "Gait")
	locomotion.connect_node("output", 0, "Pace")
	machine.add_node("Locomotion", locomotion)
	if role != "scavenger" and _human and library.has_animation("Jump01_Begin"):
		# The knees are already bent when the feet leave the ground, so the clip begins there.
		var leap := _clip_node("Jump01_Begin")
		leap.use_custom_timeline = true
		leap.start_offset = 0.1
		leap.timeline_length = library.get_animation("Jump01_Begin").length - 0.1
		leap.stretch_time_scale = false
		machine.add_node("JumpStart", leap)
	else:
		_add_clip_state(machine, library, "JumpStart", CLIP_JUMP)
	_add_clip_state(machine, library, "Fall", CLIP_FALL)
	_add_clip_state(machine, library, "Land", CLIP_LAND)
	_add_clip_state(machine, library, "Death", CLIP_DEATH)
	if role != "scavenger":
		_add_clip_state(machine, library, "FirearmIdle", CLIP_FIREARM_IDLE)
		_add_stance_blend(machine, library, "Crouch", CLIP_CROUCH_IDLE, CLIP_CROUCH_WALK, CLIP_CROUCH_BACK, CLIP_CROUCH_LEFT, CLIP_CROUCH_RIGHT)
		_add_clip_state(machine, library, "CrouchEnter", CLIP_CROUCH_ENTER)
		_add_clip_state(machine, library, "CrouchExit", CLIP_CROUCH_EXIT)
		_add_stance_blend(machine, library, "Crawl", CLIP_PRONE_IDLE, CLIP_PRONE_CRAWL, CLIP_PRONE_BACK, CLIP_PRONE_LEFT, CLIP_PRONE_RIGHT)
		_add_clip_state(machine, library, "CrawlEnter", CLIP_PRONE_ENTER)
		_add_clip_state(machine, library, "CrawlExit", CLIP_PRONE_EXIT)
		var climb := AnimationNodeBlendTree.new()
		climb.add_node("Clip", _clip_node(CLIP_LADDER if library.has_animation(CLIP_LADDER) else CLIP_CLIMB))
		climb.add_node("Seek", AnimationNodeTimeSeek.new())
		climb.connect_node("Seek", 0, "Clip")
		climb.connect_node("output", 0, "Seek")
		machine.add_node("Climb", climb)
		_add_clip_state(machine, library, "Seat", CLIP_DRIVE)
		_add_clip_state(machine, library, "Swim", CLIP_SWIM)
		_add_clip_state(machine, library, "SwimIdle", CLIP_SWIM_IDLE)
	_connect_states(machine)
	blend.add_node("Locomotion", machine)
	var below := "Locomotion"
	if role != "scavenger":
		# Arms and chest ready for a fight, over any steps.
		var stance := AnimationNodeBlend2.new()
		stance.filter_enabled = true
		for bone_name in bones:
			if not bone_name in LOWER_BONES:
				stance.set_filter_path(bones[bone_name], true)
		blend.add_node("StancePose", _clip_node(CLIP_FIREARM_IDLE))
		blend.add_node("Stance", stance)
		blend.connect_node("Stance", 0, below)
		blend.connect_node("Stance", 1, "StancePose")
		below = "Stance"
	var first := CLIP_ZOMBIE_ATTACK if role == "scavenger" else CLIP_PUNCH
	# Two slots, so that a new action fades in over the one before it.
	for slot in ACTION_SLOTS:
		var shot := AnimationNodeOneShot.new()
		shot.fadein_time = 0.1
		shot.fadeout_time = FADE
		for bone_name in bones:
			if not bone_name in LOWER_BONES:
				shot.set_filter_path(bones[bone_name], true)
		blend.add_node("Action" + slot, _clip_node(first))
		blend.add_node("Shot" + slot, shot)
		blend.connect_node("Shot" + slot, 0, below)
		blend.connect_node("Shot" + slot, 1, "Action" + slot)
		below = "Shot" + slot
	var grip := AnimationNodeBlend2.new()
	grip.filter_enabled = true
	for bone_name in bones:
		if _is_grip_finger(bone_name):
			grip.set_filter_path(bones[bone_name], true)
	blend.add_node("GripPose", _clip_node(CLIP_GRIP_TOOL))
	blend.add_node("Grip", grip)
	blend.connect_node("Grip", 0, below)
	blend.connect_node("Grip", 1, "GripPose")
	blend.connect_node("output", 0, "Grip")
	return blend


static func _add_clip_state(machine: AnimationNodeStateMachine, library: AnimationLibrary, state: String, clip_name: String) -> void:
	if library.has_animation(clip_name):
		machine.add_node(state, _clip_node(clip_name))


static func _add_stance_blend(machine: AnimationNodeStateMachine, library: AnimationLibrary, state: String, idle_clip: String, forward_clip: String, back_clip: String, left_clip: String, right_clip: String) -> void:
	if not library.has_animation(idle_clip):
		return
	var blend := AnimationNodeBlendSpace2D.new()
	blend.min_space = Vector2(-1.0, -1.0)
	blend.max_space = Vector2(1.0, 1.0)
	blend.sync = true
	blend.add_blend_point(_clip_node(idle_clip), Vector2.ZERO, -1, "idle")
	blend.add_blend_point(_clip_node(forward_clip if library.has_animation(forward_clip) else idle_clip), Vector2(0.0, 1.0), -1, "forward")
	blend.add_blend_point(_clip_node(back_clip if library.has_animation(back_clip) else forward_clip), Vector2(0.0, -1.0), -1, "back")
	blend.add_blend_point(_clip_node(left_clip if library.has_animation(left_clip) else forward_clip), Vector2(-1.0, 0.0), -1, "left")
	blend.add_blend_point(_clip_node(right_clip if library.has_animation(right_clip) else forward_clip), Vector2(1.0, 0.0), -1, "right")
	machine.add_node(state, blend)


static func _connect_states(machine: AnimationNodeStateMachine) -> void:
	var states: PackedStringArray = []
	for state in ["Locomotion", "FirearmIdle", "JumpStart", "Fall", "Land", "CrouchEnter", "Crouch", "CrouchExit", "CrawlEnter", "Crawl", "CrawlExit", "Climb", "Seat", "Swim", "SwimIdle", "Death"]:
		if machine.has_node(state):
			states.append(state)
	for from_state in states:
		for to_state in states:
			if from_state == to_state:
				continue
			machine.add_transition(from_state, to_state, _transition())


static func _clip_node(clip_name: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = clip_name
	return node


static func _cycle_node(clip_name: String) -> AnimationNodeAnimation:
	var node := _clip_node(clip_name)
	node.use_custom_timeline = true
	node.timeline_length = 1.0
	node.stretch_time_scale = true
	node.loop_mode = Animation.LOOP_LINEAR
	return node


## Standing in the middle, walking around it, jogging around that, and sprinting straight ahead.
static func _ring_space(library: AnimationLibrary) -> AnimationNodeBlendSpace2D:
	var space := AnimationNodeBlendSpace2D.new()
	space.min_space = Vector2(-4.0, -4.0)
	space.max_space = Vector2(4.0, 4.0)
	var rings := RING_HUMAN if _human else RING
	space.add_blend_point(_rest_node(library), Vector2.ZERO, -1, "rest")
	for ring in rings.size():
		for index in 8:
			var entry: Array = rings[ring][index]
			var clip: String = entry[0] if library.has_animation(entry[0]) else [CLIP_WALK, CLIP_JOG][ring]
			var node := _cycle_node(clip)
			node.start_offset = float(entry[2])
			var angle := index * PI * 0.25
			space.add_blend_point(node, Vector2(sin(angle), cos(angle)) * (ring + 1), -1, "%d_%d" % [ring, index])
	var fast := SPRINTS_HUMAN if _human else SPRINTS
	for index in fast.size():
		var node := _cycle_node(fast[index][0])
		node.start_offset = float(fast[index][2])
		space.add_blend_point(node, Vector2(0.0, 3.0 + index), -1, "sprint%d" % index)
	return space


## Standing at ease, or bent over when out of breath.
static func _rest_node(library: AnimationLibrary) -> AnimationNode:
	var calm := "Idle01" if _human and library.has_animation("Idle01") else CLIP_IDLE
	if not library.has_animation(CLIP_TIRED):
		return _cycle_node(calm)
	var rest := AnimationNodeBlendTree.new()
	rest.add_node("Calm", _cycle_node(calm))
	rest.add_node("Tired", _cycle_node(CLIP_TIRED))
	rest.add_node("Mix", AnimationNodeBlend2.new())
	rest.connect_node("Mix", 0, "Calm")
	rest.connect_node("Mix", 1, "Tired")
	var last := "Mix"
	for extra: Array in [["Guard", STANCES["1H"]], ["Hurt", CLIP_WOUNDED]]:
		if library.has_animation(extra[1]):
			rest.add_node(extra[0] + "Pose", _cycle_node(extra[1]))
			rest.add_node(extra[0], AnimationNodeBlend2.new())
			rest.connect_node(extra[0], 0, last)
			rest.connect_node(extra[0], 1, extra[0] + "Pose")
			last = extra[0]
	rest.connect_node("output", 0, last)
	return rest


static func _transition() -> AnimationNodeStateMachineTransition:
	var transition := AnimationNodeStateMachineTransition.new()
	transition.xfade_time = FADE
	transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_IMMEDIATE
	return transition


static func _tree(anim: AnimationPlayer) -> AnimationTree:
	var model := anim.get_parent()
	if model == null:
		return null
	return model.get_node_or_null("LocomotionTree") as AnimationTree


static func _drive_death(tree: AnimationTree) -> void:
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		return
	if playback.get_current_node() != "Death" and _has_state(tree, "Death"):
		playback.travel("Death")


static func _drive_locomotion(anim: AnimationPlayer, tree: AnimationTree, locomotion: int, motion: Vector3, delta: float) -> void:
	var playback := tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback
	if playback == null:
		return
	var role := "player"
	if anim.get_parent() and anim.get_parent().has_meta("role"):
		role = str(anim.get_parent().get_meta("role"))
	var current := str(playback.get_current_node())
	var loco := _settled_locomotion(anim, tree, locomotion, current)
	var state := "Locomotion"
	if role == "scavenger":
		state = "Fall" if loco == Movement.LOCO_AIR and _has_state(tree, "Fall") else "Locomotion"
	else:
		state = _player_state(anim, tree, playback, loco, motion.length() > 0.5, current)
	if current != state and _has_state(tree, state):
		playback.travel(state)
	_set_blends(anim, tree, loco, role, motion, delta)


## Ignores the short airborne moments that steps, bumps and slopes cause.
static func _settled_locomotion(anim: AnimationPlayer, tree: AnimationTree, locomotion: int, current: String) -> int:
	if locomotion != Movement.LOCO_AIR:
		tree.set_meta("air_calls", 0)
		tree.set_meta("ground_loco", locomotion)
		return locomotion
	var calls := int(tree.get_meta("air_calls", 0)) + 1
	tree.set_meta("air_calls", calls)
	var falling := _host_body(anim)
	if falling != null:
		tree.set_meta("fell", maxf(-falling.velocity.y, 0.0 if calls == 1 else float(tree.get_meta("fell", 0.0))))
	var body := _host_body(anim)
	var jumped := body != null and body.velocity.y > 2.0
	# Behind a wall that was just vaulted there is nothing under the feet, and no step to ignore.
	if falling != null and falling.get("_motion") != null and Time.get_ticks_msec() - int(falling._motion.vaulted_msec) < 400:
		return locomotion
	if jumped or calls > AIR_CALLS or current in ["JumpStart", "Fall"]:
		return locomotion
	return int(tree.get_meta("ground_loco", locomotion))


static func _player_state(anim: AnimationPlayer, tree: AnimationTree, playback: AnimationNodeStateMachinePlayback, locomotion: int, moving: bool, current: String) -> String:
	var played := playback.get_current_play_position()
	var finished := played >= playback.get_current_length() - FADE
	# One-time clips play out when standing still, and give way early to movement.
	var leave := finished or (moving and played >= MOVING_EXIT)
	match locomotion:
		Movement.LOCO_AIR:
			var body := _host_body(anim)
			if current != "JumpStart" and body != null and body.velocity.y < 1.0 and _has_state(tree, "Fall"):
				return "Fall"
			if current == "JumpStart":
				return "Fall" if finished else "JumpStart"
			return "Fall" if current == "Fall" or not _has_state(tree, "JumpStart") else "JumpStart"
		Movement.LOCO_CLIMB:
			return "Climb"
		Movement.LOCO_SEAT:
			return "Seat"
		Movement.LOCO_SWIM:
			return "Swim" if moving else "SwimIdle"
		Movement.LOCO_CROUCH:
			if current == "Crouch" or current.begins_with("Crawl"):
				return "Crouch"
			return "Crouch" if current == "CrouchEnter" and leave else "CrouchEnter"
		Movement.LOCO_PRONE:
			if current == "Crawl" or current.begins_with("Crouch"):
				return "Crawl"
			return "Crawl" if current == "CrawlEnter" and leave else "CrawlEnter"
	match current:
		"JumpStart", "Fall":
			# After a small jump the knees take the landing (see body_motion.gd). Only a real drop has its own movement.
			var after := _host_body(anim)
			var acts := int(after._motion.shown()[0]) if after != null and after.get("_motion") != null else 0
			if acts in [Motion.HARD_LAND, Motion.ROLL]:
				# That movement holds the whole landing already.
				return "Locomotion"
			return "Land" if float(tree.get_meta("fell", 0.0)) > SOFT_LANDING or not Movement.weighty else "Locomotion"
		"Crouch", "CrouchEnter":
			return "CrouchExit"
		"Crawl", "CrawlEnter":
			return "CrawlExit"
		"Land", "CrouchExit", "CrawlExit":
			if not leave:
				return current
	if locomotion == Movement.LOCO_IDLE and _holding_firearm(anim) and _has_state(tree, "FirearmIdle"):
		return "FirearmIdle"
	return "Locomotion"


static func _set_blends(anim: AnimationPlayer, tree: AnimationTree, locomotion: int, role: String, motion: Vector3, delta: float) -> void:
	var weight := 1.0 - exp(-BLEND_RATE * delta)
	var target := 0.0
	var cadence: Array = GAIT_CADENCE
	if role == "scavenger":
		cadence = SCAVENGER_CADENCE
		if locomotion == Movement.LOCO_WALK:
			target = 1.0
		elif locomotion in [Movement.LOCO_JOG, Movement.LOCO_SPRINT]:
			target = 2.0
	elif _has_ring(tree):
		_set_ring(anim, tree, locomotion, motion, delta)
		cadence = []
	else:
		target = _gait_for_speed(_gait_speed(locomotion, motion.length()))
	if not cadence.is_empty():
		var gait := lerpf(float(tree.get_meta("gait", target)), target, weight)
		if absf(gait - target) < 0.005:
			gait = target
		tree.set_meta("gait", gait)
		tree.set("parameters/Locomotion/Locomotion/Gait/blend_position", gait)
		tree.set("parameters/Locomotion/Locomotion/Pace/scale", _sample(cadence, gait))
	if role == "scavenger":
		return
	var stance: Vector2 = tree.get_meta("stance_blend", Vector2.ZERO)
	stance = stance.lerp(_stance_direction(anim, motion), weight)
	if stance.length() < 0.005:
		stance = Vector2.ZERO
	tree.set_meta("stance_blend", stance)
	for state in ["Crouch", "Crawl"]:
		if _has_state(tree, state):
			tree.set("parameters/Locomotion/%s/blend_position" % state, stance)


static func _has_ring(tree: AnimationTree) -> bool:
	if not tree.has_meta("ring"):
		var machine := (tree.tree_root as AnimationNodeBlendTree).get_node("Locomotion") as AnimationNodeStateMachine
		tree.set_meta("ring", (machine.get_node("Locomotion") as AnimationNodeBlendTree).get_node("Pace") is AnimationNodeTimeSeek)
	return tree.get_meta("ring")


## Picks clips for the way the body really moves, and turns the legs under the chest where that fits better.
static func _set_ring(anim: AnimationPlayer, tree: AnimationTree, locomotion: int, motion: Vector3, delta: float) -> void:
	var walks := locomotion in [Movement.LOCO_WALK, Movement.LOCO_JOG, Movement.LOCO_SPRINT, Movement.LOCO_IDLE, Movement.LOCO_AIR, Movement.LOCO_CROUCH]
	var way: Vector2 = tree.get_meta("way", Vector2.ZERO)
	var body := _host_body(anim)
	var wanted := Vector2.ZERO
	if body != null and walks and motion.length() > 0.12:
		var visual := body.get_node("Visual") as Node3D
		var local := visual.global_basis.orthonormalized().inverse() * motion
		wanted = Vector2(local.x, -local.z)
	# Positions of other players come in small jumps, so their speed is evened out more.
	var own: bool = body != null and body.velocity.length() > 0.15
	var eager := 9.0 if not own else (20.0 if wanted.length() > way.length() else 11.0)
	if wanted == Vector2.ZERO and body != null and body.has_method("is_local_owner") and (body.is_local_owner() or body.multiplayer.is_server()):
		# It stands. Legs that go on running for a moment on the spot are what makes a stop look like a slide.
		eager = 24.0
	way = way.lerp(wanted, 1.0 - exp(-eager * delta))
	if way.length() < 0.05 and wanted == Vector2.ZERO:
		way = Vector2.ZERO
	tree.set_meta("way", way)
	var speed := way.length()
	var angle := atan2(way.x, way.y) if speed > 0.05 else 0.0
	# A sideways step is short. Turning the hips lets the body run where it goes and still look at its target.
	var hip := 0.0
	if speed > 0.5:
		var side := angle if absf(angle) < 1.95 else angle - signf(angle) * PI
		hip = clampf(side, -HIP_TURN, HIP_TURN) * smoothstep(0.5, 1.5, speed)
	hip = lerp_angle(float(tree.get_meta("hip", 0.0)), hip, 1.0 - exp(-9.0 * delta))
	tree.set_meta("hip", hip)
	angle = wrapf(angle - hip, -PI, PI)
	var quick := _short_steps(tree, body, speed, delta)
	var fit := ring_fit(angle, speed / quick)
	fit.y *= quick
	var gait := float(fit.x)
	tree.set_meta("gait", gait)
	tree.set("parameters/Locomotion/Locomotion/Gait/blend_position", Vector2(sin(angle), cos(angle)) * gait)
	var phase := float(tree.get_meta("phase", 0.0))
	if locomotion == Movement.LOCO_AIR:
		# The step waits in the air, so that the jump grows out of the run and the run goes on after it.
		pass
	elif gait < 0.02 and speed < 0.1:
		phase += RING_CADENCE[0] * delta
		tree.set_meta("resting", true)
	else:
		if bool(tree.get_meta("resting", false)):
			# The first step starts with the right foot already leaving the ground.
			phase = 0.02
			tree.set_meta("resting", false)
		var rate := float(fit.y)
		var body_flags := int(body.get("motion_flags")) if body != null and body.get("motion_flags") != null else 0
		if (body_flags & Motion.WOUNDED) != 0 and gait < 2.2:
			# The bad leg carries the weight for as short a time as it can.
			rate *= 1.35 if phase < 0.5 else 0.79
		phase += rate * delta
	phase = fposmod(phase, 1.0)
	tree.set_meta("phase", phase)
	tree.set("parameters/Locomotion/Locomotion/Pace/seek_request", phase)
	var tired := float(tree.get_meta("tired", 0.0))
	var flags := int(body.get("motion_flags")) if body != null and body.get("motion_flags") != null else 0
	tired = move_toward(tired, 1.0 if (flags & Motion.TIRED) != 0 and speed < 0.3 else 0.0, delta * 1.2)
	tree.set_meta("tired", tired)
	tree.set("parameters/Locomotion/Locomotion/Gait/rest/Mix/blend_amount", tired)


## On stairs and steep ground people take shorter and quicker steps. The answer is how much quicker.
static func _short_steps(tree: AnimationTree, body: CharacterBody3D, speed: float, delta: float) -> float:
	if body == null or not Movement.weighty:
		return 1.0
	var height := body.global_position.y
	var rise := clampf((height - float(tree.get_meta("height", height))) / maxf(delta, 0.001), -12.0, 12.0)
	tree.set_meta("height", height)
	var climbing := lerpf(float(tree.get_meta("climbing", 0.0)), rise if body.is_on_floor() or absf(rise) < 12.0 else 0.0, 1.0 - exp(-4.0 * delta))
	tree.set_meta("climbing", climbing)
	return 1.0 + 0.5 * smoothstep(0.15, 0.45, absf(climbing) / maxf(speed, 1.0))


## The place between standing (0), walking (1), jogging (2) and sprinting (3), and the cycles per second, at which
## the steps of the blended clips carry the body exactly as fast as it goes.
static func ring_fit(angle: float, speed: float) -> Vector2:
	var cadence := RING_CADENCE_HUMAN if _human else RING_CADENCE
	if speed < 0.02:
		return Vector2(0.0, cadence[0])
	var strides := [0.0, _ring_stride(0, angle), _ring_stride(1, angle)]
	if absf(angle) < 0.6:
		for one: Array in (SPRINTS_HUMAN if _human else SPRINTS):
			strides.append(lerpf(one[1], strides[2], absf(angle) / 0.6))
	for index in range(1, strides.size()):
		var from := float(strides[index - 1])
		var to := float(strides[index])
		if speed <= to * cadence[index]:
			var low := 0.0
			var high := 1.0
			for i in 9:
				var middle := (low + high) * 0.5
				if lerpf(from, to, middle) * lerpf(cadence[index - 1], cadence[index], middle) < speed:
					low = middle
				else:
					high = middle
			return Vector2(index - 1 + low, lerpf(cadence[index - 1], cadence[index], low))
	var last := strides.size() - 1
	return Vector2(last, minf(speed / float(strides[last]), cadence[last] * 1.7))


static func _ring_stride(ring: int, angle: float) -> float:
	var at := fposmod(angle, TAU) / (PI * 0.25)
	var low := int(at) % 8
	var rings := RING_HUMAN if _human else RING
	return lerpf(rings[ring][low][1], rings[ring][(low + 1) % 8][1], at - floorf(at))


## Tells the layer that fits the body to the ground what the legs are doing.
static func _drive_body(anim: AnimationPlayer, tree: AnimationTree, host: CharacterBody3D, locomotion: int, action: String, motion: Vector3) -> void:
	var model := anim.get_parent() as Node3D
	var layer := model.find_child("BodyMotion", true, false)
	if layer == null:
		return
	var hip := float(tree.get_meta("hip", 0.0))
	model.rotation.y = PI - hip
	layer.hip = -hip
	var body := layer.host as Node3D
	var rides: bool = body.get("riding") != null or not str(body.get("held_by") if body.get("held_by") != null else "").is_empty()
	var state := str((tree.get("parameters/Locomotion/playback") as AnimationNodeStateMachinePlayback).get_current_node())
	layer.grounded = not rides and locomotion in [Movement.LOCO_IDLE, Movement.LOCO_WALK, Movement.LOCO_JOG, Movement.LOCO_SPRINT, Movement.LOCO_CROUCH] or (locomotion == Movement.LOCO_AIR and state == "Locomotion")
	var moves: Node = body.get_node_or_null("Motion")
	layer.climb = {}
	var rolled: float = moves.rolled() if moves != null else -1.0
	layer.tuck = smoothstep(0.14, 0.27, rolled) * (1.0 - smoothstep(0.4, 0.54, rolled))
	layer.skims = str(tree.get_meta("act_clip", "")).begins_with("Dodge_")
	if moves != null and moves.climbed() >= 0.0:
		layer.climb = moves.plan
		layer.climb_share = moves.climbed()
		layer.grounded = false
	if state == "Climb":
		var ladder := Climbing.ladder_near(body)
		var rungs := body.global_position.y - (ladder.global_position.y if ladder != null else 0.0)
		tree.set("parameters/Locomotion/Climb/Seek/seek_request", fposmod(rungs / Climbing.LADDER_CYCLE, 1.0) * clip_length(anim, CLIP_LADDER))
	layer.crouched = locomotion == Movement.LOCO_CROUCH
	layer.velocity = motion
	layer.speed = Vector2(motion.x, motion.z).length()
	layer.phase = float(tree.get_meta("phase", 0.0))
	layer.busy = state in ["Land", "CrouchEnter", "CrouchExit", "CrawlExit"] or (not action.is_empty() and not _upper_only(action, layer.speed > 0.5))
	var flags: Variant = body.get("motion_flags")
	layer.flags = int(flags) if flags != null else 0
	layer.stanced = float(tree.get_meta("stance_feet", 0.0)) * (1.0 - clampf(layer.speed, 0.0, 1.0))
	var gun := anim.get_animation(CLIP_FIREARM_IDLE) if anim.has_animation(CLIP_FIREARM_IDLE) else null
	var pose := (tree.tree_root as AnimationNodeBlendTree).get_node("StancePose") as AnimationNodeAnimation if (tree.tree_root as AnimationNodeBlendTree).has_node("StancePose") else null
	layer.aimed = smoothstep(0.0, 1.0, float(tree.get_meta("stance", 0.0))) if gun != null and pose != null and pose.animation == CLIP_FIREARM_IDLE and not layer.busy else 0.0
	if layer.aimed > 0.0 and layer.aim_hips == Quaternion.IDENTITY:
		for track in gun.get_track_count():
			if gun.track_get_type(track) == Animation.TYPE_ROTATION_3D and str(gun.track_get_path(track)).ends_with(":pelvis"):
				var skeleton := layer.get_parent() as Skeleton3D
				layer.aim_hips = skeleton.get_bone_global_rest(skeleton.find_bone("root")).basis.get_rotation_quaternion() * gun.rotation_track_interpolate(track, 0.0)


static func _has_state(tree: AnimationTree, state: String) -> bool:
	var machine := tree.tree_root as AnimationNodeBlendTree
	if machine == null:
		return false
	var locomotion := machine.get_node("Locomotion") as AnimationNodeStateMachine
	return locomotion != null and locomotion.has_node(state)


static func _drive_action(anim: AnimationPlayer, tree: AnimationTree, host: CharacterBody3D, action: String, loop_action: bool, moving: bool) -> void:
	var last := str(tree.get_meta("last_action", ""))
	# A repeated shot or swing keeps the same action name, but the host restarts its timer.
	var left := 0.0
	if host != null and host.get("_action_left") != null:
		left = float(host.get("_action_left"))
	var restarted := left > float(tree.get_meta("action_left", 0.0)) + 0.05
	tree.set_meta("action_left", left)
	tree.set_meta("last_action", action)
	if action.is_empty():
		if last == "attack":
			_fire_action(tree, "recover", false, moving)
		elif last in LOOPED_ACTIONS or last in ["interact", "craft"]:
			_end_action(tree)
		return
	if action != last or (restarted and not action in LOOPED_ACTIONS):
		_fire_action(tree, action, loop_action, moving)
	elif loop_action:
		var node := _action_node(tree, str(tree.get_meta("slot", "A")))
		if node:
			node.loop_mode = Animation.LOOP_LINEAR


static func _fire_action(tree: AnimationTree, action: String, loop_action: bool, moving: bool) -> void:
	var clip := action_clip(action)
	var player := tree.get_node_or_null(tree.anim_player) as AnimationPlayer
	if clip.is_empty() or player == null or not player.has_animation(clip):
		return
	var old := str(tree.get_meta("slot", "B"))
	var slot := "A" if old == "B" else "B"
	var node := _action_node(tree, slot)
	var shot := (tree.tree_root as AnimationNodeBlendTree).get_node("Shot" + slot) as AnimationNodeOneShot
	node.animation = clip
	node.start_offset = 0.0
	node.use_custom_timeline = true
	node.stretch_time_scale = true
	node.timeline_length = player.get_animation(clip).length / action_speed(action)
	node.loop_mode = Animation.LOOP_LINEAR if loop_action else Animation.LOOP_NONE
	shot.filter_enabled = _upper_only(action, moving)
	tree.set("parameters/Shot%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	_fade_slot(tree, old)
	tree.set_meta("slot", slot)


static func _upper_only(action: String, moving: bool) -> bool:
	return action in UPPER_ACTIONS or action.begins_with("Hit_") and not action.begins_with("Hit_Knock") or (moving and (action in UPPER_WHEN_MOVING or action.begins_with("Sword_") or action.begins_with("Punch_") or action.begins_with("Melee_")))


static func _end_action(tree: AnimationTree) -> void:
	for slot in ACTION_SLOTS:
		_fade_slot(tree, slot)


static func _fade_slot(tree: AnimationTree, slot: String) -> void:
	if bool(tree.get("parameters/Shot%s/active" % slot)):
		tree.set("parameters/Shot%s/request" % slot, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


static func _action_node(tree: AnimationTree, slot: String) -> AnimationNodeAnimation:
	var blend := tree.tree_root as AnimationNodeBlendTree
	return blend.get_node("Action" + slot) as AnimationNodeAnimation if blend else null


## Which stance goes with the thing in the hand, or nothing for things nobody fights with.
static func stance_of(held: String) -> String:
	if held.is_empty():
		return "none"
	if held in FIREARMS or Arsenal.is_gun(held):
		return "gun"
	if held in POLEARMS:
		return "Polearm"
	if held in TWO_HANDED:
		return "2H"
	return "1H" if held in BLADES or str(Arsenal.WEAPONS.get(held, Arsenal.LOOKS.get(held, {})).get("kind", "")) == "blade" else ""


## Raises the weapon while the player is ready to fight, and lowers it again.
static func _drive_stance(anim: AnimationPlayer, tree: AnimationTree, host: CharacterBody3D, locomotion: int, delta: float) -> void:
	var root := tree.tree_root as AnimationNodeBlendTree
	if host == null or not root.has_node("Stance"):
		return
	var flags: Variant = host.get("motion_flags")
	var kind := stance_of(str(host.get("held_def")) if host.get("held_def") != null else "")
	var clip := str(STANCES.get(kind, ""))
	var ready: bool = flags != null and (int(flags) & Motion.STEADY) != 0 and locomotion in [Movement.LOCO_IDLE, Movement.LOCO_WALK, Movement.LOCO_JOG, Movement.LOCO_CROUCH] and anim.has_animation(clip)
	var amount := float(tree.get_meta("stance", 0.0))
	var pose := root.get_node("StancePose") as AnimationNodeAnimation
	if ready and pose.animation != clip:
		# Another weapon: the old stance goes first.
		if amount > 0.05:
			ready = false
		else:
			pose.animation = clip
			if kind != "gun" and _has_ring(tree):
				var rest := ((root.get_node("Locomotion") as AnimationNodeStateMachine).get_node("Locomotion") as AnimationNodeBlendTree).get_node("Gait") as AnimationNodeBlendSpace2D
				var standing := rest.get_blend_point_node(0) as AnimationNodeBlendTree
				if standing != null and standing.has_node("GuardPose"):
					var node := standing.get_node("GuardPose") as AnimationNodeAnimation
					node.animation = clip
	amount = move_toward(amount, 1.0 if ready else 0.0, delta * (6.0 if ready else 2.5))
	tree.set_meta("stance", amount)
	var eased := smoothstep(0.0, 1.0, amount)
	tree.set("parameters/Stance/blend_amount", eased)
	var feet := 0.0 if pose.animation == CLIP_FIREARM_IDLE else eased
	tree.set_meta("stance_feet", feet)
	tree.set("parameters/Locomotion/Locomotion/Gait/rest/Guard/blend_amount", feet)
	var hurt := move_toward(float(tree.get_meta("hurt", 0.0)), 1.0 if flags != null and (int(flags) & Motion.WOUNDED) != 0 else 0.0, delta * 1.5)
	tree.set_meta("hurt", hurt)
	tree.set("parameters/Locomotion/Locomotion/Gait/rest/Hurt/blend_amount", hurt * (1.0 - eased))


## Closes the right hand around whatever it holds.
static func _drive_grip(tree: AnimationTree, delta: float) -> void:
	var held := str(tree.get_meta("held_id", ""))
	if not held.is_empty():
		var pose := (tree.tree_root as AnimationNodeBlendTree).get_node("GripPose") as AnimationNodeAnimation
		var clip := CLIP_GRIP_GUN if held in FIREARMS or Arsenal.is_gun(held) else CLIP_GRIP_TOOL
		if pose.animation != clip:
			pose.animation = clip
	var amount := move_toward(float(tree.get_meta("grip", 0.0)), 0.0 if held.is_empty() else 1.0, GRIP_RATE * delta)
	tree.set_meta("grip", amount)
	tree.set("parameters/Grip/blend_amount", amount)


static func _step_seconds(node: Node) -> float:
	if not node.is_inside_tree():
		return 0.0
	return node.get_physics_process_delta_time() if Engine.is_in_physics_frame() else node.get_process_delta_time()


## Ground velocity. Remote characters have no velocity here, so theirs comes from how far they moved.
static func _planar_motion(body: CharacterBody3D, tree: AnimationTree, delta: float) -> Vector3:
	if body == null or not body.is_inside_tree():
		return Vector3.ZERO
	var last: Vector3 = tree.get_meta("last_pos", body.global_position)
	tree.set_meta("last_pos", body.global_position)
	var motion := body.velocity
	motion.y = 0.0
	if motion.length() < 0.15 and delta > 0.0:
		motion = (body.global_position - last) / delta
		motion.y = 0.0
	# A teleport is not running.
	return motion if motion.length() < 20.0 else Vector3.ZERO


static func _gait_speed(locomotion: int, speed: float) -> float:
	if not locomotion in [Movement.LOCO_WALK, Movement.LOCO_JOG, Movement.LOCO_SPRINT]:
		return 0.0
	if speed >= 0.2:
		return speed
	match locomotion:
		Movement.LOCO_WALK:
			return Movement.WALK_SPEED
		Movement.LOCO_JOG:
			return Movement.JOG_SPEED
	return Movement.SPRINT_SPEED


## Turns a ground speed into a position between the idle, walk, jog and sprint clips.
static func _gait_for_speed(speed: float) -> float:
	for index in range(1, GAIT_SPEED.size()):
		if speed <= GAIT_SPEED[index]:
			return float(index) - 1.0 + (speed - GAIT_SPEED[index - 1]) / (GAIT_SPEED[index] - GAIT_SPEED[index - 1])
	return float(GAIT_SPEED.size() - 1)


static func _sample(values: Array, at: float) -> float:
	var low := clampi(int(at), 0, values.size() - 1)
	var high := mini(low + 1, values.size() - 1)
	return lerpf(values[low], values[high], at - float(low))


static func _stance_direction(anim: AnimationPlayer, motion: Vector3) -> Vector2:
	var body := _host_body(anim)
	if body == null or motion.length() < 0.15:
		return Vector2.ZERO
	var visual := body.get_node_or_null("Visual") as Node3D
	var basis := visual.global_transform.basis if visual else body.global_transform.basis
	var local := basis.inverse() * motion.normalized()
	return Vector2(clampf(local.x, -1.0, 1.0), clampf(-local.z, -1.0, 1.0))


static func _host_body(anim: AnimationPlayer) -> CharacterBody3D:
	var node: Node = anim
	while node:
		if node is CharacterBody3D:
			return node as CharacterBody3D
		node = node.get_parent()
	return null


static func _host_dead(host: CharacterBody3D) -> bool:
	if host == null:
		return false
	if host.has_method("is_alive"):
		return not host.is_alive()
	var health = host.get("health")
	if health != null and health.get("alive") != null:
		return not bool(health.alive)
	return false


static func _holding_firearm(anim: AnimationPlayer) -> bool:
	var host := _host_body(anim)
	if host == null:
		return false
	var held := str(host.get("held_def"))
	return held in FIREARMS or Arsenal.is_gun(held)


static func _find_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_player(child)
		if found:
			return found
	return null


static func _hold_points(hold: Node3D) -> PackedVector3Array:
	var points := PackedVector3Array()
	var meshes: Array[Node] = hold.find_children("*", "MeshInstance3D", true, false)
	if hold is MeshInstance3D:
		meshes.append(hold)
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var node: Node = mesh
		while node != null and node != hold:
			if node is Node3D:
				xf = (node as Node3D).transform * xf
			node = node.get_parent()
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for vertex in verts:
				points.append(xf * vertex)
	return points


static func _gun_ends(points: PackedVector3Array, lo: Vector3, hi: Vector3, axis: int, length: float) -> Dictionary:
	var low_max := -INF
	var high_max := -INF
	var low_min := INF
	var high_min := INF
	for point in points:
		if point[axis] <= lo[axis] + length * 0.28:
			low_max = maxf(low_max, point.y)
			low_min = minf(low_min, point.y)
		elif point[axis] >= hi[axis] - length * 0.28:
			high_max = maxf(high_max, point.y)
			high_min = minf(high_min, point.y)
	# These models carry one raised sight above the muzzle. The slanted handle is at the other end.
	var muzzle_at_high := high_max >= low_max
	if absf(high_max - low_max) < 0.004:
		muzzle_at_high = (high_max - high_min) <= (low_max - low_min)
	var rear_lo := lo[axis] if muzzle_at_high else hi[axis] - length * 0.42
	var rear_hi := lo[axis] + length * 0.42 if muzzle_at_high else hi[axis]
	var handle := Vector3.ZERO
	var count := 0
	var handle_top := lo.y + (hi.y - lo.y) * 0.58
	for point in points:
		if point[axis] < rear_lo or point[axis] > rear_hi:
			continue
		if point.y > handle_top:
			continue
		handle += point
		count += 1
	if count == 0:
		handle = (lo + hi) * 0.5
		handle[axis] = (rear_lo + rear_hi) * 0.5
	else:
		handle /= float(count)
	var tip := handle
	tip[axis] = hi[axis] if muzzle_at_high else lo[axis]
	tip.y = lo.y + (hi.y - lo.y) * 0.62
	return {"grip": handle, "tip": tip, "length": length}


static func _gun_handle(points: PackedVector3Array, grip_info: Dictionary) -> Dictionary:
	return grip_info


static func _grip_info(points: PackedVector3Array, gun: bool, prefer_thick_grip: bool = false, prefer_thin_grip: bool = false) -> Dictionary:
	var lo := points[0]
	var hi := points[0]
	for point in points:
		lo = lo.min(point)
		hi = hi.max(point)
	var size := hi - lo
	var axis := 0
	if size.y >= size.x and size.y >= size.z:
		axis = 1
	elif size.z >= size.x and size.z >= size.y:
		axis = 2
	var length := size[axis]
	if gun:
		return _gun_ends(points, lo, hi, axis, length)
	var grip_edge := lo[axis]
	var tip_edge := hi[axis]
	if prefer_thick_grip and _end_thickness(points, axis, hi[axis], length, 0.08) > _end_thickness(points, axis, lo[axis], length, 0.08):
		grip_edge = hi[axis]
		tip_edge = lo[axis]
	elif prefer_thin_grip and _end_thickness(points, axis, hi[axis], length, 0.12) < _end_thickness(points, axis, lo[axis], length, 0.12):
		grip_edge = hi[axis]
		tip_edge = lo[axis]
	var grip := Vector3.ZERO
	var count := 0
	for point in points:
		if absf(point[axis] - grip_edge) <= length * 0.2:
			grip += point
			count += 1
	if count == 0:
		grip = (lo + hi) * 0.5
	else:
		grip /= float(count)
	var tip := grip
	tip[axis] = tip_edge
	return {"grip": grip, "tip": tip, "length": length}


static func _end_thickness(points: PackedVector3Array, axis: int, edge: float, length: float, window: float = 0.2) -> float:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var found := false
	for point in points:
		if absf(point[axis] - edge) > length * window:
			continue
		lo = lo.min(point)
		hi = hi.max(point)
		found = true
	if not found:
		return 0.0
	var size := hi - lo
	size[axis] = 0.0
	return size.length()


## Puts the posed soles on the host origin plane at once. After that, play_locomotion keeps them there.
## Does not change CharacterBody collision. Returns the applied local Visual.y.
static func align_soles(host: Node3D) -> float:
	if unseen:
		return 0.0
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return 0.0
	var tree := visual.find_child("LocomotionTree", true, false) as AnimationTree
	if tree == null or tree.has_meta("lows") or not tree.is_inside_tree():
		return visual.position.y
	tree.advance(0.0)
	var low := _lowest_point(visual, SOLE_BONES)
	if is_finite(low):
		tree.set_meta("lows", [])
		visual.position.y = SOLE_CLEARANCE - low
	return visual.position.y


## Clips and bodies hold the feet at different heights. The lowest point of the last step is the ground contact,
## so the airborne part of a stride does not pull the character down.
static func _rest_soles(tree: AnimationTree, host: CharacterBody3D, locomotion: int, speed: float, delta: float) -> void:
	if unseen or host == null or delta <= 0.0 or locomotion in [Movement.LOCO_AIR, Movement.LOCO_CLIMB, Movement.LOCO_SEAT, Movement.LOCO_SWIM]:
		tree.set_meta("settling", FADE + 0.1)
		return
	if not tree.has_meta("lows"):
		align_soles(host)
		return
	# Legs that hang from an edge say nothing about the ground.
	var moves := host.get_node_or_null("Motion")
	if moves != null and moves.climbed() >= 0.0:
		(tree.get_meta("lows") as Array).clear()
		return
	var visual := host.get_node("Visual") as Node3D
	var low := _lowest_point(visual, SOLE_BONES + BODY_BONES if locomotion == Movement.LOCO_PRONE else SOLE_BONES)
	var step := 0.1
	if speed > 0.3:
		step = 0.8 if locomotion in [Movement.LOCO_CROUCH, Movement.LOCO_PRONE] else 0.55 / _sample(GAIT_CADENCE, float(tree.get_meta("gait", 0.0)))
	var lows: Array = tree.get_meta("lows")
	if moves != null and moves.rolled() >= 0.0:
		# In a roll whatever is lowest lies on the ground: hands, shoulders, back, feet. The steps after it start afresh.
		lows.clear()
		low = clampf(_lowest_point(visual, SOLE_BONES + BODY_BONES + ROLL_BONES) - 0.012, -0.35, SOLE_CLEARANCE)
	var rate := BLEND_RATE
	if moves != null and moves.rolled() < 0.0 and _whole_body(tree):
		# Only a gait needs to know the last step. In a blow, a side step or a landing each moment stands for itself, and
		# somebody who jumps in it is not drawn down to the ground.
		lows.clear()
		low = clampf(low, -0.35, LEAP_DROP)
		rate = 30.0 if low < SOLE_CLEARANCE - visual.position.y else 18.0
	elif float(tree.get_meta("settling", 0.0)) > 0.0 and moves != null and moves.rolled() < 0.0:
		# Feet that still hang from the jump point downwards. The knees take that up, not the whole body.
		tree.set_meta("settling", float(tree.get_meta("settling")) - delta)
		lows.clear()
		low = clampf(low, -0.04, LEAP_DROP)
	lows.push_front(low)
	lows.resize(mini(lows.size(), maxi(1, ceili(step / delta))))
	visual.position.y = lerpf(visual.position.y, SOLE_CLEARANCE - float(lows.min()), 1.0 - exp(-rate * delta))


## Whether a movement of its own, not a gait, has the legs at the moment.
static func _whole_body(tree: AnimationTree) -> bool:
	for slot in ACTION_SLOTS:
		if bool(tree.get("parameters/Shot%s/active" % slot)) and not ((tree.tree_root as AnimationNodeBlendTree).get_node("Shot" + slot) as AnimationNodeOneShot).filter_enabled:
			return true
	return false


static func mesh_min_y(host: Node3D) -> float:
	var visual := host.get_node_or_null("Visual") as Node3D
	return visual.global_position.y + _lowest_point(visual, SOLE_BONES + BODY_BONES) if visual else INF


## Lowest posed skin point of the given bones, relative to Visual.
static func _lowest_point(visual: Node3D, bones: Array) -> float:
	var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		return INF
	var points := _skin_points(visual.get_node("Model"), skeleton)
	var to_visual := visual.global_transform.affine_inverse() * skeleton.global_transform
	var low := INF
	for bone: String in bones:
		if points.has(bone):
			var pose := to_visual * skeleton.get_bone_global_pose(skeleton.find_bone(bone))
			for point: Vector3 in points[bone]:
				low = minf(low, (pose * point).y)
	return low


static var _skin_cache := {}


## The outermost skin points of each bone, in bone space. Read from the mesh once per body.
static func _skin_points(model: Node, skeleton: Skeleton3D) -> Dictionary:
	var key := str(model.get_meta("model_id", ""))
	if _skin_cache.has(key):
		return _skin_cache[key]
	var best := {}
	for inst: MeshInstance3D in _mesh_instances(model):
		if inst.mesh == null or inst.skin == null or str(inst.name).begins_with("Gear"):
			continue
		var names: Array[String] = []
		for bind in inst.skin.get_bind_count():
			var index := inst.skin.get_bind_bone(bind)
			names.append(skeleton.get_bone_name(index) if index >= 0 else str(inst.skin.get_bind_name(bind)))
		for surface in inst.mesh.get_surface_count():
			var arrays := inst.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var influences := int(arrays[Mesh.ARRAY_BONES].size() / float(vertices.size()))
			for i in vertices.size():
				var top := i * influences
				for k in range(top, top + influences):
					if arrays[Mesh.ARRAY_WEIGHTS][k] > arrays[Mesh.ARRAY_WEIGHTS][top]:
						top = k
				var bind: int = arrays[Mesh.ARRAY_BONES][top]
				var bone := names[bind]
				var sole := bone in SOLE_BONES
				if not sole and not bone in BODY_BONES and not bone in ROLL_BONES:
					continue
				var point: Vector3 = inst.skin.get_bind_pose(bind) * vertices[i]
				for x in [-1, 0, 1]:
					for z in [-1, 0, 1]:
						var reach := vertices[i].dot(Vector3(x * 0.5, -1.0 if sole else 0.0, z))
						var id := [bone, x, z]
						if not best.has(id) or reach > best[id][0]:
							best[id] = [reach, point]
	var out := {}
	for id in best:
		out.get_or_add(id[0], []).append(best[id][1])
	_skin_cache[key] = out
	return out


static func _mesh_instances(node: Node) -> Array:
	var out: Array = []
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		out.append_array(_mesh_instances(child))
	return out
