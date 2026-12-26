extends RefCounted

## The world each class starts on, for the class window and the guide of the first minutes.
## A class that is missing here starts aboard its ship over Industria Valley, as everybody did before.
##
## An entry:
##   "site": id in Galaxy.SITES
##   "world": the name shown in the class window
##   "line": one sentence about it, under 90 characters
##   "steps": what the guide says there, in order. Each is {"id", "key", "text", "done"}, where "done" is one of
##       walked, bag, build, outside, talked, journal, power, fought, seated, flown, map, landed
##       or "quest:<quest id>", which is done once that quest is finished.
##   "then": ids of the usual steps that follow, see _usual in scenes/ui/first_steps.gd
static var HOMES := {
	"vanguard": {"site": "cinder", "world": "Cinder", "line": "A mining world, and the last post of the Watch that guards it.",
		"steps": [
			{"id": "van_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Hedda Rusk in the yard with the orange lights. Hold {sprint} to run.", "done": "walked"},
			{"id": "van_talk", "key": "{interact}", "text": "Talk to Hedda. The yellow marker shows where she is.", "done": "talked"},
			{"id": "van_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "van_watch", "key": "{attack}", "text": "Finish your training with Hedda and hold Air Shaft Two.", "done": "quest:van_watch"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
	"survivor": {"site": "rustfall", "world": "Rustfall", "line": "Red dust, old wrecks, and people who can use every part of them.",
		"steps": [
			{"id": "sur_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Bo Tarrant, in the yard built out of ships. Hold {sprint} to run.", "done": "walked"},
			{"id": "sur_talk", "key": "{interact}", "text": "Say hello. The yellow marker shows the way.", "done": "talked"},
			{"id": "sur_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "sur_first", "key": "{attack}", "text": "Finish your training with Bo and bring his radio back to life.", "done": "quest:sur_first"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
	"ghost": {"site": "nocturne", "world": "Nocturne", "line": "A city without a sun, where it pays to be nobody.",
		"steps": [
			{"id": "gho_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Vesper Lin, south-west, where the lamps are out. Hold {sprint} to run.", "done": "walked"},
			{"id": "gho_talk", "key": "{interact}", "text": "Say hello. The yellow marker shows the way.", "done": "talked"},
			{"id": "gho_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "gho_first", "key": "{attack}", "text": "Finish your training with Vesper and open the Lender's strongbox.", "done": "quest:gho_first"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
	"scout": {"site": "zephyr", "world": "Zephyr", "line": "Islands over a sea of clouds. The best place there is to jump off.",
		"steps": [
			{"id": "sco_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Pell Anders, on the stage with the flags. Hold {sprint} to run.", "done": "walked"},
			{"id": "sco_talk", "key": "{interact}", "text": "Say hello. The yellow marker shows the way.", "done": "talked"},
			{"id": "sco_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "sco_first", "key": "{attack}", "text": "Finish your training with Pell and run her course.", "done": "quest:sco_first"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
	"luminar": {"site": "frosthollow", "world": "Frosthollow", "line": "Ice, silence, and a circle of forty stones.",
		"steps": [
			{"id": "lum_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Ivo Senn, in the stone circle to the north. Hold {sprint} to run.", "done": "walked"},
			{"id": "lum_talk", "key": "{interact}", "text": "Say hello. The yellow marker shows the way.", "done": "talked"},
			{"id": "lum_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "lum_first", "key": "{attack}", "text": "Finish your training with Ivo and ring the bell on the ice.", "done": "quest:lum_first"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
	"umbral": {"site": "glowmire", "world": "Glowmire", "line": "A violet jungle that is always hungry. You will get along.",
		"steps": [
			{"id": "umb_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Edda Voss, where the red light is. Hold {sprint} to run.", "done": "walked"},
			{"id": "umb_talk", "key": "{interact}", "text": "Say hello. The yellow marker shows the way.", "done": "talked"},
			{"id": "umb_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "umb_first", "key": "{attack}", "text": "Finish your training with Edda and wake the lanterns.", "done": "quest:umb_first"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
	"medic": {"site": "tidewater", "world": "Tidewater", "line": "Islands, boats, and a Ward that never has enough beds.",
		"steps": [
			{"id": "med_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Amparo Reis, in the Ward with the white roof. Hold {sprint} to run.", "done": "walked"},
			{"id": "med_talk", "key": "{interact}", "text": "Say hello. The yellow marker shows the way.", "done": "talked"},
			{"id": "med_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "med_first", "key": "{attack}", "text": "Finish your training with Amparo and treat her three patients.", "done": "quest:med_first"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
	"builder": {"site": "industria", "world": "Industria Valley", "line": "Pumps, workshops, and an old station that should be switched off.",
		"steps": [
			{"id": "bld_move", "key": "{move_forward} {move_left} {move_back} {move_right}", "text": "Walk to Odile Marchetti, on the workshop floor. Hold {sprint} to run.", "done": "walked"},
			{"id": "bld_talk", "key": "{interact}", "text": "Say hello. The yellow marker shows the way.", "done": "talked"},
			{"id": "bld_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the violet bar, which comes back by itself.", "done": "power"},
			{"id": "bld_first", "key": "{attack}", "text": "Finish your training with Odile and defend Pump Two.", "done": "quest:bld_first"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
}


## The classes that really begin on their world. The others start aboard their ship, as before. A class goes on this list
## once it was played from the class window to Mara and looked at on screen.
## CLASS_HOMES in the environment changes that for tests: "all", "off", or names such as "vanguard,ghost".
const READY: Array[String] = ["vanguard", "ghost", "scout", "survivor"]


static func ready(class_id: String) -> bool:
	var asked := OS.get_environment("CLASS_HOMES")
	if not HOMES.has(class_id) or asked == "off":
		return false
	return class_id in READY if asked.is_empty() else asked == "all" or class_id in asked.split(",")


static func home(class_id: String) -> Dictionary:
	return HOMES[class_id] if ready(class_id) else {}
