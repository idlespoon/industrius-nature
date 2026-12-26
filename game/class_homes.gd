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
static var HOMES := {}


static func home(class_id: String) -> Dictionary:
	return HOMES.get(class_id, {})
