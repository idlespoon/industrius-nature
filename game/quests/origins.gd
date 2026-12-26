extends RefCounted

## The worlds that classes begin on: who trains them, where, what they practise and their first missions. Data only.
## story.gd and guards.gd take in PEOPLE, TOPICS, SPOTS, CODEX, QUESTS and GUARDS; net/origins.gd runs the arrival and
## the training; scenes/origins/ draws the yards. game/class_homes.gd says which class begins where.

## A yard: "at" is its middle in metres from the middle of the world, "gate" the point that its entrance looks at.
## "foe" is the kind of enemy its holograms show, and "ring" where they stand, seen from the entrance: x right, y ahead.
const YARDS := {
	"vanguard": {"site": "cinder", "at": Vector2(-30, 48), "gate": Vector2(-45, 26), "radius": 11.0, "name": "THE BULKHEAD", "line": "Vanguards stand here", "trainer": "hedda",
		"foe": "gnasher", "style": "forge",
		"ring": [Vector2(-1.7, 3.2), Vector2(0.0, 4.4), Vector2(1.7, 3.2), Vector2(-5.2, 6.0), Vector2(5.2, 6.0)]},
}

## What can be practised, as goals of the type "train". "do" says what counts:
##   hits: a hologram struck. down: a hologram brought down. use: the power was used.
##   catch: the power struck "many" different holograms within "window" seconds of its use.
##   endure: a training shot taken while "buff" lasts. The yard's drone shoots at whoever has such a goal.
const DRILLS := {
	"van_shoot": {"do": "hits", "hint": "Close in. A scatter cannon wants to be near."},
	"van_slam": {"do": "catch", "power": 1, "many": 3, "window": 0.3, "hint": "Stand in the middle of the three, then slam."},
	"van_bulwark": {"do": "endure", "buff": "bulwark", "power": 0, "hint": "Raise Bulwark first and let the shots come."},
	"van_charge": {"do": "catch", "power": 2, "many": 1, "window": 1.2, "hint": "Look at a hologram a few steps away and charge through it."},
}

## Holograms brought down in one minute for bronze, silver and gold, and the class experience each medal pays once.
const MEDALS := [8, 14, 20]
const MEDAL_NAMES := ["No medal", "Bronze", "Silver", "Gold"]
const MEDAL_PAY := [60, 120, 200]
const TRIAL_SEC := 60.0
## Practice without a trial also teaches, up to this much in a day.
const PRACTICE_PAY := 3
const PRACTICE_DAY := 150

const PEOPLE := {
	"hedda": {"name": "Hedda Rusk", "role": "Vanguard, the last of the Watch", "faction": "compact", "site": "cinder", "anchor": "hedda", "at": Vector2(-36, 50), "yaw": 180, "look": "F_Soldier", "trains": "vanguard",
		"greet": "Feet apart. Weight low. No, lower. There. Now you're a door, and doors don't chase people."},
}

const TOPICS := {
	"hedda": [
		["What is a Vanguard for?", "Everybody else in a fight is trying to be somewhere. You're trying to be in the way. Get close, stay close, and make yourself the only thing worth biting."],
		["What happened to the Watch?", "Nineteen of us, the year I signed. Nothing ate them, if that's what you're picturing. The Compact counted the years without a breach and decided we'd stopped being needed. We were the reason they could count that high."],
		["How do I get better?", "Run the trial and beat your own number. Holograms don't get tired and they don't get kinder. When your class rank goes up, open {class_menu} and put the point into the power you lean on."]],
}

const CODEX := {
	"van_shaft": {"title": "Air Shaft Two, inspection card", "group": "Cinder", "text": "Forty-one signatures, one for each month, all in the same square hand. H. Rusk. H. Rusk. H. Rusk. Under the last one somebody else has written: 'Who checks it when she is asleep?' And under that, in the square hand: 'Me.'"},
}

const SPOTS := {
	"van_shaft": {"site": "cinder", "kind": "landmark", "at": Vector2(-100, 30), "title": "Air Shaft Two"},
	"van_lid": {"site": "cinder", "kind": "terminal", "anchor": "van_lid", "at": Vector2(-95, 27), "title": "Lid control, Air Shaft Two", "prompt": "Drop the lid", "codex": "van_shaft"},
}

const QUESTS := {
	"van_watch": {"title": "The Last of the Watch", "kind": "main", "class": "vanguard", "first": true, "finish": "hedda",
		"summary": "Hedda Rusk asked for six Vanguards to guard the mine on Cinder. She got you.",
		"stages": [
			{"text": "Hedda Rusk is waiting in the yard beside the landing place.", "do": [{"type": "talk", "target": "hedda", "need": 1, "title": "Talk to Hedda Rusk", "say": "You're the relief? I asked for six. Right. Boots on the plate, and let me see what one is worth. Those are gnashers, or the light off them. The real ones won't stand still. Get close and shoot."}]},
			{"text": "Your scatter cannon is worth little from afar. Walk right up to the holograms and press {attack}.", "do": [{"type": "train", "target": "van_shoot", "need": 6, "title": "Hit the holograms"}]},
			{"text": "Ground Slam ({power_2}) throws back everything around you. Stand among the three in the middle and use it.", "do": [{"type": "train", "target": "van_slam", "need": 1, "title": "Catch three with one Ground Slam"}]},
			{"text": "The drone will shoot at you now. Let it. Raise Bulwark ({power_1}) and hold your ground.", "do": [{"type": "train", "target": "van_bulwark", "need": 4, "title": "Take shots behind Bulwark"}]},
			{"text": "Charge ({power_3}) carries you straight through whatever you look at.", "do": [{"type": "train", "target": "van_charge", "need": 2, "title": "Charge through a hologram"}]},
			{"text": "An alarm. Something is climbing out of Air Shaft Two, west of the landing place, and there is nobody else to send.", "do": [{"type": "visit", "target": "van_shaft", "need": 1, "title": "Run to Air Shaft Two"}]},
			{"text": "Stand between the shaft and the camp. Let them come to you, slam when three are close, and raise Bulwark when it hurts.", "do": [{"type": "guard", "target": "van_shaft", "need": 1, "title": "Hold Air Shaft Two"}]},
			{"text": "The lid still works. Drop it before the next ones find the way up.", "do": [{"type": "use", "target": "van_lid", "need": 1, "title": "Drop the lid"}]}],
		"done": "I had the scope on you the whole time. If you'd run I'd have come, and I'd have been too late, and we'd both have known it. You didn't run. That's the whole job. There, on the collar. That's the Watch's pin. Two of us now.",
		"reward": {"xp": 130, "credits": 90, "items": [["ration_pack", 2]], "rep": {"compact": 40}}},
	"van_word": {"title": "Word to the Valley", "kind": "main", "class": "vanguard", "giver": "hedda", "finish": "quartermaster", "after": ["van_watch"], "settles": ["wake_up"],
		"summary": "Something drove the gnashers up out of the deep. Hedda wants the valley on Industria to know.",
		"offer": "Gnashers don't climb for fun. Something down there frightened them, the same night the old station on Industria switched its lights on. Go and tell Mara, she runs the outpost there. Then find Bram, who has been staring at that station all week. And learn to work a furnace while you're with her. A Vanguard who can't mend her own plate is a very brave lid.",
		"stages": [{"text": "Go back aboard your ship, take the pilot seat and launch. Industria is the big blue world in this same system. Land there and find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in Industria Valley", "say": "Hedda sent you? She sent somebody? Then it's real. Sit down a minute. No, stand, you people always stand."}]}],
		"done": "Gnashers in the shafts there and lights in the station here, on one night. I don't like things that rhyme. Bram's outside, he'll want every word. And when you've hands to spare, I've work that pays.",
		"reward": {"xp": 60, "credits": 80, "rep": {"compact": 20}}},
}

const GUARDS := {
	"van_shaft": {"site": "cinder", "spot": "van_shaft", "level": 1, "reach": 15.0, "delay": 3.0, "title": "Air Shaft Two", "text": "The grate bends upward. They are coming out.",
		"waves": [[1.0, ["gnasher", "gnasher"], 4.0], [0.4, ["skitter", "gnasher", "skitter"], 4.5], [0.3, ["gnasher:elite"], 0.5]]},
}


## The yard where somebody of this class trains, or {}.
static func yard(class_id: String) -> Dictionary:
	return YARDS.get(class_id, {})


## From a place in a yard, as seen from its entrance, to metres from the middle of the world.
static func spot_in(yard: Dictionary, seen: Vector2) -> Vector2:
	var ahead: Vector2 = ((yard.at as Vector2) - (yard.gate as Vector2)).normalized()
	return (yard.at as Vector2) + ahead * seen.y + Vector2(-ahead.y, ahead.x) * seen.x


static func add_to(into: Dictionary, more: Dictionary) -> void:
	for id: String in more:
		into[id] = more[id]
