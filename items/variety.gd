extends RefCounted

## Named varieties of raw materials, and of what is made from them. A variety is an item of its own, "iron_ore~talvek".
## Whoever asks for "iron_ore" takes any of them, so recipes, quests and shops know only the plain material.
## The list is fixed and the same on the server and every client. Names may be added at the end, never moved.

const MARK := "~"
## Raw material -> its varieties, the poor and common ones first.
const NAMES := {
	"iron_ore": ["talvek", "orrin", "durnhal", "sarrow", "kethic", "moorlan"],
	"copper_ore": ["brannic", "ossel", "vantry", "pellan", "harrowmere", "ysolt"],
	"cobalt_ore": ["dunmar", "ishkel", "norrith", "caldane", "wexler", "tamryn"],
	"lunite_ore": ["pallor", "greywake", "sethine", "ombric", "luthane", "whitmoor"],
	"titanium_ore": ["hadrick", "corvane", "ruskel", "elmarch", "stennick", "aurelan"],
	"cryo_crystal": ["rimefall", "northglass", "hollin", "skarn", "veyra", "stillwater"],
	"silica": ["drabben", "millrace", "feldrin", "quennel", "brightsand", "clearmark"],
	"crude_oil": ["tarrow", "blackfen", "mirelock", "ambrel", "goldenseep", "sweetwell"],
	"raw_gas": ["murkvent", "palefire", "thessel", "kindle", "bluebreath", "highflame"],
}
## What keeps the name of the variety it was made from.
const MADE := {
	"iron_ore": ["iron_ingot", "iron_plate", "steel_ingot"],
	"copper_ore": ["copper_ingot", "copper_wire"],
	"cobalt_ore": ["cobalt_ingot"],
	"lunite_ore": ["lunite_ingot", "alloy_plate"],
	"titanium_ore": ["titanium_ingot"],
}
const TRAITS := ["purity", "strength", "energy"]
const WORDS := {"purity": "Purity", "strength": "Strength", "energy": "Energy"}
const PLAIN := 40 # up to here a variety is as good as the plain material

static var _traits := {}


static func base(id: String) -> String:
	return id.get_slice(MARK, 0)


## The name of a variety, or "".
static func tag(id: String) -> String:
	return id.get_slice(MARK, 1) if id.contains(MARK) else ""


static func matches(id: String, wanted: String) -> bool:
	return id == wanted or id.begins_with(wanted + MARK)


## Which raw material a name belongs to. Every name is used once.
static func source(name: String) -> String:
	for id: String in NAMES:
		if name in (NAMES[id] as Array):
			return id
	return ""


static func is_known(id: String) -> bool:
	var name := tag(id)
	if name.is_empty():
		return false
	var from := source(name)
	return not from.is_empty() and (base(id) == from or base(id) in (MADE.get(from, []) as Array))


## An id that may come from an older or newer build: an unknown variety is the plain material.
static func safe(id: String) -> String:
	return id if not id.contains(MARK) or is_known(id) else base(id)


static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for from: String in NAMES:
		for what: String in [from] + MADE.get(from, []):
			for name: String in NAMES[from]:
				out.append(what + MARK + name)
	return out


## {"purity", "strength", "energy"}, each 1 to 100. Later names are better on average, but none is best at everything.
static func traits(id: String) -> Dictionary:
	var name := tag(id)
	if name.is_empty() or source(name).is_empty():
		return {"purity": PLAIN, "strength": PLAIN, "energy": PLAIN}
	if not _traits.has(name):
		var place: int = (NAMES[source(name)] as Array).find(name)
		var out := {}
		for i in TRAITS.size():
			var roll := 0
			for letter in (name + TRAITS[i]).to_utf8_buffer():
				roll = (roll * 131 + letter) % 9973
			out[TRAITS[i]] = clampi(30 + place * 9 + roll % 45 - 18, 5, 98)
		_traits[name] = out
	return _traits[name]


## How much a trait helps, 0 to 1. Poor varieties never do worse than the plain material.
static func help(id: String, trait_id: String) -> float:
	return clampf((float(traits(id)[trait_id]) - PLAIN) / (98.0 - PLAIN), 0.0, 1.0)


static func worth(id: String) -> int:
	var all := traits(id)
	return int(all.purity) + int(all.strength) + int(all.energy)


static func word(id: String) -> String:
	var all := worth(id)
	return "Superb" if all >= 220 else "Fine" if all >= 180 else "Good" if all >= 145 else "Fair" if all >= 110 else "Poor"


# --- amounts of things, as {id: how many} -----------------------------------------------------------

static func count(stock: Dictionary, wanted: String) -> int:
	var out := 0
	for id: String in stock:
		if matches(id, wanted):
			out += int(stock[id])
	return out


## The order in which varieties are used up: the plain and poor ones first, or the best first.
static func sorted_for(ids: Array, best: bool) -> Array:
	var out := ids.duplicate()
	out.sort_custom(func(a: String, b: String) -> bool:
		var x := worth(a) if a.contains(MARK) else 0
		var y := worth(b) if b.contains(MARK) else 0
		return a < b if x == y else (x > y if best else x < y))
	return out


## Takes pieces out of a stock and says which ones. Takes less when there is less.
static func take(stock: Dictionary, wanted: String, many: int, best := false) -> Dictionary:
	var out := {}
	var left := many
	for id: String in sorted_for(stock.keys().filter(func(id: String) -> bool: return matches(id, wanted)), best):
		if left <= 0:
			break
		var piece := mini(left, int(stock[id]))
		if piece <= 0:
			continue
		out[id] = piece
		left -= piece
		stock[id] = int(stock[id]) - piece
		if int(stock[id]) <= 0:
			stock.erase(id)
	return out


static func add(stock: Dictionary, more: Dictionary) -> void:
	for id: String in more:
		stock[id] = int(stock.get(id, 0)) + int(more[id])


## How much what went into something helps, for each trait 0 to 1, by share of the pieces that can have a variety.
static func grade(used: Dictionary) -> Dictionary:
	var out := {"purity": 0.0, "strength": 0.0, "energy": 0.0}
	var all := 0
	for id: String in used:
		if has_varieties(base(id)):
			all += int(used[id])
	if all == 0:
		return out
	for id: String in used:
		if id.contains(MARK):
			for one: String in TRAITS:
				out[one] += help(id, one) * int(used[id]) / float(all)
	return out


static func has_varieties(plain: String) -> bool:
	if NAMES.has(plain):
		return true
	for from: String in MADE:
		if plain in (MADE[from] as Array):
			return true
	return false


## The product under the name of the variety most of it was made from, if that product has names at all.
static func carry(product: String, used: Dictionary) -> String:
	var best := ""
	var most := 0
	for id: String in sorted_for(used.keys(), true):
		var named := product + MARK + tag(id)
		if id.contains(MARK) and int(used[id]) > most and is_known(named):
			best = named
			most = int(used[id])
	# A mix is only named after a variety that makes up at least half of what has names.
	var all := 0
	for id: String in used:
		if not best.is_empty() and (base(id) == source(tag(best)) or base(id) in (MADE.get(source(tag(best)), []) as Array)):
			all += int(used[id])
	return best if not best.is_empty() and most * 2 >= all else product


## Adds every variety to the item catalog, once the plain materials are in it.
static func install(catalog: Node) -> void:
	for id: String in all_ids():
		var plain: ItemDef = catalog.get_def(base(id))
		if plain == null or catalog.has_def(id):
			continue
		var data := plain.to_dict()
		data.id = id
		data.display_name = "%s %s" % [tag(id).capitalize(), plain.display_name]
		if str(data.icon_id).is_empty():
			data.icon_id = "item." + base(id)
		catalog.register_def(ItemDef.from_dict(data))
