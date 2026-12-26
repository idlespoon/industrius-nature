extends Node

## Food, drink and small trade over a counter, and the meal somebody still feels. A child of the Journal, which
## keeps the meal with the rest of the character: state.meal = {"id": dish, "until": unix time}.

const Data = preload("res://game/quests/counters.gd")
const Story = preload("res://game/quests/story.gd")
const Crafting = preload("res://game/quests/crafting.gd")
const Clock = preload("res://game/clock.gd")

var _wait := 0.0
var _fed := {} # character id -> the dish that is counted in their bonuses


func serves(who: String) -> bool:
	return Data.COUNTERS.has(who)


## Somebody with a counter says their lines like everybody else, and offers what they have.
func open(player: Node, npc: Node) -> void:
	_page(player, str(npc.npc_id), 0)


func _npc(who: String) -> Node:
	for npc in get_tree().get_nodes_in_group("town_npc"):
		if str(npc.get("npc_id")) == who:
			return npc
	return null


func _say(player: Node, who: String, line: String, choices: Array) -> void:
	var npc := _npc(who)
	Journal._show(player, who, line, choices, str(npc.role) if npc else "", str(npc.display_name) if npc else "")


func _page(player: Node, who: String, page: int) -> void:
	var npc := _npc(who)
	if npc == null:
		return
	var lines: PackedStringArray = npc._lines()
	page = clampi(page, 0, lines.size() - 1)
	var out := [Journal._choice(who, "counter", "menu", str(Data.COUNTERS[who].ask))]
	if page < lines.size() - 1:
		out.append(Journal._choice(who, "counter", "page:%d" % (page + 1), "Go on"))
	_say(player, who, lines[page], out)


## Called by the Journal, which has checked that the player stands there.
func pick(player: Node, who: String, arg: String) -> void:
	if not serves(who):
		return
	var spec: Dictionary = Data.COUNTERS[who]
	var what := arg.get_slice(":", 1)
	match arg.get_slice(":", 0):
		"page":
			_page(player, who, int(what))
			return
		"eat":
			if what in spec.get("menu", []):
				eat(player, what)
		"buy":
			for row: Array in spec.get("goods", []):
				if str(row[0]) == what:
					_buy(player, what, int(row[1]))
		"sell":
			if bool(spec.get("buys", false)) and Crafting.VALUES.has(what):
				_sell(player, what)
			_show_sell(player, who)
			return
		"selling":
			if bool(spec.get("buys", false)):
				_show_sell(player, who)
			return
	_show_menu(player, who)


func _show_menu(player: Node, who: String) -> void:
	var spec: Dictionary = Data.COUNTERS[who]
	var out := []
	for id: String in spec.get("menu", []):
		var dish: Dictionary = Data.DISHES[id]
		out.append(Journal._choice(who, "counter", "eat:" + id, "%s  (%s)  %s" % [dish.name, "free" if int(dish.price) == 0 else "%d credits" % int(dish.price), Data.dish_text(id)]))
	for row: Array in spec.get("goods", []):
		out.append(Journal._choice(who, "counter", "buy:" + str(row[0]), "%s  (%d credits)" % [Story.item_name(str(row[0])), int(row[1])]))
	if bool(spec.get("buys", false)):
		out.append(Journal._choice(who, "counter", "selling", "I have materials to sell"))
	out.append(Journal._choice(who, "counter", "page:0", "Back"))
	_say(player, who, "%s\nYou have %d credits." % [spec.line, Economy.credits_of(int(player.owner_peer_id))], out)


func _show_sell(player: Node, who: String) -> void:
	var out := []
	for id: String in Crafting.VALUES:
		var held: int = player.inventory.count_def(id)
		if held > 0 and out.size() < 7:
			out.append(Journal._choice(who, "counter", "sell:" + id, "%s x%d  (%d credits)" % [Story.item_name(id), held, held * int(Crafting.VALUES[id])]))
	var line := "Put it on the scale." if not out.is_empty() else "There is nothing in that bag for my scale."
	_say(player, who, line, out + [Journal._choice(who, "counter", "menu", "Back")])


func _pay(player: Node, price: int) -> bool:
	if price > 0:
		if not Economy.can_afford(int(player.owner_peer_id), price):
			Journal._tell(str(player.character_id), "info", "Not enough credits", "That costs %d." % price)
			return false
		Economy.add_credits(int(player.owner_peer_id), -price)
		player._push_credits()
		player._mark_persist_dirty()
	return true


func _buy(player: Node, id: String, price: int) -> void:
	if not Economy.can_afford(int(player.owner_peer_id), price):
		_pay(player, price)
		return
	if player.inventory.add_or_stack(Items.catalog().make_instance(id, 1)) != null:
		Journal._tell(str(player.character_id), "info", "Your bag is full", "Make room and try again.")
		return
	player._push_inventory()
	_pay(player, price)


func _sell(player: Node, id: String) -> void:
	var held: int = player.inventory.count_def(id)
	if held > 0 and player.inventory.consume_def(id, held):
		Economy.add_credits(int(player.owner_peer_id), held * int(Crafting.VALUES[id]))
		player._push_inventory()
		player._push_credits()
		player._mark_persist_dirty()


func eat(player: Node, id: String) -> bool:
	var dish: Dictionary = Data.DISHES[id]
	if player.has_method("is_alive") and not player.is_alive() or not _pay(player, int(dish.price)):
		return false
	var cid := str(player.character_id)
	Journal.state_of(cid)["meal"] = {"id": id, "until": Clock.now() + int(dish.get("minutes", Data.MINUTES)) * 60}
	_fed.erase(cid)
	step()
	var health: Node = player.get("_health")
	if health != null:
		health.current = minf(health.max_health, health.current + health.max_health * float(dish.heal))
		player._push_stats()
	Journal._tell(cid, "info", str(dish.name), "You feel better: %s." % Data.dish_text(id))
	Journal._touch(cid)
	return true


func meal_in(state: Dictionary) -> String:
	var meal: Dictionary = state.get("meal", {})
	return str(meal.get("id", "")) if Data.DISHES.has(str(meal.get("id", ""))) and int(meal.get("until", 0)) > Clock.now() else ""


## Asked by the combat kit whenever it counts bonuses, on the server and on the player's own computer.
func bonus_for(player: Node) -> Dictionary:
	var state: Dictionary = Journal.states.get(str(player.character_id), {}) if Journal._is_server() else (Journal.mine if player.has_method("is_local_owner") and player.is_local_owner() else {})
	var meal := meal_in(state)
	return Data.DISHES[meal].bonus if not meal.is_empty() else {}


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and Journal.active:
		_wait = 1.0
		step()


## Counts bonuses again when a meal begins or ends, also after a player comes back.
func step() -> void:
	var server: bool = Journal._is_server()
	for player: Node in get_tree().get_nodes_in_group("player"):
		var cid := str(player.character_id)
		if server and not Journal.states.has(cid) or not server and not player.is_local_owner():
			continue
		var meal := meal_in(Journal.states[cid] if server else Journal.mine)
		var kit: Node = player.get_node_or_null("Kit")
		if meal == str(_fed.get(cid, "")) or kit == null:
			continue
		if server and meal.is_empty():
			Journal._tell(cid, "info", "The meal wears off", "Something warm would be nice.")
		_fed[cid] = meal
		kit.refresh_totals()
		if server:
			player._push_stats()
