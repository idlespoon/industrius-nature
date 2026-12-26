extends RefCounted

## People who can be hired for a ship. Each world has its own, and each does one job aboard. Bigger hulls have more berths.

const BERTHS := {"wayfarer": 1, "drover": 2, "corsair": 3, "leviathan": 5}
const ROLES := {
	"pilot": {"name": "Pilot", "at": Vector3(-2.9, 0, -12.6), "yaw": 0.0},
	"gunner": {"name": "Gunner", "at": Vector3(2.9, 0, -12.6), "yaw": 0.0},
	# The rest stand in the rear section, measured from its front.
	"engineer": {"name": "Engineer", "at": Vector3(3.5, 0, 2.9), "yaw": -60.0, "rear": true},
	"quartermaster": {"name": "Quartermaster", "at": Vector3(2.6, 0, 4.9), "yaw": -90.0, "rear": true},
	"medic": {"name": "Medic", "at": Vector3(-2.6, 0, 4.6), "yaw": -90.0, "rear": true},
}

## What each one adds: speed, damage, shield and freight are shares, fuel is the share of a jump saved, repair is the
## share of the hull mended in a minute, sell is the share added when goods are sold.
const PEOPLE := {
	"wren": {"name": "Wren Calloway", "role": "engineer", "site": "industria", "price": 180, "look": "F_Worker", "adds": {"repair": 0.10},
		"note": "Mends 10% of the hull every minute.",
		"lines": ["I keep the reactor humming and the hull on the outside. That is the whole job.", "You fly it, I fix it. Try not to test how fast I can do that.", "There is a rattle behind the pod. I know where it is. I have named it."]},
	"brask": {"name": "Brask Odell", "role": "gunner", "site": "cinder", "price": 260, "look": "M_Worker", "adds": {"damage": 0.15},
		"note": "+15% laser damage.",
		"lines": ["Twenty years on mining charges. A laser is just a very polite drill.", "Put the ring on them and hold it there. I will do the rest.", "Raiders always break left. Do not ask me why. They just do."]},
	"juno": {"name": "Juno Sarkany", "role": "pilot", "site": "rustfall", "price": 280, "look": "F_Punk", "adds": {"speed": 0.08, "fuel": 0.15},
		"note": "+8% top speed, jumps cost 15% less fuel.",
		"lines": ["I grew up racing sand skiffs. This handles better, and nothing bites.", "Plot the jump along the dust and you save a good tenth of the tank.", "You take the helm whenever you like. I only wince a little."]},
	"pell": {"name": "Dr. Pell Aster", "role": "medic", "site": "frosthollow", "price": 300, "look": "F_Suit", "adds": {"heal": 1.0},
		"note": "Treats your wounds aboard, as often as you need it.",
		"lines": ["Hold still. There. You are welcome.", "Frostbite, blaster burns and one very odd fungus. I have had a quiet month.", "Sleep more. That is not a suggestion."]},
	"osric": {"name": "Osric Tan", "role": "quartermaster", "site": "tidewater", "price": 320, "look": "M_Casual_Hoodie", "adds": {"freight": 0.25, "sell": 0.03},
		"note": "+25% freight room, goods sell for 3% more.",
		"lines": ["Everything fits if you stack it like you mean it.", "Medicine to Glowmire, biogel to Meridian. You can thank me at the bank.", "Never sell where it is made. Second rule: never forget the first."]},
	"vesna": {"name": "Vesna Holt", "role": "pilot", "site": "glowmire", "price": 900, "look": "F_Adventurer", "adds": {"speed": 0.15, "fuel": 0.30},
		"note": "+15% top speed, jumps cost 30% less fuel.",
		"lines": ["I flew survey for six years. The charts of Ashmere are mostly my handwriting.", "Listen to the drive. It tells you when it wants to go.", "Some of those lost ships were friends. If you find a log, read it properly."]},
	"corvin": {"name": "Corvin Hale", "role": "gunner", "site": "meridian", "price": 1100, "look": "M_Swat", "adds": {"damage": 0.30, "shield": 0.15},
		"note": "+30% laser damage, +15% shield.",
		"lines": ["Station security, retired. Civilians are easier to shoot for than to talk to.", "I have tuned the emitters. They will forgive you one mistake.", "Let them come closer. Closer. Good."]},
	"odile": {"name": "Odile Marsh", "role": "engineer", "site": "meridian", "price": 950, "look": "F_SciFi", "adds": {"repair": 0.25, "shield": 0.10},
		"note": "Mends 25% of the hull every minute, +10% shield.",
		"lines": ["I built half the docking arms on Meridian. This ship is a holiday.", "The hull heals while you argue with raiders. Take your time.", "If a light turns purple, come and find me. Quickly."]},
}


static func berths(hull_id: String) -> int:
	return int(BERTHS.get(hull_id, 1))


## Who is aboard: the ones called aboard, as far as the hull has berths for them.
static func aboard(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var crew: Dictionary = data.get("crew", {})
	for id: String in PEOPLE:
		if bool(crew.get(id, false)) and out.size() < berths(str(data.get("hull_id", ""))):
			out.append(id)
	return out


static func adds(data: Dictionary, what: String) -> float:
	var total := 0.0
	for id in aboard(data):
		total += float(PEOPLE[id].adds.get(what, 0.0))
	return total


static func clean(saved: Variant) -> Dictionary:
	var out := {}
	if saved is Dictionary:
		for id: Variant in saved:
			if PEOPLE.has(str(id)):
				out[str(id)] = bool(saved[id])
	return out


## Calls someone aboard or sends them ashore. Returns what to tell the owner.
static func move(data: Dictionary, id: String) -> String:
	var crew: Dictionary = data.crew
	if not crew.has(id):
		return "They do not work for you."
	var who: Dictionary = PEOPLE[id]
	if bool(crew[id]):
		crew[id] = false
		return "%s waits ashore." % who.name
	for other: String in crew:
		if bool(crew[other]) and str(PEOPLE[other].role) == str(who.role):
			crew[other] = false
	if aboard(data).size() >= berths(str(data.hull_id)):
		return "Every berth is taken. Send somebody ashore, or fly a bigger hull."
	crew[id] = true
	return "%s is aboard." % who.name
