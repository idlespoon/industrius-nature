extends RefCounted

## The worlds that classes begin on: who trains them, where, what they practise and their first missions. Data only.
## story.gd and guards.gd take in PEOPLE, TOPICS, SPOTS, CODEX, QUESTS and GUARDS; net/origins.gd runs the arrival and
## the training; scenes/origins/ draws the yards. game/class_homes.gd says which class begins where.

## A yard: "at" is its middle in metres from the middle of the world, "gate" the point that its entrance looks at.
## "foe" is the kind of enemy its holograms show, and "ring" where they stand, seen from the entrance: x right, y ahead.
const YARDS := {
	"vanguard": {"site": "cinder", "at": Vector2(-30, 48), "gate": Vector2(-45, 26), "radius": 11.0, "name": "THE BULKHEAD", "line": "Vanguards stand here", "trainer": "hedda", "stand": Vector2(3.6, -5.6), "turn": 18.0,
		"foe": "gnasher", "style": "forge",
		"ring": [Vector2(-1.7, 3.2), Vector2(0.0, 4.4), Vector2(1.7, 3.2), Vector2(-5.2, 6.0), Vector2(5.2, 6.0)]},
	"survivor": {"site": "rustfall", "glow": Color(0.25, 0.85, 1.0), "at": Vector2(-31, 54), "gate": Vector2(-45, 26), "radius": 11.0, "name": "LOST AND FOUND", "trainer": "bo", "stand": Vector2(-4.0, -5.2), "turn": -20.0,
		"foe": "skitter", "ring": [Vector2(-1.4, 5.0), Vector2(0.0, 6.4), Vector2(1.4, 5.0), Vector2(-6.0, 3.4), Vector2(6.0, 3.4), Vector2(0.0, 2.0)]},
	"ghost": {"site": "nocturne", "at": Vector2(-42, 58), "gate": Vector2(-45, 30), "radius": 10.5, "name": "THE BLIND SPOT", "trainer": "vesper", "stand": Vector2(4.4, -5.0), "turn": 22.0,
		"foe": "raider", "ring": [Vector2(-5.8, 5.6), Vector2(-3.0, 7.6), Vector2(0.0, 5.0), Vector2(3.0, 7.6), Vector2(5.8, 5.6)]},
	"scout": {"site": "zephyr", "at": Vector2(-30, 48), "gate": Vector2(-45, 26), "radius": 11.0, "name": "THE JUMPING-OFF", "trainer": "pell", "stand": Vector2(3.8, -5.4), "turn": 20.0,
		"foe": "watcher", "ring": [Vector2(-7.0, 2.0), Vector2(-4.4, 6.6), Vector2(0.0, 8.0), Vector2(4.4, 6.6), Vector2(7.0, 2.0), Vector2(0.0, 3.4)]},
	"luminar": {"site": "frosthollow", "at": Vector2(-50, -1), "gate": Vector2(-45, 26), "radius": 11.0, "stones": true, "name": "THE STILL CIRCLE", "trainer": "ivo", "stand": Vector2(-4.2, -5.0), "turn": -22.0,
		"foe": "raider", "ring": [Vector2(-1.8, 5.4), Vector2(0.0, 6.6), Vector2(1.8, 5.4), Vector2(-5.6, 3.0), Vector2(5.6, 3.0)]},
	"umbral": {"site": "glowmire", "at": Vector2(-30, 48), "gate": Vector2(-45, 26), "radius": 11.0, "name": "THE HUNGRY ROOTS", "trainer": "edda", "stand": Vector2(4.0, -5.2), "turn": 20.0,
		"foe": "gnasher", "ring": [Vector2(-2.6, 6.0), Vector2(0.0, 7.4), Vector2(2.6, 6.0), Vector2(-5.8, 4.0), Vector2(5.8, 4.0)]},
	"medic": {"site": "tidewater", "at": Vector2(-34, -20), "gate": Vector2(-20, -4), "radius": 10.5, "name": "THE WARD", "trainer": "amparo", "stand": Vector2(-3.8, -5.0), "turn": -20.0,
		"foe": "skitter", "ring": [Vector2(-1.5, 4.8), Vector2(0.0, 6.0), Vector2(1.5, 4.8), Vector2(-5.6, 3.2), Vector2(5.6, 3.2)]},
	"builder": {"site": "industria", "at": Vector2(20, 61), "gate": Vector2(4, 61), "radius": 9.5, "name": "THE PROVING FLOOR", "trainer": "odile", "stand": Vector2(4.0, -5.0), "turn": 20.0,
		"foe": "strider", "ring": [Vector2(-2.4, 5.6), Vector2(0.0, 7.2), Vector2(2.4, 5.6), Vector2(-6.0, 3.6), Vector2(6.0, 3.6)]},
}

## What can be practised, as goals of the type "train". "do" says what counts:
##   hits: a hologram struck, with "buff" only while that lasts. down: a hologram brought down. use: the power was used.
##   catch: the power struck "many" different holograms within "window" seconds of its use.
##   endure: a training shot taken while "buff" lasts. The yard's drone shoots at whoever has such a goal, or one with "drone".
##   at: the power was used within "reach" metres of the place "at" on "site".
const DRILLS := {
	"van_shoot": {"yard": "vanguard", "do": "hits", "hint": "Close in. A scatter cannon wants to be near."},
	"van_slam": {"yard": "vanguard", "do": "catch", "power": 1, "many": 3, "window": 0.3, "hint": "Stand in the middle of the three, then slam."},
	"van_bulwark": {"yard": "vanguard", "do": "endure", "buff": "bulwark", "power": 0, "hint": "Raise Bulwark first and let the shots come."},
	"van_charge": {"yard": "vanguard", "do": "catch", "power": 2, "many": 1, "window": 1.2, "hint": "Look at a hologram a few steps away and charge through it."},
	"sur_shoot": {"yard": "survivor", "do": "hits", "hint": ""},
	"sur_frag": {"yard": "survivor", "do": "catch", "power": 1, "many": 3, "window": 4.0, "hint": "Aim at the ground between the three at the back."},
	"sur_haste": {"yard": "survivor", "do": "hits", "buff": "haste", "power": 2, "hint": "Use Adrenaline first, then shoot."},
	"sur_wind": {"yard": "survivor", "do": "use", "power": 0, "drone": true, "hint": "Wait until you are hurt."},
	"gho_rail": {"yard": "ghost", "do": "hits", "hint": ""},
	"gho_cloak": {"yard": "ghost", "do": "catch", "power": 0, "many": 1, "window": 10.0, "hint": "Cloak, take your time, then strike once before it runs out."},
	"gho_dash": {"yard": "ghost", "do": "use", "power": 1, "hint": ""},
	"gho_eye": {"yard": "ghost", "do": "catch", "power": 2, "many": 2, "window": 7.0, "hint": "Two different ones before it fades."},
	"sco_shoot": {"yard": "scout", "do": "hits", "hint": ""},
	"sco_leap": {"yard": "scout", "do": "use", "power": 0, "hint": ""},
	"sco_scan": {"yard": "scout", "do": "use", "power": 1, "hint": ""},
	"sco_fast": {"yard": "scout", "do": "catch", "power": 2, "many": 4, "window": 8.0, "hint": "Run past them and spray. One hit on each is enough."},
	"lum_cut": {"yard": "luminar", "do": "hits", "hint": ""},
	"lum_guard": {"yard": "luminar", "do": "endure", "buff": "guard", "hint": "Hold {aim} and face the drone."},
	"lum_push": {"yard": "luminar", "do": "catch", "power": 1, "many": 3, "window": 0.4, "hint": "Step back until all three are in front of you."},
	"lum_throw": {"yard": "luminar", "do": "catch", "power": 0, "many": 2, "window": 2.0, "hint": "Line two of them up, one behind the other. The blade cuts on its way back, too."},
	"umb_storm": {"yard": "umbral", "do": "catch", "power": 0, "many": 3, "window": 0.4, "hint": "Look at the one in the middle. The lightning finds its neighbours."},
	"umb_grip": {"yard": "umbral", "do": "catch", "power": 1, "many": 1, "window": 3.0, "hint": "Look straight at one of them."},
	"umb_pull": {"yard": "umbral", "do": "catch", "power": 2, "many": 2, "window": 0.4, "hint": "Everything in front of you comes. Face at least two."},
	"umb_lamp_1": {"yard": "umbral", "do": "at", "power": 0, "site": "glowmire", "at": Vector2(-54, 72), "reach": 7.0, "hint": "Too far away. Stand close to the dead lantern."},
	"umb_lamp_2": {"yard": "umbral", "do": "at", "power": 0, "site": "glowmire", "at": Vector2(-42, 86), "reach": 7.0, "hint": "Too far away. Stand close to the dead lantern."},
	"umb_lamp_3": {"yard": "umbral", "do": "at", "power": 0, "site": "glowmire", "at": Vector2(-26, 80), "reach": 7.0, "hint": "Too far away. Stand close to the dead lantern."},
	"med_shoot": {"yard": "medic", "do": "hits", "hint": ""},
	"med_toxin": {"yard": "medic", "do": "catch", "power": 2, "many": 3, "window": 0.4, "hint": "Walk right up to the three in the middle first."},
	"med_heal": {"yard": "medic", "do": "use", "power": 0, "drone": true, "hint": "Let the drone hit you, then heal."},
	"med_stim": {"yard": "medic", "do": "hits", "buff": "haste", "power": 1, "hint": "Use Stim Field first, then shoot."},
	"med_bed_1": {"yard": "medic", "do": "at", "power": 0, "site": "tidewater", "at": Vector2(-7, 62), "reach": 9.0, "hint": "Too far away. The cloud reaches ten metres."},
	"med_bed_2": {"yard": "medic", "do": "at", "power": 0, "site": "tidewater", "at": Vector2(40, 14), "reach": 9.0, "hint": "Too far away. The cloud reaches ten metres."},
	"med_bed_3": {"yard": "medic", "do": "at", "power": 0, "site": "tidewater", "at": Vector2(-57, 22), "reach": 9.0, "hint": "Too far away. The cloud reaches ten metres."},
	"bld_shoot": {"yard": "builder", "do": "hits", "hint": ""},
	"bld_sentry": {"yard": "builder", "do": "catch", "power": 0, "many": 3, "window": 25.0, "hint": "Set it down where it can see at least three."},
	"bld_dome": {"yard": "builder", "do": "endure", "buff": "dome", "power": 1, "hint": "Stay inside the dome."},
	"bld_shock": {"yard": "builder", "do": "catch", "power": 2, "many": 3, "window": 0.4, "hint": "Stand between the three in the middle."},
	"bld_post": {"yard": "builder", "do": "at", "power": 0, "site": "industria", "at": Vector2(-33, 98), "reach": 9.0, "hint": "Closer to the pump, so that it covers the pump."},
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
	"bo": {"name": "Bo Tarrant", "role": "Has crashed nine times", "faction": "freehold", "site": "rustfall", "anchor": "bo", "at": Vector2(-36, 48), "yaw": 180, "look": "M_Adventurer", "trains": "survivor",
		"greet": "Mind the step, it's a wing. Most things here are a wing."},
	"vesper": {"name": "Vesper Lin", "role": "Nobody you have seen", "faction": "freehold", "site": "nocturne", "anchor": "vesper", "at": Vector2(-38, 52), "yaw": 180, "look": "F_Suit", "trains": "ghost",
		"greet": "You walked past me twice. That's all right. Everyone does. It is more or less the job."},
	"pell": {"name": "Pell Anders", "role": "Pathfinder, retired twice", "faction": "wayfinders", "site": "zephyr", "anchor": "pell", "at": Vector2(-34, 42), "yaw": 180, "look": "F_Worker", "trains": "scout",
		"greet": "Legs all right? Good. Everything else we can fix on the way."},
	"ivo": {"name": "Ivo Senn", "role": "Luminar, keeper of the Circle", "faction": "wayfinders", "site": "frosthollow", "anchor": "ivo", "at": Vector2(-48, 6), "yaw": 180, "look": "M_Suit", "trains": "luminar",
		"greet": "Listen first. The ice is never quite silent. When you can hear that, draw your blade. Not before."},
	"edda": {"name": "Edda Voss", "role": "Umbral, not sorry", "faction": "freehold", "site": "glowmire", "anchor": "edda", "at": Vector2(-34, 42), "yaw": 180, "look": "F_Punk", "trains": "umbral",
		"greet": "They told you it would eat you. It does. You just have to stay hungrier than it is."},
	"amparo": {"name": "Amparo Reis", "role": "Ward sister of Tidewater", "faction": "wayfinders", "site": "tidewater", "anchor": "amparo", "at": Vector2(-28, -12), "yaw": 180, "look": "F_SciFi", "trains": "medic",
		"greet": "Wash your hands. Yes, now. Hello, by the way."},
	"odile": {"name": "Odile Marchetti", "role": "Engineer, builds it twice", "faction": "compact", "site": "industria", "anchor": "odile", "at": Vector2(14, 57), "yaw": 180, "look": "F_Worker", "trains": "builder",
		"greet": "Don't lean on that. Or that. The floor is fine, I did the floor myself."},
}

const TOPICS := {
	"hedda": [
		["What is a Vanguard for?", "Everybody else in a fight is trying to be somewhere. You're trying to be in the way. Get close, stay close, and make yourself the only thing worth biting."],
		["What happened to the Watch?", "Nineteen of us, the year I signed. Nothing ate them, if that's what you're picturing. The Compact counted the years without a breach and decided we'd stopped being needed. We were the reason they could count that high."],
		["How do I get better?", "Run the trial and beat your own number. Holograms don't get tired and they don't get kinder. When your class rank goes up, open {class_menu} and put the point into the power you lean on."]],
	"bo": [
		["What is a Drifter for?", "For Tuesday. Everybody else trains for the big day. We train for the day the engine quits, the map's wrong and lunch is a bolt. A bit of everything, and never out of ideas."],
		["Nine crashes?", "Nine landings, if you ask me. The insurance says crashes. The sixth one was lovely, actually. Soft. There was a goat."],
		["How do I get better?", "Run my trial and count what you drop. When your class rank goes up, open {class_menu} and put the point into what saved you last."]],
	"vesper": [
		["What is a Ghost for?", "One shot. Then an empty roof. If there has to be a second shot, there was something wrong with the first."],
		["Who do you work for?", "Someone who pays on time and has never asked my name. In this city that is practically a marriage."],
		["How do I get better?", "The trial. Strike from cloak whenever you can, it counts double. And when your class rank goes up, spend the point at {class_menu}."]],
	"pell": [
		["What is a Pathfinder for?", "Someone has to go first. It isn't brave. It's mostly being nosy, quickly."],
		["Retired twice?", "First time I got as far as buying a chair. Second time I sat in it. Dreadful. You could see the same tree all day."],
		["How do I get better?", "Run. My course is always up, and the trial too. New class rank? {class_menu}, put it into your legs."]],
	"ivo": [
		["What is a Luminar for?", "To stand where the noise is and not add to it. A blade is a poor answer to most questions. I teach you to use it well, so that you will seldom need to."],
		["Were there more of you?", "Forty, once, round this circle at dawn. Some left. One was angry. The ice took none of them, whatever they say in Hearthline. People just go, one by one, for good reasons."],
		["How do I get better?", "Come back and breathe. Then try the trial, without hurrying. A new class rank buys a stronger power at {class_menu}."]],
	"edda": [
		["What is an Umbral for?", "Winning. Next question. All right: some things out there don't care how calm you are. For those, there's us."],
		["And Ivo Senn?", "He told you about me? No. He'll have said 'one was angry' and looked at the snow. I still have his good kettle. Tell him nothing."],
		["How do I get better?", "Hurt more things. The trial counts them for you. When your class rank goes up, feed the point to a power at {class_menu}."]],
	"amparo": [
		["What is a Medic for?", "Everyone goes home. That is the whole of it. Sometimes that means a bandage, and sometimes it means whatever is chewing on them has to stop."],
		["Is it always this busy?", "This? This is quiet. In the storm year we had beds on the pier. One of them floated off. He says he slept beautifully."],
		["How do I get better?", "The trial, for your hands. For your head: count your people before you count your enemies. And a new class rank is a stronger power, at {class_menu}."]],
	"odile": [
		["What is an Engineer for?", "Being somewhere else when it happens. You arrive early, you put something clever on the ground, you go and have a sandwich."],
		["Builds it twice?", "Once to see how it breaks. Once properly. People only ever pay for the second one, and it's the first that costs."],
		["How do I get better?", "Trial's always on. Let the sentry work while you shoot, two guns are better than one. When your class rank goes up, {class_menu}, pick a power, make it bigger."]],
}

const CODEX := {
	"van_shaft": {"title": "Air Shaft Two, inspection card", "group": "Cinder", "text": "Forty-one signatures, one for each month, all in the same square hand. H. Rusk. H. Rusk. H. Rusk. Under the last one somebody else has written: 'Who checks it when she is asleep?' And under that, in the square hand: 'Me.'"},
	"sur_radio": {"title": "What the radio said", "group": "Rustfall", "text": "Static, and under it a carrier tone from Industria, from a station that has been dark for years. It repeats every nine seconds. In between, very quietly, something is counting the ships that did not come home. It has the number right."},
	"gho_file": {"title": "The file in the wall", "group": "Nocturne", "text": "A lender's record of what was bought in one night: eleven memories, all from people who used to work at the old station on Industria. Every one of the eleven had sold the same evening. Price paid: whatever they asked."},
	"sco_glass": {"title": "Through Pell's glass", "group": "Zephyr", "text": "The long glass is bolted to its stand and points at one star. Next to the eyepiece, in pencil: 'Industria station. Dark 9 yrs.' The 'dark' has been crossed out, and not by Pell, who says she never touched it."},
	"lum_bell": {"title": "The bell on the ice", "group": "Frosthollow", "text": "Cast from a ship's hull. Round the rim: STRIKE ONCE AND WAIT. The answer comes back from the wrong side, from above, from the direction of the home star. Ivo says it never used to answer."},
	"umb_lantern": {"title": "What the lanterns were for", "group": "Glowmire", "text": "They were never meant to light the path. They were meant to be brighter than something else, so that it would look at them and not at the village. Someone stopped feeding them on the night the old station on Industria woke up."},
	"med_chart": {"title": "Three charts from the Ward", "group": "Tidewater", "text": "Three patients who never met. The same fever, begun in the same minute of the same night, and the same dream: a long corridor in which the lights come on, one after another, towards them. All three can describe the door at the end. None of them has ever been to Industria station."},
	"bld_meter": {"title": "Pump Two, meter log", "group": "Industria Valley", "text": "Nine years of the same number. Then, on the night the station lit up, the valley's pumps give more than they take, for four minutes. Odile has underlined it three times and written: 'NOT A FAULT. Somebody up there paid the bill.'"},
}

const SPOTS := {
	"van_shaft": {"site": "cinder", "kind": "landmark", "at": Vector2(-67, 47), "title": "Air Shaft Two"},
	"van_lid": {"site": "cinder", "kind": "terminal", "anchor": "van_lid", "at": Vector2(-74, 51), "title": "Lid control, Air Shaft Two", "prompt": "Drop the lid", "codex": "van_shaft"},
	"sur_heap_1": {"site": "rustfall", "kind": "terminal", "look": "wreck", "at": Vector2(-58, 56), "title": "Burnt-out lander", "prompt": "Search the lander", "say": "Under the seat: a copper coil, still wrapped. Somebody was saving it."},
	"sur_heap_2": {"site": "rustfall", "kind": "terminal", "look": "wreck", "at": Vector2(-74, 80), "title": "Half a cargo sled", "prompt": "Search the sled", "say": "A tuning dial, in a sock, in a boot. You do not ask the boot any questions."},
	"sur_heap_3": {"site": "rustfall", "kind": "terminal", "look": "wreck", "at": Vector2(-56, 92), "title": "Somebody's tent", "prompt": "Search the tent", "say": "A speaker horn. And tracks around it, small and many, going in and not out."},
	"sur_nest": {"site": "rustfall", "kind": "landmark", "at": Vector2(-60, 78), "title": "The skitter nest", "hidden": true},
	"sur_radio": {"site": "rustfall", "kind": "terminal", "look": "none", "anchor": "sur_radio", "at": Vector2(-26, 58), "title": "Bo's radio", "prompt": "Fit the parts", "codex": "sur_radio"},
	"gho_wall": {"site": "nocturne", "kind": "terminal", "look": "none", "anchor": "gho_wall", "at": Vector2(-74, 66), "title": "Lender's strongbox", "prompt": "Open the box", "codex": "gho_file", "buff": "cloak", "seen": "The eye above the box turns to you, and the lock folds itself shut. It opens for nobody. So be nobody: use Cloak ({power_1}) and try again."},
	"sco_glass": {"site": "zephyr", "kind": "terminal", "look": "none", "anchor": "sco_glass", "at": Vector2(-24, 54), "title": "Pell's long glass", "prompt": "Look through the glass", "codex": "sco_glass"},
	"lum_field": {"site": "frosthollow", "kind": "landmark", "anchor": "lum_field", "at": Vector2(-48, -33), "title": "The duelling ice"},
	"lum_bell": {"site": "frosthollow", "kind": "terminal", "look": "none", "anchor": "lum_bell", "at": Vector2(-60, -33), "title": "The bell on the ice", "prompt": "Strike the bell once", "codex": "lum_bell"},
	"umb_post": {"site": "glowmire", "kind": "terminal", "look": "none", "anchor": "umb_post", "at": Vector2(-40, 74), "title": "Lantern keeper's post", "prompt": "Read the keeper's board", "codex": "umb_lantern"},
	"med_shed": {"site": "tidewater", "kind": "landmark", "at": Vector2(-57, 22), "title": "The boat shed", "hidden": true},
	"med_chart": {"site": "tidewater", "kind": "terminal", "look": "none", "anchor": "med_chart", "at": Vector2(-38, -14), "title": "The Ward's charts", "prompt": "Write up the charts", "codex": "med_chart"},
	"bld_pump": {"site": "industria", "kind": "terminal", "look": "none", "anchor": "bld_pump", "at": Vector2(-33, 98), "title": "Pump Two", "prompt": "Start the pump", "codex": "bld_meter"},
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
			{"text": "An alarm. Something is climbing out of Air Shaft Two, west of the yard, and there is nobody else to send.", "do": [{"type": "visit", "target": "van_shaft", "need": 1, "title": "Run to Air Shaft Two"}]},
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
	"sur_first": {"title": "Nothing Wasted", "kind": "main", "class": "survivor", "first": true, "finish": "bo",
		"summary": "Bo Tarrant has walked away from nine crashes on Rustfall. Now his radio has died, and he wants it back.",
		"stages": [
			{"text": "Somebody is waving from the yard beside the landing place, the one that is built out of ships.", "do": [{"type": "talk", "target": "bo", "need": 1, "title": "Talk to Bo Tarrant", "say": "You landed! On purpose! Look at that, not a scratch. Well, we'll get you ready for the other kind. Pistol out. Those things in the light are skitters. One's a joke and ten are a funeral."}]},
			{"text": "Point your sidearm at the holograms and press {attack}.", "do": [{"type": "train", "target": "sur_shoot", "need": 6, "title": "Hit the holograms"}]},
			{"text": "Frag Toss ({power_2}) is for when there are too many. Aim at the ground between them.", "do": [{"type": "train", "target": "sur_frag", "need": 1, "title": "Catch three with one Frag Toss"}]},
			{"text": "Adrenaline ({power_3}) makes you quicker for eight seconds. Use it, then shoot as fast as you can.", "do": [{"type": "train", "target": "sur_haste", "need": 6, "title": "Hit holograms on Adrenaline"}]},
			{"text": "Now the drone shoots at you. Everybody gets hit. A Drifter gets up again: use Second Wind ({power_1}) once you are hurt.", "do": [{"type": "train", "target": "sur_wind", "need": 1, "title": "Get hurt, then use Second Wind"}]},
			{"text": "Bo's radio needs a coil, a dial and a horn. There is no shop for that. There are wrecks, south-west of the yard.", "do": [
				{"type": "use", "target": "sur_heap_1", "need": 1, "title": "Search the burnt-out lander"},
				{"type": "use", "target": "sur_heap_2", "need": 1, "title": "Search the cargo sled"},
				{"type": "use", "target": "sur_heap_3", "need": 1, "title": "Search the tent"}]},
			{"text": "You have the parts, and you have woken something. Keep moving, throw a grenade where they bunch up, and catch your breath when you must.", "do": [{"type": "guard", "target": "sur_nest", "need": 1, "title": "Fight off the skitters"}]},
			{"text": "Bring the parts back to the yard and fit them into the radio.", "do": [{"type": "use", "target": "sur_radio", "need": 1, "title": "Repair Bo's radio"}]}],
		"done": "It works! It actually... hang on. That isn't the traders' channel. That's Industria station, and Industria station's been dead for nine years. I should know, I bought half of it. No, keep your hands on the table a second. Right. All right. You fixed a radio, and the radio's brought you a problem. Happens more than you'd think.",
		"reward": {"xp": 130, "credits": 90, "items": [["ration_pack", 2]], "rep": {"freehold": 40}}},
	"sur_word": {"title": "A Dead Station Calling", "kind": "main", "class": "survivor", "giver": "bo", "finish": "quartermaster", "after": ["sur_first"], "settles": ["wake_up"],
		"summary": "Bo's radio picked up a station that has been dark for nine years. The people who live next to it should hear about that.",
		"offer": "There's an outpost under that station. Industria Valley, over in the Halcyon system. Mara runs it. Don't call her, she thinks I'm selling something. She's not wrong, usually. Go and stand in front of her and say it out loud. And eat when she offers. She only offers once.",
		"stages": [{"text": "Go back aboard, take the pilot seat and launch. Open the star map with {star_map}, choose Industria Valley in the Halcyon system and jump. Then find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in Industria Valley", "say": "Bo Tarrant sent you. If this is about the freezer, I'm not... oh. Oh, it's not the freezer."}]}],
		"done": "Then we aren't imagining it. The lights came on up there on that same night, and nobody here would say it first. Bram's outside, he'll want every word. When you've hands to spare I have work, too. The paid sort.",
		"reward": {"xp": 60, "credits": 120, "rep": {"compact": 20}}},
	"gho_first": {"title": "Nobody in Particular", "kind": "main", "class": "ghost", "first": true, "finish": "vesper",
		"summary": "Vesper Lin has a job for somebody whom nobody will remember. In Nocturne that is a compliment.",
		"stages": [
			{"text": "Someone is waiting south-west of the landing place, where the street lamps do not work.", "do": [{"type": "talk", "target": "vesper", "need": 1, "title": "Talk to Vesper Lin", "say": "Good. You're late, and I didn't hear you come. One of those is a talent. Take the long rifle. Those are three of the Lender's collectors, in light. Shoot them from here. Don't walk up and introduce yourself."}]},
			{"text": "Hold {aim} to look through the scope of your rail lance, then press {attack}. Reload with {reload}.", "do": [{"type": "train", "target": "gho_rail", "need": 4, "title": "Hit the holograms"}]},
			{"text": "Use Cloak ({power_1}). Nobody sees you for ten seconds. The first strike out of it hurts twice as much, and ends it.", "do": [{"type": "train", "target": "gho_cloak", "need": 2, "title": "Strike out of Cloak"}]},
			{"text": "Phase Dash ({power_2}) takes you out of trouble before trouble has noticed.", "do": [{"type": "train", "target": "gho_dash", "need": 2, "title": "Use Phase Dash"}]},
			{"text": "For six seconds of Deadeye ({power_3}) every shot lands where it hurts most.", "do": [{"type": "train", "target": "gho_eye", "need": 1, "title": "Hit two on one Deadeye"}]},
			{"text": "The Lender keeps a strongbox behind the pump house, west along the wall. An eye watches it. Go unseen and open it.", "do": [{"type": "use", "target": "gho_wall", "need": 1, "title": "Open the strongbox while cloaked"}]},
			{"text": "The box had a second eye. Collectors are coming. Keep your distance, dash when they get close, and make every shot count.", "do": [{"type": "guard", "target": "gho_wall", "need": 1, "title": "Deal with the collectors"}]}],
		"done": "Eleven names. Eleven people who worked on one station, and all of them sold the same night, whatever it was that they knew. Somebody bought a silence, and paid properly for it. Hm. I don't like it when a thing is done well and I don't know who did it.",
		"reward": {"xp": 130, "credits": 120, "items": [["ration_pack", 2]], "rep": {"freehold": 40}}},
	"gho_word": {"title": "Eleven Names", "kind": "main", "class": "ghost", "giver": "vesper", "finish": "quartermaster", "after": ["gho_first"], "settles": ["wake_up"],
		"summary": "Eleven people sold their memory of Industria station in one night. The outpost below it may not know.",
		"offer": "The station's on Industria, in the Halcyon system. There's an outpost in the valley under it, and a woman called Mara who writes everything down. Paper. I admire that. Paper is very hard to buy back. Tell her what was in the box. Don't tell her about me. You couldn't, really, could you? What colour are my eyes? See.",
		"stages": [{"text": "Go back aboard, take the pilot seat and launch. Open the star map with {star_map}, choose Industria Valley in the Halcyon system and jump. Then find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in Industria Valley", "say": "Goodness! How long have you been standing there?"}]}],
		"done": "Eleven. I can give you the names without looking, they used to come down here for bread. I wondered why they stopped waving. Go and see Bram, outside. The lights came on up there the same night. And there's honest work here if you want some, for a change.",
		"reward": {"xp": 60, "credits": 120, "rep": {"compact": 20}}},
	"sco_first": {"title": "Somebody Has to Go First", "kind": "main", "class": "scout", "first": true, "finish": "pell",
		"summary": "Pell Anders is looking for a new Pathfinder. The last one was herself.",
		"stages": [
			{"text": "There is a woman on the platform by the edge, looking at your shoes.", "do": [{"type": "talk", "target": "pell", "need": 1, "title": "Talk to Pell Anders", "say": "Those'll do. Right, I talk while you move, that's how it works. Watcher drones, there, made of light. A Pathfinder doesn't win fights, a Pathfinder has already left. But you may shoot on the way out."}]},
			{"text": "Your plasma gun is light. Keep walking while you hold {attack}.", "do": [{"type": "train", "target": "sco_shoot", "need": 10, "title": "Hit the holograms"}]},
			{"text": "Jet Leap ({power_1}) throws you up and forward. Look where you want to be.", "do": [{"type": "train", "target": "sco_leap", "need": 3, "title": "Use Jet Leap"}]},
			{"text": "Pulse Scan ({power_2}) shows what hides behind walls, and marked enemies take more damage.", "do": [{"type": "train", "target": "sco_scan", "need": 1, "title": "Use Pulse Scan"}]},
			{"text": "Overdrive ({power_3}) is eight seconds of being somewhere else. Use it and hit four different drones before it ends.", "do": [{"type": "train", "target": "sco_fast", "need": 1, "title": "Hit four on one Overdrive"}]},
			{"text": "Now Pell's course, once round the village. The clock starts at the first ring. Overdrive on the straights, Jet Leap for the high ones.", "do": [{"type": "course", "target": "sco_run", "need": 1, "title": "Run Pell's course"}]},
			{"text": "Pell is not looking at her watch. She is looking at the sky. See for yourself, through the long glass in the yard.", "do": [{"type": "use", "target": "sco_glass", "need": 1, "title": "Look through the long glass"}]}],
		"done": "You see it as well. Good. I thought it was my eyes. Nine years that light's been out, and I've looked every night, and please don't ask me why. No, all right. My brother was posted there. So. It's back on. And I bought a chair.",
		"reward": {"xp": 130, "credits": 90, "items": [["ration_pack", 2]], "rep": {"wayfinders": 40}}},
	"sco_word": {"title": "First There", "kind": "main", "class": "scout", "giver": "pell", "finish": "quartermaster", "after": ["sco_first"], "settles": ["wake_up"],
		"summary": "The station on Industria is lit again after nine years. Pell cannot go. You can.",
		"offer": "Industria, in the Halcyon system. There's an outpost right underneath, ask for Mara. I'd go myself. I've had my boots on since this morning, look. But the doctor says one more jump and my knees stay there. So you go first. That's the job. You go first, and then you come back and tell people it's all right.",
		"stages": [{"text": "Go back aboard, take the pilot seat and launch. Open the star map with {star_map}, choose Industria Valley in the Halcyon system and jump. Then find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in Industria Valley", "say": "You ran here from the landing field? People usually walk. There's no... well. Sit. What is it?"}]}],
		"done": "All the way from Zephyr, she saw it? We're right under it and it took us two days to say so out loud. Anders. There was an Anders up there, he sang. Go and find Bram outside, he's been watching the door. And if you need to earn something, I've always got a list.",
		"reward": {"xp": 60, "credits": 120, "rep": {"compact": 20}}},
	"lum_first": {"title": "The Still Circle", "kind": "main", "class": "luminar", "first": true, "finish": "ivo",
		"summary": "Forty Luminars once greeted the dawn on Frosthollow. Ivo Senn still sweeps the snow for all of them.",
		"stages": [
			{"text": "A man is sweeping snow from a stone circle north of the landing place. He has seen you, and goes on sweeping.", "do": [{"type": "talk", "target": "ivo", "need": 1, "title": "Talk to Ivo Senn", "say": "One moment. There. Now it is ready, and so, I think, are you. These shapes are only light. They cannot be harmed, so you cannot do harm. It is the best place to learn. Show me your cut."}]},
			{"text": "Step close to the holograms and press {attack}. Let one swing finish before the next begins.", "do": [{"type": "train", "target": "lum_cut", "need": 6, "title": "Strike the holograms"}]},
			{"text": "Hold {aim} to guard. A blade that is held still turns shots aside. Face the drone and let it come.", "do": [{"type": "train", "target": "lum_guard", "need": 4, "title": "Turn shots aside"}]},
			{"text": "Resonant Push ({power_2}) moves everything in front of you away, and gives you room to breathe.", "do": [{"type": "train", "target": "lum_push", "need": 1, "title": "Push three at once"}]},
			{"text": "Blade Throw ({power_1}) flies out and comes home. Line two of them up.", "do": [{"type": "train", "target": "lum_throw", "need": 1, "title": "Cut two with one Blade Throw"}]},
			{"text": "Behind the circle, to the north, lies the duelling ice, and beside it hangs a bell. The bell should be rung at dawn, and nobody has dared for a while. Resonant Leap ({power_3}) makes the way short.", "do": [{"type": "visit", "target": "lum_field", "need": 1, "title": "Go to the duelling ice"}]},
			{"text": "Outlaws have made themselves at home on the ice. Turn their shots aside, close in, and push them off you when they crowd you.", "do": [{"type": "guard", "target": "lum_field", "need": 1, "title": "Clear the duelling ice"}]},
			{"text": "It is quiet now. Strike the bell, once, and wait for the answer.", "do": [{"type": "use", "target": "lum_bell", "need": 1, "title": "Strike the bell"}]}],
		"done": "You heard it as well. From above. For nineteen years I have struck that bell, and it was only ever a bell. Forgive me, I find I need to sit down. No. No, it is not a bad feeling. It is like hearing your name in a house that you thought was empty.",
		"reward": {"xp": 130, "credits": 90, "items": [["ration_pack", 2]], "rep": {"wayfinders": 40}}},
	"lum_word": {"title": "The Answer", "kind": "main", "class": "luminar", "giver": "ivo", "finish": "quartermaster", "after": ["lum_first"], "settles": ["wake_up"],
		"summary": "Something answered the bell on Frosthollow. The answer came from the direction of Industria.",
		"offer": "The sound came from the home star, from Halcyon. There is a station above the valley on Industria. We used to say good morning to one another, they with their lights and we with the bell. Then they went dark. Go to the outpost below it and ask for Mara. Say only what you heard. Leave out what you hope it means. That part is heavy, and you need not carry it for me.",
		"stages": [{"text": "Go back aboard, take the pilot seat and launch. Open the star map with {star_map}, choose Industria Valley in the Halcyon system and jump. Then find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in Industria Valley", "say": "Bless you, you've got frost on your collar. Where on earth have you come from?"}]}],
		"done": "A bell. Well, we got lights, and I think I'd have liked the bell better. It was the same night, too. Tell Bram, he's outside, he's gone quiet about it and that isn't like him. And if you're staying, there's work. It's good for the hands.",
		"reward": {"xp": 60, "credits": 120, "rep": {"compact": 20}}},
	"umb_first": {"title": "Stay Hungry", "kind": "main", "class": "umbral", "first": true, "finish": "edda",
		"summary": "Edda Voss teaches what the Luminars will not. The jungle of Glowmire does not mind.",
		"stages": [
			{"text": "Red light between the roots, south of the landing place. Somebody is laughing in there.", "do": [{"type": "talk", "target": "edda", "need": 1, "title": "Talk to Edda Voss", "say": "Ooh, you've got the look. Who was it? No, don't tell me, keep it. It burns longer if you keep it. See those? They're not real, so there's no need to be nice. Go on. Make them sorry."}]},
			{"text": "Storm ({power_1}) jumps from one enemy to the next. Look at the one in the middle.", "do": [{"type": "train", "target": "umb_storm", "need": 2, "title": "Strike three with one Storm"}]},
			{"text": "Resonant Pull ({power_3}) drags them to you. They can run, but not away.", "do": [{"type": "train", "target": "umb_pull", "need": 1, "title": "Pull two at once"}]},
			{"text": "Crushing Grip ({power_2}) lifts one off the ground, and what it loses, you gain.", "do": [{"type": "train", "target": "umb_grip", "need": 1, "title": "Crush a hologram"}]},
			{"text": "Three lanterns kept the mire away from the village. They are dead, and Edda says it wasn't her. Stand close to each and wake it with Storm ({power_1}).", "do": [
				{"type": "train", "target": "umb_lamp_1", "need": 1, "title": "Wake the west lantern"},
				{"type": "train", "target": "umb_lamp_2", "need": 1, "title": "Wake the south lantern"},
				{"type": "train", "target": "umb_lamp_3", "need": 1, "title": "Wake the east lantern"}]},
			{"text": "The light has called everything that was sitting in the dark. Good. Pull them together, then let the Storm loose.", "do": [{"type": "guard", "target": "umb_post", "need": 1, "title": "Feed on what comes"}]},
			{"text": "There is a board at the lantern keeper's post. Find out who let the lanterns die.", "do": [{"type": "use", "target": "umb_post", "need": 1, "title": "Read the keeper's board"}]}],
		"done": "Ha! Look at you. You're shaking. That's not fear, love, that's supper. Hm? The board? Give it here. 'The night the old station woke.' Well, well. So it wasn't laziness. Something up there coughed, and down here the lights went out. I'd very much like to know what's got lungs that size.",
		"reward": {"xp": 130, "credits": 90, "items": [["ration_pack", 2]], "rep": {"freehold": 40}}},
	"umb_word": {"title": "Lungs That Size", "kind": "main", "class": "umbral", "giver": "edda", "finish": "quartermaster", "after": ["umb_first"], "settles": ["wake_up"],
		"summary": "The lanterns of Glowmire died on the night that a dead station on Industria woke up. Edda wants to know why.",
		"offer": "Industria. Halcyon system, dull little valley, a station on top of it. Go and look at the thing. There's a Mara in the outpost who feeds people, so be polite, or at least be quiet. And if it turns out that there's something in there worth being afraid of, you come and get me first. Promise. I never get asked to anything.",
		"stages": [{"text": "Go back aboard, take the pilot seat and launch. Open the star map with {star_map}, choose Industria Valley in the Halcyon system and jump. Then find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in Industria Valley", "say": "You can put that out, dear, we've lamps in here. That's it. Now, who's hurt?"}]}],
		"done": "Nobody hurt. Well, that's a start. Lanterns out there, and lights on up here, on one and the same night. Go and frighten Bram a little, he's outside, he's been needing someone to agree with him. And I've work, if you can hold a tool without crushing it.",
		"reward": {"xp": 60, "credits": 120, "rep": {"compact": 20}}},
	"med_first": {"title": "Everyone Goes Home", "kind": "main", "class": "medic", "first": true, "finish": "amparo",
		"summary": "The Ward on Tidewater has three beds too few and one Medic too few. You cannot help with the beds.",
		"stages": [
			{"text": "The white roof behind the landing place is the Ward. Somebody in there is shouting for clean towels.", "do": [{"type": "talk", "target": "amparo", "need": 1, "title": "Talk to Amparo Reis", "say": "You're the new one. Good. Can you shoot? Don't look at me like that. I've lost nobody to a fever this year, and two to skitters in the boat shed. Show me, on the light ones."}]},
			{"text": "Your plasma gun is light and quick. Aim at the holograms and hold {attack}.", "do": [{"type": "train", "target": "med_shoot", "need": 8, "title": "Hit the holograms"}]},
			{"text": "Toxin Burst ({power_3}) poisons whatever stands close to you, and what it loses, you get back. Walk up to the three in the middle.", "do": [{"type": "train", "target": "med_toxin", "need": 1, "title": "Catch three with one Toxin Burst"}]},
			{"text": "Stim Field ({power_2}) makes everybody near you quicker, you too. Use it, then shoot.", "do": [{"type": "train", "target": "med_stim", "need": 8, "title": "Hit holograms under Stim Field"}]},
			{"text": "The drone will hurt you a little now. Nano Cloud ({power_1}) heals you and everybody within ten metres.", "do": [{"type": "train", "target": "med_heal", "need": 1, "title": "Heal yourself with Nano Cloud"}]},
			{"text": "Three people caught the same fever last night, and none of them can be moved. Go to them and use Nano Cloud ({power_1}) beside each.", "do": [
				{"type": "train", "target": "med_bed_1", "need": 1, "title": "Treat Joana on the pier"},
				{"type": "train", "target": "med_bed_2", "need": 1, "title": "Treat Old Beck by the boats"},
				{"type": "train", "target": "med_bed_3", "need": 1, "title": "Treat Tiago in the shed"}]},
			{"text": "Skitters are coming for the shed. Tiago cannot walk. Stay near him, and keep healing.", "do": [{"type": "guard", "target": "med_shed", "need": 1, "title": "Protect Tiago"}]},
			{"text": "All three of them are asleep and breathing well. Go back to the Ward and write up their charts.", "do": [{"type": "use", "target": "med_chart", "need": 1, "title": "Write up the charts"}]}],
		"done": "Everyone's home. Well done. Now sit, and read me those charts again. The same minute? And the same corridor. No, that's no fever. I've been a nurse for thirty years, and I have never once had three people catch a dream.",
		"reward": {"xp": 130, "credits": 90, "items": [["ration_pack", 2]], "rep": {"wayfinders": 40}}},
	"med_word": {"title": "The Same Dream", "kind": "main", "class": "medic", "giver": "amparo", "finish": "quartermaster", "after": ["med_first"], "settles": ["wake_up"],
		"summary": "Three strangers dreamt of the same corridor on the same night. It sounds like a station on Industria.",
		"offer": "I know that corridor. My first post was up on Industria station, before they shut it. Nobody should be dreaming of it who hasn't mopped it. There's an outpost in the valley below, in the Halcyon system. Mara runs it, and she'll know if anybody there has the fever. Take towels. No, I'm serious, take some.",
		"stages": [{"text": "Go back aboard, take the pilot seat and launch. Open the star map with {star_map}, choose Industria Valley in the Halcyon system and jump. Then find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in Industria Valley", "say": "A Medic! Nobody's ill, love, thank goodness. Why, should we be? And why have you brought towels?"}]}],
		"done": "No fever here. But the lights came on up there, that same night, one after another along the whole corridor. You could see it from the yard. Go and tell Bram, he's outside, he'll be glad it isn't only him. And there's always work here for a pair of clean hands.",
		"reward": {"xp": 60, "credits": 120, "rep": {"compact": 20}}},
	"bld_first": {"title": "Build It Twice", "kind": "main", "class": "builder", "first": true, "finish": "odile",
		"summary": "Odile Marchetti keeps the valley's pumps running. One of them has started to behave, which worries her.",
		"stages": [
			{"text": "Sparks and swearing, from the workshop floor between the landing place and the outpost.", "do": [{"type": "talk", "target": "odile", "need": 1, "title": "Talk to Odile Marchetti", "say": "You're the engineer? Oh, thank heavens, I'd started talking to the pump. Right, quick tour. Those are striders, in light. You'll meet real ones, they come down for the copper. Pop a few with the revolver while I find my good spanner."}]},
			{"text": "Aim at the holograms with your arc revolver and press {attack}.", "do": [{"type": "train", "target": "bld_shoot", "need": 4, "title": "Hit the holograms"}]},
			{"text": "Now let something else do it. A Sentry Turret ({power_1}) shoots at whatever it can see. Set one down in the middle of the floor.", "do": [{"type": "train", "target": "bld_sentry", "need": 1, "title": "Let one sentry hit three"}]},
			{"text": "The drone will shoot at you. Raise a Shield Dome ({power_2}) and stay inside it.", "do": [{"type": "train", "target": "bld_dome", "need": 3, "title": "Take shots inside the dome"}]},
			{"text": "Shock Field ({power_3}) is for when the clever plan did not work. Stand among them and use it.", "do": [{"type": "train", "target": "bld_shock", "need": 1, "title": "Stun three at once"}]},
			{"text": "Something has been at Pump Two, at the west end of the valley, and it will be back. Get there first and set up a Sentry Turret ({power_1}) beside the pump.", "do": [{"type": "train", "target": "bld_post", "need": 1, "title": "Set up a sentry at Pump Two"}]},
			{"text": "Here they come. Keep a sentry standing, fall back into your dome, and stun whatever gets through.", "do": [{"type": "guard", "target": "bld_pump", "need": 1, "title": "Defend Pump Two"}]},
			{"text": "The pump is in one piece. Start it again, and have a look at the meter.", "do": [{"type": "use", "target": "bld_pump", "need": 1, "title": "Start Pump Two"}]}],
		"done": "It ran backwards? For four minutes? It can't run backwards, I built it. Twice! Show me. Huh. That power came down the old line, and the only thing at the other end of the old line is... no. That station's been off for nine years. I pulled the breaker with this hand.",
		"reward": {"xp": 130, "credits": 90, "items": [["ration_pack", 2]], "rep": {"compact": 40}}},
	"bld_word": {"title": "Somebody Paid the Bill", "kind": "main", "class": "builder", "giver": "odile", "finish": "quartermaster", "after": ["bld_first"], "settles": ["wake_up"],
		"summary": "The dead station above the valley is sending power down. Mara should know before the lamps start to sing.",
		"offer": "Take that to Mara, will you, in the outpost, just over there. She'll say I've been at the wiring again. I have. That's got nothing to do with it. Tell her: the station is on, it's really on, and whoever's up there has manners. Four minutes, on the dot, and not one fuse blown. I couldn't have done it better, and I don't say that. Ever.",
		"stages": [{"text": "Mara is in the outpost, right next door.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Tell Mara in the outpost", "say": "If Odile wants more copper, the answer is still no. What? It did what?"}]}],
		"done": "So the lights weren't just lights. Bram said it, and I told him to go to bed. Go and see him, he's outside, tell him I'm sorry, or let him work it out from my face. And stay a while, would you? I've got a list of things that want fixing, and Odile only ever does the interesting ones.",
		"reward": {"xp": 60, "credits": 80, "rep": {"compact": 20}}},
}

const GUARDS := {
	"van_shaft": {"site": "cinder", "spot": "van_shaft", "at": Vector2(-72, 47), "level": 1, "reach": 15.0, "delay": 3.0, "title": "Air Shaft Two", "text": "The grate bends upward. They are coming out.",
		"waves": [[1.0, ["gnasher", "gnasher"], 4.0], [0.4, ["skitter", "gnasher", "skitter"], 4.5], [0.3, ["gnasher:elite"], 4.0]]},
	"sur_nest": {"site": "rustfall", "spot": "sur_nest", "level": 1, "reach": 26.0, "delay": 2.0, "title": "The skitter nest", "text": "The sand is moving. All of it.",
		"waves": [[1.0, ["skitter", "skitter", "skitter"], 6.0], [0.4, ["skitter", "skitter", "skitter", "skitter"], 6.5], [0.3, ["gnasher", "skitter", "skitter"], 6.0]]},
	"gho_wall": {"site": "nocturne", "spot": "gho_wall", "at": Vector2(-62, 74), "level": 1, "reach": 30.0, "delay": 4.0, "title": "The Lender's collectors", "text": "'That box is private property. So are you, in about a minute.'",
		"waves": [[1.0, ["raider"], 5.0], [0.3, ["raider", "raider"], 6.0], [0.3, ["raider:elite"], 5.0]]},
	"lum_field": {"site": "frosthollow", "spot": "lum_field", "level": 1, "reach": 15.0, "delay": 2.0, "title": "The duelling ice", "text": "'It's a monk! Look, lads, a little monk!'",
		"waves": [[1.0, ["raider"], 6.0], [0.3, ["raider", "raider"], 7.0], [0.3, ["raider:elite"], 6.0]]},
	"umb_post": {"site": "glowmire", "spot": "umb_post", "level": 1, "reach": 26.0, "delay": 3.0, "title": "The dark comes to eat", "text": "Eyes, everywhere between the trees. They have seen the light.",
		"waves": [[1.0, ["gnasher", "gnasher"], 7.0], [0.5, ["skitter", "gnasher", "skitter"], 7.0], [0.3, ["gnasher:elite", "skitter"], 7.0]]},
	"med_shed": {"site": "tidewater", "spot": "med_shed", "level": 1, "reach": 24.0, "delay": 2.0, "title": "The boat shed", "text": "Something is scratching at the planks, low down.",
		"waves": [[1.0, ["skitter", "skitter", "skitter"], 7.0], [0.4, ["skitter", "gnasher", "skitter"], 7.5], [0.3, ["gnasher", "gnasher", "skitter"], 7.0]]},
	"bld_pump": {"site": "industria", "spot": "bld_pump", "level": 1, "reach": 20.0, "delay": 5.0, "title": "Pump Two", "text": "Feet on the rocks. More of them than last time.",
		"waves": [[1.0, ["skitter", "skitter", "skitter"], 9.0], [0.4, ["watcher", "skitter", "skitter"], 9.0], [0.3, ["strider"], 9.0]]},
}


## Rings to pass in order before the time is up. gates: [metres from the middle of the world, height above the ground],
## or with a third value, true, a height that does not follow the ground. "wide" is how near counts.
const COURSES := {
	"sco_run": {"yard": "scout", "site": "zephyr", "seconds": 60.0, "wide": 3.4, "hint": "Go back to the first ring. Use Overdrive ({power_3}) on the straights.",
		"gates": [[Vector2(-32, 12), 1.8], [Vector2(-57, 2), 1.8], [Vector2(-52, -30), 4.6], [Vector2(-28, -46), 1.8], [Vector2(0, -56), 4.6], [Vector2(27, -44), 1.8], [Vector2(52, -28), 4.6], [Vector2(57, 4), 1.8], [Vector2(64, 26), 1.8], [Vector2(46, 44), 1.8]]},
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


## Where nobody may build in a world: the yards, and the places that first missions lead to. [middle, metres].
static func kept_free(site: String) -> Array:
	var out := []
	for class_id: String in YARDS:
		if str(YARDS[class_id].site) == site:
			out.append([Vector3(YARDS[class_id].at.x, 0, YARDS[class_id].at.y), float(YARDS[class_id].radius) + 5.0])
	for id: String in SPOTS:
		if str(SPOTS[id].site) == site:
			out.append([Vector3(SPOTS[id].at.x, 0, SPOTS[id].at.y), 9.0])
	for id: String in DRILLS:
		if str(DRILLS[id].get("site", "")) == site:
			out.append([Vector3(DRILLS[id].at.x, 0, DRILLS[id].at.y), 5.0])
	for id: String in COURSES:
		if str(COURSES[id].site) == site:
			for gate: Array in COURSES[id].gates:
				out.append([Vector3(gate[0].x, 0, gate[0].y), 5.0])
	return out
