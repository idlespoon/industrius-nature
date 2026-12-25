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
	"npc.idle": {"source": UAL2, "clip": "Zombie_Idle", "loop": true, "use": "scavenger idle"},
	"npc.patrol": {"source": UAL2, "clip": "Zombie_Walk_Fwd", "loop": true, "use": "scavenger patrol"},
	"npc.chase": {"source": UAL2, "clip": "Zombie_Run_Fwd", "loop": true, "use": "scavenger chase"},
	"npc.attack": {"source": UAL2, "clip": "Zombie_Scratch", "loop": false, "use": "scavenger attack"},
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
