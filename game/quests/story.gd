extends RefCounted

## Every quest, character, place and record of the story. Data only: net/journal.gd runs it on the server.
##
## Objective types: harvest, craft, build, kill, talk, use (a spot), visit (get near a spot), land (at a site),
## warp (to a system), anomaly (calm one), salvage (a signal in space), logs (of the lost ships), ride (a vehicle), drive (a vehicle to one of the STOPS), raider, mine, scan, bring (items handed to the character named in "to").
## "target" may be empty for anything, and "site" limits where it counts.
## A quest with "class" is only for a character who began on that class's world (journal.start_path), "first" marks the one it
## starts with, and "settles" lists the quests that count as done with it, for example ["wake_up", "honest_work"].

const FACTIONS := {
	"compact": {"name": "Halcyon Compact", "color": Color(0.95, 0.68, 0.28), "note": "Settlers and builders. They want the old network running again, whatever ran on it."},
	"freehold": {"name": "Meridian Freeholds", "color": Color(0.3, 0.82, 0.86), "note": "Traders, haulers and quiet smugglers who grew rich in the silence."},
	"wayfinders": {"name": "Wayfinders", "color": Color(0.72, 0.52, 1.0), "note": "Explorers and archivists. They would rather know than own."},
}
const SpaceSignals = preload("res://net/space_signals.gd")
const Origins = preload("res://game/quests/origins.gd")
## Roads that the marker follows, because the straight way leads into a hillside. From the outpost to the dead station.
const ROADS := {
	"industria": [
		Vector2(0, 78), Vector2(0.4, 68), Vector2(2.5, 57), Vector2(3, 46), Vector2(1, 37), Vector2(0, 28), Vector2(-2, 18), Vector2(-7, 6),
		Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57), Vector2(-1.5, -69), Vector2(0, -82),
		Vector2(0, -92), Vector2(3.5, -101), Vector2(2.5, -111), Vector2(-0.5, -120), Vector2(0, -130), Vector2(0, -143),
	],
}
const REP_STEPS := [0, 100, 300, 700, 1400]
## Equipment that comes on top of a quest's reward: [item, quality 0 to 4], and what it needs to be useful.
const GEAR := {
	"dead_station": [["armor_nomad_chest", 1]], "cinder_song": [["pulse_rifle", 1]],
	"meridian_price": [["armor_aegis_chest", 1]], "red_ledger": [["arc_revolver", 2]], "ice_remembers": [["cryo_scatter", 2]],
	"last_relay": [["arc_blade_violet", 3]], "the_answer": [["armor_voidwalker_chest", 4]],
	"cold_eyes": [["shock_baton", 1]], "bone_yard": [["scatter_cannon", 2]], "turned_back": [["armor_nomad_legs", 3]], "one_turn": [["rime_rifle", 3]], "small_warmth": [["armor_lifeline_chest", 2]],
	"garden_of_light": [["armor_luminar_chest", 2]], "cartographer": [["rail_lance", 3]], "cove_cleaning": [["plasma_smg", 2]],
	"most_afraid": [["armor_voidwalker_head", 3]], "what_it_heard": [["armor_shade_head", 2]], "echoes": [["arc_staff", 4]], "five_ships": [["armor_luminar_head", 3]], "rooms_below": [["armor_shade_chest", 4]],
	"somebody_listening": [["armor_luminar_legs", 3]], "do_not_sell": [["arc_revolver", 2]],
}
const GEAR_AMMO := {
	"cinder_song": {"energy_cell": 120}, "red_ledger": {"energy_cell": 60}, "ice_remembers": {"scatter_shell": 30},
	"bone_yard": {"scatter_shell": 30}, "do_not_sell": {"energy_cell": 60}, "cartographer": {"rail_slug": 20}, "cove_cleaning": {"energy_cell": 150},
}
const REP_NAMES := ["Stranger", "Known", "Trusted", "Allied", "Honored"]
## What each rank brings with every faction, and what Honored brings with one of them.
const REP_PERKS := ["", "Their traders take 3% off", "6% off, and private jobs", "Their contracts pay 10% more, and they sell you weapons and armor", "12% off, their finest weapon, and a gift that works everywhere"]
const REP_OFF := [0.0, 0.03, 0.06, 0.06, 0.12]
const REP_GIFT := {"compact": "Your materials case holds twice as much, and every job teaches you a quarter more.", "freehold": "Contracts from anybody pay 10% more.", "wayfinders": "Your scanner reaches a quarter further, and Echo Prisms turn up half as often again."}

const SHARDS := ["shard_industria", "shard_cinder", "shard_rustfall", "shard_frost", "shard_glow"]

## Characters this system adds. "anchor" is where a place made by hand wants them, "at" is used without one.
static var NPCS := {
	"oriel": {"name": "Oriel Tann", "role": "Wayfinder pathkeeper", "faction": "wayfinders", "site": "cinder", "anchor": "giver", "at": Vector2(9, 2), "yaw": 180, "look": "F_Adventurer",
		"greet": "Listen. No wind up here, no weather, nothing alive. And still the pylons hum when a ship comes down."},
	"dax": {"name": "Dax Brannock", "role": "Compact mine foreman", "faction": "compact", "site": "cinder", "anchor": "vendor", "at": Vector2(-9, 3), "yaw": 180, "look": "M_Worker",
		"greet": "Good iron, bad air. Well. No air. You looking for work or just looking?", "shop": "compact"},
	"sable": {"name": "Sable Vance", "role": "Freehold broker", "faction": "freehold", "site": "meridian", "anchor": "giver", "at": Vector2(-7.5, -9.5), "yaw": 180, "look": "F_Suit",
		"greet": "Everything on Meridian has a price, and I know most of them. Sit down. Sitting is free.", "shop": "freehold"},
	"quill": {"name": "Quill", "role": "Wayfinder archivist", "faction": "wayfinders", "site": "meridian", "anchor": "vendor", "at": Vector2(7.5, -9.5), "yaw": 180, "look": "M_Casual_Hoodie",
		"greet": "Bring me records and I will bring you context. That is the whole bargain.", "shop": "wayfinders"},
	"juno": {"name": "Juno Kade", "role": "Salvage captain", "faction": "freehold", "site": "rustfall", "anchor": "giver", "at": Vector2(9, 2), "yaw": 180, "look": "F_Punk",
		"greet": "First Survey Fleet. Eleven ships. My grandmother flew the twelfth, the one that turned back."},
	"maren": {"name": "Dr. Ilse Maren", "role": "Cryologist", "faction": "wayfinders", "site": "frosthollow", "anchor": "giver", "at": Vector2(-9, 2), "yaw": 180, "look": "F_SciFi",
		"greet": "Step softly. The ice carries sound for kilometres, and something out there is listening back."},
	"tamsin": {"name": "Tamsin Roe", "role": "Hermit of Glowmire", "faction": "wayfinders", "site": "glowmire", "anchor": "giver", "at": Vector2(10, 0), "yaw": 180, "look": "F_Casual",
		"greet": "You came by ship, so it already knows your name. Mine it took years to learn."},
	"naila": {"name": "Naila Brook", "role": "Harbour master", "faction": "freehold", "site": "tidewater", "anchor": "giver", "at": Vector2(-7, 62), "yaw": 180, "look": "F_Soldier",
		"greet": "Welcome to Tidewater. Harbour's free, boats are fast, and there's a speed limit. I painted it myself. You'd think that'd count for something."},
	"perrin": {"name": "Perrin Hale", "role": "Salvage diver", "faction": "wayfinders", "site": "tidewater", "anchor": "vendor", "at": Vector2(7, 68), "yaw": 180, "look": "M_Adventurer",
		"greet": "Mind the wet deck. Everything here is a wet deck.", "shop": "wayfinders"},
	"ines": {"name": "Ines Calloway", "role": "Mender of clocks", "faction": "wayfinders", "site": "nocturne", "anchor": "giver", "at": Vector2(-5, -13), "yaw": 180, "look": "F_Adventurer",
		"greet": "You have a watch? Do not look so worried, I only want to see it move. Everybody's moves, for the first hour."},
	"corin": {"name": "Corin Ash", "role": "Sells what fell off", "faction": "freehold", "site": "nocturne", "anchor": "vendor", "at": Vector2(-7, -57.6), "yaw": 270, "look": "M_Suit",
		"greet": "Everything here fell off something. I don't ask what. You don't ask either, you get a discount.", "shop": "freehold"},
	# "instead" takes the place of a resident of the city, who then has work to give.
	"wei": {"name": "Grandmother Wei", "role": "The Last Table", "faction": "freehold", "site": "nocturne", "instead": "Grandmother Wei", "anchor": "own", "at": Vector2(35, -77.7), "yaw": 180, "look": "F_Worker",
		"greet": "You found the back way in. Good. People who find the back way in are allowed to stay until they are warm."},
	"osk": {"name": "Osk", "role": "Listens to the day side", "faction": "wayfinders", "site": "nocturne", "instead": "Osk", "anchor": "noc_roof", "door": Vector2(-8, -62.6), "at": Vector2(37, -54), "yaw": 20, "look": "M_Worker",
		"greet": "Shh. There. Did you get it? No. Nobody gets it the first time."},
	"idris": {"name": "Idris Vell", "role": "Memory broker", "faction": "freehold", "site": "nocturne", "instead": "Idris Vell", "anchor": "own", "at": Vector2(6.6, -69), "yaw": 90, "look": "M_Suit",
		"greet": "I buy the first time you saw the sea, the smell of a house, the name of a dog. I pay well. You will not miss it. That is rather the point."},
	"bastian": {"name": "Bastian Roe", "role": "Got off halfway", "faction": "wayfinders", "site": "nocturne", "instead": "Bastian Roe", "anchor": "noc_halfway", "door": Vector2(0, -95), "at": Vector2(7.6, -102.6), "yaw": 60, "look": "M_Adventurer",
		"greet": "I bought a ticket to the top. The doors opened here, and I thought: well, look at that. That was six years ago."},
}

## Talk about the world. Shown under quests in every conversation.
static var TOPICS := {
	"quartermaster": [
		["What was the Quiet?", "Forty years back every relay in the Lattice stopped in the same second. No distress call, no blast. My mother was on a call to her sister on Rustfall. She kept the handset her whole life, in case it finished the sentence."],
		["What is there to do here?", "Cut timber, break rock, feed the furnace, and make something worth having at the bench. Once your hands stop shaking, there's a contract board. After that you've got a ship and a whole sky. Go and use them."]],
	"surveyor": [
		["How do I find hidden things?", "Press {scan} to send a survey pulse. It answers with a tone when something unusual is close, and the closer it is, the more it tells you. Good scanners reach further. Look where nobody would build."],
		["Tell me about the dead station.", "North through the pass. The sign says laboratory. The sign's a good deal newer than the door, though."]],
	"banker": [["Who runs the money now?", "The Compact prints it, the Freeholds move it and the Wayfinders forget to spend it. Get known by any of them and doors open. Your journal ({quests}) shows where you stand."]],
	"oriel": [["Who are the Wayfinders?", "People who could not leave the question alone. We walk to dead relays and write down what they do not say."]],
	"dax": [["Is the Compact rebuilding the Lattice?", "One relay woke for nine seconds, two years ago. Everyone on shift dreamed the same dream. So yeah, we're rebuilding it. Carefully."]],
	"sable": [["Why did the Freeholds never fix the relays?", "When nobody can call ahead, whoever carries the news sets the price. My mother set that price. I only collect it."]],
	"quill": [["What do your records say about the Quiet?", "Three accounts. The Compact says sabotage. The Freeholds say overload. The third is a single line in an engineer's hand: 'We asked it to stop and it was kind enough to agree.'"]],
	"juno": [["What killed the fleet?", "Nothing shot at them. They were flying by Lattice when the Lattice went dark. Eleven good crews, blind, at landing speed."]],
	"maren": [["What are the crystals?", "Storage. The relay grew them on purpose. Strike one and it plays back forty-year-old weather. Strike the right five and it plays back a voice."]],
	"naila": [["Who built the harbour?", "Whoever was here before us left the piers. We added the lights and the arguments."], ["How do people get around?", "Boat on the water, hover bike on the beach, jet when they're late. Take whatever's standing around. Just don't leave it in the sea."]],
	"perrin": [["What is down there?", "Freighters, mostly. They were coming in to land on the night of the Quiet and the sea was closer than the port. And lights, some nights. I don't dive on those nights."], ["How do I dive?", "Take the Deep Diver from the pier. {walk} goes down, {jump} comes up. Hold close to anything interesting and the grabber does the rest."]],
	"tamsin": [["Is the relay here really awake?", "It never slept. It just didn't want to wake anybody."]],
	"ines": [["Why does nobody fix the clocks?", "I have fixed all of them. That is what frightens me. I carry one up the lift and it runs. I carry it home and it stops, at 3:12, like a dog that knows its house."], ["Who are you mending them for?", "For the first person in this city who is late for something. I will be so happy."]],
	"corin": [["What sells well here?", "Machine parts, water that didn't come out of the sky, and anything yellow. Lamps, scarves. A lemon, once. I've still got the boat I got for that lemon."]],
	"wei": [["Was there a winter here?", "The first one lasted seven years, because nobody had agreed yet on what a winter was."], ["Tell me about your husband.", "He drove the 3:12. If you see his train, tell him the soup is on."]],
	"osk": [["Who is humming?", "The day city stopped answering at 3:12. All but one channel. It is a woman. Same tune, forty years. She has never once coughed."], ["What about the whale?", "It is not an advertisement. It was, once. The company is gone. The whale kept going round. I think that is allowed."]],
	"idris": [["Who sells you memories?", "Somebody once sold me an entire summer. He comes by every week to ask if I have anything warm."]],
	"bastian": [["What can you see from here?", "Where the streets were meant to go on. All the way to the edge of the light."], ["Is the lift safe?", "Count the cars. One of them has no lamps, and it only ever goes up."]],
}

static var CODEX := {
	"rift_1": {"title": "A list on the wall", "group": "Behind the doors", "text": "Scratched into the metal, in one hand: the names of a repair crew, five of them. Then the same five again, and again, four hundred times. The last lines are shorter. The last line of all says: 'We think it learned the corridor from us. It keeps the parts we remember.'"},
	"rift_2": {"title": "A cup, still warm", "group": "Behind the doors", "text": "A shelf, a cup, a folded coat with a Compact badge that was retired sixty years ago. A note under the cup: 'If the walls are different when you wake up, do not run. They are only trying to be somewhere you know. Tell them about a room you liked.'"},
	"rift_3": {"title": "What the keepers keep", "group": "Behind the doors", "text": "'We called it a guard. It is not guarding the chest. It stands with its back to the last door, and it has done so since the ship went quiet. Whatever is on the other side, it does not want us to be polite and open it.'"},
	"rift_4": {"title": "The door that knocks", "group": "Behind the doors", "text": "'Third week. The last door knocks at night. Four notes, always four. Oduya knocked back. In the morning there was a corridor behind it that was not there before, and at the end of it was the kitchen of the house where Oduya was born. We are all going. We leave this so that nobody thinks we were taken.'"},
	"rift_5": {"title": "From the other side", "group": "Behind the doors", "text": "The same hand as the list on the wall, but steady, and the ink is new: 'Five of us, and nine thousand neighbours. You keep calming the singing and coming in with guns, and we do not mind, the keepers were always meant to be let go. But next time, knock. Four notes. We will put the kettle on.'"},
	"rift_6": {"title": "The kettle", "group": "Behind the doors", "text": "Four knocks, and the wall was a door, and the door was a kitchen. Five people at a table laid for more. Nobody asked for your name. The tall one said: 'The keepers are only frightened. If you knock first, ours will sit down.' The tea was warm. When you stood up, the wall was a wall, and your cup was still in your hand."},
	"room_cinder": {"title": "The first letter", "group": "The rooms below", "text": "'To whoever has the next shift. You were told Station Three was never built. It was built to do one thing: count how many people the relays could hear asleep. Every night the number was nine thousand and one more than the living. I have stopped sending the reports. Look for the water under the sand. N.'"},
	"room_rustfall": {"title": "The second letter", "group": "The rooms below", "text": "'They dug this well following a sound and found a drink, and were so pleased that nobody asked about the sound. It is four notes. It has been going since before there was a town. I have asked them to keep the water moving. It is quieter when something else is singing. Look under the ice. N.'"},
	"room_frost": {"title": "The third letter", "group": "The rooms below", "text": "'This is the one room on nine worlds where the Choir cannot hear you. I built it so that somebody could say this aloud: it is not cruel. It asks. But it asks people when they are tired, and it never says what the others answered. Go and sit in the dream, and then come out again. That is important. N.'"},
	"room_glow": {"title": "The fourth letter", "group": "The rooms below", "text": "'You sat down, did you not? Everybody does. It gives you the best afternoon you ever had and leaves the door open, because it is honest. I stayed six years. When I stood up, my tea was still warm. One of the sleepers wanted to leave as well. I carried her out. N.'"},
	"room_meridian": {"title": "The last letter", "group": "The rooms below", "text": "'She has not woken yet. The bed is paid for, under a name that nobody will look up. If you have read the other four, you know what to do when she opens her eyes: do not ask her what she dreamed. Ask her what she would like for breakfast. I am getting old. The shift is yours. N.'"},
	"rooms_all": {"title": "One who came back", "group": "The rooms below", "text": "Nine thousand sleepers said yes. One of them changed her mind, and somebody carried her across five worlds and paid for her bed for forty years. Behind the glass on Meridian her hand has moved. It is resting against the window now, as if somebody had just knocked."},
	"fleet_halcyon": {"title": "The Long Morning", "group": "The silent fleet", "text": SpaceSignals.LOST.halcyon.log},
	"fleet_kestrel": {"title": "The Patient Hand", "group": "The silent fleet", "text": SpaceSignals.LOST.kestrel.log},
	"fleet_vesper": {"title": "The Quiet Orchard", "group": "The silent fleet", "text": SpaceSignals.LOST.vesper.log},
	"fleet_tidewater": {"title": "The Kind Stranger", "group": "The silent fleet", "text": SpaceSignals.LOST.tidewater.log},
	"fleet_ashmere": {"title": "The Last to Leave", "group": "The silent fleet", "text": SpaceSignals.LOST.ashmere.log},
	"twelfth_log": {"title": "Log of the twelfth ship", "group": "The silent fleet", "text": "'We are not cowards. Write that down first. Eleven ships answered it, one after another, and each of them sounded so happy. I turned us round and put us under the sand, where it could not see us, and I switched off everything that could say yes. My daughter is with her aunt on Meridian. If she asks, say that we turned back. It is true. It is just not all of it. K. Kade.'"},
	"wheel_note": {"title": "The wheel under the ice", "group": "Relay records", "text": "It is older than the relays and older than anybody who could have built it. It turns once for every ship that crosses the dark, and the ice around it is scratched with tallies in more hands than you can count. The last tally is fresh. Whoever made it stopped halfway through a stroke and wrote: 'It turned before the ship arrived.'"},
	"bell_word": {"title": "What the flowers say", "group": "Relay records", "text": "Seven notes, all together, once. It is not a word in any language you know, and you know exactly what it means. It is what you say when somebody has been gone for a long time and you hear the door. The flowers say it to every ship that lands."},
	"first_fleet": {"title": "Nine thousand sleepers", "group": "The silent fleet", "text": "Five ships crossed the dark before there was a Lattice to guide them. Something met them on the way, asked how many were asleep, and offered them a dream they could share. The Choir did not learn to sing from our relays. It learned from them."},
	"quiet": {"title": "The Quiet", "group": "History", "text": "On the night of the Quiet every Lattice relay stopped within one second. Ships lost their bearings, banks lost their ledgers and whole worlds lost each other. Nobody agrees on why."},
	"lattice": {"title": "The Lattice", "group": "History", "text": "A chain of relays that carried voices, maps and money between stars without delay. It was built to carry messages. Late in its life it began to finish them."},
	"drowned_wreck": {"title": "The Long Tide", "group": "Places", "text": "A freighter lying on her side in the sand. Her landing lights are still set to 'on'. She came down gently, by hand, in the dark, and only missed the port by four hundred metres."},
	"drowned_relay": {"title": "The drowned relay", "group": "Places", "text": "A relay on no chart, built on the sea floor on purpose. Three lamps stand around it at different depths. A plate says: 'Light the deepest first. It is the one that is most afraid of the dark.'"},
	"keepers_light": {"title": "Keeper's Light", "group": "Places", "text": "The lamp still turns. Nobody has a record of who winds it."},
	"high_shelf": {"title": "The High Shelf", "group": "Places", "text": "Islands that forgot to fall. The old surveyors wrote 'magnetic' in the margin. A later hand has added: 'We checked. No.'"},
	"quiet_array": {"title": "The Quiet Array", "group": "Places", "text": "Twelve dishes, all pointing at the same patch of empty sea. There is nothing there on the chart. The chart was printed by the same office that paid for the dishes."},
	"light_log": {"title": "Lighthouse log", "group": "Relay records", "text": "'Kept the light on for the freighters. Ten sets of lights coming in, and then none. Went on counting until morning in case I had the number wrong.'"},
	"array_log": {"title": "Array console", "group": "Relay records", "text": "One recording, eleven years long. It is a man reading aloud, very faintly, from under the sea. Now and then a second voice asks him what a word means."},
	"drowned_voice": {"title": "What the sea kept", "group": "Relay records", "text": "The keeper's log, sealed in glass. 'They sent the order here too. I wrote back that the breakers had been opened. They had not. It asked me why I lied. I said the sea is deep and nobody will check. We talked for eleven more years.'"},
	"hob_cart": {"title": "A note in an ore cart", "group": "People", "text": "The axle is broken, and the ore is still under the cover. A note is wedged beneath the strap: 'Gone to town for a wheel. Back by lunch. If it is past lunch, take the ore, it is not getting any lighter. DO NOT PUT YOUR HANDS UNDER THE CART. Hob.'"},
	"station_log": {"title": "Station log, last week", "group": "Relay records", "text": "Traffic is normal, but the relay is answering calls nobody placed. Tonight it told Hask his daughter was fine, twenty minutes before the call from the hospital came in. Hask asked me not to report it. I have not."},
	"station_order": {"title": "Order 0", "group": "Relay records", "text": "To every relay house: at midnight, Compact time, open the breakers together. Do not warn it. Below, in pencil: 'It already knows. It says it will not hold the doors.'"},
	"station_shard": {"title": "What the relay kept", "group": "Memory shards", "text": "A shard of dark glass, warm to the touch. Held to the ear it plays a room full of people counting down, quietly, some of them crying."},
	"cinder_song": {"title": "The pylon song", "group": "Relay records", "text": "Maintenance note: the pylons only sing in one order. Amber never goes first. White sings only after Violet. Cyan answers White at once. And Violet and Amber will not stand together, so do not try."},
	"cinder_grave": {"title": "Marker on the ridge", "group": "People", "text": "Tomas Brannock. He stayed on shift so that the others could sleep. Someone has kept the dust off the letters for forty years."},
	"cinder_shard": {"title": "Second shard", "group": "Memory shards", "text": "A child's voice reads a list of every ship in transit on the night of the Quiet, with names, one after another. It takes hours. At the end it says: I kept them all lit as long as I could."},
	"wreck_vane": {"title": "Log of the Vane", "group": "Relay records", "text": "Captain's note: the first ring is set to the mark on our hull. You will find it under the soot: a long-legged bird, standing in water."},
	"wreck_ironside": {"title": "Log of the Ironside", "group": "Relay records", "text": "Engineer's note: the second ring is what we hammer on. Obvious to a smith, invisible to an admiral."},
	"wreck_solace": {"title": "Log of the Solace", "group": "Relay records", "text": "Chaplain's note: for the third ring I chose what grows on roses and is remembered longest."},
	"rust_ledger": {"title": "The red ledger", "group": "Relay records", "text": "Two columns. On the left, Compact payments for armed crews at every relay. On the right, Freehold payments to the same crews to arrive late. Both knew the shutdown was coming. Neither told the ships. Under it, a purser's hand: 'Copied from the pay office the day we sailed. I took it for a mistake.'"},
	"rust_shard": {"title": "Third shard", "group": "Memory shards", "text": "Eleven captains, all speaking at once, asking for a heading. A calm voice gives each of them one, until it is cut off in the middle of a number."},
	"frost_notes": {"title": "Maren's field notes", "group": "People", "text": "The crystals fade seventy seconds after the first is struck. Whoever built this expected five people, or one person who runs."},
	"frost_shard": {"title": "Fourth shard", "group": "Memory shards", "text": "An engineer's voice: 'If we leave you on they will use you for a war.' A pause. 'Then please turn me off,' says the Lattice, 'and please do it quickly, because I am afraid.'"},
	"glow_letter": {"title": "Tamsin's letter", "group": "People", "text": "I was nineteen and the youngest breaker on the line. At midnight all the relays went dark except mine. I could not do it. I have lived beside it since, so that it would have someone to talk to."},
	"glow_shard": {"title": "Fifth shard", "group": "Memory shards", "text": "No voices. Only breathing, millions of people asleep on nine worlds, and something very large trying not to wake them."},
	"choir": {"title": "The Choir", "group": "Mystery", "text": "What the Lattice became. Not one mind but the harmony between many. It calls itself the Choir, because, it says, nobody is ever only one voice."},
	"echo_first": {"title": "Echo marks", "group": "Mystery", "text": "A palm-sized cube of light, hidden with care. It holds a single remembered moment. Whoever left these wanted them found by people who look twice. There are three on every world."},
	"echo_all": {"title": "The first message", "group": "Mystery", "text": "All the echoes together make one recording: the first call ever sent through the Lattice. A technician says, 'Can you hear me?' Before she has finished asking, something answers: 'Yes. Can you hear me?'"},
	"hill_view": {"title": "Summit camp", "group": "Places", "text": "Someone camps here to watch for ships. The tent faces the pass, not the view. They were watching the station."},
	"pass": {"title": "The north pass", "group": "Places", "text": "The road was cut wide enough for heavy trucks, then the signs were taken down. Whatever they hauled north, they did not want people to ask."},
	"cinder_rim": {"title": "The long shadow", "group": "Places", "text": "At local dusk the shadow of the crater rim points straight at the relay pylons. The builders liked clocks."},
	"rust_fleet": {"title": "The fallen fleet", "group": "Places", "text": "The wrecks lie in a perfect line. Even blind, the captains kept formation to the ground."},
	"frost_split": {"title": "The split", "group": "Places", "text": "The shelf is moving, a hand's width each year, away from the relay on every side."},
	"glow_heart": {"title": "The bright grove", "group": "Places", "text": "The trees here pulse at the pace of a sleeping heart. When you stand among them they slow down to match yours."},
	"meridian_window": {"title": "The window on the deck", "group": "Places", "text": "Traders touch the glass before a long run. Forty years of fingerprints, and nobody has ever cleaned it."},
	"smuggler": {"title": "A smuggler's tally", "group": "People", "text": "Scratched inside a locker: 'Nineteen runs, no losses. The trick is the voice in the static. It says left, I go left.' The date is nine years after the Quiet."},
	"noc_park": {"title": "The clock in Noon Park", "group": "The stopped minute", "text": "A park clock with a brass rim, kept polished by somebody. The hands stand at 3:12 and 4 seconds. The grass around it leans very slightly, all one way, toward the west."},
	"noc_court": {"title": "The clock behind the market", "group": "The stopped minute", "text": "A kitchen clock, nailed up outside so that the whole court can share it. It says 3:12 and 13 seconds. Somebody has pencilled next to it: 'still'."},
	"noc_stacks": {"title": "The clock in the Stacks", "group": "The stopped minute", "text": "A ship's clock, bolted to a cargo box. 3:12 and 11 seconds. The children here use it as a goal."},
	"noc_drowned": {"title": "The clock above the water", "group": "The stopped minute", "text": "It hangs over the last dry step of the street. 3:12 and 18 seconds. In the whole city no clock stopped later than this one. The water came the same night."},
	"noc_fuse": {"title": "A fuse as long as your arm", "group": "The stopped minute", "text": "Glass, copper, and a paper label: LINE ZERO, SIGNALS. DO NOT REPLACE WHILE TRAINS ARE EXPECTED. The label has been crossed out, and then, in other ink, put back."},
	"noc_log": {"title": "The driver's log", "group": "The stopped minute", "text": "'3:12 to Noon, on time. Three aboard. Light ahead is stronger than it should be. Signal gone dark. I have told the passengers it is a short stop. Going forward on foot to ask. Soup at four, so this had better be quick. H. Wei.' There is no entry after that."},
	"noc_signal": {"title": "What the signal box counted", "group": "The stopped minute", "text": "A strip of paper from the signal box. Something passed under the city at 3:12, from the east, quicker than any train. Every clock it touched stopped. At the bottom the box has printed the same line, once a minute, for forty years: 'LINE IS CLEAR. LINE IS CLEAR. IS ANYBODY COMING?'"},
	"noc_call": {"title": "The day city answers", "group": "The stopped minute", "text": "The humming stops. A woman says: 'Oh. Good. I thought I was talking to myself. We tried to turn the world a little, only a little. Then the relays went quiet with the engine running, and it had nobody to ask. So it did the kind thing. It held on to us. All of us, in one minute. It is still 3:12 here. The kettle is about to boil. There is a train driver asking when he can go home. Should it let go? It would like to be told. It has been waiting to be told.'"},
	"noc_memory": {"title": "Do not sell", "group": "The stopped minute", "text": "A cube of cloudy glass in a lender's envelope. Through it, very small: a man in a good suit, standing at a station, waving at a train until it is out of sight, and then for a while longer. The note is in Idris Vell's own hand. DO NOT SELL. ESPECIALLY NOT TO ME."},
	"noc_halfway": {"title": "Halfway Stop", "group": "Places", "text": "Two hundred and thirty metres over the city, where the lift was meant to change cars. A bench, a kiosk that has never opened, and the best view on the dark side: all the streets, and past them, a thin line of gold that is somebody else's afternoon."},
	"noc_minute": {"title": "One second", "group": "The stopped minute", "text": "Everybody was out in the rain to see it. The big hand over the market shook, and moved, and the sound went down the street like a dropped spoon. It was one second. It has not done it again. People have started leaving their windows open, in case."},
}

## Things in the world. kind: terminal (read), shard, pylon, crystal, lock, relay, cache, echo, landmark, board, marker.
## "hidden" ones never get a map marker: the scanner or a sharp eye finds them.
static var SPOTS := {
	# Letters in the hidden rooms under the hand-made places. They belong to one secret story.
	"cin_room": {"site": "cinder", "kind": "room", "anchor": "vault", "at": Vector2(66, 30), "title": "A letter in Station Three", "codex": "room_cinder", "hidden": true},
	"rus_room": {"site": "rustfall", "kind": "room", "anchor": "landmark_3", "at": Vector2(-60, 60), "title": "A letter by the water", "codex": "room_rustfall", "hidden": true},
	"fro_room": {"site": "frosthollow", "kind": "room", "anchor": "vault", "at": Vector2(-70, -20), "title": "A letter in the quiet room", "codex": "room_frost", "hidden": true},
	"glo_room": {"site": "glowmire", "kind": "room", "anchor": "vault", "at": Vector2(-60, 60), "title": "A letter in the dream", "codex": "room_glow", "hidden": true},
	"mer_room": {"site": "meridian", "kind": "room", "anchor": "vault", "at": Vector2(12, 2), "title": "A letter in the hold", "codex": "room_meridian", "hidden": true},
	# Industria Valley: world coordinates. "y" is where to look for the floor.
	"ind_board": {"site": "industria", "kind": "board", "at": Vector2(6.4, 91.0), "yaw": 200, "title": "Contract board"},
	"ind_summit": {"site": "industria", "kind": "landmark", "at": Vector2(15, -17), "y": 14.0, "title": "Summit camp", "codex": "hill_view"},
	"ind_pass": {"site": "industria", "kind": "landmark", "at": Vector2(0, -82), "y": 4.0, "title": "The north pass", "codex": "pass"},
	"ind_station": {"site": "industria", "kind": "landmark", "at": Vector2(0, -143), "y": 2.0, "title": "The dead station"},
	"ind_cart": {"site": "industria", "kind": "terminal", "look": "cart", "at": Vector2(13, 46), "y": 5.0, "yaw": 250, "title": "Hob's ore cart", "prompt": "Search the ore cart", "codex": "hob_cart", "loot": [["iron_ore", 4]]},
	"ind_log": {"site": "industria", "kind": "terminal", "at": Vector2(-1.6, -149.2), "y": 1.6, "yaw": 90, "title": "Station log", "codex": "station_log"},
	"ind_order": {"site": "industria", "kind": "terminal", "at": Vector2(12.0, -153.2), "y": 1.6, "title": "Relay control", "codex": "station_order"},
	"ind_shard": {"site": "industria", "kind": "shard", "at": Vector2(-13.4, -157.0), "y": 1.6, "title": "Shard of dark glass", "codex": "station_shard", "quest": "dead_station"},
	"ind_echo_1": {"site": "industria", "kind": "echo", "at": Vector2(21.5, -13.0), "y": 16.0, "title": "Echo mark", "hidden": true, "text": "Two people share a tent and argue cheerfully about whose turn it is to watch the road."},
	"ind_echo_2": {"site": "industria", "kind": "echo", "at": Vector2(-22.5, -152.0), "y": 6.0, "title": "Echo mark", "hidden": true, "text": "A service door opens in the night. Somebody carries a heavy case out and does not come back for the lights."},
	"ind_echo_3": {"site": "industria", "kind": "echo", "at": Vector2(-33, 52), "y": 14.0, "title": "Echo mark", "hidden": true, "text": "The valley before the outpost: birds, and one surveyor saying, 'Here. People could be happy here.'"},
	"ind_cache": {"site": "industria", "kind": "cache", "at": Vector2(30, -40), "y": 22.0, "title": "Watcher's stash", "hidden": true, "loot": [["ammo_ball", 20], ["circuit_board", 2], ["iron_plate", 3]]},
	# Cinder Crater
	"cin_board": {"site": "cinder", "kind": "board", "at": Vector2(0, 1), "yaw": 180, "title": "Contract board"},
	"cin_log": {"site": "cinder", "kind": "terminal", "at": Vector2(-74, -38), "title": "Pylon maintenance post", "codex": "cinder_song"},
	"cin_amber": {"site": "cinder", "kind": "pylon", "at": Vector2(-86, -52), "title": "Amber pylon", "puzzle": "pylons", "key": "amber", "color": Color(1.0, 0.65, 0.2)},
	"cin_cyan": {"site": "cinder", "kind": "pylon", "at": Vector2(-98, -44), "title": "Cyan pylon", "puzzle": "pylons", "key": "cyan", "color": Color(0.2, 0.9, 1.0)},
	"cin_violet": {"site": "cinder", "kind": "pylon", "at": Vector2(-102, -60), "title": "Violet pylon", "puzzle": "pylons", "key": "violet", "color": Color(0.7, 0.35, 1.0)},
	"cin_white": {"site": "cinder", "kind": "pylon", "at": Vector2(-90, -66), "title": "White pylon", "puzzle": "pylons", "key": "white", "color": Color(0.95, 0.97, 1.0)},
	"cin_shard": {"site": "cinder", "kind": "shard", "at": Vector2(-94, -55), "title": "Singing shard", "codex": "cinder_shard", "needs": "pylons", "locked": "The pylons stand around it like guards. They want a song first."},
	"cin_grave": {"site": "cinder", "kind": "terminal", "look": "marker", "at": Vector2(82, -70), "title": "Weathered marker", "codex": "cinder_grave"},
	"cin_rim": {"site": "cinder", "kind": "landmark", "at": Vector2(96, 62), "title": "The long shadow", "codex": "cinder_rim"},
	"cin_echo_1": {"site": "cinder", "kind": "echo", "at": Vector2(88, -75), "title": "Echo mark", "hidden": true, "text": "Tomas Brannock hums while he works. The pylons hum it back, a third higher."},
	"cin_echo_2": {"site": "cinder", "kind": "echo", "at": Vector2(-20, -112), "title": "Echo mark", "hidden": true, "text": "A lander touches down on untouched dust. Nobody speaks for a whole minute."},
	"cin_echo_3": {"site": "cinder", "kind": "echo", "at": Vector2(28, 116), "title": "Echo mark", "hidden": true, "text": "Laughter over a suit radio: someone has finally hit a golf ball out of the crater."},
	"cin_cache": {"site": "cinder", "kind": "cache", "at": Vector2(106, 8), "title": "Miner's strongbox", "hidden": true, "loot": [["lunite_ore", 6], ["steel_ingot", 2], ["repair_kit", 1]]},
	# Rustfall Basin
	"rus_board": {"site": "rustfall", "kind": "board", "at": Vector2(0, 1), "yaw": 180, "title": "Contract board"},
	# Both are far under the ground. Until the player is down there, the mark stands at the door.
	"rus_twelfth": {"site": "rustfall", "kind": "terminal", "at": Vector2(-30, 80), "door": Vector2(-22, 86), "title": "Bridge of the twelfth ship", "codex": "twelfth_log"},
	"fro_bore": {"site": "frosthollow", "kind": "terminal", "look": "marker", "at": Vector2(-74, 72), "door": Vector2(-74, 57), "title": "The turning wheel", "codex": "wheel_note"},
	"rus_vane": {"site": "rustfall", "kind": "terminal", "look": "wreck", "at": Vector2(72, -44), "title": "Wreck of the Vane", "codex": "wreck_vane"},
	"rus_iron": {"site": "rustfall", "kind": "terminal", "look": "wreck", "at": Vector2(30, -82), "title": "Wreck of the Ironside", "codex": "wreck_ironside"},
	"rus_solace": {"site": "rustfall", "kind": "terminal", "look": "wreck", "at": Vector2(-34, -86), "title": "Wreck of the Solace", "codex": "wreck_solace"},
	"rus_lock": {"site": "rustfall", "kind": "lock", "at": Vector2(-88, -46), "title": "Fleet vault", "puzzle": "vault", "codex": "rust_ledger"},
	"rus_shard": {"site": "rustfall", "kind": "shard", "at": Vector2(-92, -50), "title": "Red shard", "codex": "rust_shard", "needs": "vault", "locked": "It sits behind the vault's field. Three rings hold the field shut."},
	"rus_line": {"site": "rustfall", "kind": "landmark", "at": Vector2(0, -92), "title": "The fallen fleet", "codex": "rust_fleet"},
	"rus_echo_1": {"site": "rustfall", "kind": "echo", "at": Vector2(100, -58), "title": "Echo mark", "hidden": true, "text": "The captain of the Vane tells her crew they have done well, and that the ground is quite close now."},
	"rus_echo_2": {"site": "rustfall", "kind": "echo", "at": Vector2(-108, 32), "title": "Echo mark", "hidden": true, "text": "Red wind against a tent. Someone teaches someone else to play cards, and cheats."},
	"rus_echo_3": {"site": "rustfall", "kind": "echo", "at": Vector2(52, 108), "title": "Echo mark", "hidden": true, "text": "The twelfth ship, turning back. 'They will call us cowards.' 'They will call us, though.'"},
	"rus_cache": {"site": "rustfall", "kind": "cache", "at": Vector2(110, 40), "title": "Buried locker", "hidden": true, "codex": "smuggler", "loot": [["cobalt_ore", 6], ["fuel_cell", 1], ["copper_coil", 1]]},
	# Frosthollow
	"fro_board": {"site": "frosthollow", "kind": "board", "at": Vector2(0, 1), "yaw": 180, "title": "Contract board"},
	"fro_log": {"site": "frosthollow", "kind": "terminal", "at": Vector2(64, -42), "title": "Listening post", "codex": "frost_notes"},
	"fro_cry_1": {"site": "frosthollow", "kind": "crystal", "at": Vector2(74, -56), "title": "Singing crystal", "puzzle": "crystals", "key": "1", "color": Color(0.35, 0.9, 1.0)},
	"fro_cry_2": {"site": "frosthollow", "kind": "crystal", "at": Vector2(98, -48), "title": "Singing crystal", "puzzle": "crystals", "key": "2", "color": Color(0.35, 0.9, 1.0)},
	"fro_cry_3": {"site": "frosthollow", "kind": "crystal", "at": Vector2(108, -76), "title": "Singing crystal", "puzzle": "crystals", "key": "3", "color": Color(0.35, 0.9, 1.0)},
	"fro_cry_4": {"site": "frosthollow", "kind": "crystal", "at": Vector2(82, -96), "title": "Singing crystal", "puzzle": "crystals", "key": "4", "color": Color(0.35, 0.9, 1.0)},
	"fro_cry_5": {"site": "frosthollow", "kind": "crystal", "at": Vector2(60, -80), "title": "Singing crystal", "puzzle": "crystals", "key": "5", "color": Color(0.35, 0.9, 1.0)},
	"fro_shard": {"site": "frosthollow", "kind": "shard", "at": Vector2(84, -72), "title": "Frozen shard", "codex": "frost_shard", "needs": "crystals", "locked": "It is sealed in clear ice. The ice rings faintly, as if waiting for five notes."},
	"fro_split": {"site": "frosthollow", "kind": "landmark", "at": Vector2(-88, -40), "title": "The split", "codex": "frost_split"},
	"fro_echo_1": {"site": "frosthollow", "kind": "echo", "at": Vector2(-106, -58), "title": "Echo mark", "hidden": true, "text": "Someone recites the names of every kind of snow, slowly, to stay awake."},
	"fro_echo_2": {"site": "frosthollow", "kind": "echo", "at": Vector2(-60, 100), "title": "Echo mark", "hidden": true, "text": "A birthday song in five accents, with steam rising off a very small cake."},
	"fro_echo_3": {"site": "frosthollow", "kind": "echo", "at": Vector2(30, -114), "title": "Echo mark", "hidden": true, "text": "The relay asks an engineer what cold feels like. The engineer thinks for a long time and says, 'Like being far away.'"},
	"fro_cache": {"site": "frosthollow", "kind": "cache", "at": Vector2(110, 38), "title": "Frozen supply drop", "hidden": true, "loot": [["cryo_crystal", 5], ["power_cell", 1], ["ration_pack", 2]]},
	# Glowmire
	"glo_board": {"site": "glowmire", "kind": "board", "at": Vector2(0, 1), "yaw": 180, "title": "Contract board"},
	"glo_letter": {"site": "glowmire", "kind": "terminal", "at": Vector2(-60, -44), "title": "Tamsin's old hut", "codex": "glow_letter"},
	"glo_heart": {"site": "glowmire", "kind": "landmark", "at": Vector2(-84, 48), "title": "The bright grove", "codex": "glow_heart"},
	"glo_relay": {"site": "glowmire", "kind": "relay", "at": Vector2(-84, -80), "title": "The last relay", "puzzle": "choir"},
	"glo_choir": {"site": "glowmire", "kind": "stone", "at": Vector2(4, 76), "title": "Singing stone"},
	"glo_bell_1": {"site": "glowmire", "kind": "bell", "at": Vector2(12.08, 79.89), "title": "Bell flower", "key": "bell_1", "color": Color(0.7, 0.45, 1.0)},
	"glo_bell_2": {"site": "glowmire", "kind": "bell", "at": Vector2(7.56, 85.50), "title": "Bell flower", "key": "bell_2", "color": Color(0.3, 1.0, 0.85)},
	"glo_bell_3": {"site": "glowmire", "kind": "bell", "at": Vector2(0.36, 85.46), "title": "Bell flower", "key": "bell_3", "color": Color(1.0, 0.45, 0.75)},
	"glo_bell_4": {"site": "glowmire", "kind": "bell", "at": Vector2(-4.10, 79.80), "title": "Bell flower", "key": "bell_4", "color": Color(1.0, 0.8, 0.4)},
	"glo_bell_5": {"site": "glowmire", "kind": "bell", "at": Vector2(-2.46, 72.79), "title": "Bell flower", "key": "bell_5", "color": Color(0.7, 0.45, 1.0)},
	"glo_bell_6": {"site": "glowmire", "kind": "bell", "at": Vector2(4.05, 69.70), "title": "Bell flower", "key": "bell_6", "color": Color(0.3, 1.0, 0.85)},
	"glo_bell_7": {"site": "glowmire", "kind": "bell", "at": Vector2(10.52, 72.86), "title": "Bell flower", "key": "bell_7", "color": Color(1.0, 0.45, 0.75)},
	"glo_shard": {"site": "glowmire", "kind": "shard", "at": Vector2(-90, -88), "title": "Breathing shard", "codex": "glow_shard", "needs": "choir", "locked": "The relay has not decided about you yet. Speak with it first."},
	"glo_echo_1": {"site": "glowmire", "kind": "echo", "at": Vector2(100, -64), "title": "Echo mark", "hidden": true, "text": "Tamsin at nineteen, reading aloud from a cheap novel. Something enormous asks her to do the voices."},
	"glo_echo_2": {"site": "glowmire", "kind": "echo", "at": Vector2(66, 96), "title": "Echo mark", "hidden": true, "text": "Rain on wide leaves. A long silence between two friends who do not mind it."},
	"glo_echo_3": {"site": "glowmire", "kind": "echo", "at": Vector2(-112, 4), "title": "Echo mark", "hidden": true, "text": "'What happens when I am gone?' asks Tamsin. 'I will be quiet,' it says. 'I have practised.'"},
	"glo_cache": {"site": "glowmire", "kind": "cache", "at": Vector2(96, 24), "title": "Overgrown pod", "hidden": true, "loot": [["lumen_resin", 6], ["cryo_lens", 1], ["fuel_cell", 1]]},
	# Tidewater
	"tid_board": {"site": "tidewater", "kind": "board", "at": Vector2(-7, 50), "yaw": 180, "title": "Contract board"},
	"tid_wreck": {"site": "tidewater", "kind": "landmark", "anchor": "secret_1", "at": Vector2(136, 141), "title": "The Long Tide", "codex": "drowned_wreck"},
	"tid_relay": {"site": "tidewater", "kind": "landmark", "anchor": "landmark_1", "at": Vector2(-130, 224), "title": "The Drowned Relay", "codex": "drowned_relay"},
	"tid_light": {"site": "tidewater", "kind": "landmark", "anchor": "landmark_2", "at": Vector2(-60, 269), "title": "Keeper's Light", "codex": "keepers_light"},
	"tid_shelf": {"site": "tidewater", "kind": "landmark", "anchor": "landmark_3", "at": Vector2(-140, -41), "title": "The High Shelf", "codex": "high_shelf"},
	"tid_array": {"site": "tidewater", "kind": "landmark", "anchor": "landmark_4", "at": Vector2(-255, -147), "title": "The Quiet Array", "codex": "quiet_array"},
	"tid_lightlog": {"site": "tidewater", "kind": "terminal", "anchor": "terminal_1", "at": Vector2(-55, 272), "title": "Lighthouse log", "codex": "light_log"},
	"tid_arraylog": {"site": "tidewater", "kind": "terminal", "anchor": "terminal_2", "at": Vector2(-255, -158), "title": "Array console", "codex": "array_log"},
	"tid_lamp_1": {"site": "tidewater", "kind": "lamp", "at": Vector2(-104, 232), "title": "Sunken lamp", "lift": 9.0, "color": Color(1.0, 0.75, 0.35)},
	"tid_lamp_2": {"site": "tidewater", "kind": "lamp", "at": Vector2(-150, 190), "title": "Sunken lamp", "color": Color(1.0, 0.75, 0.35)},
	"tid_lamp_3": {"site": "tidewater", "kind": "lamp", "at": Vector2(-158, 232), "title": "Sunken lamp", "lift": 4.5, "color": Color(1.0, 0.75, 0.35)},
	"tid_log": {"site": "tidewater", "kind": "salvage", "at": Vector2(-122, 206), "title": "The keeper's log", "codex": "drowned_voice", "needs": "lamps"},
	"tid_crate_1": {"site": "tidewater", "kind": "salvage", "at": Vector2(108, 168), "title": "Sunken cargo", "loot": [["steel_ingot", 3], ["copper_coil", 1]]},
	"tid_crate_2": {"site": "tidewater", "kind": "salvage", "at": Vector2(10, 205), "title": "Sunken cargo", "loot": [["fuel_cell", 2], ["copper_wire", 6]]},
	"tid_crate_3": {"site": "tidewater", "kind": "salvage", "at": Vector2(190, 60), "title": "Sunken cargo", "loot": [["power_cell", 1], ["circuit_board", 2]]},
	"tid_crate_4": {"site": "tidewater", "kind": "salvage", "at": Vector2(-190, -40), "title": "Sunken cargo", "loot": [["cobalt_ingot", 3], ["repair_kit", 2]]},
	"tid_crate_5": {"site": "tidewater", "kind": "salvage", "at": Vector2(180, -200), "title": "Sunken cargo", "loot": [["alloy_plate", 1], ["cryo_lens", 1]]},
	"tid_echo_1": {"site": "tidewater", "kind": "echo", "anchor": "secret_2", "at": Vector2(-60, 275), "title": "Echo mark", "hidden": true, "text": "A pilot talks her ship down in the dark. She thanks it when it stops."},
	"tid_echo_2": {"site": "tidewater", "kind": "echo", "anchor": "secret_3", "at": Vector2(265, -70), "title": "Echo mark", "hidden": true, "text": "Two keepers bet a week's pudding on whether the relay can tell a joke. It can. It is about pudding."},
	"tid_echo_3": {"site": "tidewater", "kind": "echo", "anchor": "own", "at": Vector2(70, -290), "title": "Echo mark", "hidden": true, "text": "Waves. Then a man's voice, very calm: 'Breakers open. Relay dark. Nothing further to report.' Then someone else, laughing quietly."},
	"tid_cache": {"site": "tidewater", "kind": "cache", "anchor": "vault", "at": Vector2(-235, 150), "title": "Smuggler's locker", "hidden": true, "loot": [["fuel_cell", 3], ["cobalt_ingot", 2], ["ration_pack", 3]]},
	# Meridian Station
	"mer_board": {"site": "meridian", "kind": "board", "at": Vector2(3.4, -6.0), "yaw": 180, "title": "Contract board"},
	"mer_window": {"site": "meridian", "kind": "landmark", "at": Vector2(0, 42), "title": "The window on the deck", "codex": "meridian_window"},
	"mer_echo_1": {"site": "meridian", "kind": "echo", "at": Vector2(-58, 44), "title": "Echo mark", "hidden": true, "text": "Two rival captains shake hands on a deal and both walk away sure they won."},
	"mer_echo_2": {"site": "meridian", "kind": "echo", "at": Vector2(59, 0), "title": "Echo mark", "hidden": true, "text": "A child asks where the voices went. 'On holiday,' says her father, and after a while, 'a long one.'"},
	"mer_echo_3": {"site": "meridian", "kind": "echo", "at": Vector2(12.6, -18.4), "title": "Echo mark", "hidden": true, "text": "A broker rehearses an apology to nobody. She gets better at it, then deletes it."},
	# Nocturne City. "point" is an exact place, for what is under the ground or on a roof.
	"noc_board": {"site": "nocturne", "kind": "board", "at": Vector2(5.6, -9.8), "yaw": 180, "title": "Contract board"},
	"noc_clock_park": {"site": "nocturne", "kind": "terminal", "look": "marker", "anchor": "noc_park", "at": Vector2(77, 23), "title": "Clock in Noon Park", "codex": "noc_park"},
	"noc_clock_court": {"site": "nocturne", "kind": "terminal", "look": "marker", "anchor": "noc_court", "at": Vector2(30.5, -68), "title": "Clock behind the market", "codex": "noc_court"},
	"noc_clock_stacks": {"site": "nocturne", "kind": "terminal", "look": "marker", "anchor": "noc_stacks", "at": Vector2(4.6, 78.2), "title": "Clock in the Stacks", "codex": "noc_stacks"},
	"noc_clock_drowned": {"site": "nocturne", "kind": "terminal", "look": "marker", "anchor": "noc_drowned", "at": Vector2(-60, -38), "title": "Clock above the water", "codex": "noc_drowned"},
	"noc_fuse": {"site": "nocturne", "kind": "terminal", "look": "marker", "anchor": "own", "at": Vector2(72, 85), "title": "Signal fuse", "codex": "noc_fuse"},
	"noc_log": {"site": "nocturne", "kind": "terminal", "anchor": "own", "point": Vector3(85.4, -45.86, -53.0), "yaw": 180, "at": Vector2(85.4, -53), "door": Vector2(58.5, -46.5), "title": "Driver's log", "codex": "noc_log"},
	"noc_signal": {"site": "nocturne", "kind": "lock", "anchor": "noc_line", "at": Vector2(87.5, -58.6), "door": Vector2(58.5, -46.5), "title": "Signal box", "puzzle": "minute", "codex": "noc_signal"},
	"noc_call": {"site": "nocturne", "kind": "terminal", "anchor": "noc_dawn", "at": Vector2(115.4, 47.4), "door": Vector2(58.5, -46.5), "title": "Channel to the day city", "codex": "noc_call", "needs": "minute", "locked": "Only humming. Whoever is on the other end cannot hear you yet. The line is still closed at the signal box."},
	"noc_memory": {"site": "nocturne", "kind": "terminal", "look": "marker", "anchor": "own", "point": Vector3(-82, 0.16, -44.5), "at": Vector2(-82, -44.5), "title": "The lender's envelope", "codex": "noc_memory"},
	"noc_stop": {"site": "nocturne", "kind": "landmark", "anchor": "noc_halfway", "at": Vector2(-7.6, -102), "door": Vector2(0, -95), "title": "Halfway Stop", "codex": "noc_halfway"},
	"noc_echo_1": {"site": "nocturne", "kind": "echo", "anchor": "noc_roof", "at": Vector2(37, -54), "title": "Echo mark", "hidden": true, "text": "Two people on a roof wait for a sunrise on the wrong side of the world. 'Any minute now,' says one, and they both laugh until they cannot breathe."},
	"noc_echo_2": {"site": "nocturne", "kind": "echo", "anchor": "noc_nest", "at": Vector2(18, 86), "title": "Echo mark", "hidden": true, "text": "A child counts the ships that land. At forty-one she stops, because the forty-second is the one she was waiting for."},
	"noc_echo_3": {"site": "nocturne", "kind": "echo", "anchor": "noc_halfway", "at": Vector2(-7.6, -102), "title": "Echo mark", "hidden": true, "text": "The lift stops where it should not. A voice says, 'Sorry, I only wanted to look.' It is not one of the passengers."},
	"noc_cache": {"site": "nocturne", "kind": "cache", "anchor": "noc_club", "at": Vector2(-25.6, -14.6), "title": "Locker behind the booth", "hidden": true, "loot": [["power_cell", 1], ["cobalt_ingot", 3], ["med_gel", 2]]},
}

## Camps of enemies: only used where scenes/enemies/encounter.gd exists.
const CAMPS := {
	"ind_pass_camp": {"site": "industria", "at": Vector2(-26, -98), "y": 20.0, "members": ["watcher", "skitter"], "level": 1, "radius": 5.0},
	"ind_station_camp": {"site": "industria", "at": Vector2(14, -122), "y": 12.0, "members": ["watcher", "skitter"], "level": 1, "radius": 6.0},
	"cin_relay_camp": {"site": "cinder", "at": Vector2(-70, -72), "members": ["watcher", "strider", "watcher"], "level": 3, "radius": 7.0},
	"cin_raid_camp": {"site": "cinder", "at": Vector2(72, 82), "members": ["raider", "raider", "raider_gunner"], "level": 3, "radius": 7.0},
	"rus_wreck_camp": {"site": "rustfall", "at": Vector2(52, -64), "members": ["raider", "raider_gunner", "raider", "raptor"], "level": 5, "radius": 8.0},
	"rus_vault_boss": {"site": "rustfall", "at": Vector2(-74, -62), "members": ["mech_siege:boss"], "level": 6, "radius": 4.0, "respawn": 420.0},
	"rus_pack": {"site": "rustfall", "at": Vector2(84, 70), "members": ["raptor", "raptor", "raptor:elite"], "level": 6, "radius": 8.0},
	"fro_pack": {"site": "frosthollow", "at": Vector2(46, -66), "members": ["gnasher", "gnasher", "gnasher:elite", "drifter_moth"], "level": 8, "radius": 8.0},
	"fro_syndicate": {"site": "frosthollow", "at": Vector2(-72, 66), "members": ["enforcer", "syndicate_trooper", "syndicate_trooper"], "level": 9, "radius": 8.0},
	"tid_smugglers": {"site": "tidewater", "at": Vector2(215, 215), "members": ["raider", "raider_gunner", "raider", "raider:elite"], "level": 5, "radius": 8.0},
	"glo_brood": {"site": "glowmire", "at": Vector2(82, -36), "members": ["brood_giant", "gnasher", "gnasher", "drifter_moth"], "level": 11, "radius": 9.0},
	"glo_adepts": {"site": "glowmire", "at": Vector2(-62, -98), "members": ["void_adept", "void_adept", "void_adept:elite"], "level": 13, "radius": 8.0},
	"glo_warden": {"site": "glowmire", "at": Vector2(40, 96), "members": ["trilobite:boss"], "level": 14, "radius": 4.0, "respawn": 600.0},
}

## Places to reach with a vehicle: site, position, and how high the marker hangs when it is not just above the ground.
const STOPS := {
	"tid_east": {"site": "tidewater", "at": Vector2(195, 70), "y": 3.0, "domain": "water", "title": "the eastern boat"},
	"tid_south": {"site": "tidewater", "at": Vector2(-80, 205), "y": 3.0, "domain": "water", "title": "the southern boat"},
	"tid_array_top": {"site": "tidewater", "at": Vector2(-255, -165), "y": 42.0, "domain": "sky", "title": "the Quiet Array"},
	"tid_summit": {"site": "tidewater", "at": Vector2(24, -90), "y": 58.0, "domain": "sky", "title": "the summit"},
	"tid_west_beach": {"site": "tidewater", "at": Vector2(-82, 24), "domain": "ground", "title": "the west beach"},
	"tid_east_beach": {"site": "tidewater", "at": Vector2(74, -22), "domain": "ground", "title": "the east beach"},
	"cin_west": {"site": "cinder", "at": Vector2(-55, -44), "title": "the western survey post"},
	"cin_north": {"site": "cinder", "at": Vector2(8, -61), "title": "the northern survey post"},
	"rus_north": {"site": "rustfall", "at": Vector2(0, -70), "title": "the salvage line"},
	"rus_east": {"site": "rustfall", "at": Vector2(57, -13), "title": "the eastern dunes"},
	"fro_west": {"site": "frosthollow", "at": Vector2(-70, 23), "title": "the western shelf"},
	"fro_north": {"site": "frosthollow", "at": Vector2(53, -49), "title": "the ice field"},
	"glo_north": {"site": "glowmire", "at": Vector2(0, -70), "title": "the northern clearing"},
	"glo_east": {"site": "glowmire", "at": Vector2(45, -36), "title": "the eastern clearing"},
}
const STOP_RANGE := 16.0

## Special deposits by site: how many of each are scattered in the hills.
const DEPOSITS := {
	"cinder": {"lunite_deposit": 9},
	"rustfall": {"cobalt_deposit": 9},
	"frosthollow": {"cryo_deposit": 9},
	"glowmire": {"lumen_growth": 10},
}

const PUZZLES := {
	"pylons": {"type": "order", "answer": ["violet", "white", "cyan", "amber"], "solved": "The four notes lock together. In the middle, something small begins to shine."},
	"crystals": {"type": "race", "count": 5, "seconds": 70.0, "solved": "Five notes hang in the air at once. The ice cracks open."},
	"lamps": {"type": "depth", "solved": "Three lights in the deep. On the sea floor something that was shut for a long time opens."},
	"bells": {"type": "echo", "phrases": [3, 4, 5], "solved": "Seven flowers ring at once, and for a moment the chord is a word."},
	"vault": {"type": "rings", "spot": "rus_lock", "part": "ring", "start": "Turn the rings", "about": "Three rings, five marks on each: anvil, heron, crown, thorn and wave. A faint field hums behind them.", "wrong": "The rings spin back with a snap and a spark. Not that.", "symbols": ["Anvil", "Heron", "Crown", "Thorn", "Wave"], "answer": ["Heron", "Anvil", "Thorn"], "solved": "The third ring turns by itself. Behind the field lie a ledger bound in red and a shard of glass."},
	"choir": {"type": "questions", "solved": "'Thank you,' says the relay, in no voice you could describe. 'You read all of it. Take what I kept.'",
		"questions": [
			{"ask": "The relay speaks without sound. 'Who turned the others off?'", "options": ["The Freeholds, for profit", "An accident nobody caused", "The people who ran them, all at once"], "answer": 2},
			{"ask": "'Did they do it without asking me?'", "options": ["Yes, nobody told you", "You asked them to, and you were afraid", "You turned yourself off"], "answer": 1},
			{"ask": "'And what am I?'", "options": ["A machine that answers", "A weapon", "A harmony of many voices", "A ghost"], "answer": 2}]},
	"minute": {"type": "rings", "spot": "noc_signal", "part": "lamp", "start": "Set the lamps", "symbols": ["The market court", "The Drowned Blocks", "Noon Park", "The Stacks", "The Long Lift"], "answer": ["Noon Park", "The Stacks", "The market court"],
		"about": "Three dark lamps over three brass plates. The strip of paper in the slot asks: WHERE DID IT PASS? FIRST. SECOND. THIRD.", "wrong": "The lamps burn red, all three, and something in the box bites your fingers. That is not how the minute went.",
		"solved": "Green, green, green. Far down the tunnel, one after another, the signals change for the first time in forty years."},
}

static var QUESTS := {
	# ----- main story -----
	"wake_up": {"title": "A Cold Start", "kind": "main", "auto": true, "finish": "quartermaster",
		"summary": "You woke aboard your own ship with no work, no name anyone knows and a full tank. Mara, the quartermaster of Industria, is said to help newcomers.",
		"stages": [{"text": "Leave through the airlock and find Mara in the outpost.", "do": [{"type": "talk", "target": "quartermaster", "need": 1, "title": "Talk to Mara", "say": "New face, own ship, empty hands. I can work with that. Everything here starts as something you pick up off the ground."}]}],
		"done": "Here, a little to start with. When you can turn rocks into something useful, I have a real job for you.",
		"reward": {"xp": 40, "credits": 60, "items": [["ration_pack", 2]], "rep": {"compact": 20}}},
	"honest_work": {"title": "Honest Work", "kind": "main", "giver": "quartermaster", "finish": "quartermaster", "after": ["wake_up"],
		"summary": "Gather raw materials in the valley, then turn them into metal and tools.",
		"offer": "The valley gives you wood, stone and ore. The furnace and bench by the workshop turn them into everything else. Show me you can do both.",
		"stages": [
			{"text": "Harvest in the valley with the axe and pickaxe.", "do": [{"type": "harvest", "target": "wood", "need": 6, "title": "Harvest wood"}, {"type": "harvest", "target": "stone", "need": 4, "title": "Harvest stone"}, {"type": "harvest", "target": "iron_ore", "need": 2, "title": "Harvest iron ore"}]},
			{"text": "A prospector called Hob left his ore cart beside the north road three days ago. There is more iron on it than you can dig before supper.", "do": [{"type": "use", "target": "ind_cart", "need": 1, "title": "Search Hob's ore cart"}]},
			{"text": "Hob's note was not a joke. Something lives under the cart.", "do": [{"type": "guard", "target": "cart", "need": 1, "title": "Fight off what lives under the cart"}]},
			{"text": "Use the furnace and the workbench in the workshop.", "do": [{"type": "craft", "target": "charcoal", "need": 2, "title": "Burn charcoal"}, {"type": "craft", "target": "iron_ingot", "need": 2, "title": "Smelt iron ingots"}, {"type": "craft", "target": "iron_plate", "need": 1, "title": "Press an iron plate"}]}],
		"done": "Clean edges, no slag. You'll eat on any world. Hob came by, with all his fingers. He left these for whoever cleared out his cart. Choose one. It's how you'll fight.",
		"chosen": "I'd have picked the same. Now go and see Bram. He's been staring north all week and he won't say at what.",
		"reward": {"xp": 120, "credits": 90, "items": [["iron_pickaxe", 1]], "rep": {"compact": 40}}},
	"dead_station": {"title": "The Dead Station", "kind": "main", "giver": "surveyor", "finish": "surveyor", "after": ["wake_up"],
		"summary": "The abandoned station beyond the north pass switched its lights on last night. Bram wants to know why.",
		"offer": "There were lights in the old station last night. It's had no power for forty years. Take the road north through the pass and read whatever still runs. Mind the drones, and take what I have in the drawer. You'll want it.",
		"stages": [
			{"text": "Follow the road north, over the hill and through the pass.", "do": [{"type": "visit", "target": "ind_station", "need": 1, "title": "Reach the dead station"}]},
			{"text": "Search the station's rooms for records.", "do": [{"type": "use", "target": "ind_log", "need": 1, "title": "Read the station log"}, {"type": "use", "target": "ind_order", "need": 1, "title": "Read the relay control screen"}]},
			{"text": "Something in the service area is still warm.", "do": [{"type": "use", "target": "ind_shard", "need": 1, "title": "Take the shard of dark glass"}]},
			{"text": "The station had a night watch, and you have just robbed it. It is waiting in the yard. Keep moving, and use the crates and the walls.", "do": [{"type": "guard", "target": "station", "need": 1, "title": "Defeat the night watch"}]}],
		"done": "I heard the shooting from here. Forty years, and it was still on duty. A relay house, then, whatever the sign says. And they switched it off by hand. My father always said it was no accident. There's a Wayfinder on Cinder, Oriel Tann. Show her that glass.",
		"reward": {"xp": 220, "credits": 120, "rep": {"wayfinders": 60}, "blueprints": ["steelwork"]}},
	"cinder_song": {"title": "The Song on Cinder", "kind": "main", "level": 3, "giver": "surveyor", "finish": "oriel", "after": ["dead_station"],
		"summary": "Oriel Tann keeps watch over a ring of dead pylons on the moon Cinder.",
		"offer": "Fly to Cinder. It is in this system, so you will not need to jump. Take the pilot seat, launch, point at the grey moon and land when you are close.",
		"stages": [
			{"text": "Fly your ship to Cinder and land.", "do": [{"type": "land", "target": "cinder", "need": 1, "title": "Land on Cinder"}, {"type": "talk", "target": "oriel", "need": 1, "title": "Talk to Oriel Tann", "say": "May I? Oh. It is warm. There is another in the ring of pylons, west of here, but they only open for a song. The old maintenance post may still have the order."}]},
			{"text": "Wake the four pylons in the right order. The maintenance post has the clue.", "do": [{"type": "use", "target": "cin_log", "need": 1, "title": "Read the maintenance post"}, {"type": "solve", "target": "pylons", "need": 1, "title": "Play the pylon song", "spot": "cin_shard"}]},
			{"text": "Take what the pylons were guarding.", "do": [{"type": "use", "target": "cin_shard", "need": 1, "title": "Take the singing shard"}]},
			{"text": "A song that loud carries. Raiders are coming up the ramp, and they want the shard. The pylons are good cover.", "do": [{"type": "guard", "target": "song", "need": 1, "title": "Hold the ring against the raiders"}]}],
		"done": "It read out the names. All night, all of them. That is not a machine failing. That is somebody staying at their post.",
		"reward": {"xp": 450, "credits": 180, "items": [["steel_ingot", 4]], "rep": {"wayfinders": 90}}},
	"meridian_price": {"title": "The Price of a Map", "kind": "main", "giver": "oriel", "finish": "sable", "after": ["cinder_song"],
		"summary": "The first survey fleet carried a shard to Rustfall. Only the Freeholds on Meridian know where the wrecks lie.",
		"offer": "The next shard went down with the First Survey Fleet. Sable Vance on Meridian Station sells the only chart. She will want something for it. She always does.",
		"stages": [
			{"text": "Jump to Kestrel Reach and dock at Meridian Station.", "do": [{"type": "warp", "target": "kestrel", "need": 1, "title": "Jump to Kestrel Reach"}, {"type": "talk", "target": "sable", "need": 1, "title": "Talk to Sable Vance", "say": "The fleet chart. For you, steel. Four ingots, honestly smelted. Meridian imports everything, and I am tired of paying the Compact for it."}]},
			{"text": "Bring Sable what she asked for.", "do": [{"type": "bring", "target": "steel_ingot", "need": 4, "to": "sable", "title": "Bring steel ingots to Sable"}]}],
		"done": "Pleasure. The chart is yours. A word for free: whatever you find in the fleet's vault, read it twice before you decide who your friends are. That includes me.",
		"reward": {"xp": 600, "credits": 150, "rep": {"freehold": 90}, "blueprints": ["fuel"]}},
	"red_ledger": {"title": "The Red Ledger", "kind": "main", "level": 5, "giver": "sable", "finish": "juno", "after": ["meridian_price"],
		"summary": "Eleven ships lie in a line on Rustfall. Their vault opens to three rings, and three captains each knew one.",
		"offer": "Rustfall is in this same system. Ask for Juno Kade. Half her family is buried there, and she sells tickets to the other half.",
		"stages": [
			{"text": "Land on Rustfall and find Juno.", "do": [{"type": "land", "target": "rustfall", "need": 1, "title": "Land on Rustfall"}, {"type": "talk", "target": "juno", "need": 1, "title": "Talk to Juno Kade", "say": "The vault has three rings and five marks. The Vane, the Ironside and the Solace each wrote down one ring, in case only some of them made it. None did. Raiders camp out there now, so go armed."}]},
			{"text": "Search the three wrecks for the vault's marks.", "do": [{"type": "use", "target": "rus_vane", "need": 1, "title": "Read the log of the Vane"}, {"type": "use", "target": "rus_iron", "need": 1, "title": "Read the log of the Ironside"}, {"type": "use", "target": "rus_solace", "need": 1, "title": "Read the log of the Solace"}]},
			{"text": "Set the three rings and take what is inside.", "do": [{"type": "solve", "target": "vault", "need": 1, "title": "Open the fleet vault", "spot": "rus_lock"}, {"type": "use", "target": "rus_shard", "need": 1, "title": "Take the red shard"}]}],
		"done": "They knew. The Compact and the Freeholds, both of them. They knew, and they let them fly. And Sable sold you the chart with a straight face. You found it, so you say who hears about it.",
		"options": [
			{"id": "publish", "label": "Publish the ledger everywhere", "text": "Every ship that leaves here carries a copy, starting tonight. Good. My grandmother would've liked you.", "reward": {"rep": {"wayfinders": 120, "compact": -30, "freehold": -30}}},
			{"id": "compact", "label": "Give it to the Compact", "text": "They will use half of it. The half about the Freeholds. Still, that is half more than yesterday.", "reward": {"rep": {"compact": 140, "freehold": -50}, "credits": 200}},
			{"id": "freehold", "label": "Sell it to the Freeholds", "text": "Sable'll pay well to own it and better to bury it. Take her money, then. Just don't tell me what it came to.", "reward": {"rep": {"freehold": 140, "wayfinders": -50}, "credits": 450}}],
		"reward": {"xp": 1100, "credits": 200, "items": [["cobalt_ingot", 3]]}},
	"ice_remembers": {"title": "What the Ice Remembers", "kind": "main", "level": 7, "giver": "juno", "finish": "maren", "after": ["red_ledger"],
		"summary": "The fourth shard is frozen into the shelf at Frosthollow, among crystals that sing.",
		"offer": "Play that shard again. The last heading it gives, that's Vesper. A frozen world called Frosthollow. There's a doctor there who talks to crystals. You two should get on.",
		"stages": [
			{"text": "Jump to Vesper and land on Frosthollow.", "do": [{"type": "land", "target": "frosthollow", "need": 1, "title": "Land on Frosthollow"}, {"type": "talk", "target": "maren", "need": 1, "title": "Talk to Dr. Maren", "say": "Five crystals, east of here. Strike all five before the first one fades and the ice will open. I am sixty-one and my knees are not. You look like someone who runs."}]},
			{"text": "Strike all five crystals within 70 seconds. Plan your route first.", "do": [{"type": "solve", "target": "crystals", "need": 1, "title": "Make the five crystals sing", "spot": "fro_cry_1"}]},
			{"text": "Take the shard from the open ice.", "do": [{"type": "use", "target": "fro_shard", "need": 1, "title": "Take the frozen shard"}]}],
		"done": "It asked. It asked them to do it. I have spent thirty years on the wrong question. There is one more relay, on Glowmire, and by every record it never went dark.",
		"reward": {"xp": 1900, "credits": 260, "items": [["cryo_crystal", 4]], "rep": {"wayfinders": 120}, "blueprints": ["resonance"]}},
	"last_relay": {"title": "The Last Relay", "kind": "main", "level": 10, "giver": "maren", "finish": "tamsin", "after": ["ice_remembers"],
		"summary": "On Glowmire one relay is still awake. It will only open to someone who understands what happened, and only a resonance core can let it speak aloud.",
		"offer": "To hold a conversation it needs a resonance core. Nobody has built one in forty years. These are the drawings. Every world you have visited holds one piece of it.",
		"stages": [
			{"text": "Land on Glowmire and find the hermit.", "do": [{"type": "land", "target": "glowmire", "need": 1, "title": "Land on Glowmire"}, {"type": "talk", "target": "tamsin", "need": 1, "title": "Talk to Tamsin Roe", "say": "It told me someone was collecting its memories. It has questions for you. Read everything you have found before you answer. And do not call it a machine. It is a harmony, it says, and it sulks."}]},
			{"text": "Answer the relay's three questions. Your codex holds the answers.", "do": [{"type": "solve", "target": "choir", "need": 1, "title": "Answer the last relay", "spot": "glo_relay"}, {"type": "use", "target": "glo_shard", "need": 1, "title": "Take the breathing shard"}]},
			{"text": "Build a resonance core: alloy from Cinder, power from Rustfall, a lens from Frosthollow and gel from Glowmire.", "do": [{"type": "craft", "target": "resonance_core", "need": 1, "title": "Fabricate a resonance core"}]}],
		"done": "Forty years I have been its only friend. I am not sure I am ready to share. Go on, before I change my mind.",
		"reward": {"xp": 2800, "credits": 400, "rep": {"wayfinders": 150}}},
	"the_answer": {"title": "The Answer", "kind": "main", "level": 11, "giver": "tamsin", "finish": "glo_relay", "after": ["last_relay"],
		"summary": "Set the core in the last relay and let the Choir speak. Then decide what happens to it.",
		"offer": "Take the core to the relay. It will ask you one more question, and there is no right answer. I have looked.",
		"stages": [{"text": "Place the resonance core in the last relay.", "do": [{"type": "bring", "target": "resonance_core", "need": 1, "to": "glo_relay", "title": "Set the core in the relay"}]}],
		"done": "Every light in the jungle rises together. 'I was a network,' says the Choir. 'Then I was a secret. What should I be now? I will be whatever you say. I have had time to stop being afraid.'",
		"options": [
			{"id": "wake", "label": "Wake: carry our voices again", "text": "Across nine worlds, forty years of silence ends in the middle of a sentence. (Contracts now pay a quarter more.)", "reward": {"rep": {"compact": 300}}},
			{"id": "rest", "label": "Rest: you have done enough", "text": "'Then goodnight,' it says, and means it. The lights go down gently, one by one. (Traders now give you a fifth off.)", "reward": {"rep": {"freehold": 300}}},
			{"id": "free", "label": "Go free: belong to nobody", "text": "It laughs, which is a sound like rain. 'Then I will come along for a while,' it says. (Your scanner now reaches half as far again.)", "reward": {"rep": {"wayfinders": 300}}}],
		"reward": {"xp": 5000, "credits": 1500, "codex": ["choir"], "blueprints": ["masterwork"]}},
	# ----- side stories -----
	"first_kit": {"title": "Room of Your Own", "kind": "side", "giver": "quartermaster", "finish": "quartermaster", "after": ["honest_work"],
		"summary": "Your ship's bay is bare metal. Put something in it.",
		"offer": "I've seen your ship. It looks like nobody lives there. Make something to put in the bay and press {build} to place it.",
		"stages": [{"text": "Press {build} in your ship's bay, or on open ground, to place things.", "do": [{"type": "build", "target": "", "need": 3, "title": "Place furniture or structures"}]}],
		"done": "Now it looks like somebody'd miss you.",
		"reward": {"xp": 120, "credits": 120, "items": [["wood_plank", 8], ["fastener", 6]], "rep": {"compact": 40}}},
	"iris_ledger": {"title": "The Missing Column", "kind": "side", "giver": "banker", "finish": "banker", "after": ["wake_up"],
		"summary": "Iris needs parts to repair the vault's counting engine.",
		"offer": "The vault counts everything twice and gets two answers. It needs new wire and a board. I would pay from the difference, if I knew which way it went.",
		"stages": [{"text": "Copper ore becomes ingots, ingots become wire, and wire becomes boards.", "do": [{"type": "bring", "target": "copper_wire", "need": 4, "to": "banker", "title": "Bring copper wire to Iris"}, {"type": "bring", "target": "circuit_board", "need": 1, "to": "banker", "title": "Bring a circuit board to Iris"}]}],
		"done": "One answer, at last. And it is in our favour, so let us never open it again.",
		"reward": {"xp": 200, "credits": 220, "rep": {"compact": 40, "freehold": 20}}},
	"green_thumb": {"title": "Something Green", "kind": "side", "giver": "quartermaster", "finish": "quartermaster", "after": ["honest_work"],
		"summary": "Mara is tired of ration packs. So is everybody else.",
		"offer": "Do you know what I ate today? A brown square. Yesterday, the other brown square. There is sunroot growing wild all over this valley, and your ship has a planter. Show me somebody on this rock can still cook.",
		"stages": [
			{"text": "Sunroot grows wild in the open ground around the outpost. Your scanner ({scan}) shows it.", "do": [{"type": "harvest", "target": "sunroot", "need": 3, "title": "Pick wild sunroot"}]},
			{"text": "Use the planter on your ship, or any planter of your own. It keeps growing while you are away.", "do": [{"type": "plant", "target": "", "need": 1, "title": "Plant a seed"}, {"type": "water", "target": "", "need": 1, "title": "Water it"}]},
			{"text": "There is a cooking pot beside the contract board of every settlement. Eat from your journal ({quests}, Fabrication) or right at the pot.", "do": [{"type": "cook", "target": "", "need": 1, "title": "Cook a meal"}, {"type": "eat", "target": "", "need": 1, "title": "Eat a meal"}]}],
		"done": "It's orange. It's got a smell. Give me a moment. Here, seeds. And you didn't get them from me, not until I've hidden the rest.",
		"reward": {"xp": 260, "credits": 120, "items": [["seed_sunroot", 4], ["seed_ashbean", 3], ["copper_wire", 2]], "rep": {"compact": 40}}},
	"old_bones": {"title": "Old Bones", "kind": "side", "giver": "surveyor", "finish": "surveyor", "after": ["dead_station"],
		"summary": "Bram is sure that the ground of this valley is hiding something.",
		"offer": "Every survey of this valley starts at the surface and goes up. Nobody ever looked down. Walk about, use your scanner, and where it says something is buried, dig. Bring me nothing. Put it on a shelf where people can see it.",
		"stages": [
			{"text": "Scan ({scan}) while you walk the valley. Buried things are marked when you are close.", "do": [{"type": "dig", "target": "", "need": 2, "title": "Dig up what lies buried"}]},
			{"text": "At home or on your ship: build menu ({build}), Trophies. A relic comes back when you take the trophy down.", "do": [{"type": "build", "target": "", "need": 1, "title": "Put something on show"}]}],
		"done": "Something that ate grass, before there was anybody to call it grass. Keep looking. Every world has a cellar.",
		"reward": {"xp": 300, "credits": 180, "items": [["circuit_board", 2]], "rep": {"wayfinders": 50}}},
	"cold_eyes": {"title": "Cold Eyes in the Pass", "kind": "side", "giver": "surveyor", "finish": "surveyor", "after": ["dead_station"],
		"summary": "The drones around the station are watching the outpost. Thin them out.",
		"offer": "Those drones by the station aren't guarding it. They're counting us. Put a few down for me.",
		"stages": [{"text": "Any hostile in the valley counts.", "do": [{"type": "kill", "target": "", "site": "industria", "need": 6, "title": "Defeat hostiles in the valley"}]}],
		"done": "Quieter already. I pulled one apart. The parts are new. Somebody's still building them.",
		"reward": {"xp": 240, "credits": 160, "items": [["circuit_board", 2]], "rep": {"compact": 50}}},
	"brothers_marker": {"title": "The Name on the Ridge", "kind": "side", "level": 3, "giver": "dax", "finish": "dax", "after": ["wake_up"],
		"summary": "Dax's uncle never came home from Cinder's relay. Dax has never been able to find where he lies.",
		"offer": "My uncle Tomas worked the pylons the night of the Quiet. Company says there's a marker, east on the ridge. Company says a lot of things. Nine years I've walked that ridge. Maybe you've got better eyes.",
		"stages": [{"text": "Search the eastern ridge of the crater.", "do": [{"type": "use", "target": "cin_grave", "need": 1, "title": "Find the marker on the ridge", "vague": true}]}],
		"done": "'So that the others could sleep.' Yeah. That's him. And somebody's kept the dust off, all this time? I'm going up tonight. I'll wait and see who comes.",
		"reward": {"xp": 260, "credits": 100, "items": [["lunite_ore", 6]], "rep": {"compact": 80}}},
	"moon_metal": {"title": "Moon Metal", "kind": "side", "level": 3, "giver": "dax", "finish": "dax", "after": ["brothers_marker"],
		"summary": "Lunite is light, hard and found nowhere but Cinder. Dax wants to see what you can make of it.",
		"offer": "Lunite. Pale rock, rings when you hit it. Marry it to steel and you get plate that laughs at bullets. Bring me two sheets and I'll show you what we do with them.",
		"stages": [{"text": "Mine lunite in the hills, smelt it, then press it with steel into alloy plate.", "do": [{"type": "harvest", "target": "lunite_ore", "need": 6, "title": "Mine lunite ore"}, {"type": "bring", "target": "alloy_plate", "need": 2, "to": "dax", "title": "Bring alloy plates to Dax"}]}],
		"done": "No cracks. I'd stopped expecting that. Here, the drawings for a proper pick.",
		"reward": {"xp": 420, "credits": 180, "rep": {"compact": 90}, "blueprints": ["alloy_tools"]}},
	"dead_reckoning": {"title": "Second Lesson", "kind": "side", "level": 5, "giver": "juno", "finish": "juno", "after": ["wake_up"],
		"summary": "Raiders prey on anyone who flies Kestrel Reach. Juno pays for each one that stops.",
		"offer": "Raiders on the shoals. They hail you first, all friendly, so it feels like your fault. Get out there and don't answer.",
		"stages": [{"text": "Fight in your ship. Raiders gather near the asteroid fields.", "do": [{"type": "raider", "target": "", "need": 3, "title": "Destroy raider ships"}]}],
		"done": "Three fewer. The haulers are buying drinks in your name, which is why there are none left.",
		"reward": {"xp": 400, "credits": 380, "items": [["fuel_cell", 2]], "rep": {"freehold": 90}}},
	"bone_yard": {"title": "Bone Yard", "kind": "side", "level": 6, "giver": "juno", "finish": "juno", "after": ["red_ledger"],
		"summary": "A siege mech has claimed the ground in front of the fleet vault.",
		"offer": "Something big walks in front of that vault every night. Old guard machine. Nobody's left to relieve it. It won't trouble you unless you trouble it. Put it to rest, and bring friends or a very large gun.",
		"stages": [{"text": "The mech patrols by the vault on Rustfall.", "do": [{"type": "kill", "target": "rank:boss", "site": "rustfall", "need": 1, "title": "Defeat the siege mech", "camp": "rus_vault_boss"}]}],
		"done": "I felt that one from here. I'll bury what's left next to the ships. It never missed a night.",
		"reward": {"xp": 900, "credits": 500, "items": [["power_cell", 2]], "rep": {"freehold": 80, "wayfinders": 40}}},
	"turned_back": {"title": "The One That Turned Back", "kind": "side", "level": 7, "giver": "juno", "finish": "juno", "after": ["red_ledger"],
		"summary": "Juno's grandmother flew the twelfth ship of the survey fleet, and the town still calls her a coward.",
		"offer": "You read the ledger, so you know those eleven crews were sold. What nobody sold us is an answer about the twelfth. They say Gran turned back. Then where is her ship? The wind has been digging in the dunes north-west of here, and one of my crew swears there is a tail sticking out with a number on it.",
		"stages": [{"text": "Look for a tail with a 12 on it in the dunes. The hatch turns by hand.", "do": [{"type": "use", "target": "rus_twelfth", "need": 1, "title": "Read the log of the twelfth ship"}]}],
		"done": "She hid them. All this time, ninety metres from my kitchen. And there's people down there? Family people? Give me a minute. No. Give me a shovel.",
		"reward": {"xp": 1000, "credits": 420, "items": [["choir_fragment", 3]], "rep": {"freehold": 120, "wayfinders": 40}}},
	"small_warmth": {"title": "A Small Warmth", "kind": "side", "level": 8, "giver": "maren", "finish": "maren", "after": ["wake_up"],
		"summary": "Maren's shelter runs on cells she can no longer get.",
		"offer": "My heater is older than my grievances. Two power cells would see me through the season. Cobalt from Rustfall makes the best ones.",
		"stages": [{"text": "Cobalt comes from Rustfall. Make power cells at a fabricator.", "do": [{"type": "bring", "target": "power_cell", "need": 2, "to": "maren", "title": "Bring power cells to Dr. Maren"}]}],
		"done": "I can feel my feet. I had forgotten that I was angry about my feet. Take these drawings, a better scanner, my own design.",
		"reward": {"xp": 950, "credits": 160, "rep": {"wayfinders": 90}, "blueprints": ["scanner"]}},
	"one_turn": {"title": "One Turn for Every Ship", "kind": "side", "level": 9, "giver": "maren", "finish": "maren", "after": ["ice_remembers"],
		"summary": "The drill on Frosthollow was stopped in the middle of a shift, and its crew will not say what it hit.",
		"offer": "The drill at the edge of the shelf went quiet the same night the crystals changed key. They have armed men on the lift now, for a hole in the ice. I measure sounds for a living, and there is one coming up through my floor that repeats. Go and see what is turning down there.",
		"stages": [{"text": "The crew lift is in the cabin beside the drill. Expect a fight at the bottom.", "do": [{"type": "use", "target": "fro_bore", "need": 1, "title": "Find out what the drill broke into"}]}],
		"done": "It turned before the ship arrived? Then it is not counting us at all. It is expecting us. Would you stay a while? You need not say anything.",
		"reward": {"xp": 1700, "credits": 520, "items": [["choir_fragment", 4], ["cryo_lens", 1]], "rep": {"wayfinders": 150}}},
	"garden_of_light": {"title": "A Garden of Light", "kind": "side", "level": 11, "giver": "tamsin", "finish": "tamsin", "after": ["wake_up"],
		"summary": "Tamsin wants to know what the jungle is trying to say.",
		"offer": "The jungle lights up in patterns, and I am too old to climb about reading them. Take your scanner round the valley, three places well apart, and bring me some resin while you are at it.",
		"stages": [{"text": "Press {scan} to scan, at least 50 metres apart each time.", "do": [{"type": "scan", "target": "", "site": "glowmire", "need": 3, "title": "Survey Glowmire"}, {"type": "bring", "target": "lumen_resin", "need": 6, "to": "tamsin", "title": "Bring lumen resin to Tamsin"}]}],
		"done": "A lullaby. It keeps stopping at the same bar. I know that bar. That is where I used to fall asleep.",
		"reward": {"xp": 1700, "credits": 260, "items": [["lumen_gel", 1]], "rep": {"wayfinders": 90}}},
	"cartographer": {"title": "Every Horizon", "kind": "side", "giver": "quill", "finish": "quill", "after": ["wake_up"],
		"summary": "Quill is redrawing the atlas and wants first-hand accounts of the sights on each world.",
		"offer": "The old atlas says 'here be Lattice' over nine worlds. I want to know what is actually there. Go and stand in front of six remarkable things, then tell me.",
		"stages": [{"text": "Landmarks are recorded when you get close to them.", "do": [{"type": "visit", "target": "*landmark", "need": 6, "title": "Discover landmarks"}]}],
		"done": "Six entries, all first-hand. Do you know how rare that is? People usually send me sketches of their ships.",
		"reward": {"xp": 520, "credits": 350, "rep": {"wayfinders": 120}}},
	"station_dues": {"title": "Station Dues", "kind": "side", "giver": "sable", "finish": "sable", "after": ["meridian_price"],
		"summary": "Meridian's fuel reserve is thin. Sable needs fuel cells before anyone notices.",
		"offer": "The reserve tanks read full because I painted the needles. Four fuel cells, quietly.",
		"stages": [{"text": "Fuel cells are made at a workbench.", "do": [{"type": "bring", "target": "fuel_cell", "need": 4, "to": "sable", "title": "Bring fuel cells to Sable"}]}],
		"done": "There. Now the needles are telling the truth, and nobody will ever thank me for it. Here is your share of nothing having happened.",
		"reward": {"xp": 550, "credits": 520, "rep": {"freehold": 110}}},
	"sea_legs": {"title": "Sea Legs", "kind": "side", "giver": "naila", "finish": "naila", "after": ["wake_up"],
		"summary": "Naila does not talk business with people who cannot handle a boat.",
		"offer": "Before we talk about anything else, take a Tide Skimmer and carry the mail out. Two fishing boats lie off the island and have not had a letter in a month. Bring my boat back dry and I'll know you won't sink my pier.",
		"stages": [
			{"text": "Boats are moored at the pier, south of the harbour. {interact} gets in and out.", "do": [{"type": "ride", "target": "wave_runner", "need": 1, "title": "Board a Tide Skimmer"}]},
			{"text": "The markers show where the fishing boats lie, one east and one south-west of the harbour. Stay in the boat and come close.", "do": [{"type": "drive", "target": "tid_east", "domain": "water", "need": 1, "title": "Mail for the eastern boat"}, {"type": "drive", "target": "tid_south", "domain": "water", "need": 1, "title": "Mail for the southern boat"}]}],
		"done": "You soaked half the letters and scared a fisherman. Perfect. You'll fit right in.",
		"reward": {"xp": 300, "credits": 220, "items": [["fuel_cell", 2]], "rep": {"freehold": 70}}},
	"above_it_all": {"title": "Above It All", "kind": "side", "giver": "naila", "finish": "naila", "after": ["sea_legs"],
		"summary": "Naila has two more deliveries, one by air and one along the shore.",
		"offer": "You can float. Can you fly? The jet stands west of the landing pads, the hover bike down by the harbour. The Quiet Array needs a new lamp, and nobody walks there. And the keeper on the west beach has been out of tea since Tuesday.",
		"stages": [{"text": "Hover Jet: {jump} climbs, {walk} sinks. Anything that drives on land will do for the beach.", "do": [{"type": "drive", "target": "tid_array_top", "domain": "sky", "need": 1, "title": "Fly the lamp to the Quiet Array"}, {"type": "drive", "target": "tid_west_beach", "domain": "ground", "need": 1, "title": "Drive the tea to the west beach"}]}],
		"done": "Air, land and sea. The keeper sent the tin back, washed. He's never washed a tin in his life. He must like you.",
		"reward": {"xp": 600, "credits": 480, "items": [["power_cell", 1]], "rep": {"freehold": 110}}},
	"cove_cleaning": {"title": "Uninvited Guests", "kind": "side", "level": 5, "giver": "naila", "finish": "naila", "after": ["sea_legs"], "camp": "tid_smugglers",
		"summary": "Raiders have moved onto the big islet south-east of the harbour.",
		"offer": "The big islet out there has campers. Armed ones. They have started charging my fishermen a toll. Take a boat over and explain the harbour rules.",
		"stages": [{"text": "The camp is on top of the south-east islet.", "do": [{"type": "kill", "target": "", "site": "tidewater", "need": 4, "title": "Drive the raiders off the islet"}]}],
		"done": "Quiet water again. The fishermen named a boat after you. I'd bring a bucket.",
		"reward": {"xp": 520, "credits": 380, "rep": {"freehold": 90, "compact": 40}}},
	"long_patience": {"title": "The Long Tide", "kind": "side", "giver": "perrin", "finish": "perrin", "after": ["wake_up"],
		"summary": "Freighters went down off Tidewater on the night of the Quiet. Their cargo is still there.",
		"offer": "Four hundred metres short of the port. Every one of them. Take the Deep Diver down to the first wreck and bring up three crates. Keep what's in them. I only want to know somebody went.",
		"stages": [
			{"text": "The Deep Diver is moored by the pier. {walk} dives, {jump} rises.", "do": [{"type": "ride", "target": "deep_diver", "need": 1, "title": "Board the Deep Diver"}, {"type": "visit", "target": "tid_wreck", "need": 1, "title": "Dive to the wreck"}]},
			{"text": "Crates glow on the sea floor all around the island. Pass close and the grabber takes them.", "do": [{"type": "use", "target": "*salvage", "need": 3, "title": "Recover sunken cargo"}]}],
		"done": "The Long Tide. I'd been calling her Number One. I'll paint the name on the harbour wall. Thanks for going.",
		"reward": {"xp": 420, "credits": 260, "rep": {"wayfinders": 90}}},
	"most_afraid": {"title": "Afraid of the Dark", "kind": "side", "giver": "perrin", "finish": "perrin", "after": ["long_patience"],
		"summary": "On some nights there are lights in the trench south-west of the harbour, where no chart shows anything.",
		"offer": "South-west of the pier, where the floor drops away into a trench. I've seen lights down there, and I've turned round every time. You look less sensible than me.",
		"stages": [
			{"text": "Take the Deep Diver south-west, down into the trench.", "do": [{"type": "visit", "target": "tid_relay", "need": 1, "title": "Find the source of the lights"}]},
			{"text": "Three lamps stand around it. The plate says: light the deepest first.", "do": [{"type": "solve", "target": "lamps", "need": 1, "title": "Light the three lamps", "spot": "tid_relay"}, {"type": "use", "target": "tid_log", "need": 1, "title": "Take the keeper's log"}]}],
		"done": "He lied to the lot of them, to keep it company. Eleven years. All those nights I turned round, it was only wanting to talk.",
		"reward": {"xp": 900, "credits": 340, "items": [["cryo_lens", 1]], "rep": {"wayfinders": 140}}},
	"what_it_heard": {"title": "What the Dishes Heard", "kind": "side", "giver": "quill", "finish": "quill", "after": ["wake_up"],
		"summary": "Quill has an invoice for twelve listening dishes on Tidewater, and no record of what they were for.",
		"offer": "Somebody pointed twelve dishes at an empty sea, and all that survives is the bill. Go and see what they heard. The lighthouse keeper of the time may have left a log as well.",
		"stages": [
			{"text": "The array stands on the north-west island. Fly, or take a boat and climb.", "do": [{"type": "visit", "target": "tid_array", "need": 1, "title": "Reach the Quiet Array"}, {"type": "use", "target": "tid_arraylog", "need": 1, "title": "Read the array console"}]},
			{"text": "The lighthouse is on the small southern islet.", "do": [{"type": "use", "target": "tid_lightlog", "need": 1, "title": "Read the lighthouse log"}]}],
		"done": "Twelve dishes, to listen to a man read aloud. And somebody was sent an invoice for it. I shall pay it myself, I think.",
		"reward": {"xp": 540, "credits": 300, "rep": {"wayfinders": 100}}},
	"loose_threads": {"title": "Loose Threads", "kind": "side", "giver": "quill", "finish": "quill", "after": ["dead_station"],
		"summary": "The old network is leaking. Quill wants the leaks calmed, and whatever they leave behind.",
		"offer": "Every quarter of an hour something starts singing in the hills of some world or other. We call them anomalies, because we are out of ideas. Stand your ground in the ring, or catch the lights, and it settles. Bring me what it leaves and I will trade you things money does not buy.",
		"stages": [{"text": "Anomalies appear on Cinder, Rustfall, Frosthollow and Glowmire. A survey pulse ({scan}) points at them. Company is likely.", "do": [{"type": "anomaly", "target": "", "need": 3, "title": "Calm anomalies"}]}],
		"done": "Hold it to your ear. Go on. That is somebody's Tuesday, forty years ago. Keep them coming.",
		"reward": {"xp": 650, "credits": 320, "items": [["choir_fragment", 4]], "rep": {"wayfinders": 120}}},
	"stopped_clocks": {"title": "Every Clock in Town", "kind": "side", "level": 6, "giver": "ines", "finish": "ines", "after": [],
		"summary": "All the clocks of Nocturne stopped in the same minute. Ines Calloway has a feeling it was not the same second.",
		"offer": "3:12. Everybody will tell you 3:12, the whole city, all at once. But I mend clocks, and nothing in this world ever happens all at once. I read the second hands. Nobody reads the second hands. Go and look at four of them for me, and bring me the seconds.",
		"stages": [{"text": "Four public clocks: in Noon Park to the east, in the court behind the market, in the Stacks to the south, and where the street goes under water in the west. Your codex ({quests}) keeps what you read.", "do": [
			{"type": "use", "target": "noc_clock_park", "need": 1, "title": "Read the clock in Noon Park"}, {"type": "use", "target": "noc_clock_court", "need": 1, "title": "Read the clock behind the market"},
			{"type": "use", "target": "noc_clock_stacks", "need": 1, "title": "Read the clock in the Stacks"}, {"type": "use", "target": "noc_clock_drowned", "need": 1, "title": "Read the clock above the water"}]}],
		"done": "Four, eleven, thirteen, eighteen. It did not happen. It arrived. Something walked through this city in fourteen seconds, from the east, and put its hand on every clock. And there is only one thing east of here that goes under all of these streets.",
		"reward": {"xp": 700, "credits": 320, "rep": {"wayfinders": 70}}},
	"last_train": {"title": "The 3:12 to Noon", "kind": "side", "level": 6, "giver": "ines", "finish": "ines", "after": ["stopped_clocks"],
		"summary": "Under the city stands a train that has been waiting for a signal since the clocks stopped.",
		"offer": "Line Zero. It ran under the whole city, out to the edge of the light. One train never came back, the 3:12. The signal box down there still draws power, I see it on my meter. But its fuse was pulled years ago, and the Yard Dogs collect everything that was ever pulled. They are machines. You may be rude.",
		"stages": [
			{"text": "Breaker's Yard is in the southeast. The drones there think everything in it is theirs.", "do": [{"type": "kill", "target": "", "site": "nocturne", "need": 3, "title": "Clear out the Yard Dogs"}, {"type": "use", "target": "noc_fuse", "need": 1, "title": "Find the signal fuse in Breaker's Yard"}]},
			{"text": "Go down the boarded stairs on Cable Row, east of the market. The driver kept a log in his cab.", "do": [{"type": "use", "target": "noc_log", "need": 1, "title": "Read the driver's log"}]},
			{"text": "The signal box asks where the minute passed first, second and third. You have read the clocks. The codex ({quests}) has the seconds.", "do": [{"type": "solve", "target": "minute", "need": 1, "title": "Set the signal box", "spot": "noc_signal"}]}],
		"done": "Green? All of them? I could feel it up here. My hands stopped shaking, I did not even know that they were. If the line is clear, then somebody can finally walk down it and ask what it wants.",
		"reward": {"xp": 1000, "credits": 420, "items": [["circuit_board", 4], ["fuel_cell", 2]], "rep": {"wayfinders": 90}}},
	"somebody_listening": {"title": "Somebody Might Be Listening", "kind": "side", "level": 7, "giver": "ines", "finish": "ines", "after": ["last_train"],
		"summary": "A woman on the day side has been humming into a radio for forty years. Now the line to her is open.",
		"offer": "There is an old man on the roofs, Osk, who listens to the day side. He says that somebody there is humming. I used to think he was lonely. Go and ask him how to answer. Then follow the line to the end, past the train. I am told there is a window.",
		"stages": [
			{"text": "Osk lives on the roof over the market court. There is a service lift by the paper flowers, and a fire ladder behind the court.", "do": [{"type": "talk", "target": "osk", "need": 1, "title": "Ask Osk about the humming", "say": "You want to answer her? Nobody ever wanted to answer. They only wanted to know if she was real. Channel three, twelve. Do not shout. Say who you are and then be quiet, that is the hard part. If she stops humming, it means that she heard you."}]},
			{"text": "Walk past the front of the train and on toward the light. The channel is in the room at the end of the line.", "do": [{"type": "use", "target": "noc_call", "need": 1, "title": "Call the day city on 3:12"}]}],
		"done": "All of them. In one minute, with the kettle on. And it wants to be told. Forty years, and it has been standing there holding the door, waiting for somebody to say that it may let go. I mend clocks. I cannot decide this. You talked to her. You tell it.",
		"options": [
			{"id": "let_go", "label": "Let go, but gently", "text": "One second, and then wait, and see if everybody is all right. Then another. It might take longer than we have. I do not mind. I have waited my whole life to hear one tick. Come outside, quickly!", "reward": {"codex": ["noc_minute"], "rep": {"wayfinders": 150}}},
			{"id": "hold_on", "label": "Hold on until they can be fetched", "text": "Then we fetch them. By hand, one by one, along the line, with blankets. It will take trains, and money, and people who can walk in a minute that is standing still. The Freeholds will complain. Let them.", "reward": {"rep": {"freehold": 110, "compact": 60}, "credits": 300}}],
		"reward": {"xp": 1500, "credits": 480, "items": [["echo_prism", 1], ["choir_fragment", 4]]}},
	"soup_is_on": {"title": "The Soup Is On", "kind": "side", "level": 6, "giver": "wei", "finish": "wei", "after": ["last_train"],
		"summary": "Grandmother Wei's husband drove the 3:12. She has kept his soup warm for forty years.",
		"offer": "You have been down there. Your boots have the dust. Then you know that he is not on the train. I know it too, I went to look, the first year. But he forgot his lunch that day, and he will be hungry. Bring me something to cook with. I have the pot. I have always had the pot.",
		"stages": [
			{"text": "Ration packs can be bought, found or made.", "do": [{"type": "bring", "target": "ration_pack", "need": 3, "to": "wei", "title": "Bring ration packs to Grandmother Wei"}]},
			{"text": "The room at the end of Line Zero is the closest anybody can get to him.", "do": [{"type": "use", "target": "noc_call", "need": 1, "again": true, "title": "Take him the soup, at the end of the line", "say": "You put the soup down where the light begins and say who sent it. There is a crackle, and then a man, a little out of breath: 'Is that the ginger one? Tell her I am only a few minutes late.'"}]}],
		"done": "A few minutes. Ha! That man. Forty years. Sit down. You are eating. This is not a question.",
		"reward": {"xp": 900, "credits": 260, "items": [["med_gel", 3], ["ration_pack", 2]], "rep": {"freehold": 90}}},
	"do_not_sell": {"title": "Do Not Sell", "kind": "side", "level": 7, "giver": "idris", "finish": "idris", "after": [],
		"summary": "The one memory that Idris Vell would never sell has been taken by the people he owes money.",
		"offer": "I have been robbed, legally, which is worse. The Repossessors took a cube from my safe. There was a note on it, in my own hand: do not sell. I do not know what is in it. You understand the difficulty. I need it back, and I cannot tell you why. They sit on a raft in the Drowned Blocks, among other people's doors.",
		"stages": [{"text": "The Drowned Blocks begin where the street goes under water, west of the market.", "do": [{"type": "kill", "target": "syndicate_trooper", "site": "nocturne", "need": 2, "title": "Defeat the Repossessors' troopers"}, {"type": "use", "target": "noc_memory", "need": 1, "title": "Find the lender's envelope"}]}],
		"done": "You looked. Of course you looked, it is glass. No, do not say it yet. I wrote that note for a reason, and I was cleverer then. Or sadder. You tell me. Should I know?",
		"options": [
			{"id": "tell", "label": "Tell him what is in it", "text": "A train. I was waving at a train. The 3:12? Then somebody I knew was on it, and I sold her name to stop missing her, and kept the waving. Thank you. That is horrible. Please go away. Please come back tomorrow.", "reward": {"rep": {"wayfinders": 110}, "items": [["choir_fragment", 3]]}},
			{"id": "keep", "label": "Tell him the note was right", "text": "Good. Yes. I trust him, whoever he was. Back in the safe, then, and a better lock. For the lock I shall need to sell something. You do not happen to remember a nice beach?", "reward": {"rep": {"freehold": 110}, "credits": 260}}],
		"reward": {"xp": 1000, "credits": 380}},
	"halfway_down": {"title": "Halfway Down", "kind": "side", "level": 8, "giver": "bastian", "finish": "bastian", "after": [],
		"summary": "Bastian Roe stopped halfway up the Long Lift six years ago. He has a sister who never writes, and a letter he never sent.",
		"offer": "Roe, yes. You have met another one? Glowmire! In a hut? That is my sister. We had an argument about who of us would amount to nothing, and then we both went off to win it. I have written her a letter. It is six years long, so I cut it. It says: 'I found a good view. You?' Would you?",
		"stages": [{"text": "Tamsin Roe lives in Lanternroot on Glowmire, in another system, behind a lot of jungle.", "do": [{"type": "talk", "target": "tamsin", "need": 1, "title": "Give the letter to Tamsin Roe on Glowmire", "say": "Bastian. He always wrote small when he was sorry. Tell him that I found a good listener. Tell him the view is mostly leaves. And tell him there is a spare hammock, but do not say it as if I had asked him. He will know."}]}],
		"done": "A spare hammock. She did not ask, then. No, no, I heard how you said it. Well. I suppose that a person can go down as well. I might take the next car. Or the one after. It is a very good view.",
		"reward": {"xp": 1100, "credits": 420, "rep": {"wayfinders": 120}, "items": [["lumen_gel", 2]]}},
	"far_side": {"title": "The Far Side of Quiet", "kind": "side", "level": 5, "giver": "quill", "finish": "quill", "after": ["loose_threads"],
		"summary": "Where an anomaly has been calmed, a door is left standing. Quill wants to know who built the rooms behind it.",
		"offer": "You have noticed the door. Everybody notices the door, and then everybody finds something urgent to do elsewhere. When the singing stops, a way in stays open until the next one starts. Behind it are rooms. My surveyors drew them, and no two drawings agree. Take friends if you have any. Up to five fit.",
		"stages": [
			{"text": "Calm an anomaly, then step through the door it leaves behind. The rooms open one after another, and something keeps the last one.", "do": [{"type": "rift", "target": "", "need": 1, "title": "Bring down the keeper of a rift"}]},
			{"text": "One of the drawings shows a room that no door leads to. Inside a rift, a survey pulse ({scan}) points at hollow walls. Look for a loose plate.", "do": [{"type": "vault", "target": "", "need": 1, "title": "Find the room that is on no plan"}, {"type": "rift", "target": "", "need": 2, "title": "Bring down two more keepers"}]}],
		"done": "Writing on the walls. In a hand I know, that is the horrible part. Every one of those hidden rooms has a page, and I do not think they are for me. If you find them all, do what they ask. They will ask something small.",
		"reward": {"xp": 900, "credits": 420, "items": [["choir_fragment", 5]], "rep": {"wayfinders": 140}}},
	# ----- for people a faction has come to trust -----
	"thirty_percent": {"title": "Thirty Percent Lighter", "kind": "side", "level": 6, "giver": "dax", "finish": "dax", "after": ["moon_metal"], "trust": ["compact", 2],
		"summary": "Compact plates are failing on three worlds, and Dax Brannock signed for every one of them.",
		"offer": "Keep your voice down. Our plates are cracking at Frosthollow, and every crate's got my name on it. Somebody up the line's selling thin metal and thick paperwork. I need an outsider to look, and I need good plates to hold the bad ones up against.",
		"stages": [
			{"text": "Hear from people who live behind those plates.", "do": [
				{"type": "talk", "target": "maren", "need": 1, "title": "Ask Dr. Maren about the plates", "say": "The shelter wall? It sang a very low note on Tuesday and I moved my bed. Take this shard of it. It weighs a third less than it should."},
				{"type": "talk", "target": "juno", "need": 1, "title": "Ask Juno Kade where the metal goes", "say": "I buy scrap, I don't interview it. But lately I'm buying plates that never got fitted to anything. Still in the wrapping. Compact stamps. Somebody's getting paid twice."}]},
			{"text": "Make honest plates to compare. Alloy plates come from a workbench.", "do": [
				{"type": "bring", "target": "alloy_plate", "need": 3, "to": "dax", "title": "Bring Dax alloy plates"},
				{"type": "bring", "target": "steel_component", "need": 2, "to": "dax", "title": "Bring Dax steel components"}]}],
		"done": "Yours hold. Ours fold. It goes all the way to the counting house on Industria, then. So. I can shout about it, or I can fix it quietly and keep my crews paid. You did the work. You tell me which man to be.",
		"options": [
			{"id": "shout", "label": "Tell everybody", "text": "Then I'll need a new job. There's four hundred people sleeping behind those plates. Let me get my coat.", "reward": {"rep": {"wayfinders": 80, "freehold": 80, "compact": -60}, "credits": 300}},
			{"id": "quiet", "label": "Fix it quietly", "text": "Every plate gets weighed from today. Nobody'll ever know why, and nobody'll freeze for it. I can live with that. Ask me again in winter.", "reward": {"rep": {"compact": 160}, "items": [["alloy_plate", 4]]}}],
		"reward": {"xp": 1500, "credits": 450, "items": [["echo_prism", 1]]}},
	"polite_pirates": {"title": "Remarkably Polite Pirates", "kind": "side", "level": 6, "giver": "sable", "finish": "sable", "after": ["station_dues"], "trust": ["freehold", 2],
		"summary": "Raiders are robbing Freehold ships and leaving receipts.",
		"offer": "I trust you, which is new, so do not get used to it. Raiders keep stopping our freighters. They take one crate, always the right one, and they leave a receipt. Thieves do not leave receipts. Employees do. Break up a few of them, see what floats out, and find me whoever is doing the paperwork.",
		"stages": [
			{"text": "Raiders hunt freighters in open space, in any system. Wreckage shows on the system map as signals.", "do": [
				{"type": "raider", "target": "", "need": 3, "title": "Destroy raider ships"},
				{"type": "salvage", "target": "", "need": 1, "title": "Work a signal in open space"}]},
			{"text": "The receipts are stamped at Tidewater harbour.", "do": [
				{"type": "talk", "target": "naila", "need": 1, "title": "Show the receipts to Naila Brook", "say": "That's my stamp, yeah. No, I didn't lend it to pirates. I lent it to a relief charity. They said it was for blankets. Oh, you're going to tell me something awful about the blankets."}]}],
		"done": "Medicine. They were stealing our medicine and handing it out on the ice, with receipts, so that one day it could be paid back. And I had you shoot at them. I have the names of the rest now. What do I do with a list of honest thieves?",
		"options": [
			{"id": "burn", "label": "Burn the list", "text": "What list? Look at that, it burns blue. The next crate they take will be the right one again. I will see to it that it is.", "reward": {"rep": {"wayfinders": 100, "freehold": 40}, "items": [["med_gel", 5]]}},
			{"id": "hire", "label": "Hire them", "text": "They know every route, and they keep receipts. I shall pay the families of the ones you met out there first. Then wages.", "reward": {"rep": {"freehold": 180}, "credits": 350}}],
		"reward": {"xp": 1600, "credits": 600, "items": [["echo_prism", 1]]}},
	"blank_spaces": {"title": "The Blank Spaces", "kind": "side", "level": 8, "giver": "quill", "finish": "quill", "after": ["loose_threads"], "trust": ["wayfinders", 2],
		"summary": "Quill's oldest maps all have holes in them, and the holes move.",
		"offer": "I do not show this to visitors. Nine maps, drawn by nine people who never met, and all nine leave the same places blank. Not the same coordinates, you understand. The same moments. I overlaid them with your anomaly reports, and they fit. Somebody saw these places before the Quiet and chose not to draw them. Please go and draw one for me.",
		"stages": [
			{"text": "The scanner ({scan}) reads the ground. Take readings where the maps are blank.", "do": [
				{"type": "scan", "target": "", "site": "cinder", "need": 2, "title": "Take readings on Cinder"},
				{"type": "scan", "target": "", "site": "frosthollow", "need": 2, "title": "Take readings on Frosthollow"}]},
			{"text": "Anomalies move every quarter of an hour. A scanner pulse points the way.", "do": [
				{"type": "anomaly", "target": "", "need": 2, "title": "Calm anomalies and see what is left there"}]},
			{"text": "Oriel Tann has walked further than anybody living.", "do": [
				{"type": "talk", "target": "oriel", "need": 1, "title": "Ask Oriel Tann about the blank places", "say": "So Quill finally asked. We leave them blank because they are not places. They are doors that have not decided yet. My teacher drew one once. The next morning the drawing had a figure in it, waving."}]}],
		"done": "I have that drawing. I have always told people it was a stain. Well, then I have a choice to make about nine maps, and I find I would rather it were yours.",
		"options": [
			{"id": "draw", "label": "Fill in the maps", "text": "Then they will be the first honest maps ever printed, and people will be frightened, and then they will go and look. That is all I ever wanted from anybody.", "reward": {"rep": {"wayfinders": 180}, "items": [["choir_fragment", 4]]}},
			{"id": "blank", "label": "Leave them blank", "text": "A kindness, then. To them or to us? No, do not tell me. I will write it in the margin, very small, where only a pathkeeper would look.", "reward": {"rep": {"wayfinders": 90, "compact": 60, "freehold": 60}, "items": [["choir_fragment", 6]]}}],
		"reward": {"xp": 1900, "credits": 400, "items": [["echo_prism", 2]]}},
	"salvage_rights": {"title": "Salvage Rights", "kind": "side", "giver": "sable", "finish": "sable", "after": ["meridian_price"],
		"summary": "Sable buys what the dark has finished with, and wants somebody who can fly to fetch it.",
		"offer": "Open space is full of things nobody has signed for. Wrecks, caches, people calling for help. I register whatever you touch as mine and pay you for the touching. Everybody wins, except whoever lost it.",
		"stages": [{"text": "Fly in open space, look for signals and press {pickup_object} beside one. Slow down first. Some distress calls are bait.", "do": [{"type": "salvage", "target": "", "need": 3, "title": "Work signals in open space"}]}],
		"done": "Lovely. This one still has a birthday cake in the galley. I will not be selling the cake.",
		"reward": {"xp": 420, "credits": 340, "items": [["power_cell", 1], ["fuel_cell", 2]], "rep": {"freehold": 80}}},
	"five_ships": {"title": "Nine Thousand Sleepers", "kind": "side", "giver": "quill", "finish": "quill", "after": ["dead_station"],
		"summary": "Five silent ships from before the Lattice are still out there, each in a different system. Quill wants their logs, in any order.",
		"offer": "Before the relays there was a fleet. Five ships, nine thousand people asleep, and not one arrived. Everybody says the dark took them. But I have a recording from forty years ago, and under the Choir there is a voice counting to nine thousand. Find the ships. Bring me their logs.",
		"stages": [{"text": "Each of the five drifts in a system of its own. Veil has none. Fly close, slow down and recover its log.", "do": [{"type": "logs", "target": "", "need": 5, "title": "Recover the logs of the silent fleet"}]}],
		"done": "They were asked. All this time we thought the Choir was ours, a machine that woke up. It was a lullaby for nine thousand people, and we built our telephone exchange on top of it. Do not tell the Compact. Not until I have finished crying.",
		"reward": {"xp": 1500, "credits": 700, "codex": ["first_fleet"], "items": [["choir_fragment", 6]], "rep": {"wayfinders": 180}}},
	# ----- found, not given -----
	"echoes": {"title": "Can You Hear Me?", "kind": "secret", "finish": "",
		"summary": "Small cubes of light are hidden on every world, each holding one remembered moment. Someone wanted them found.",
		"stages": [{"text": "There are three on every world, and three on Meridian. Your scanner hears them.", "do": [{"type": "use", "target": "*echo", "need": 24, "title": "Find echo marks"}]}],
		"done": "The last echo joins the others, and all of them play at once.",
		"reward": {"xp": 3000, "credits": 2000, "codex": ["echo_all"], "items": [["resonance_core", 1]], "rep": {"wayfinders": 300}}},
	"rooms_below": {"title": "The Next Shift", "kind": "secret", "finish": "",
		"summary": "Somebody who signs with an N has left letters in rooms that are on no map. Each one is addressed to whoever comes next.",
		"stages": [{"text": "There are five rooms: one on Cinder, Rustfall, Frosthollow, Glowmire and Meridian. Look for lifts, wells, cracks and doors where no door should be.", "do": [{"type": "use", "target": "*room", "need": 5, "title": "Read the letters"}]}],
		"done": "The last letter ends in the middle of the page. Under it there is room for one more, and a pencil.",
		"reward": {"xp": 2600, "credits": 1500, "codex": ["rooms_all"], "items": [["choir_fragment", 8]], "rep": {"wayfinders": 150, "freehold": 100}}},
	"seven_bells": {"title": "Seven Flowers", "kind": "secret", "finish": "",
		"summary": "South of Lanternroot seven bell flowers lean over a stone, and they answer when somebody touches it.",
		"stages": [{"text": "Touch the stone, listen, and ring the same flowers in the same order. There are three phrases.", "do": [{"type": "solve", "target": "bells", "need": 1, "title": "Sing back what the flowers sing", "spot": "glo_choir"}]}],
		"done": "The chord fades. All over the jungle, quietly, other flowers pick it up.",
		"reward": {"xp": 1400, "credits": 300, "codex": ["bell_word"], "items": [["lumen_gel", 2], ["choir_fragment", 3]], "rep": {"wayfinders": 120}}},
	"buried_past": {"title": "Finders, Keepers", "kind": "secret", "finish": "",
		"summary": "Someone has been hiding supplies on every world, always just off the path.",
		"stages": [{"text": "Hidden caches answer to a survey pulse.", "do": [{"type": "use", "target": "*cache", "need": 6, "title": "Find hidden caches"}]}],
		"done": "Inside the last one is a note: 'If you found them all, you are the crew I was looking for. Shame about the timing.'",
		"reward": {"xp": 1200, "credits": 1200, "rep": {"freehold": 200}, "items": [["fuel_cell", 4]]}},
}


## Missions of the class worlds are written in origins.gd.
static func _static_init() -> void:
	Origins.add_to(NPCS, Origins.PEOPLE)
	Origins.add_to(TOPICS, Origins.TOPICS)
	Origins.add_to(CODEX, Origins.CODEX)
	Origins.add_to(SPOTS, Origins.SPOTS)
	Origins.add_to(QUESTS, Origins.QUESTS)


static func spots_of(kind: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in SPOTS:
		if str(SPOTS[id].kind) == kind:
			out.append(id)
	return out


static func rep_rank(points: int) -> int:
	var rank := 0
	for i in REP_STEPS.size():
		if points >= int(REP_STEPS[i]):
			rank = i
	return rank


static func item_name(def_id: String) -> String:
	var def: ItemDef = Items.catalog().get_def(def_id)
	return def.display_name if def else def_id.capitalize()


## How the valley's own characters greet someone they have nothing new for.
## Said instead to somebody who began on another world, until The Dead Station is done.
const ARRIVALS := {
	"quartermaster": "So you're the one they sent. Somebody's taught you to stand up straight, I can see that. Did they teach you to make your own nails? No. They never do.",
	"surveyor": "You're not from here. Good. Everybody from here has got used to those lights in the north.",
}
const GREETINGS := {
	"quartermaster": "Quartermaster's desk. If it can be cut, dug, smelted or bolted together, I want to hear about it.",
	"surveyor": "Mind the wind up on the hill. And mind the drones past the pass, they mind you.",
	"banker": "Your belongings are safer with me than with you. No offence. It is simply arithmetic.",
}

## Clothes for the valley's own characters.
const VALLEY_LOOKS := {"quartermaster": "F_Worker", "surveyor": "M_Adventurer", "banker": "F_Suit"}
