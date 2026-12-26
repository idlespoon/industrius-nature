extends Node

## Runs planters, stoves, meals, wild plants, dig sites and the catalog on the server. Child of the Journal.
## What a player has picked, dug up, eaten and recorded is kept in their journal. Crops are kept with the world,
## because they stand in a planter that anybody on board can see.

const Data = preload("res://game/quests/homestead.gd")
const Clock = preload("res://game/clock.gd")
const Thing = preload("res://scenes/quests/field_thing.gd")
const Story = preload("res://game/quests/story.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Art = preload("res://game/art.gd")
const DIGS := 3

signal grown_changed

## entity id of a planter -> {crop, at (planted), wet (watered by a friend or by its owner)}
var crops := {}
## Where things stand. The server looks for good ground once, and everybody else is told.
var field := {} # site -> [[kind, id, crop, position]]
var things := {} # id -> Node3D
var _hosts := {}
var _wait := 0
var _tick := 0.0
var _fed := {} # character id -> the meal their bonuses were last counted with
var _views := {} # entity id -> {node, step}
## Tests set this. Otherwise it is the real clock.
var now_override := -1


func now() -> int:
	return now_override if now_override >= 0 else int(Clock.now())


func reset() -> void:
	field.clear()
	things.clear()
	_hosts = {}
	_fed.clear()
	_views.clear()
	crops.clear()


func add_places(hosts: Dictionary) -> void:
	_hosts = hosts
	_wait = 20
	if not field.is_empty():
		_build()


func _physics_process(_delta: float) -> void:
	if _wait <= 0:
		return
	_wait -= 1
	if _wait == 0 and Journal._is_server() and field.is_empty() and not _hosts.is_empty():
		_survey()


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or not Journal.active and Journal.mine.is_empty():
		return
	_tick = 1.0
	step()
	if DisplayServer.get_name() != "headless":
		_show_crops()


# --- good ground ---------------------------------------------------------------------------------

func _survey() -> void:
	var space: PhysicsDirectSpaceState3D = (_hosts.values()[0] as Node3D).get_world_3d().direct_space_state
	for site: String in _hosts:
		var crop := Data.crop_at(site)
		if crop.is_empty():
			continue
		var rows := []
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("garden " + site)
		var used: Array[Vector3] = []
		for id: String in Journal.spots:
			if str(Story.SPOTS[id].site) == site and is_instance_valid(Journal.spots[id]):
				used.append(Journal.spots[id].global_position)
		for i in Data.WILD + DIGS:
			var dig := i >= Data.WILD
			var at := _ground(space, site, rng, used, 45.0 if dig else 18.0, 125.0 if dig else 90.0)
			if at == Vector3.INF:
				continue
			used.append(at)
			rows.append(["dig" if dig else "plant", "%s_%s_%d" % ["dig" if dig else "wild", site, i - Data.WILD if dig else i], "" if dig else crop, at])
		field[site] = rows
	for id: String in Journal.spots:
		if str(Story.SPOTS[id].kind) != "board" or not is_instance_valid(Journal.spots[id]):
			continue
		var board: Node3D = Journal.spots[id]
		var site := str(Story.SPOTS[id].site)
		for side: float in [2.6, -2.6, 3.6, -3.6]:
			var from := board.global_position + board.global_basis.x.normalized() * side + Vector3.UP * 1.5
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1))
			if hit.is_empty() or hit.normal.y < 0.9 or absf(hit.position.y - board.global_position.y) > 0.8 or not _roomy(space, hit.position, 0.75):
				continue
			if not field.has(site):
				field[site] = []
			field[site].append(["pot", "pot_" + site, "", hit.position])
			break
	_build()
	for peer in multiplayer.get_peers() if multiplayer.has_multiplayer_peer() else PackedInt32Array():
		_receive_field.rpc_id(peer, field)


func _ground(space: PhysicsDirectSpaceState3D, site: String, rng: RandomNumberGenerator, used: Array[Vector3], from: float, to: float) -> Vector3:
	var base: Vector3 = Galaxy.SITES[site].at
	var ground: Node3D = Fleet.world.sites.get(site) if Fleet.world != null and "sites" in Fleet.world else null
	for _try in 400:
		var way := Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(from, to)
		var top := base + Vector3(way.x, 70.0, way.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 120.0, 1))
		if hit.is_empty() or hit.normal.y < 0.88:
			continue
		var at: Vector3 = hit.position
		if Journal.origins.Data.kept_free(site).any(func(yard: Array) -> bool: return Vector2(yard[0].x, yard[0].z).distance_to(way) < float(yard[1])):
			continue # training yards and the places of first missions
		if ground != null and ground.has_method("height"):
			# A roof or a rock is not the ground, and nothing grows under water.
			if absf(at.y - ground.position.y - ground.height(way.x, way.y)) > 0.35 or site == "tidewater" and at.y < base.y + 0.8:
				continue
		elif not _is_soil(hit.collider):
			continue
		if used.any(func(p: Vector3) -> bool: return p.distance_to(at) < 9.0) or not _roomy(space, at, 0.8):
			continue
		return at
	return Vector3.INF


func _is_soil(what: Object) -> bool:
	return what != null and (what.is_class("Terrain3D") or "Terrain" in str((what as Node).get_path()) or "Ground" in str((what as Node).name))


func _roomy(space: PhysicsDirectSpaceState3D, at: Vector3, radius: float) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = radius
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = ball
	room.transform.origin = at + Vector3.UP * (radius + 0.4)
	room.collision_mask = 5
	return space.intersect_shape(room, 1).is_empty()


func _build() -> void:
	for site: String in field:
		if not _hosts.has(site) or not is_instance_valid(_hosts[site]):
			continue
		for row: Array in field[site]:
			if things.has(row[1]):
				continue
			var thing: Node3D = Thing.make(str(row[0]), str(row[1]), str(row[2]))
			_hosts[site].add_child(thing)
			thing.global_position = row[3]
			things[row[1]] = thing


func send_to(player: Node) -> void:
	var peer := int(player.owner_peer_id)
	if Journal._remote(peer):
		if not field.is_empty():
			_receive_field.rpc_id(peer, field)
		_receive_crops.rpc_id(peer, crops)


@rpc("authority", "reliable", "call_remote")
func _receive_field(all: Dictionary) -> void:
	field = all
	_build()


@rpc("authority", "reliable", "call_remote")
func _receive_crops(all: Dictionary) -> void:
	crops = all
	grown_changed.emit()


@rpc("authority", "reliable", "call_remote")
func _receive_crop(entity_id: String, row: Dictionary) -> void:
	if row.is_empty():
		crops.erase(entity_id)
	else:
		crops[entity_id] = row
	grown_changed.emit()


func _tell_crop(entity_id: String) -> void:
	for peer in multiplayer.get_peers() if multiplayer.has_multiplayer_peer() else PackedInt32Array():
		_receive_crop.rpc_id(peer, entity_id, crops.get(entity_id, {}))
	if Persist:
		Persist.mark_world_dirty()


## Into the bag, then into the materials case. Only what fits in neither lands on the floor.
func _hand(player: Node, def_id: String, qty: int) -> void:
	var left: ItemInstance = player.inventory.add_or_stack(Items.catalog().make_instance(def_id, qty))
	if left == null:
		player._push_inventory()
		player._mark_persist_dirty()
		return
	var over: int = left.quantity - Journal.stow_item(player, left)
	player._push_inventory()
	if over > 0:
		Journal.give(player, def_id, over)
	else:
		Journal._tell(str(player.character_id), "info", "Your bag is full", "%s went into your materials case." % Story.item_name(def_id))


# --- in the wild ---------------------------------------------------------------------------------

## Seconds until this player finds something here again, 0 when it is ready.
func rests(state: Dictionary, id: String) -> int:
	return maxi(0, int((state.get("garden", {}) as Dictionary).get(id, 0)) - now())


func use(player: Node, thing: Node) -> void:
	var cid := str(player.character_id)
	if not Journal.active or cid.is_empty():
		return
	var state: Dictionary = Journal.state_of(cid)
	if thing.kind == "pot":
		open_stove(player, "hs:" + str(thing.thing_id))
		return
	var left := rests(state, thing.thing_id)
	if left > 0:
		Journal._tell(cid, "info", "Nothing here yet", "%s in %d min." % ["This one grows back" if thing.kind == "plant" else "The ground settles", ceili(left / 60.0)])
		return
	if thing.kind == "plant":
		_pick(player, cid, state, thing)
	else:
		_dig(player, cid, state, thing)
	Journal._touch(cid)


func _pick(player: Node, cid: String, state: Dictionary, thing: Node) -> void:
	var crop := str(thing.crop)
	state.garden[thing.thing_id] = now() + Data.REGROW
	var got := randi_range(1, 2)
	var seeds := 1 + int(randf() < 0.4)
	_hand(player, crop, got)
	_hand(player, Data.seed_of(crop), seeds)
	player.server_add_xp(12)
	record(player, [["greens", crop]])
	Journal.note_harvest(player, crop, got)
	Journal._tell(cid, "info", str(Data.CROPS[crop].name), "+%d, and %d seed%s for a planter." % [got, seeds, "" if seeds == 1 else "s"])


func _dig(player: Node, cid: String, state: Dictionary, thing: Node) -> void:
	var id := str(thing.thing_id)
	var parts := id.split("_")
	var relic: String = Data.relics_of(parts[1])[int(parts[2])]
	var known: bool = state.catalog.has("relics:" + relic)
	# A relic that was lost can be found again. It has no price, so nobody gains by having two.
	var fresh := not known or not _owns(player, relic)
	if fresh and player.inventory.find_fit(Items.catalog().make_instance(relic, 1)).x < 0:
		Journal._tell(cid, "info", "Your bag is full", "Something big is down there. Make room for it (2 by 2) and dig again.")
		return
	state.garden[id] = now() + Data.SETTLE
	if fresh:
		Journal.give(player, relic, 1)
		player.server_add_xp(40 if known else 150)
		Journal._tell(cid, "found", str(Data.RELICS[relic][0]), "Put it on show at home: build menu ({build}), Trophies.")
		record(player, [["relics", relic]])
	else:
		var shards := randi_range(2, 4)
		_hand(player, Data.SHARD, shards)
		player.server_add_xp(40)
		Journal._tell(cid, "info", "Fossil shards", "+%d. Collectors pay for them." % shards)
	Journal.event(player, "dig", relic if fresh else Data.SHARD)


func _owns(player: Node, relic: String) -> bool:
	if player.inventory.count_def(relic) > 0:
		return true
	for piece: Node in get_tree().get_nodes_in_group("building"):
		if str(piece.def_id) == relic + "_shown" and str(piece.owner_character_id) == str(player.character_id):
			return true
	return false


# --- planters ------------------------------------------------------------------------------------

func near(player: Node3D, who: String) -> bool:
	var id := who.substr(3)
	var thing: Node3D = things.get(id) if things.has(id) and is_instance_valid(things[id]) else Construction.find_piece(id)
	return thing != null and thing.can_reach(player.global_position)


func title(who: String) -> String:
	var piece: Node = Construction.find_piece(who.substr(3))
	return "Cooking pot" if piece == null else str(BuildingRegistry.get_def(str(piece.def_id)).get("display_name", "Planter"))


## 0 to 1. Watering takes a fifth off the time.
func ripeness(entity_id: String) -> float:
	if not crops.has(entity_id):
		return 0.0
	var row: Dictionary = crops[entity_id]
	return Data.grown(str(row.crop), int(row.at), now())


func minutes_left(entity_id: String) -> int:
	var row: Dictionary = crops[entity_id]
	return ceili((float(Data.CROPS[row.crop].minutes) * 60.0 - (now() - int(row.at))) / 60.0)


func open_planter(player: Node, piece: Node, line := "") -> void:
	var id := str(piece.entity_id)
	var who := "hs:" + id
	var cid := str(player.character_id)
	var mine: bool = piece.can_modify(cid)
	var choices := []
	if crops.has(id):
		var crop: Dictionary = Data.CROPS[crops[id].crop]
		if ripeness(id) >= 1.0:
			line += "The %s is ripe." % str(crop.name).to_lower()
			if mine:
				choices.append(Journal._choice(who, "harvest", "", "Harvest %s" % crop.name))
		else:
			line += "%s, about %d min to go. It keeps growing while you are away." % [crop.name, minutes_left(id)]
			if not bool(crops[id].get("wet", false)):
				choices.append(Journal._choice(who, "water", "", "Water it (ready a fifth sooner)"))
			if mine:
				choices.append(Journal._choice(who, "clear", "", "Pull it out and keep the seed"))
	elif mine:
		choices.append(Journal._choice(who, "rations", "", "Collect rations"))
		for crop: String in Data.CROPS:
			var held: int = Journal.held(player, Data.seed_of(crop))
			if held > 0:
				choices.append(Journal._choice(who, "plant", crop, "Plant %s (%d seeds, %d min)" % [Data.CROPS[crop].name, held, int(Data.CROPS[crop].minutes)]))
		if line.is_empty():
			line = "Plain rations grow here by themselves. What will you plant instead?" if choices.size() > 1 else "Plain rations grow here by themselves. Wild plants on every world give seeds for something better."
	else:
		line += "This planter belongs to somebody else."
	Journal._show(player, who, line, choices, "Garden")


func _planter_choice(player: Node, piece: Node, verb: String, arg: String) -> void:
	var id := str(piece.entity_id)
	var cid := str(player.character_id)
	var mine: bool = piece.can_modify(cid)
	var line := ""
	match verb:
		"rations":
			if crops.has(id) or not mine:
				return
			line = Construction.collect(player, piece) + " "
		"plant":
			if crops.has(id) or not mine or not Data.CROPS.has(arg) or not Journal.spend(player, Data.seed_of(arg), 1):
				return
			if int(Construction.Furnishings.ready(BuildingRegistry.get_def(str(piece.def_id)).makes, maxi(int(piece.worked_unix), int(piece.built_unix)), now()).qty) > 0:
				Construction.collect(player, piece) # the rations that were ready are not thrown away
			crops[id] = {"crop": arg, "at": now(), "wet": false, "by": cid}
			_tell_crop(id)
			Journal.event(player, "plant", arg)
			Construction._commit(player) # seed and crop are saved together
			line = "Planted. "
		"water":
			if not crops.has(id) or bool(crops[id].get("wet", false)) or ripeness(id) >= 1.0:
				return
			crops[id].wet = true
			crops[id].at = int(crops[id].at) - int(Data.CROPS[crops[id].crop].minutes * 60.0 * 0.2)
			_tell_crop(id)
			player.server_add_xp(15)
			Journal.event(player, "water", str(crops[id].crop))
			line = "The leaves lift a little. "
		"clear":
			if not crops.has(id) or not mine:
				return
			_hand(player, Data.seed_of(str(crops[id].crop)), 1)
			crops.erase(id)
			piece.worked_unix = now()
			_tell_crop(id)
			Construction._commit(player)
		"harvest":
			if not crops.has(id) or not mine or ripeness(id) < 1.0:
				return
			var crop := str(crops[id].crop)
			var span: Array = Data.CROPS[crop]["yield"]
			var got := randi_range(int(span[0]), int(span[1]))
			var seeds := 1 + int(randf() < 0.5)
			crops.erase(id)
			piece.worked_unix = now()
			_tell_crop(id)
			_hand(player, crop, got)
			_hand(player, Data.seed_of(crop), seeds)
			player.server_add_xp(20 + 2 * int(Data.CROPS[crop].minutes))
			Journal.note_harvest(player, crop, got)
			Construction._commit(player)
			line = "%d %s and %d seed%s. " % [got, Data.CROPS[crop].name, seeds, "" if seeds == 1 else "s"]
	open_planter(player, piece, line)


## Called when a planter is taken down. What grew in it goes to whoever takes it down.
func cleared(player: Node, piece: Node) -> void:
	var id := str(piece.entity_id)
	if not crops.has(id):
		return
	var crop := str(crops[id].crop)
	var ripe := ripeness(id) >= 1.0
	crops.erase(id)
	_tell_crop(id)
	_hand(player, Data.seed_of(crop), 1)
	if ripe:
		_hand(player, crop, int(Data.CROPS[crop]["yield"][0]))


# --- cooking -------------------------------------------------------------------------------------

func _missing(player: Node, meal: String) -> PackedStringArray:
	var out := PackedStringArray()
	for id: String in Data.MEALS[meal]["in"]:
		var short: int = int(Data.MEALS[meal]["in"][id]) - Journal.held(player, id)
		if short > 0:
			out.append("%d %s" % [short, Story.item_name(id)])
	return out


## What can be cooked now comes first. The rest shows what is missing, so there is something to look for.
func open_stove(player: Node, who: String, line := "") -> void:
	var can := []
	var not_yet := PackedStringArray()
	for meal: String in Data.MEALS:
		var missing := _missing(player, meal)
		if missing.is_empty():
			can.append(Journal._choice(who, "cook", meal, "Cook %s: %s" % [Data.MEALS[meal].name, Data.meal_text(meal)]))
		elif missing.size() < (Data.MEALS[meal]["in"] as Dictionary).size() or not_yet.size() < 3:
			not_yet.append("%s needs %s more." % [Data.MEALS[meal].name, ", ".join(missing)])
	for meal: String in Data.MEALS:
		if Journal.held(player, "meal_" + meal) > 0:
			can.append(Journal._choice(who, "eat", meal, "Eat %s now" % Data.MEALS[meal].name))
	if line.is_empty():
		line = "It is hot, and it smells of somebody else's good idea."
	Journal._show(player, who, line + ("\n" + "\n".join(not_yet.slice(0, 4)) if not not_yet.is_empty() else ""), can, "Kitchen")


func pick(player: Node, who: String, verb: String, arg: String) -> void:
	var piece: Node = Construction.find_piece(who.substr(3))
	if piece != null and str(piece.def_id) == "planter":
		_planter_choice(player, piece, verb, arg)
		return
	if piece != null and str(BuildingRegistry.get_def(str(piece.def_id)).get("does", "")) != "cook" or not Data.MEALS.has(arg):
		return
	match verb:
		"cook":
			if not _missing(player, arg).is_empty():
				return
			for id: String in Data.MEALS[arg]["in"]:
				Journal.spend(player, id, int(Data.MEALS[arg]["in"][id]))
			_hand(player, "meal_" + arg, 1)
			player.server_add_xp(60 if bool(Data.MEALS[arg].get("table", false)) else 25)
			Journal.event(player, "cook", arg)
			open_stove(player, who, "One %s. Take it with you, or eat it while it is hot." % Data.MEALS[arg].name)
		"eat":
			eat(player, arg)
			open_stove(player, who)


## One meal counts at a time. A new one takes the place of the old one.
func eat(player: Node, meal: String) -> bool:
	if not Data.MEALS.has(meal) or player.has_method("is_alive") and not player.is_alive() or not Journal.spend(player, "meal_" + meal, 1):
		return false
	var spec: Dictionary = Data.MEALS[meal]
	var guests := [player]
	if bool(spec.get("table", false)):
		guests.append_array(Journal.company.mates(player))
	for guest: Node in guests:
		feel(guest, meal)
	Journal.event(player, "eat", meal)
	return true


## Starts what a meal does, from the own stove or from a counter. A new meal takes the place of the last one.
func feel(player: Node, meal: String) -> void:
	var cid := str(player.character_id)
	var spec := Data.meal(meal)
	Journal.state_of(cid)["meal"] = {"id": meal, "until": now() + int(spec.get("minutes", Data.MEAL_MINUTES)) * 60}
	step()
	var health: Node = player.get("_health")
	if health != null and spec.has("heal"):
		health.current = minf(health.max_health, health.current + health.max_health * float(spec.heal))
		player._push_stats()
	Journal._tell(cid, "info", str(spec.name), Data.meal_text(meal))
	Journal._touch(cid)


## The meal a journal still feels, or nothing.
func meal_in(state: Dictionary) -> String:
	var meal: Dictionary = state.get("meal", {})
	return str(meal.get("id", "")) if not Data.meal(str(meal.get("id", ""))).is_empty() and int(meal.get("until", 0)) > now() else ""


## Asked by the combat kit whenever it counts bonuses, on the server and on the player's own computer.
func bonus_for(player: Node) -> Dictionary:
	var state: Dictionary = Journal.states.get(str(player.character_id), {}) if Journal._is_server() else (Journal.mine if player.has_method("is_local_owner") and player.is_local_owner() else {})
	var meal := meal_in(state)
	return Data.meal(meal).bonus if not meal.is_empty() else {}


## Counts bonuses again when a meal begins or ends, also after a player comes back.
func step() -> void:
	var server: bool = Journal._is_server()
	if server:
		for id: String in crops:
			var grower := str(crops[id].get("by", ""))
			if not grower.is_empty() and ripeness(id) >= 1.0 and Journal._player_of(grower) != null:
				crops[id].by = "" # told once
				Journal._tell(grower, "info", "Ready to harvest", "The %s in your planter is ripe." % str(Data.CROPS[crops[id].crop].name).to_lower())
	for player: Node in Journal.company._players():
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


# --- the catalog ---------------------------------------------------------------------------------

## Adds what is new, pays for it, and pays for full pages. entries: [[set, id]]
func record(player: Node, entries: Array) -> int:
	var cid := str(player.character_id)
	var state: Dictionary = Journal.state_of(cid)
	var fresh := PackedStringArray()
	for entry: Array in entries:
		var key := "%s:%s" % [entry[0], entry[1]]
		if state.catalog.has(key) or not Data.members(entry[0]).has(entry[1]):
			continue
		state.catalog[key] = 1
		fresh.append("%s (%d of %d)" % [Data.entry_name(entry[0], entry[1]), have(state, entry[0]), Data.members(entry[0]).size()])
	if fresh.is_empty():
		return 0
	player.server_add_xp(25 * fresh.size())
	Journal._tell(cid, "found", "Recorded in your catalog", ", ".join(fresh))
	Journal.event(player, "record", "", fresh.size())
	for set_id: String in Data.SETS:
		if not state.sets.has(set_id) and have(state, set_id) >= Data.members(set_id).size():
			state.sets[set_id] = 1
			Journal._tell(cid, "done", "Page complete: %s" % Data.SETS[set_id].title, "  ".join(Journal._reward(cid, Data.SETS[set_id].reward, false)))
	for site: String in Galaxy.SITES:
		var under := Data.relics_of(site)
		var key := "relics_" + site
		if not under.is_empty() and not state.sets.has(key) and under.all(func(r: String) -> bool: return state.catalog.has("relics:" + r)):
			state.sets[key] = 1
			Journal._tell(cid, "done", "Everything under %s" % Galaxy.SITES[site].name, "  ".join(Journal._reward(cid, Data.RELIC_SITE_REWARD, false)))
	Journal._touch(cid)
	return fresh.size()


func have(state: Dictionary, set_id: String) -> int:
	return Data.members(set_id).filter(func(id: String) -> bool: return (state.get("catalog", {}) as Dictionary).has("%s:%s" % [set_id, id])).size()


## A survey pulse sees what is close, and shows what is worth walking to.
func scanned(player: Node3D, reach: float) -> Array:
	var state: Dictionary = Journal.state_of(str(player.character_id))
	var here := player.global_position
	var seen := []
	var close := reach * 0.55
	for enemy: Node in get_tree().get_nodes_in_group("enemy"):
		if not enemy is Node3D or here.distance_to(enemy.global_position) > close or not "kind_id" in enemy:
			continue
		for set_id: String in ["machines", "beasts", "outlaws"]:
			if (Data.SETS[set_id].of as Array).has(str(enemy.kind_id)):
				seen.append([set_id, str(enemy.kind_id)])
	for id: String in Data.members("buildings"):
		if Journal.spots.has(id) and is_instance_valid(Journal.spots[id]) and here.distance_to(Journal.spots[id].global_position) < reach:
			seen.append(["buildings", id])
	var echoes := []
	for id: String in things:
		var thing: Node3D = things[id]
		if not is_instance_valid(thing) or thing.kind == "pot":
			continue
		var gap := here.distance_to(thing.global_position)
		if gap > reach:
			continue
		if thing.kind == "plant" and gap < close:
			seen.append(["greens", str(thing.crop)])
		if rests(state, id) > 0:
			continue
		var exact := gap < close
		echoes.append({"at": thing.global_position if exact else here + (thing.global_position - here).normalized() * close, "near": exact, "gap": snappedf(gap, 1.0),
			"label": (str(Data.CROPS[thing.crop].name) if thing.kind == "plant" else "Something buried") if exact else "Faint signal"})
	record(player, seen)
	return echoes



## Where the quest marker points: the nearest wild plant that is ready, or the nearest pot.
func marks(what: String, crop: String, label: String) -> Array:
	var camera := get_viewport().get_camera_3d()
	var best: Node3D = null
	for id: String in things:
		var thing: Node3D = things[id]
		if not is_instance_valid(thing) or thing.kind != ("pot" if what == "cook" else "plant") or what == "harvest" and thing.crop != crop or rests(Journal.mine, id) > 0:
			continue
		if best == null or camera != null and camera.global_position.distance_to(thing.global_position) < camera.global_position.distance_to(best.global_position):
			best = thing
	return [] if best == null else [{"site": Galaxy.site_at(best.global_position), "at": best.global_position + Vector3(0, 1.6, 0), "label": label}]


# --- saving --------------------------------------------------------------------------------------

func snapshot() -> Dictionary:
	return crops.duplicate(true)


## After the buildings. The numbers of pieces that are gone are used again, so a crop without its planter must go.
func restore(saved: Variant) -> void:
	crops.clear()
	if not saved is Dictionary:
		return
	for id: String in saved:
		var row: Variant = saved[id]
		if row is Dictionary and Data.CROPS.has(row.get("crop", "")) and _is_planter(id):
			crops[id] = {"crop": str(row.crop), "at": int(row.get("at", 0)), "wet": bool(row.get("wet", false)), "by": str(row.get("by", ""))}


func _is_planter(id: String) -> bool:
	var piece: Node = Construction.find_piece(id)
	return piece != null and str(piece.def_id) == "planter"


# --- what it looks like ---------------------------------------------------------------------------

func _show_crops() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var there := {}
	for piece: Node in get_tree().get_nodes_in_group("building"):
		if str(piece.def_id) == "planter" and camera.global_position.distance_to(piece.global_position) < 60.0:
			there[str(piece.entity_id)] = piece
	for id: String in _views.keys():
		if not there.has(id) or not crops.has(id) or not is_instance_valid(_views[id].node):
			if is_instance_valid(_views[id].node):
				_views[id].node.queue_free()
			_views.erase(id)
			if there.has(id):
				_leaves(there[id], true)
	for id: String in there:
		if not crops.has(id):
			continue
		var stage := int(ripeness(id) * 5.0)
		var key := "%s %d" % [crops[id].crop, stage]
		if _views.has(id) and _views[id].step == key:
			continue
		if _views.has(id):
			_views[id].node.queue_free()
		_leaves(there[id], false)
		var crop: Dictionary = Data.CROPS[crops[id].crop]
		var bed := Node3D.new()
		bed.name = "Crop"
		there[id].add_child(bed)
		for i in 3:
			Thing.plant(bed, crop, 0.2 + 0.11 * stage, Vector3((i - 1) * 0.48, 0.42 - 0.75, 0.0), i * 70.0, stage >= 5)
		_views[id] = {"node": bed, "step": key}


func _leaves(piece: Node, on: bool) -> void:
	for mesh: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh is SphereMesh and mesh.has_meta("keep"):
			mesh.visible = on
