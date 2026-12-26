extends RefCounted

## The rules of settlements that players found: their size, who works there for pay, and what travellers buy.
## Only rules; net/towns.gd runs them on the server and scenes/structures/town_exterior.gd shows the square.

const RADIUS := 60.0 # metres from the marker that belong to a settlement
const APART := 130.0 # between two markers
const DAY := 86400.0
const MEMBERS := 40
const MONEY_ROOM := 100000
const STALL_ROOM := 40 # goods of everybody together
const STALL_EACH := 12
const CATCH_UP := 72 # hours that travellers make up for
const TRAVELLERS := 40 # credits they spend in an hour
const GUARD_REACH := 50.0 # metres around the marker
const GUARD_HEALTH := 120.0
const GUARD_REST := 180.0 # seconds until a guard who was beaten stands up again
const GUARD_SHOT := 1.5 # seconds between shots
const GUARD_HARM := 0.08 # of an ordinary enemy's health with each shot
const RULES := {"all": "Anybody may build here", "members": "Members may build here", "founder": "Only the founder builds here"}
const STAFF := {
	"keeper": {"title": "Shopkeeper", "wage": 60, "note": "Sells what members put on the stall, also to travellers while everybody is away."},
	"banker": {"title": "Banker", "wage": 80, "note": "Opens your own bank storage right here."},
	"guard_1": {"title": "Guard", "wage": 120, "note": "Shoots at creatures and raiders near the marker. A strong enemy can still win."},
	"guard_2": {"title": "Second guard", "wage": 120, "note": "Two guards bring down an enemy twice as fast."},
}
const LOOKS := {"keeper": ["F_Casual", "M_Casual_Hoodie"], "banker": ["F_Suit", "M_Suit"], "guard_1": ["F_Soldier", "M_Swat"], "guard_2": ["M_Swat", "F_Soldier"]}
const NAMES := [
	["Marta Quill", "Ansel Broom", "Ione Tarrow", "Hob Lessing", "Pia Corvane"], ["Edda Finch", "Silas Ardmore", "Ruth Callender", "Orsino Pell"],
	["Dagny Holt", "Bram Castellan", "Yara Voss", "Kester Rudd", "Nils Okonjo"],
]


static func blank() -> Dictionary:
	return {"rule": "members", "join": true, "members": {}, "money": 0, "staff": {}, "goods": [], "due": {}, "sold_at": 0.0, "left": "", "old": []}


static func hire(town: Dictionary, role: String, now: float, pick: int) -> void:
	var names: Array = NAMES[{"keeper": 0, "banker": 1}.get(role, 2)]
	var taken: Array = town.staff.values().map(func(one: Dictionary) -> String: return str(one.name))
	var free := names.filter(func(label: String) -> bool: return not taken.has(label))
	town.money = int(town.money) - int(STAFF[role].wage)
	town.staff[role] = {"name": free[posmod(pick, free.size())], "look": posmod(pick, 2), "until": now + DAY}
	if role == "keeper":
		town.sold_at = now


static func wages(town: Dictionary) -> int:
	var out := 0
	for role: String in town.staff:
		out += int(STAFF[role].wage)
	return out


## Pays everybody whose day is over, the earliest first, and lets go whom the money does not reach. Also makes the
## sales of the time that passed. Returns {"left": [names], "sold": credits}. prices: item -> its market price.
static func advance(town: Dictionary, now: float, prices: Dictionary, seed_number: int) -> Dictionary:
	var out := {"left": [], "sold": 0}
	var works_until := now if town.staff.has("keeper") else 0.0
	while true:
		var next := ""
		for role: String in town.staff:
			if float(town.staff[role].until) <= now and (next.is_empty() or float(town.staff[role].until) < float(town.staff[next].until)):
				next = role
		if next.is_empty():
			break
		var wage := int(STAFF[next].wage)
		if int(town.money) >= wage:
			town.money = int(town.money) - wage
			town.staff[next].until = float(town.staff[next].until) + DAY
		else:
			if next == "keeper":
				works_until = float(town.staff[next].until)
			out.left.append(str(town.staff[next].name))
			town.staff.erase(next)
	if works_until > 0.0:
		town.sold_at = maxf(float(town.sold_at), works_until - CATCH_UP * 3600.0)
		while float(town.sold_at) + 3600.0 <= works_until:
			town.sold_at = float(town.sold_at) + 3600.0
			out.sold += _travellers(town, prices, hash([seed_number, int(float(town.sold_at) / 3600.0)]))
	return out


## An hour of travellers: they buy one kind of thing, and never for more than a market asks.
static func _travellers(town: Dictionary, prices: Dictionary, seed_number: int) -> int:
	var fair: Array = town.goods.filter(func(good: Dictionary) -> bool: return int(good.price) <= int(prices.get(str(good.item.def_id), 0)))
	if fair.is_empty():
		return 0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number
	var good: Dictionary = fair[rng.randi() % fair.size()]
	var many := mini(TRAVELLERS / int(good.price), int(good.item.quantity))
	if many < 1:
		# Something dear is bought now and then instead of every hour.
		if rng.randf() > float(TRAVELLERS) / int(good.price):
			return 0
		many = 1
	return sell(town, good, many)


## Takes pieces off the stall and notes what their seller is owed.
static func sell(town: Dictionary, good: Dictionary, many: int) -> int:
	var money := many * int(good.price)
	town.due[str(good.by)] = int(town.due.get(str(good.by), 0)) + money
	good.item.quantity = int(good.item.quantity) - many
	if int(good.item.quantity) <= 0:
		town.goods.erase(good)
	return money


## Puts right what a damaged or older save holds.
static func clean(saved: Variant, now: float, known: Callable) -> Dictionary:
	var out := blank()
	if not saved is Dictionary:
		return out
	if RULES.has(str(saved.get("rule", ""))):
		out.rule = str(saved.rule)
	out.join = bool(saved.get("join", true))
	out.money = clampi(int(saved.get("money", 0)), 0, MONEY_ROOM)
	out.sold_at = clampf(float(saved.get("sold_at", now)), 0.0, now)
	out.left = str(saved.get("left", ""))
	for cid: Variant in saved.old if saved.get("old") is Array else []:
		out.old.append(str(cid))
	for cid: String in saved.members if saved.get("members") is Dictionary else {}:
		out.members[cid] = str(saved.members[cid])
	for cid: String in saved.due if saved.get("due") is Dictionary else {}:
		if int(saved.due[cid]) > 0:
			out.due[cid] = int(saved.due[cid])
	for role: String in saved.staff if saved.get("staff") is Dictionary else {}:
		var one: Variant = saved.staff[role]
		if STAFF.has(role) and one is Dictionary:
			out.staff[role] = {"name": str(one.get("name", "Somebody")), "look": posmod(int(one.get("look", 0)), 2), "until": minf(float(one.get("until", now)), now + DAY)}
	for good: Variant in saved.goods if saved.get("goods") is Array else []:
		if good is Dictionary and good.get("item") is Dictionary and known.call(str(good.item.get("def_id", ""))) and int(good.item.get("quantity", 0)) > 0:
			out.goods.append({"id": int(good.get("id", 0)), "item": good.item.duplicate(true), "price": maxi(1, int(good.get("price", 1))), "by": str(good.get("by", "")), "by_name": str(good.get("by_name", "Nomad"))})
	return out
