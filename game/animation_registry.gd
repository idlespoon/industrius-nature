extends RefCounted

## Stable gameplay animation identifiers mapped to real imported clips.
## Source provenance is preserved. Missing names are not invented.

const UAL1 := "ual1"
const UAL2 := "ual2"

const PATHS := {
	UAL1: "res://assets/quaternius_runtime/ual1/UAL1.glb",
	UAL2: "res://assets/quaternius_runtime/ual2/UAL2.glb",
}

## Each entry: source library, clip name, looping, gameplay use.
const ENTRIES := {
	"locomotion.idle": {"source": UAL1, "clip": "Idle", "loop": true, "use": "standing idle"},
	"locomotion.walk": {"source": UAL1, "clip": "Walk", "loop": true, "use": "walking"},
	"locomotion.jog": {"source": UAL1, "clip": "Jog_Fwd", "loop": true, "use": "jogging"},
	"locomotion.sprint": {"source": UAL1, "clip": "Sprint", "loop": true, "use": "sprinting"},
	"locomotion.walk_forward": {"source": UAL2, "clip": "Walk_Fwd", "loop": true, "use": "walk forward"},
	"locomotion.walk_forward_right": {"source": UAL2, "clip": "Walk_Fwd_R", "loop": true, "use": "walk forward right"},
	"locomotion.walk_right": {"source": UAL2, "clip": "Walk_R", "loop": true, "use": "walk right"},
	"locomotion.walk_back_right": {"source": UAL2, "clip": "Walk_Bwd_R", "loop": true, "use": "walk back right"},
	"locomotion.walk_back": {"source": UAL2, "clip": "Walk_Bwd", "loop": true, "use": "walk back"},
	"locomotion.walk_back_left": {"source": UAL2, "clip": "Walk_Bwd_L", "loop": true, "use": "walk back left"},
	"locomotion.walk_left": {"source": UAL2, "clip": "Walk_L", "loop": true, "use": "walk left"},
	"locomotion.walk_forward_left": {"source": UAL2, "clip": "Walk_Fwd_L", "loop": true, "use": "walk forward left"},
	"locomotion.jog_forward_right": {"source": UAL1, "clip": "Jog_Fwd_R", "loop": true, "use": "jog forward right"},
	"locomotion.jog_right": {"source": UAL1, "clip": "Jog_Right", "loop": true, "use": "jog right"},
	"locomotion.jog_back_right": {"source": UAL1, "clip": "Jog_Bwd_R", "loop": true, "use": "jog back right"},
	"locomotion.jog_back": {"source": UAL1, "clip": "Jog_Bwd", "loop": true, "use": "jog back"},
	"locomotion.jog_back_left": {"source": UAL1, "clip": "Jog_Bwd_L", "loop": true, "use": "jog back left"},
	"locomotion.jog_left": {"source": UAL1, "clip": "Jog_Left", "loop": true, "use": "jog left"},
	"locomotion.jog_forward_left": {"source": UAL1, "clip": "Jog_Fwd_L", "loop": true, "use": "jog forward left"},
	"locomotion.idle_tired": {"source": UAL1, "clip": "Idle_Tired", "loop": true, "use": "idle tired"},
	"locomotion.jump_start": {"source": UAL1, "clip": "Jump_Start", "loop": false, "use": "jump takeoff"},
	"locomotion.jump": {"source": UAL1, "clip": "Jump", "loop": true, "use": "airborne loop"},
	"locomotion.land": {"source": UAL1, "clip": "Jump_Land", "loop": false, "use": "landing"},
	"stance.crouch_enter": {"source": UAL1, "clip": "Crouch_Enter", "loop": false, "use": "stand to crouch"},
	"stance.crouch_idle": {"source": UAL1, "clip": "Crouch_Idle", "loop": true, "use": "crouch idle"},
	"stance.crouch_walk": {"source": UAL1, "clip": "Crouch_Fwd", "loop": true, "use": "crouch movement"},
	"stance.crouch_back": {"source": UAL1, "clip": "Crouch_Bwd", "loop": true, "use": "crouch backward"},
	"stance.crouch_left": {"source": UAL1, "clip": "Crouch_Left", "loop": true, "use": "crouch left"},
	"stance.crouch_right": {"source": UAL1, "clip": "Crouch_Right", "loop": true, "use": "crouch right"},
	"stance.crouch_exit": {"source": UAL1, "clip": "Crouch_Exit", "loop": false, "use": "crouch to stand"},
	"stance.prone_enter": {"source": UAL1, "clip": "Crawl_Enter", "loop": false, "use": "stand to prone"},
	"stance.prone_idle": {"source": UAL1, "clip": "Crawl_Idle", "loop": true, "use": "prone idle"},
	"stance.prone_crawl": {"source": UAL1, "clip": "Crawl_Fwd", "loop": true, "use": "crawling"},
	"stance.prone_back": {"source": UAL1, "clip": "Crawl_Bwd", "loop": true, "use": "crawl backward"},
	"stance.prone_left": {"source": UAL1, "clip": "Crawl_Left", "loop": true, "use": "crawl left"},
	"stance.prone_right": {"source": UAL1, "clip": "Crawl_Right", "loop": true, "use": "crawl right"},
	"stance.prone_exit": {"source": UAL1, "clip": "Crawl_Exit", "loop": false, "use": "prone to stand"},
	"traversal.climb_enter": {"source": UAL1, "clip": "Climb_Enter", "loop": false, "use": "climb entry"},
	"traversal.climb": {"source": UAL1, "clip": "Climb_Up", "loop": true, "use": "climbing loop"},
	"traversal.climb_idle": {"source": UAL1, "clip": "Climb_Idle", "loop": true, "use": "climb hold"},
	"traversal.climb_exit": {"source": UAL1, "clip": "Climb_Exit", "loop": false, "use": "climb exit"},
	"traversal.ledge": {"source": UAL1, "clip": "ClimbLedge", "loop": false, "use": "ledge completion"},
	"vehicle.drive": {"source": UAL1, "clip": "Driving", "loop": true, "use": "seated at the controls"},
	"locomotion.swim": {"source": UAL1, "clip": "Swim_Fwd", "loop": true, "use": "swimming"},
	"locomotion.swim_idle": {"source": UAL1, "clip": "Swim_Idle", "loop": true, "use": "treading water"},
	"combat.melee": {"source": UAL2, "clip": "Sword_Regular_A", "loop": false, "use": "blade attack"},
	"combat.melee_recover": {"source": UAL2, "clip": "Sword_Regular_A_Rec", "loop": false, "use": "blade recovery"},
	"combat.unarmed": {"source": UAL1, "clip": "Punch_Jab", "loop": false, "use": "unarmed attack"},
	"combat.firearm_idle": {"source": UAL1, "clip": "Pistol_Idle", "loop": true, "use": "firearm idle"},
	"combat.firearm_aim": {"source": UAL1, "clip": "Pistol_Aim_Neutral", "loop": false, "use": "firearm aim pose"},
	"combat.firearm_fire": {"source": UAL1, "clip": "Pistol_Shoot", "loop": false, "use": "firearm firing"},
	"combat.reload": {"source": UAL1, "clip": "Pistol_Reload", "loop": false, "use": "reloading"},
	"combat.hit": {"source": UAL1, "clip": "Hit_Chest", "loop": false, "use": "damage reaction"},
	"combat.death": {"source": UAL1, "clip": "Death01", "loop": false, "use": "death"},
	"interaction.gather": {"source": UAL2, "clip": "Farm_Harvest", "loop": false, "use": "gathering"},
	"interaction.mine": {"source": UAL2, "clip": "Mining", "loop": false, "use": "mining"},
	"interaction.chop": {"source": UAL2, "clip": "TreeChopping", "loop": false, "use": "chopping"},
	"interaction.craft": {"source": UAL1, "clip": "Fixing_Kneeling", "loop": false, "use": "crafting"},
	"interaction.object": {"source": UAL1, "clip": "Interact", "loop": false, "use": "object interaction"},
	"combat.melee_b": {"source": UAL2, "clip": "Sword_Regular_B", "loop": false, "use": "second blade attack"},
	"combat.melee_c": {"source": UAL2, "clip": "Sword_Regular_C", "loop": false, "use": "third blade attack"},
	"combat.throw": {"source": UAL2, "clip": "OverhandThrow", "loop": false, "use": "grenades and blade throw"},
	"combat.slam": {"source": UAL2, "clip": "Sword_GroundPound", "loop": false, "use": "ground slam"},
	"combat.dash": {"source": UAL2, "clip": "Sword_Dash", "loop": false, "use": "dash powers"},
	"combat.leap": {"source": UAL2, "clip": "NinjaJump_Start", "loop": false, "use": "leap powers"},
	"combat.power_push": {"source": UAL1, "clip": "Spell_Double_Shoot", "loop": false, "use": "push and pull powers"},
	"combat.power_cast": {"source": UAL1, "clip": "Spell_Simple_Shoot", "loop": false, "use": "one-handed powers"},
	"clip.sword_light_a": {"source": UAL2, "clip": "Sword_Light_A", "loop": false, "use": "fighting and climbing"},
	"clip.sword_light_a_rec": {"source": UAL2, "clip": "Sword_Light_A_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_light_b": {"source": UAL2, "clip": "Sword_Light_B", "loop": false, "use": "fighting and climbing"},
	"clip.sword_light_b_rec": {"source": UAL2, "clip": "Sword_Light_B_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_light_c": {"source": UAL2, "clip": "Sword_Light_C", "loop": false, "use": "fighting and climbing"},
	"clip.sword_light_c_rec": {"source": UAL2, "clip": "Sword_Light_C_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_light_d": {"source": UAL2, "clip": "Sword_Light_D", "loop": false, "use": "fighting and climbing"},
	"clip.sword_regular_b_rec": {"source": UAL2, "clip": "Sword_Regular_B_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_heavy_a": {"source": UAL2, "clip": "Sword_Heavy_A", "loop": false, "use": "fighting and climbing"},
	"clip.sword_heavy_a_rec": {"source": UAL2, "clip": "Sword_Heavy_A_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_heavy_b": {"source": UAL2, "clip": "Sword_Heavy_B", "loop": false, "use": "fighting and climbing"},
	"clip.sword_heavy_b_rec": {"source": UAL2, "clip": "Sword_Heavy_B_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_heavy_c": {"source": UAL2, "clip": "Sword_Heavy_C", "loop": false, "use": "fighting and climbing"},
	"clip.sword_heavy_c_rec": {"source": UAL2, "clip": "Sword_Heavy_C_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_heavy_d": {"source": UAL2, "clip": "Sword_Heavy_D", "loop": false, "use": "fighting and climbing"},
	"clip.sword_uppercut": {"source": UAL2, "clip": "Sword_UpperCut", "loop": false, "use": "fighting and climbing"},
	"clip.sword_block": {"source": UAL2, "clip": "Sword_Block", "loop": false, "use": "fighting and climbing"},
	"clip.sword_aerial_a": {"source": UAL2, "clip": "Sword_Aerial_A", "loop": false, "use": "fighting and climbing"},
	"clip.sword_aerial_a_rec": {"source": UAL2, "clip": "Sword_Aerial_A_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.sword_aerial_b": {"source": UAL2, "clip": "Sword_Aerial_B", "loop": false, "use": "fighting and climbing"},
	"clip.idle_shield_break": {"source": UAL2, "clip": "Idle_Shield_Break", "loop": false, "use": "fighting and climbing"},
	"clip.shield_dash": {"source": UAL2, "clip": "Shield_Dash", "loop": false, "use": "fighting and climbing"},
	"clip.shield_oneshot": {"source": UAL2, "clip": "Shield_OneShot", "loop": false, "use": "fighting and climbing"},
	"clip.hit_knockback": {"source": UAL2, "clip": "Hit_Knockback", "loop": false, "use": "fighting and climbing"},
	"clip.kipup": {"source": UAL2, "clip": "KipUp", "loop": false, "use": "fighting and climbing"},
	"clip.laytoidle": {"source": UAL2, "clip": "LayToIdle", "loop": false, "use": "fighting and climbing"},
	"clip.slide_start": {"source": UAL2, "clip": "Slide_Start", "loop": false, "use": "fighting and climbing"},
	"clip.slide_exit": {"source": UAL2, "clip": "Slide_Exit", "loop": false, "use": "fighting and climbing"},
	"clip.safetyvault": {"source": UAL2, "clip": "SafetyVault", "loop": false, "use": "fighting and climbing"},
	"clip.stepup": {"source": UAL2, "clip": "StepUp", "loop": false, "use": "fighting and climbing"},
	"clip.climbup_1m": {"source": UAL2, "clip": "ClimbUp_1m", "loop": false, "use": "fighting and climbing"},
	"clip.climbup_2m": {"source": UAL2, "clip": "ClimbUp_2m", "loop": false, "use": "fighting and climbing"},
	"clip.getoffwall_2m": {"source": UAL2, "clip": "GetOffWall_2m", "loop": false, "use": "fighting and climbing"},
	"clip.melee_hook": {"source": UAL2, "clip": "Melee_Hook", "loop": false, "use": "fighting and climbing"},
	"clip.melee_hook_rec": {"source": UAL2, "clip": "Melee_Hook_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.melee_knee": {"source": UAL2, "clip": "Melee_Knee", "loop": false, "use": "fighting and climbing"},
	"clip.melee_knee_rec": {"source": UAL2, "clip": "Melee_Knee_Rec", "loop": false, "use": "fighting and climbing"},
	"clip.melee_uppercut": {"source": UAL2, "clip": "Melee_Uppercut", "loop": false, "use": "fighting and climbing"},
	"clip.hit_head": {"source": UAL1, "clip": "Hit_Head", "loop": false, "use": "fighting and climbing"},
	"clip.hit_stomach": {"source": UAL1, "clip": "Hit_Stomach", "loop": false, "use": "fighting and climbing"},
	"clip.hit_shoulder_l": {"source": UAL1, "clip": "Hit_Shoulder_L", "loop": false, "use": "fighting and climbing"},
	"clip.hit_shoulder_r": {"source": UAL1, "clip": "Hit_Shoulder_R", "loop": false, "use": "fighting and climbing"},
	"clip.roll": {"source": UAL1, "clip": "Roll", "loop": false, "use": "fighting and climbing"},
	"clip.dodge_left": {"source": UAL1, "clip": "Dodge_Left", "loop": false, "use": "fighting and climbing"},
	"clip.dodge_right": {"source": UAL1, "clip": "Dodge_Right", "loop": false, "use": "fighting and climbing"},
	"clip.punch_cross": {"source": UAL1, "clip": "Punch_Cross", "loop": false, "use": "fighting and climbing"},
	"clip.kick": {"source": UAL1, "clip": "Kick", "loop": false, "use": "fighting and climbing"},
	"clip.climbledge": {"source": UAL1, "clip": "ClimbLedge", "loop": false, "use": "fighting and climbing"},
	"clip.sword_idle": {"source": UAL1, "clip": "Sword_Idle", "loop": true, "use": "stances and climbing"},
	"clip.idle_shield": {"source": UAL2, "clip": "Idle_Shield", "loop": true, "use": "stances and climbing"},
	"clip.slide": {"source": UAL2, "clip": "Slide", "loop": true, "use": "stances and climbing"},
	"clip.climb_idle": {"source": UAL1, "clip": "Climb_Idle", "loop": true, "use": "stances and climbing"},
	"clip.climb_down": {"source": UAL1, "clip": "Climb_Down", "loop": true, "use": "stances and climbing"},
	"clip.climb_left": {"source": UAL1, "clip": "Climb_Left", "loop": true, "use": "stances and climbing"},
	"clip.climb_right": {"source": UAL1, "clip": "Climb_Right", "loop": true, "use": "stances and climbing"},
	"npc.idle": {"source": UAL2, "clip": "Zombie_Idle", "loop": true, "use": "scavenger idle"},
	"npc.patrol": {"source": UAL2, "clip": "Zombie_Walk_Fwd", "loop": true, "use": "scavenger patrol"},
	"npc.chase": {"source": UAL2, "clip": "Zombie_Run_Fwd", "loop": true, "use": "scavenger chase"},
	"npc.attack": {"source": UAL2, "clip": "Zombie_Scratch", "loop": false, "use": "scavenger attack"},
}

## Clips made by tools/moves/bake.gd from packs that may not be published, and whether they repeat. A copy of the game
## without them shows the clips above instead.
const MOVES_AT := "res://assets/scifi_runtime/moves/%s.res"
const MOVES := {
	"Roll01": false,
	"Jump01_Begin": false,
	"Idle01": true, "Walk01_Forward": true, "Walk01_Backward": true, "Run01_Forward": true, "Run01_Backward": true, "Sprint01_Forward": true,
	"StrafeWalk01_ForwardRight": true, "StrafeWalk01_Right": true, "StrafeWalk01_BackwardRight": true, "StrafeWalk01_BackwardLeft": true, "StrafeWalk01_Left": true, "StrafeWalk01_ForwardLeft": true,
	"StrafeRun01_ForwardRight": true, "StrafeRun01_Right": true, "StrafeRun01_BackwardRight": true, "StrafeRun01_BackwardLeft": true, "StrafeRun01_Left": true, "StrafeRun01_ForwardLeft": true,
	"CombatIdle01": true, "CombatIdle1H01": true, "CombatIdle2H01": true, "CombatIdlePolearm01": true, "IdleWounded01": true,
	"Dodge01": false, "Stun01": true, "Knockdown01_Fall": false, "Knockdown01_Ground": true, "Knockdown01_StandUp": false,
	"CombatDamage01": false, "CombatDamage02": false,
	"Attack1H01_R": false, "Attack1H02_R": false, "Attack1H03_R": false, "Attack1H04_R": false, "Attack1H05_R": false,
	"Attack2H01": false, "Attack2H02": false, "Attack2H03": false, "Attack2H04": false,
	"AttackPolearm01": false, "AttackPolearm02": false, "AttackPolearm03": false, "AttackPolearm04": false,
	"AttackPunch01_L": false, "AttackPunch01_R": false, "AttackPunch02_L": false, "AttackPunch02_R": false, "AttackKick01_R": false, "AttackKick02_R": false,
	"Parry1H01_R_Loop": true, "Parry1H01_R_Hit": false, "Parry2H01_Loop": true, "Parry2H01_Hit": false, "ParryPolearm01_Loop": true, "ParryPolearm01_Hit": false,
	"ClimbLadder01_90_EnterBottom_L": false, "ClimbLadder01_90_EnterTop_L": false, "ClimbLadder01_90_ExitBottom_L": false, "ClimbLadder01_90_ExitTop_L": false,
	"ClimbLadder01_90_Idle_L": true, "ClimbLadder01_90_Idle_R": true, "ClimbLadder01_90_MoveUp_L": false, "ClimbLadder01_90_MoveUp_R": false, "ClimbLadder01_90_MoveDown_L": false, "ClimbLadder01_90_MoveDown_R": false,
}

## Requested states with no matching clip in either installed library.
const MISSING := [
	"Hang",
]


static func ids() -> Array[String]:
	var out: Array[String] = []
	for key in ENTRIES.keys():
		out.append(str(key))
	out.sort()
	return out


static func has_id(anim_id: String) -> bool:
	return ENTRIES.has(anim_id)


static var _clips := {}


static func has_clip(clip: String) -> bool:
	if MOVES.has(clip):
		return true
	if _clips.is_empty():
		for key: String in ENTRIES:
			_clips[ENTRIES[key].clip] = true
	return _clips.has(clip)


static func entry(anim_id: String) -> Dictionary:
	return ENTRIES.get(anim_id, {})


static func clip_name(anim_id: String) -> String:
	return str(entry(anim_id).get("clip", ""))


static func source_id(anim_id: String) -> String:
	return str(entry(anim_id).get("source", ""))


static func source_path(anim_id: String) -> String:
	return str(PATHS.get(source_id(anim_id), ""))


static func should_loop(anim_id: String) -> bool:
	return bool(entry(anim_id).get("loop", false))


static func clips_for_source(source: String) -> PackedStringArray:
	var clips := PackedStringArray()
	for anim_id in ENTRIES.keys():
		var item: Dictionary = ENTRIES[anim_id]
		if str(item.source) != source:
			continue
		var clip := str(item.clip)
		if not clips.has(clip):
			clips.append(clip)
	return clips


static func active_clip_names() -> PackedStringArray:
	var clips := PackedStringArray()
	for anim_id in ENTRIES.keys():
		var clip := str(ENTRIES[anim_id].clip)
		if not clips.has(clip):
			clips.append(clip)
	return clips


static func missing_clips() -> PackedStringArray:
	return PackedStringArray(MISSING)
