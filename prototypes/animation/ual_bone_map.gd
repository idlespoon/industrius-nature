extends RefCounted

## Explicit Quaternius UAL DEF-* map onto the Kenney medium deform skeleton.
## Kenney control and IK bones stay unmapped and remain at rest.

const UAL_TO_KENNEY := {
	"DEF-hips": "Hips",
	"DEF-spine.001": "Spine",
	"DEF-spine.002": "Chest",
	"DEF-spine.003": "UpperChest",
	"DEF-neck": "Neck",
	"DEF-head": "Head",
	"DEF-shoulder.L": "LeftShoulder",
	"DEF-upper_arm.L": "LeftArm",
	"DEF-forearm.L": "LeftForeArm",
	"DEF-hand.L": "LeftHand",
	"DEF-f_index.01.L": "LeftHandIndex1",
	"DEF-f_index.02.L": "LeftHandIndex2",
	"DEF-f_index.03.L": "LeftHandIndex3",
	"DEF-thumb.01.L": "LeftHandThumb1",
	"DEF-thumb.02.L": "LeftHandThumb2",
	"DEF-shoulder.R": "RightShoulder",
	"DEF-upper_arm.R": "RightArm",
	"DEF-forearm.R": "RightForeArm",
	"DEF-hand.R": "RightHand",
	"DEF-f_index.01.R": "RightHandIndex1",
	"DEF-f_index.02.R": "RightHandIndex2",
	"DEF-f_index.03.R": "RightHandIndex3",
	"DEF-thumb.01.R": "RightHandThumb1",
	"DEF-thumb.02.R": "RightHandThumb2",
	"DEF-thigh.L": "LeftUpLeg",
	"DEF-shin.L": "LeftLeg",
	"DEF-foot.L": "LeftFoot",
	"DEF-toe.L": "LeftToes",
	"DEF-thigh.R": "RightUpLeg",
	"DEF-shin.R": "RightLeg",
	"DEF-foot.R": "RightFoot",
	"DEF-toe.R": "RightToes",
}

const PROTOTYPE_CLIPS := {
	"idle": "Idle",
	"walk": "Walk",
	"jog": "Jog_Fwd",
	"sprint": "Sprint",
	"jump": "Jump",
	"jump_start": "Jump_Start",
	"jump_land": "Jump_Land",
	"crouch_idle": "Crouch_Idle",
	"crouch_fwd": "Crouch_Fwd",
}

const REQUIRED_UAL := ["Idle", "Walk", "Jog_Fwd", "Sprint", "Jump", "Crouch_Idle", "Crouch_Fwd"]
const MISSING_SEARCH := ["prone", "crawl", "climb", "mantle", "hang", "ledge"]


static func mapped_kenney_bones() -> PackedStringArray:
	var names := PackedStringArray()
	for kenney_name in UAL_TO_KENNEY.values():
		names.append(str(kenney_name))
	return names
