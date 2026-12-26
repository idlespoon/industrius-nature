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
			{"id": "van_power", "key": "{power_1} {power_2} {power_3}", "text": "These are your class powers. They cost flux, the blue bar, which comes back by itself.", "done": "power"},
			{"id": "van_watch", "key": "{attack}", "text": "Finish your training with Hedda and hold Air Shaft Two.", "done": "quest:van_watch"}],
		"then": ["bag", "quests", "seat", "launch", "map", "land"]},
}


static func home(class_id: String) -> Dictionary:
	return HOMES.get(class_id, {})
