extends RefCounted

## Settlements that players found, on the server: who belongs to them, who may build there, the people who work there
## and their pay. A settlement is a structure of type "settlement"; its place and its saving are in net/structures.gd,
## the rules in game/towns.gd.

const Towns = preload("res://game/towns.gd")
const Catalog = preload("res://game/structure_catalog.gd")
const Market = preload("res://game/market.gd")
const Bestiary = preload("res://game/combat/bestiary.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Clock = preload("res://game/clock.gd")
const REACH := 14.0 # metres from the marker for every order

var land: Node # net/structures.gd
var guards := {} # "index:role" -> {"hp", "down": seconds left, "wait": until the next shot}
var _here := -1 # client: the settlement the player stands in
var _next_good := 1


static func is_town(type: String) -> bool:
	return str((Catalog.TYPES.get(type, {}) as Dictionary).get("kind", "")) == "town"


# --- lookups, on both sides --------------------------------------------------------------------

func all() -> Array:
	return land.structures.keys().filter(func(index: int) -> bool: return is_town(str(land.structures[index].type)))


## The settlement whose ground a point belongs to, or -1.
func at(point: Vector3) -> int:
	if land.up_here(point):
		return -1
	var site: String = Galaxy.site_at(point)
	for index: int in all():
		var data: Dictionary = land.structures[index]
		if str(data.site) == site and _flat(land.at(data)).distance_to(_flat(point)) <= Towns.RADIUS:
			return index
	return -1


## Every settlement on a world, for maps and for choosing where to land. position is relative to the middle of
## the world, so it also holds while an uncharted world is closed.
func on(site: String) -> Array:
	var out := []
	for index: int in all():
		var data: Dictionary = land.structures[index]
		if str(data.site) != site:
			continue
		var town: Dictionary = data.town
		out.append({
			"index": index, "name": str(data.name), "founder": str(data.owner_name), "position": land.at(data) - Galaxy.SITES[site].at,
			"radius": Towns.RADIUS, "members": int(town.get("count", town.members.size())) + 1, "staff": town.staff.keys(), "join": bool(town.join), "rule": str(town.rule),
			"mine": belongs(index, land.own_character()),
		})
	return out


func belongs(index: int, cid: String) -> bool:
	var data: Dictionary = land.structures[index]
	return not cid.is_empty() and (str(data.owner) == cid or (data.town.members as Dictionary).has(cid))


## Why somebody may not put this here, or "". type is a structure, or "" for anything else.
func problem(cid: String, type: String, point: Vector3) -> String:
	if is_town(type):
		var site: String = Galaxy.site_at(point)
		for index: int in all():
			var data: Dictionary = land.structures[index]
			if str(data.owner) == cid:
				return "You have founded %s already. Pack up its marker first." % data.name
			if str(data.site) == site and _flat(land.at(data)).distance_to(_flat(point)) < Towns.APART:
				return "Too close to the settlement %s." % data.name
		return ""
	var here := at(point)
	if here < 0:
		return ""
	var town: Dictionary = land.structures[here].town
	var own: bool = str(land.structures[here].owner) == cid
	if own or (town.get("old", []) as Array).has(cid) or str(town.rule) == "all" or str(town.rule) == "members" and belongs(here, cid):
		return ""
	return "%s. %s" % [land.structures[here].name, "Join it at its marker to build here." if str(town.rule) == "members" and bool(town.join) else Towns.RULES[str(town.rule)] + "."]


## A new one. Whoever has something standing here already may go on building, whatever the founder decides later.
func begin(data: Dictionary) -> void:
	data.town = Towns.blank()
	data.name = ("%s's Landing" % data.owner_name).left(32)
	for index: int in land.structures:
		var other: Dictionary = land.structures[index]
		if str(other.site) == str(data.site) and str(other.owner) != str(data.owner) and not data.town.old.has(str(other.owner)) and _flat(land.at(other)).distance_to(_flat(land.at(data))) <= Towns.RADIUS:
			data.town.old.append(str(other.owner))
	_new[int(data.index)] = true


var _new := {} # settlements whose founder has not seen the panel yet


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


# --- time, on the server -----------------------------------------------------------------------

func turn(now: float) -> void:
	if not owed.is_empty():
		deliver()
	var changed := false
	for index: int in all():
		var data: Dictionary = land.structures[index]
		var before: int = data.town.staff.size()
		var out := Towns.advance(data.town, now, Market.SUPPLIES, index)
		if not (out.left as Array).is_empty():
			data.town.left = "%s left, because there was no pay." % ", ".join(out.left)
			land._tell_owner(data, "%s: %s Nothing on the stall is lost." % [data.name, data.town.left])
		changed = changed or before != data.town.staff.size() or int(out.sold) > 0
	if changed:
		land.refresh()
		land.broadcast()
		Persist.mark_world_dirty()


## A few times a second: guards who are on duty look around.
func watch(delta: float) -> void:
	for index: int in all():
		var data: Dictionary = land.structures[index]
		var posts: Array = data.town.staff.keys().filter(func(role: String) -> bool: return role.begins_with("guard"))
		if posts.is_empty() or not land.standing(data):
			continue
		var middle: Vector3 = land.at(data)
		var foes := []
		for foe: Node in land.get_tree().get_nodes_in_group("enemy"):
			if foe is Node3D and foe.health != null and foe.health.alive and middle.distance_to(foe.global_position) < Towns.GUARD_REACH and not (foe.get("calm") == true and int(foe._last_source) <= 1):
				foes.append(foe)
		for role: String in posts:
			_guard(index, data, role, foes, delta)


func _guard(index: int, data: Dictionary, role: String, foes: Array, delta: float) -> void:
	var key := "%d:%s" % [index, role]
	if not guards.has(key):
		guards[key] = {"hp": Towns.GUARD_HEALTH, "down": 0.0, "wait": 0.0}
	var guard: Dictionary = guards[key]
	if float(guard.down) > 0.0:
		guard.down = float(guard.down) - delta
		if float(guard.down) <= 0.0:
			guard.hp = Towns.GUARD_HEALTH
			land.tell_near(data, "guard_state", [index, role, false])
		return
	guard.wait = maxf(0.0, float(guard.wait) - delta)
	var post := stand(data, role) + Vector3.UP * 1.4
	var space: PhysicsDirectSpaceState3D = land.fleet.world.get_world_3d().direct_space_state
	var target: Node3D = null
	for foe: Node3D in foes:
		if not foe.health.alive:
			continue
		var chest := foe.global_position + Vector3.UP
		if target != null and post.distance_to(chest) >= post.distance_to(target.global_position + Vector3.UP):
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(post, chest, 1)).is_empty():
			target = foe
	if target == null:
		guard.hp = minf(Towns.GUARD_HEALTH, float(guard.hp) + 4.0 * delta)
		return
	# Enemies look for players only, so what a guard suffers is worked out here.
	if post.distance_to(target.global_position) < float(target.attack_range) + 2.0:
		guard.hp = float(guard.hp) - float(target.attack_damage) * 0.35 * delta / maxf(0.5, float(target.attack_cooldown))
		if float(guard.hp) <= 0.0:
			guard.down = Towns.GUARD_REST
			land.tell_near(data, "guard_state", [index, role, true])
			land._tell_owner(data, "%s: %s is down and needs a few minutes." % [data.name, data.town.staff[role].name])
			return
	if float(guard.wait) > 0.0:
		return
	guard.wait = Towns.GUARD_SHOT * randf_range(0.9, 1.2)
	land.tell_near(data, "guard_shot", [index, role, target.global_position + Vector3.UP])
	var harm := Towns.GUARD_HARM * float(Bestiary.kind(str(target.kind_id)).hp) * Bestiary.level_scale(int(target.level)) if target.get("kind_id") != null else 5.0
	if int(target._last_source) <= 1 and target.health.current <= harm:
		_drive_off(target)
	else:
		target.server_receive_damage(harm, 0)


## An enemy nobody but the guards fought leaves nothing behind, or a settlement beside a camp would be a mint.
func _drive_off(foe: Node3D) -> void:
	foe.health.current = 0.0
	foe.health.alive = false
	foe.state = "dead"
	foe.velocity = Vector3.ZERO
	foe.sync_enemy_death(foe.global_position)
	foe._tell(foe.sync_enemy_death.bind(foe.global_position))
	if foe.has_method("show_death"):
		foe._tell(foe.show_death)
	var camp := foe.get_parent()
	if camp != null and camp.has_method("member_died"):
		camp.member_died(foe)
	await land.get_tree().create_timer(2.4).timeout
	if is_instance_valid(foe):
		foe.queue_free()


## Where somebody who works here stands.
func stand(data: Dictionary, role: String) -> Vector3:
	return land.at(data) + (Catalog.POSTS[role][0] as Vector3).rotated(Vector3.UP, deg_to_rad(float(data.yaw)))


# --- orders, on the server ---------------------------------------------------------------------

## What the panels show.
func show(player: Node3D, data: Dictionary) -> Dictionary:
	var town: Dictionary = data.town
	var cid := str(player.character_id)
	var own := str(data.owner) == cid
	var seen := {
		"own": own, "member": belongs(int(data.index), cid), "rule": town.rule, "join": town.join, "members": town.members, "money": town.money,
		"staff": town.staff, "goods": town.goods, "due": int(town.due.get(cid, 0)), "me": cid, "left": town.left, "now": Clock.now(), "wages": Towns.wages(town), "down": [],
	}
	seen.fresh = own and _new.erase(int(data.index))
	for role: String in town.staff:
		if is_down(int(data.index), role):
			seen.down.append(role)
	return seen


func order(player: Node3D, peer_id: int, data: Dictionary, kind: String, id: String, value: int) -> String:
	var town: Dictionary = data.town
	var cid := str(player.character_id)
	var own := str(data.owner) == cid
	var member := belongs(int(data.index), cid)
	match kind:
		"join":
			if member:
				return "You belong to %s already." % data.name
			if not bool(town.join):
				return "%s takes nobody in right now. Ask %s." % [data.name, data.owner_name]
			if town.members.size() >= Towns.MEMBERS:
				return "%s is full." % data.name
			town.members[cid] = str(player.display_name).get_slice("#", 0)
			land._tell_owner(data, "%s has joined %s." % [town.members[cid], data.name])
			return "Welcome to %s." % data.name
		"leave":
			if own:
				return "You founded this place. Pack up the marker to give it up."
			town.members.erase(cid)
			return "You have left %s. Your buildings and goods stay yours." % data.name
		"give":
			var gift := clampi(value, 0, Towns.MONEY_ROOM - int(town.money))
			if gift < 1:
				return "The chest is full." if value > 0 else "How much?"
			if not land.fleet._pay(peer_id, gift):
				return "Not enough credits."
			town.money = int(town.money) + gift
			Persist.commit_related([cid], true)
			return "%d credits are in the chest now." % int(town.money)
		"earnings":
			var money := int(town.due.get(cid, 0))
			if money < 1:
				return "Nothing of yours was sold yet."
			town.due.erase(cid)
			Economy.add_credits(peer_id, money)
			Persist.commit_related([cid], true)
			return "%d credits for what you sold." % money
		"stall_add", "stall_back", "stall_buy":
			return _stall(player, peer_id, data, kind, id, value, member)
	if not own:
		return "Only %s can do that." % data.owner_name
	match kind:
		"rename":
			var label: String = land._clean(id, 32)
			if label.length() < 3:
				return "A name has 3 to 32 letters."
			for index: int in all():
				if index != int(data.index) and str(land.structures[index].name).to_lower() == label.to_lower():
					return "There is a settlement with that name already."
			data.name = label
			return "This place is called %s now." % label
		"rule":
			if not Towns.RULES.has(id):
				return "That is not a rule."
			town.rule = id
			return Towns.RULES[id] + "."
		"joining":
			town.join = not bool(town.join)
			return "Anybody may join now." if town.join else "Nobody new can join now."
		"add":
			for other: Node in land.get_tree().get_nodes_in_group("player"):
				if str(other.character_id) == id and id != cid and town.members.size() < Towns.MEMBERS:
					town.members[id] = str(other.display_name).get_slice("#", 0)
					land.fleet.tell(int(other.owner_peer_id), "You belong to the settlement %s now." % data.name)
					return "%s belongs to %s now." % [town.members[id], data.name]
			return "They are not here any more."
		"remove":
			var gone := str(town.members.get(id, ""))
			town.members.erase(id)
			return "%s no longer belongs here. Their buildings and goods stay theirs." % gone if not gone.is_empty() else "They do not belong here."
		"take":
			var money := clampi(value, 0, int(town.money))
			if money < 1:
				return "The chest is empty."
			town.money = int(town.money) - money
			Economy.add_credits(peer_id, money)
			Persist.commit_related([cid], true)
			return "You took %d credits out of the chest." % money
		"hire":
			if not Towns.STAFF.has(id) or town.staff.has(id):
				return "That job is taken."
			if int(town.money) < int(Towns.STAFF[id].wage):
				return "Put the first day's pay of %d credits into the chest." % int(Towns.STAFF[id].wage)
			Towns.hire(town, id, Clock.now(), randi())
			guards.erase("%d:%s" % [int(data.index), id])
			town.left = ""
			return "%s starts right away." % town.staff[id].name
		"dismiss":
			var who := str((town.staff.get(id, {}) as Dictionary).get("name", ""))
			if who.is_empty():
				return "Nobody has that job."
			town.staff.erase(id)
			return "%s has packed and gone. The day that was paid stays theirs." % who
	return ""


func _stall(player: Node3D, peer_id: int, data: Dictionary, kind: String, id: String, value: int, member: bool) -> String:
	var town: Dictionary = data.town
	var cid := str(player.character_id)
	if kind == "stall_add":
		if not member:
			return "Only members sell here."
		if not town.staff.has("keeper"):
			return "There is no shopkeeper to sell it."
		if town.goods.size() >= Towns.STALL_ROOM or town.goods.filter(func(good: Dictionary) -> bool: return str(good.by) == cid).size() >= Towns.STALL_EACH:
			return "There is no room on the stall."
		if value < 1 or value > land.PRICE_LIMIT:
			return "A price is between 1 and %d credits." % land.PRICE_LIMIT
		var item: ItemInstance = player.inventory.get_item(id)
		if item == null:
			return "That is not in your bag."
		player.inventory.remove(id)
		for one: Dictionary in town.goods:
			_next_good = maxi(_next_good, int(one.id) + 1)
		town.goods.append({"id": _next_good, "item": item.to_dict(), "price": value, "by": cid, "by_name": str(player.display_name).get_slice("#", 0)})
		_next_good += 1
		land._bag_changed(player)
		return "%s is on the stall for %d credits each." % [Items.catalog().get_def(item.def_id).display_name, value]
	var good := {}
	for one: Dictionary in town.goods:
		if str(one.id) == id:
			good = one
	if good.is_empty():
		return "That is gone already."
	if kind == "stall_back":
		if str(good.by) != cid:
			return "That is not yours."
		var rest: ItemInstance = player.inventory.add_or_stack(ItemInstance.from_dict(good.item))
		if rest == null:
			town.goods.erase(good)
		else:
			good.item = rest.to_dict()
		land._bag_changed(player)
		return "Back in your bag." if rest == null else "Your bag is full. The rest stays on the stall."
	if not town.staff.has("keeper"):
		return "Nobody is at the stall."
	if str(good.by) == cid:
		return "These are your own goods."
	var many := clampi(value, 1, int(good.item.quantity))
	var price := many * int(good.price)
	if Economy.credits_of(peer_id) < price:
		return "Not enough credits."
	var part: Dictionary = good.item.duplicate(true)
	part.quantity = many
	part.uid = Items.catalog().next_uid()
	var backup: Dictionary = player.inventory.to_dict()
	if player.inventory.add_or_stack(ItemInstance.from_dict(part)) != null:
		player.inventory.from_dict(backup)
		return "There is no room in your bag."
	land.fleet._pay(peer_id, price)
	var title: String = Items.catalog().get_def(str(good.item.def_id)).display_name
	var seller: int = Persist.peer_of_character(str(good.by))
	Towns.sell(town, good, many)
	land._bag_changed(player)
	if seller > 1:
		land.fleet.tell(seller, "%s sold %d of your %s for %d credits." % [town.staff.keeper.name, many, title, price])
	return "You bought %d %s for %d credits." % [many, title, price]


func pack_problem(data: Dictionary) -> String:
	if int(data.town.money) > 0:
		return "Take the credits out of the chest first."
	return ""


# --- what is left on the stall of a settlement that is given up --------------------------------

var owed := {} # character id -> {"money": credits, "goods": [items]}, waits until they play again


func send_home(data: Dictionary) -> void:
	for cid: String in data.town.due:
		_owe(cid).money += int(data.town.due[cid])
	for good: Dictionary in data.town.goods:
		_owe(str(good.by)).goods.append((good.item as Dictionary).duplicate(true))
	data.town.due = {}
	data.town.goods = []
	deliver()


func _owe(cid: String) -> Dictionary:
	if not owed.has(cid):
		owed[cid] = {"money": 0, "goods": []}
	return owed[cid]


## Into the bank storage of everybody who is in the game. What finds no room there waits.
func deliver() -> void:
	for cid: String in owed.keys():
		var peer: int = Persist.peer_of_character(cid)
		var player: Node3D = land.fleet.player_of(peer) if peer > 0 else null
		if player == null or str(player.character_id) != cid or player.get("_bank_open") == true:
			continue
		var mine: Dictionary = owed[cid]
		var money := int(mine.money)
		var rest := []
		var moved := 0
		for item: Dictionary in mine.goods:
			moved += int(item.get("quantity", 1))
			var over: ItemInstance = player.bank.add_or_stack(ItemInstance.from_dict(item))
			if over != null:
				rest.append(over.to_dict())
				moved -= int(over.quantity)
		if money == 0 and moved == 0:
			continue
		if money > 0:
			Economy.add_credits(peer, money)
			player._push_credits()
		mine.money = 0
		mine.goods = rest
		if rest.is_empty():
			owed.erase(cid)
		player._mark_persist_dirty()
		land.fleet.tell(peer, "A settlement you sold in was given up. %s%s." % ["Your goods are in your bank storage" if rest.is_empty() else "Your bank storage is full, the rest of your goods waits", ", and %d credits are yours" % money if money > 0 else ""])
		Persist.commit_related([cid], true)


func take_back(saved: Variant) -> void:
	for cid: String in saved if saved is Dictionary else {}:
		if not saved[cid] is Dictionary:
			continue
		_owe(cid).money = maxi(0, int(saved[cid].get("money", 0)))
		for item: Variant in saved[cid].goods if saved[cid].get("goods") is Array else []:
			if item is Dictionary and Items.catalog().get_def(str(item.get("def_id", ""))) != null:
				owed[cid].goods.append(item)


func is_down(index: int, role: String) -> bool:
	return float((guards.get("%d:%s" % [index, role], {}) as Dictionary).get("down", 0.0)) > 0.0


# --- what a player notices, on the client ------------------------------------------------------

func notice(player: Node3D) -> void:
	var now := at(player.global_position)
	if now == _here:
		return
	if now >= 0:
		player.show_build_message("%s, founded by %s" % [land.structures[now].name, land.structures[now].owner_name])
	elif land.structures.has(_here) and is_town(str(land.structures[_here].type)):
		player.show_build_message("You leave %s" % land.structures[_here].name)
	_here = now
