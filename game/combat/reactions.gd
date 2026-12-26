extends RefCounted

## What happens when a hit meets an effect that is already on the enemy. It does not matter who left the effect,
## so friends can set each other up. Each uses up the effect it needs, and an enemy reacts once every PAUSE_MSEC.

const PAUSE_MSEC := 1500
const HEAVY := 5.0 # knockback that counts as a heavy blow

const KINDS := {
	"shatter": {"name": "SHATTER", "text": "A heavy blow breaks a chilled enemy: 60% more damage.", "mul": 1.6, "uses": "slow", "color": Color(0.55, 0.9, 1.0)},
	"overload": {"name": "OVERLOAD", "text": "A shock makes a burning enemy explode and hurt those around it.", "mul": 1.0, "uses": "burn", "color": Color(1.0, 0.6, 0.15), "blast": [4.5, 0.5, 14.0]},
	"thermal": {"name": "THERMAL SHOCK", "text": "Fire on a chilled enemy, or cold on a burning one: 35% more damage and a short stun.", "mul": 1.35, "uses": "", "color": Color(1.0, 0.85, 0.9), "stun": 0.8},
}


## status is what the enemy already has, hit is what the new hit brings. Returns "" when nothing happens.
static func find(status: Dictionary, hit: Dictionary) -> String:
	var chilled := float(status.get("slow", 0.0)) > 0.0
	var burning := float(status.get("burn", 0.0)) > 0.0
	if chilled and absf(float(hit.get("knock", 0.0))) >= HEAVY:
		return "shatter"
	if burning and float(hit.get("stun", 0.0)) > 0.0 and float(hit.get("slow", 0.0)) <= 0.0:
		return "overload"
	if (chilled and float(hit.get("burn", 0.0)) > 0.0) or (burning and float(hit.get("slow", 0.0)) > 0.0):
		return "thermal"
	return ""
