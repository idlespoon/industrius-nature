extends RefCounted

## Movement gear that every class can earn and wear. Nobody sells it: each piece is unlocked by something a player
## does, counted in "deeds". One piece fits the legs and one fits the thrusters. scenes/combat/rig_motion.gd moves the player.

const SLOTS := {"legs": "Legs", "thrust": "Thrusters"}

## deed is what is counted, need is how many.
const RIGS := {
	"lift": {"name": "Lift Boots", "slot": "legs", "text": "Jump once more in the air.", "deed": "defeats", "need": 25, "how": "Defeat 25 enemies"},
	"drift": {"name": "Drift Wing", "slot": "legs", "text": "Hold jump while falling to glide for up to 6 seconds.", "deed": "bosses", "need": 1, "how": "Defeat a boss or a camp leader"},
	"burst": {"name": "Burst Thrusters", "slot": "thrust", "text": "Tap sprint twice to dash, on the ground or in the air.", "deed": "elites", "need": 3, "how": "Defeat 3 elite enemies"},
	"grip": {"name": "Grip Plates", "slot": "thrust", "text": "Jump off a wall you touch, twice before you land.", "deed": "camps", "need": 4, "how": "Clear 4 different camps"},
}


static func rig(id: String) -> Dictionary:
	return RIGS.get(id, {})


static func done(deeds: Dictionary, id: String) -> int:
	var count: Variant = deeds.get(str(rig(id).get("deed", "")), 0)
	return (count as Array).size() if count is Array else int(count)


static func earned(deeds: Dictionary, id: String) -> bool:
	return done(deeds, id) >= int(rig(id).get("need", 1))
