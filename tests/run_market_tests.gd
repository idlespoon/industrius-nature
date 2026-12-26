extends SceneTree

## Money: nobody may get rich by standing between two traders. Every shop and market is compared with every
## place that buys, directly and through crafting. Prints a table of what each recipe earns.

## Buying everything and crafting may pay for the time it takes, but not more than this.
const MAX_CREDITS_PER_SEC := 1.5
const Market = preload("res://game/market.gd")

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var Crafting: GDScript = load("res://game/quests/crafting.gd")
	var recipes: Node = root.get_node("RecipeRegistry")
	var cost := {} # cheapest price in credits
	for faction: String in Crafting.SHOPS:
		for row: Array in Crafting.SHOPS[faction]:
			if not str(row[0]).begins_with("bp:"):
				cost[row[0]] = minf(float(cost.get(row[0], INF)), ceilf(float(row[1]) * (0.8 if Crafting.VALUES.has(row[0]) else 0.68))) # the best discount: Rest and Honored
	var Counters: GDScript = load("res://game/quests/counters.gd")
	for who: String in Counters.COUNTERS:
		for row: Array in Counters.COUNTERS[who].get("goods", []):
			cost[row[0]] = minf(float(cost.get(row[0], INF)), float(row[1]))
	for id: String in Market.SUPPLIES:
		cost[id] = minf(float(cost.get(id, INF)), float(Market.SUPPLIES[id]))
	var sale := {}
	for id: String in Crafting.VALUES:
		sale[id] = float(Crafting.VALUES[id])
	for id: String in Market.SUPPLIES:
		sale[id] = maxf(float(sale.get(id, 0.0)), Market.supply_sell_price(id))
	for id: String in Market.AMMO:
		cost[id] = float(Market.AMMO[id][1]) / float(Market.AMMO[id][0])
		_check(not sale.has(id), "nobody buys %s back" % id)
	for id: String in cost:
		_check(float(sale.get(id, 0.0)) <= float(cost[id]), "%s: bought for %d, sold for %d" % [id, cost[id], sale.get(id, 0)])
	_test_plain(cost.duplicate(), sale, recipes)
	var time := {}
	for _round in 12:
		for recipe_id: String in recipes.all_ids():
			var recipe: Dictionary = recipes.get_recipe(recipe_id)
			var spent := 0.0
			var secs := float(recipe.duration_sec)
			for need: Dictionary in recipe.inputs:
				spent += float(cost.get(need.def_id, INF)) * int(need.qty)
				secs += float(time.get(need.def_id, 0.0)) * int(need.qty)
			for made: Dictionary in recipe.outputs:
				var each: float = spent / (int(made.qty) * (1.0 + (Crafting.extra_chance(10) + (0.15 if str(recipe.station_type) == "furnace" else 0.0))))
				if each < float(cost.get(made.def_id, INF)):
					cost[made.def_id] = each
					time[made.def_id] = secs * Crafting.speed(10) * (0.75 if str(recipe.station_type) == "furnace" else 1.0) / (int(made.qty) * (1.0 + (Crafting.extra_chance(10) + (0.15 if str(recipe.station_type) == "furnace" else 0.0))))
	var rows := []
	for id: String in time:
		if sale.has(id):
			var gain: float = (float(sale[id]) - float(cost[id])) / maxf(0.1, float(time[id]))
			rows.append([gain, id])
			_check(gain <= MAX_CREDITS_PER_SEC, "%s: %.1f in, %.1f out, %.2f credits a second" % [id, cost[id], sale[id], gain])
	rows.sort()
	print("credits a second from bought goods: ", ", ".join(rows.map(func(r: Array) -> String: return "%s %.2f" % [r[1], r[0]])))
	for recipe_id: String in recipes.all_ids():
		var recipe: Dictionary = recipes.get_recipe(recipe_id)
		var before := 0.0
		for need: Dictionary in recipe.inputs:
			before += float(sale.get(need.def_id, 0.0)) * int(need.qty)
		var out: Dictionary = recipe.outputs[0]
		if sale.has(out.def_id):
			var after: float = float(sale[out.def_id]) * int(out.qty)
			print("%-26s %5.0f -> %5.0f" % [recipe_id, before, after])
			# Bolts are cheap everywhere, so nobody makes them to sell.
			_check(after >= before * 0.75 or out.def_id == "fastener", "%s: working the materials must not make them cheaper (%d to %d)" % [recipe_id, before, after])
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(1 if _failures > 0 else 0)


## Without a crafter's bonuses, buying the parts, making the thing and selling it must never leave more than it cost.
func _test_plain(cost: Dictionary, sale: Dictionary, recipes: Node) -> void:
	for _round in 12:
		for recipe_id: String in recipes.all_ids():
			var recipe: Dictionary = recipes.get_recipe(recipe_id)
			var spent := 0.0
			for need: Dictionary in recipe.inputs:
				spent += float(cost.get(need.def_id, INF)) * int(need.qty)
			for made: Dictionary in recipe.outputs:
				cost[made.def_id] = minf(float(cost.get(made.def_id, INF)), spent / int(made.qty))
	for id: String in cost:
		_check(float(sale.get(id, 0.0)) <= float(cost[id]), "%s: made for %.1f, sold for %.1f" % [id, cost[id], sale.get(id, 0.0)])


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL ", what)
