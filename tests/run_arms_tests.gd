extends SceneTree

## Sci-fi combat on the server: weapons, shields, flux, powers, armor, enemies and saving.

const Arsenal = preload("res://game/combat/arsenal.gd")
const Abilities = preload("res://game/combat/abilities.gd")
const Bestiary = preload("res://game/combat/bestiary.gd")

var _failures := 0
var _world: Node3D
var _player: CharacterBody3D
var _kit: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(7)
	_test_data()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(200, 1, 200)
	shape.position.y = -0.5
	floor_body.add_child(shape)
	_world.add_child(floor_body)
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.owner_peer_id = 4
	_player.position = Vector3(0, 0.05, 0)
	_world.add_child(_player)
	await _ticks(3)
	_kit = _player.get_node("Kit")
	# The free starting armor has its own check. These start from bare stats.
	_kit.worn = {}
	_kit._gear_changed()
	await _checks()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


## The other half is in run_arms_fights_tests.gd, so that neither takes long.
func _checks() -> void:
	await _test_classes()
	await _test_guns()
	await _test_blades()
	await _test_defence()
	await _test_powers()
	await _test_supplies()
	await _test_flyers()
	_test_saving()
	_test_growth()
	_test_newcomer()


func _test_data() -> void:
	for data in Arsenal.item_dicts():
		var def: ItemDef = Items.catalog().get_def(str(data.id))
		_check(def != null, "%s is a registered item" % data.id, true)
	for recipe in Arsenal.craft_recipes():
		for need: Dictionary in recipe.inputs:
			_check(Items.catalog().has_def(str(need.def_id)), "%s needs a real item: %s" % [recipe.id, need.def_id], true)
	for id: String in Abilities.CLASSES:
		var def := Abilities.class_def(id)
		_check(def.powers.size() == 3 and Arsenal.SETS.has(def.armor), "%s has three powers and armor" % id, true)
		for item: String in def.loadout:
			_check(Items.catalog().has_def(item), "%s loadout item %s exists" % [id, item], true)
		for power: String in def.powers:
			_check(Abilities.POWERS.has(power), "%s power %s exists" % [id, power], true)
	for table: String in Bestiary.LOOT:
		for entry: Array in Bestiary.LOOT[table]:
			_check(Items.catalog().has_def(str(entry[0])), "loot %s in %s exists" % [entry[0], table], true)
	print("PASS data tables")


func _test_classes() -> void:
	_check(is_equal_approx(_player._health.max_health, 100.0), "the starting class keeps 100 health")
	_check(is_equal_approx(_player.move_scale, 1.0), "the starting class keeps normal speed")
	for id: String in Abilities.CLASSES:
		_player.inventory.items.clear()
		_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
		_player.class_id = id
		_kit.granted.erase(id)
		_kit.worn.clear()
		_kit.class_changed()
		_check(_kit.handles(_player._equipped_def()), "%s starts with a sci-fi weapon in hand" % id)
		_check(_kit.worn.size() == 4 and _kit.max_shield > 0.0, "%s wears a full set with a shield" % id)
		var set_gives: Dictionary = load("res://game/combat/relics.gd").set_bonus({str(Abilities.class_def(id).armor): 4})
		_check(is_equal_approx(_player._health.max_health, 100.0 + float(Abilities.class_def(id).mods.get("health", 0.0)) + float(set_gives.get("health", 0.0))), "%s has its health bonus" % id)
	var before: int = _player.inventory.items.size()
	_kit.class_changed()
	_check(_player.inventory.items.size() == before, "choosing a class again gives no second kit")
	await _ticks(1)


func _equip(id: String) -> void:
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	var w := Arsenal.weapon(id)
	var item: ItemInstance = Items.catalog().make_instance(id, int(w.get("stack", 1)))
	_player.inventory.add_or_stack(item)
	if w.has("ammo"):
		_player.inventory.add_or_stack(Items.catalog().make_instance(str(w.ammo), Items.catalog().get_def(str(w.ammo)).max_stack))
	_player.equipped_uid = item.uid
	_player.magazine = 0
	_player._autoload_magazine()
	_player._attack_cd = 0.0


func _foe(at: Vector3, kind: String = "raider", frozen: bool = true) -> CharacterBody3D:
	var enemy: CharacterBody3D = load("res://scenes/enemies/robot.gd").new()
	enemy.kind_id = kind
	enemy.position = at
	_world.add_child(enemy)
	enemy.health.setup(5000.0)
	if frozen:
		enemy._status["stun"] = 999.0
	return enemy


func _clear() -> void:
	_kit.fight.cancel(0.0) # nothing of the last check is still going on
	for node in get_nodes_in_group("enemy"):
		node.remove_from_group("enemy")
		node.queue_free()
	for i in 3:
		_kit.cooldowns[i] = 0.0
	_kit.flux = _kit.max_flux
	_player.global_position = Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	_kit._boost_left = 0.0
	await _ticks(1)


func _test_guns() -> void:
	_player.class_id = "survivor"
	_kit.refresh_totals()
	for id: String in Arsenal.WEAPONS:
		var w := Arsenal.weapon(id)
		if w.kind != "gun":
			continue
		await _clear()
		_equip(id)
		var foe := _foe(Vector3(0, 0, -9))
		await _ticks(1)
		var ammo: int = _player.magazine
		_check(ammo == int(w.mag), "%s loads a full magazine" % id)
		_kit.use(_player._equipped_def(), foe.global_position + Vector3.UP)
		await _ticks(28)
		_check(foe.health.current < 5000.0, "%s damages its target (%.0f)" % [id, 5000.0 - foe.health.current])
		_check(_player.magazine == ammo - int(w.get("burst", 1)), "%s spends the right ammo" % id)
	await _clear()
	_equip("rail_lance")
	var near := _foe(Vector3(0, 0, -8))
	var far := _foe(Vector3(0, 0, -14))
	await _ticks(1)
	_kit.use(_player._equipped_def(), Vector3(0, 1.2, -30))
	_check(near.health.current < 5000.0 and far.health.current < 5000.0, "the rail lance pierces a line of enemies")
	await _clear()
	_equip("cryo_scatter")
	var cold := _foe(Vector3(0, 0, -5))
	await _ticks(1)
	_kit.use(_player._equipped_def(), cold.global_position + Vector3.UP)
	_check(cold._status.has("slow"), "the cryo scatter slows its target")
	_player.magazine = 0
	_player._attack_cd = 0.0
	_kit.use(_player._equipped_def(), Vector3.INF)
	_check(_player.magazine > 0, "an empty gun reloads by itself")
	await _clear()
	_equip("pulse_rifle")
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4, 4, 0.4)
	wall.add_child(shape)
	wall.position = Vector3(0, 2, -4)
	_world.add_child(wall)
	var hidden := _foe(Vector3(0, 0, -8))
	await _ticks(2)
	_kit.use(_player._equipped_def(), hidden.global_position + Vector3.UP)
	_check(is_equal_approx(hidden.health.current, 5000.0), "walls stop shots")
	wall.free()


func _test_blades() -> void:
	for id: String in Arsenal.WEAPONS:
		var w := Arsenal.weapon(id)
		if w.kind != "blade":
			continue
		await _clear()
		_equip(id)
		var foe := _foe(Vector3(0, 0, -1.6))
		var behind := _foe(Vector3(0, 0, 1.8))
		await _ticks(1)
		_kit.use(_player._equipped_def(), Vector3.INF)
		_check(foe.health.current >= 5000.0 and _kit.fight.busy(), "%s winds up first" % id)
		for i in 60:
			if not _kit.fight.busy():
				break
			await _ticks(1)
		_check(foe.health.current < 5000.0, "%s cuts in front" % id)
		_check((behind.health.current < 5000.0) == w.has("sweep"), "%s %s behind" % [id, "reaches" if w.has("sweep") else "does not reach"])


func _test_defence() -> void:
	await _clear()
	_player.class_id = "trooper"
	_kit.worn = {}
	for slot: String in Arsenal.SLOTS:
		_kit.worn[slot] = Arsenal.armor_id("aegis", slot)
	_kit.refresh_totals()
	_kit.shield = _kit.max_shield
	_player._health.current = _player._health.max_health
	_player.server_receive_damage(20.0, 0)
	_check(_kit.shield < _kit.max_shield and is_equal_approx(_player._health.current, _player._health.max_health), "the shield takes damage before health")
	var low: float = _kit.shield
	await _ticks(20)
	_check(is_equal_approx(_kit.shield, low), "the shield waits before it recharges")
	_kit._shield_wait = 0.0
	await _ticks(20)
	_check(_kit.shield > low, "the shield recharges")
	_player.server_receive_damage(400.0, 0)
	_check(_kit.shield <= 0.0 and _player._health.current < _player._health.max_health, "a heavy hit breaks the shield")
	_player._health.heal_full()
	_equip("arc_blade_azure")
	_kit.flux = 100.0
	_kit._set_guard(true)
	_check(_player.move_scale < 0.7, "guarding slows the player")
	var foe := _foe(Vector3(0, 0, -6), "strider")
	await _ticks(1)
	_check(_kit.turn_shot(foe, 10.0) and foe.health.current < 5000.0, "a guarding arc blade sends a shot back")
	_kit._set_guard(false)
	_kit._swung_msec = -10000
	_check(not _kit.turn_shot(foe, 10.0), "shots are not turned without a guard")
	var turned := 0
	for i in 200:
		_kit._swung_msec = Time.get_ticks_msec()
		turned += 1 if _kit.turn_shot(foe, 0.1) else 0
	_check(turned > 50 and turned < 110, "a swinging arc blade turns some shots, %d of 200" % turned)
	_kit._next_lunge = 0
	_kit._boost_left = 0.0
	var from := _player.global_position
	_kit._use_blade(Items.catalog().get_def("arc_blade_azure"), Arsenal.weapon("arc_blade_azure"))
	_check(_kit._boost_left > 0.0 and _kit._boost.z < -4.0, "a swing that falls short lunges at the enemy")
	await _ticks(20)
	_check(_player.global_position.distance_to(foe.global_position) < from.distance_to(foe.global_position) - 1.5, "the lunge closes the distance, %.1f m" % from.distance_to(_player.global_position))
	_kit._boost_left = 0.0
	_player.global_position = from


func _test_powers() -> void:
	for id: String in Abilities.CLASSES:
		for i in 3:
			await _clear()
			_player.class_id = id
			_kit.buffs.clear()
			_kit.refresh_totals()
			_kit.flux = _kit.max_flux
			_player._health.current = 20.0
			var foe := _foe(Vector3(0, 0, -4))
			_kit._aim = Vector3(0, 1.1, -4)
			await _ticks(1)
			var power := Abilities.power_of(id, i)
			var before: Vector3 = _player.global_position
			var used: bool = _kit.use_power(i)
			_check(used and _kit.flux < _kit.max_flux and _kit.cooldowns[i] > 0.0, "%s can use %s" % [id, power.name])
			_check(not _kit.use_power(i), "%s has to recharge" % power.name, true)
			await _ticks(55)
			match str(power.do):
				"wave", "cone", "lightning", "missiles", "grip", "blade_throw":
					_check(foe.health.current < 5000.0, "%s hurts an enemy (%.0f)" % [power.name, 5000.0 - foe.health.current])
				"heal_self", "heal_area":
					_check(_player._health.current > 40.0, "%s heals" % power.name)
				"dash":
					_check(_player.global_position.distance_to(before) > 3.0, "%s moves the player (%.1f m)" % [power.name, _player.global_position.distance_to(before)])
				"buff", "buff_area":
					_check(_player.combat_flags != 0, "%s is active" % power.name)
				"deploy":
					_check(_kit.get_children().any(func(n: Node) -> bool: return n.get("time_left") != null), "%s is placed" % power.name)
				"scan":
					_check(foe.is_marked(), "%s marks enemies" % power.name)
	await _clear()
	_kit.flux = 0.0
	_check(not _kit.use_power(0), "powers need flux")
	_kit.add_buff("cloak", 5.0)
	var hunter := _foe(Vector3(0, 0, -5), "raider", false)
	_check(hunter._nearest_player() == null, "enemies do not see a cloaked player")
	_kit.buffs.clear()
	_kit._refresh_speed()
	_check(hunter._nearest_player() == _player, "enemies see the player again without the cloak")


func _test_supplies() -> void:
	await _clear()
	_player.class_id = "survivor"
	_kit.refresh_totals()
	_equip("med_gel")
	_player._health.current = 10.0
	_kit.use(_player._equipped_def(), Vector3.INF)
	_check(_player._health.current >= 69.0, "med gel heals 60")
	_equip("frag_grenade")
	var foe := _foe(Vector3(0, 0, -9))
	await _ticks(1)
	var count: int = _player.inventory.count_def("frag_grenade")
	_kit.use(_player._equipped_def(), foe.global_position)
	_check(_player.inventory.count_def("frag_grenade") == count - 1, "throwing uses one grenade")
	await _ticks(130)
	_check(foe.health.current < 5000.0, "the grenade explodes near its target")
	await _clear()
	_equip("proximity_mine")
	_kit.use(_player._equipped_def(), Vector3(0, 0, -4))
	await _ticks(80)
	_check(_kit._shots.size() == 1, "a mine waits")
	var victim := _foe(_kit._shots.values()[0].global_position)
	await _ticks(10)
	_check(victim.health.current < 5000.0, "a mine explodes when an enemy comes close")


func _test_saving() -> void:
	_kit.worn = {"head": _kit._new_piece("armor_shade_head"), "chest": _kit._new_piece("armor_aegis_chest")}
	_kit.worn.chest.traits = {"q": 2, "bonus": {"health": 10}, "up": 3}
	_kit.mastery = {"vanguard": 900}
	_player.class_id = "vanguard"
	_kit.refresh_totals()
	var blob: Dictionary = JSON.parse_string(JSON.stringify(_player.to_persist_blob()))
	var other: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	other.owner_peer_id = 5
	_world.add_child(other)
	other.apply_persist_blob(blob)
	var kit: Node = other.get_node("Kit")
	_check(kit.worn.head == _kit.worn.head and int(kit.worn.chest.traits.up) == 3 and kit.max_shield == _kit.max_shield and int(kit.mastery.vanguard) == 900 and other.class_id == "vanguard", "worn armor and class survive a save")
	_check(is_equal_approx(other._health.max_health, _player._health.max_health), "the health bonus is not added twice")
	var old := blob.duplicate(true)
	old.erase("gear")
	old.class_id = "scout"
	other.apply_persist_blob(old)
	_check(kit.worn.is_empty(), "older saves without gear still load")
	other.free()


func _test_camp() -> void:
	await _clear()
	var camp: Node3D = load("res://scenes/enemies/encounter.gd").new()
	camp.name = "Camp"
	camp.members = ["watcher", "strider:elite", "raider"] as Array[String]
	camp.position = Vector3(0, 0, -14)
	camp.respawn_sec = 1.5 # longer than the fuse of a volatile elite
	_world.add_child(camp)
	await _ticks(75)
	var foes := get_nodes_in_group("enemy")
	_check(foes.size() == 3, "a camp fills when a player is near")
	_player._health.current = _player._health.max_health
	_kit.shield = 0.0
	var before: float = _player._health.current + _kit.shield
	await _ticks(420)
	_check(_player._health.current < before, "machines fight back (%.0f damage)" % (before - _player._health.current))
	var xp: int = _player.xp
	for foe in foes:
		if is_instance_valid(foe):
			foe.server_receive_damage(99999.0, 4)
	_check(_player.xp > xp, "defeating enemies gives experience")
	await _ticks(240)
	_check(get_nodes_in_group("enemy").size() >= 3, "a camp comes back after its rest")


func _test_reactions() -> void:
	var Reactions: GDScript = load("res://game/combat/reactions.gd")
	_check(Reactions.find({}, {"knock": 9.0, "burn": 3.0, "stun": 1.0}) == "", "nothing reacts on a clean enemy")
	_check(Reactions.find({"slow": 1.0}, {"knock": -15.0}) == "shatter", "a heavy blow shatters a chilled enemy")
	_check(Reactions.find({"burn": 1.0}, {"slow": 2.0, "stun": 1.0}) == "thermal", "cold on fire is a thermal shock")
	_kit.buffs.clear()
	var foes := []
	for i in 2:
		var foe: Node3D = load("res://scenes/enemies/robot.gd").new()
		foe.kind_id = "trilobite"
		foe.position = _player.global_position + Vector3(i * 3.4, 0.1, -12)
		_world.add_child(foe)
		foe.set_physics_process(false)
		foes.append(foe)
	await _ticks(2)
	foes[0].server_apply_status({"burn": 4.0}, 4)
	var near: float = foes[1].health.current
	_kit.deal(foes[0], 30.0, {"stun": 1.0})
	await _ticks(3)
	_check(foes[1].health.current < near and not foes[0]._status.has("burn"), "an overload hurts the enemies around it (%.0f)" % (near - foes[1].health.current))
	foes[1].server_apply_status({"slow": 3.0}, 9)
	_kit.deal(foes[1], 30.0, {"knock": 8.0})
	_check(not foes[1]._status.has("slow") and foes[1].reacts_at > Time.get_ticks_msec(), "one player shatters what another chilled")
	foes[1].server_apply_status({"slow": 3.0}, 9)
	_kit.deal(foes[1], 1.0, {"knock": 8.0})
	_check(foes[1]._status.has("slow"), "an enemy does not react twice at once")
	for foe: Node in foes:
		foe.queue_free()
	await _ticks(2)
	for broken in [false, true]:
		var giant: Node3D = load("res://scenes/enemies/robot.gd").new()
		giant.kind_id = "brood_giant"
		giant.position = _player.global_position + Vector3(0, 0.1, -11)
		_world.add_child(giant)
		giant._leap_rest = 0.0
		_player._health.current = _player._health.max_health
		_kit.shield = 0.0
		_kit._shield_wait = 99.0
		await _ticks(12)
		_check(giant._leap_left > 0.0 and not giant.rings.is_empty(), "a big melee enemy leaps at a distant player")
		if broken:
			giant.server_apply_status({"stun": 2.0}, 4)
		await _ticks(75)
		if broken:
			_check(_player._health.current == _player._health.max_health and giant.global_position.distance_to(_player.global_position) > 8.0, "a stun breaks the leap")
		else:
			_check(_player._health.current < _player._health.max_health and giant.global_position.distance_to(_player.global_position) < 4.0, "the leap lands beside the player and hurts")
		giant.queue_free()
		await _ticks(2)
	_player._health.current = _player._health.max_health
	_kit._shield_wait = 0.0
	var wall := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	slab.shape = BoxShape3D.new()
	slab.shape.size = Vector3(7, 5, 0.6)
	wall.add_child(slab)
	wall.position = _player.global_position + Vector3(0, 2.5, -6)
	_world.add_child(wall)
	var hunter: Node3D = load("res://scenes/enemies/robot.gd").new()
	hunter.kind_id = "raptor"
	hunter.position = _player.global_position + Vector3(0, 0.1, -9)
	_world.add_child(hunter)
	var closest := INF
	for i in 480:
		await physics_frame
		closest = minf(closest, hunter.global_position.distance_to(_player.global_position))
	_check(closest < 4.0, "an enemy finds its way around a wall (%.1f m)" % closest)
	hunter.queue_free()
	wall.queue_free()
	_player._health.heal_full()
	await _ticks(2)


func _test_relics() -> void:
	var Relics: GDScript = load("res://game/combat/relics.gd")
	var Quality: GDScript = load("res://game/combat/quality.gd")
	for id: String in Arsenal.SETS:
		_check(Relics.SETS.has(id) and Relics.SETS[id].has(2) and Relics.SETS[id].has(4), "%s has two set bonuses" % id, true)
	_kit.worn = {}
	_kit.refresh_totals()
	var gun: float = _kit.mod("gun")
	var reload: float = _kit.mod("reload")
	for slot: String in ["head", "chest"]:
		_kit.worn[slot] = _kit._new_piece(Arsenal.armor_id("aegis", slot))
	_kit.refresh_totals()
	_check(is_equal_approx(_kit.mod("gun") - gun, 0.06) and is_equal_approx(_kit.mod("reload"), reload), "two pieces give the first set bonus only")
	for slot: String in ["arms", "legs"]:
		_kit.worn[slot] = _kit._new_piece(Arsenal.armor_id("aegis", slot))
	_kit.refresh_totals()
	_check(is_equal_approx(_kit.mod("reload") - reload, 0.2), "four pieces give the second one")
	_kit.worn = {}
	var item: ItemInstance = Quality.make("pulse_rifle", 4, 5)
	_check(Relics.RELICS.has(item.traits.relic) and ItemInstance.from_dict(item.to_dict()).traits.relic == item.traits.relic, "a relic weapon has a lasting effect: %s" % Quality.title(item))
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_player.inventory.add_or_stack(item)
	_player.equipped_uid = item.uid
	var foes := []
	for i in 2:
		var foe: Node3D = load("res://scenes/enemies/robot.gd").new()
		foe.kind_id = "trilobite"
		foe.position = _player.global_position + Vector3(i * 3.4, 0.1, -12)
		_world.add_child(foe)
		foe.set_physics_process(false)
		foes.append(foe)
	await _ticks(2)
	item.traits.relic = "arc"
	_kit.refresh_totals()
	var near: float = foes[1].health.current
	for i in 4:
		_check(i > 0 or foes[1].health.current == near, "the storm waits for its hits", true)
		_kit.deal(foes[0], 10.0)
	_check(foes[1].health.current < near, "a relic of the Storm jumps to another enemy")
	item.traits.relic = "pyre"
	_kit.refresh_totals()
	near = foes[1].health.current
	_kit.deal(foes[0], 99999.0)
	await _ticks(3)
	_check(foes[1].health.current < near, "a relic of the Pyre makes the fallen explode")
	item.traits.relic = "hunger"
	_kit.refresh_totals()
	_player._health.current = 20.0
	_kit.deal(foes[1], 99999.0)
	_check(_player._health.current > 25.0, "a relic of Hunger heals with each defeat")
	_player._health.heal_full()
	await _ticks(2)


func _test_blade_light() -> void:
	const LIT := 512
	var blade: ItemInstance = Items.catalog().make_instance("arc_blade_azure", 1)
	var baton: ItemInstance = Items.catalog().make_instance("shock_baton", 1)
	for uid: String in _player.inventory.items.keys():
		_player.inventory.remove(uid)
	_player.inventory.add_or_stack(blade)
	_player.inventory.add_or_stack(baton)
	_player.equipped_uid = blade.uid
	_player.global_position = Vector3(60, 0.05, 60)
	await _ticks(3)
	_check(_player.combat_flags & LIT == 0, "an energy blade starts switched off")
	_player._attack_cd = 0.0
	_kit.use(_player._equipped_def(), _player.global_position + Vector3(0, 1, -5))
	_check(_player.combat_flags & LIT != 0, "a swing lights it, for everybody")
	_kit._lit_left = 0.05
	await _ticks(8)
	_check(_player.combat_flags & LIT == 0, "it goes out after a while")
	_kit.reload()
	_check(_player.combat_flags & LIT != 0, "the key lights it")
	_player.equipped_uid = baton.uid
	await _ticks(3)
	_check(_player.combat_flags & LIT == 0, "putting it away puts it out")
	_player._attack_cd = 0.0
	_kit.use(_player._equipped_def(), _player.global_position + Vector3(0, 1, -5))
	_check(_player.combat_flags & LIT == 0, "other weapons do not light")
	_player.equipped_uid = blade.uid
	# Changing weapons ends the swing, and only then can the new one guard.
	await _ticks(60)
	_kit._set_guard(true)
	_check(_player.combat_flags & LIT != 0 and _kit.has_buff("guard"), "guarding lights it")
	_kit.reload()
	_check(_player.combat_flags & LIT == 0 and not _kit.has_buff("guard"), "the key puts it out and ends the guard")
	# What players see: the beam grows out of the hilt and the hilt stays.
	var model: Node3D = load("res://art/weapons/arc_blade_azure.tscn").instantiate()
	var core := model.get_node("Core") as MeshInstance3D
	var middle := core.position.y
	var Light := load("res://scenes/combat/blade_light.gd")
	Light.extend(model, 0.0)
	_check(not core.visible and model.find_children("*", "MeshInstance3D", true, false).any(func(part: Node) -> bool: return part.visible), "an unlit blade shows only its hilt")
	Light.extend(model, 0.5)
	_check(core.visible and core.position.y < middle, "the beam grows out of the hilt")
	Light.extend(model, 1.0)
	_check(is_equal_approx(core.position.y, middle) and is_equal_approx(core.scale.y, 1.0), "and reaches its full length")
	model.free()


func _test_city() -> void:
	_player._health.heal_full()
	_kit.shield = 0.0
	var got := {}
	for i in 40:
		for item: ItemInstance in Bestiary.roll_gear("yard_breaker", "chief", 6, 0.0):
			if item.def_id == "gravity_maul":
				got[i] = str(item.traits.get("relic", ""))
	_check(got.size() == 40 and "static" in got.values() and "" in got.values(), "the Breaker always drops its maul, sometimes as a relic")
	for id: String in ["debt_collector", "appraiser"]:
		var foe: Node3D = load("res://scenes/enemies/robot.gd").new()
		foe.kind_id = id
		var start := 9.0 if id == "debt_collector" else 3.0
		foe.position = _player.global_position + Vector3(0, 0.1, -start)
		_world.add_child(foe)
		foe._blink_rest = 0.0
		var ahead: Vector3 = _player._aim_forward()
		await _ticks(50)
		var way: Vector3 = foe.global_position - _player.global_position
		if id == "debt_collector":
			_check(way.length() < 4.0 and foe._blink_rest > 0.0, "a collector blinks to its target (%.1f m, %.1f in front)" % [way.length(), way.dot(ahead)])
		else:
			_check(way.length() > 8.0, "the Appraiser blinks away from somebody close (%.1f m)" % way.length())
		foe.queue_free()
		await _ticks(2)
	_player._health.heal_full()


func _test_traits() -> void:
	await _clear()
	for node in get_nodes_in_group("encounter"):
		node.queue_free()
	await _ticks(5)
	for node in get_nodes_in_group("enemy"):
		node.queue_free()
	await _ticks(2)
	var Traits: Dictionary = load("res://game/combat/bestiary.gd").TRAITS
	var camp: Node3D = load("res://scenes/enemies/encounter.gd").new()
	camp.name = "TraitCamp"
	camp.position = Vector3(0, 0, -20)
	camp.wake_range = 0.0
	_world.add_child(camp)
	var foes := {}
	var spot := 0
	for id: String in ["", "swift", "armored", "volatile"]:
		foes[id] = camp._make(100 + spot, "strider", "elite" + ("/" + id if not id.is_empty() else ""), 1, camp.position + Vector3(spot * 12.0 - 18.0, 0.2, -30))
		camp.add_child(foes[id])
		spot += 1
	_check(foes.swift.move_speed > foes[""].move_speed and foes.swift.attack_cooldown < foes[""].attack_cooldown, "a swift elite moves and attacks faster")
	_check(foes.armored.health.max_health > foes[""].health.max_health * 1.4, "an armored elite has more health")
	_check(foes.volatile.title().begins_with("Volatile Elite") and foes[""].title().begins_with("Elite"), "the name tells the trait")
	var alone: float = foes[""].health.current
	foes[""].server_receive_damage(20.0, 0)
	alone -= foes[""].health.current
	var ward: Node3D = camp._make(110, "strider", "elite/warding", 1, foes[""].global_position + Vector3(4, 0, 0))
	camp.add_child(ward)
	var covered: float = foes[""].health.current
	foes[""].server_receive_damage(20.0, 0)
	covered -= foes[""].health.current
	_check(is_equal_approx(covered, alone * 0.65), "a warding elite protects those near it (%.1f, then %.1f)" % [alone, covered])
	var own: float = ward.health.current
	ward.server_receive_damage(20.0, 0)
	_check(is_equal_approx(own - ward.health.current, alone), "a warding elite does not protect itself")
	ward.global_position = foes.volatile.global_position + Vector3(2, 0, 0)
	own = ward.health.current
	foes.volatile.server_receive_damage(99999.0, 0)
	await _ticks(20)
	_check(is_equal_approx(ward.health.current, own), "a volatile elite waits before it goes off")
	await _ticks(70)
	_check(ward.health.current < own, "a volatile elite hurts its own side when it goes off")
	camp.queue_free()
	await _ticks(2)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


## Flying enemies stay in the air, and fit under a low roof.
func _test_flyers() -> void:
	for kind: String in ["watcher", "stinger", "drifter_moth"]:
		await _clear()
		var foe := _foe(Vector3(9, 1.0, 9), kind, false)
		foe.calm = true
		await _ticks(90)
		_check(absf(foe.global_position.y) < 0.3, "%s hovers over the ground (%.2f)" % [kind, foe.global_position.y])
	await _clear()
	var roof := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(20, 0.2, 20)
	roof.add_child(shape)
	roof.position = Vector3(9, 2.4, 9)
	_world.add_child(roof)
	await _ticks(2)
	var low := _foe(Vector3(9, -1.0, 9), "watcher", false)
	low.calm = true
	await _ticks(90)
	var body: Dictionary = low.combat_body()
	_check(body.low.y - body.radius > 0.05 and body.high.y + body.radius < 2.3, "a watcher fits under a low roof")
	roof.queue_free()
	await _clear()
	# A wall with a door 1.8 m wide and 2.4 m high between it and the player.
	var wall := StaticBody3D.new()
	for box: Array in [[Vector3(-5.9, 2.5, 0), Vector3(10, 5, 0.3)], [Vector3(5.9, 2.5, 0), Vector3(10, 5, 0.3)], [Vector3(0, 3.7, 0), Vector3(1.8, 2.6, 0.3)]]:
		var part := CollisionShape3D.new()
		part.shape = BoxShape3D.new()
		part.shape.size = box[1]
		part.position = box[0]
		wall.add_child(part)
	wall.position = Vector3(0, 0, 14.5)
	_world.add_child(wall)
	await _ticks(2)
	for kind: String in ["watcher", "stinger"]:
		var comer := _foe(Vector3(0, 0.0, 18.5), kind, false)
		comer._target = _player
		var through := false
		for i in 600:
			await _ticks(1)
			_player._health.heal_full()
			if is_instance_valid(comer) and comer.global_position.z < 13.6:
				through = true
				break
		_check(through, "a %s flies through a door (%.1f)" % [kind, comer.global_position.z])
		await _clear()
	wall.queue_free()
	await _clear()


func _check(condition: bool, message: String, quiet: bool = false) -> void:
	if condition:
		if not quiet:
			print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1


func _test_growth() -> void:
	var Talents: GDScript = load("res://game/combat/talents.gd")
	var Quality: GDScript = load("res://game/combat/quality.gd")
	_player.inventory.from_dict({"width": 8, "height": 10, "items": []})
	_kit.worn = {}
	_kit.mastery = {}
	_kit.power_ranks = {}
	_kit.bonus_points = 0
	_player.skill_ranks = {}
	_player.class_id = "trooper"
	_player.level = 1
	_player.xp = 0
	_kit.refresh_totals()
	_check(not _kit.spend_talent("t_steady"), "no talent without a point")
	_kit.grant({"talent_points": 30})
	_check(not _kit.spend_talent("t_overkill"), "a deep talent needs points in its tree first")
	var plain: float = _kit._weapon_strength("gun")
	for i in 9:
		_kit.spend_talent("t_steady")
	_check(int(_player.skill_ranks.t_steady) == 5, "a talent stops at its last rank")
	_check(is_equal_approx(_kit._weapon_strength("gun") - plain, 0.2), "five ranks of Steady Hands add 20% gun damage")
	_check(_kit.free_talent_points() == 25, "refused talents cost nothing")
	var health: float = _player._health.max_health
	_kit.spend_talent("t_tough")
	_check(is_equal_approx(_player._health.max_health, health + 12.0), "Toughness adds health")
	_check(not _kit.power_unlocked(3) and not _kit.use_power(3), "the ultimate is locked at first")
	_kit.grant({"mastery": Talents.mastery_xp(3)})
	_check(_kit.mastery_rank() == 3 and _kit.power_unlocked(3), "mastery 3 unlocks the ultimate")
	var before := float(_kit.power(0).cool)
	_check(_kit.train_power(0) and _kit.power(0).cool < before, "a trained power recharges sooner")
	_kit.train_power(0)
	_kit.train_power(0)
	_check(not _kit.train_power(0), "power points run out")
	_kit._shield_wait = 0.0
	var Forms: GDScript = load("res://game/combat/forms.gd")
	var plain_time := float(_kit.power(0).time)
	_check(not _kit.choose_form(1, 1), "an untrained power has no forms")
	_check(_kit.choose_form(0, 1) and is_equal_approx(_kit.power(0).time, plain_time * 1.5), "a form changes its power")
	_kit.flux = 200.0
	_check(_kit.choose_form(0, 2) and _kit.use_power(0) and _kit.has_buff("deadeye") and _kit.has_buff("overcharge"), "the second form adds its own effect")
	_kit._shield_wait = 1.0
	_check(not _kit.choose_form(0, 1), "forms stay as they are in a fight")
	_kit._shield_wait = 0.0
	_check(int(_kit.to_dict().power_forms["trooper/overcharge"]) == 2, "the chosen form is saved")
	_kit.buffs.clear()
	for id: String in Abilities.POWERS:
		var pair: Array = Forms.of(id)
		_check(pair.size() == 2, "%s has two forms" % id, true)
		for choice in [1, 2]:
			var base: Dictionary = Abilities.POWERS[id].duplicate()
			base.id = id
			for key: String in pair[choice - 1].get("mul", {}):
				_check(base.has(key), "%s has %s to change" % [id, key], true)
			_check(Forms.apply(base, choice).form == pair[choice - 1].name, "%s takes form %d" % [id, choice], true)

	var item: ItemInstance = Quality.make("pulse_rifle", 3, 5)
	_check(Quality.of(item.traits) == 3 and item.traits.bonus.size() == 3, "a prototype has three bonuses")
	_player.inventory.add_or_stack(item)
	_check(not _kit.upgrade(item.uid) and not item.traits.has("up"), "an upgrade needs materials")
	root.get_node("Economy").set_credits(_player.owner_peer_id, 1000)
	var cost: Dictionary = Quality.upgrade_cost(item)
	_kit.grant({"items": cost})
	var strength: float = Quality.strength(item.traits)
	_check(_kit.upgrade(item.uid) and Quality.strength(_player.inventory.get_item(item.uid).traits) > strength, "an upgrade makes the item stronger")
	_check(_player.inventory.count_def("circuit_board") == 0 and root.get_node("Economy").credits_of(_player.owner_peer_id) < 1000, "an upgrade uses the materials and credits")
	_player.equipped_uid = item.uid
	_check(not _kit.salvage(item.uid), "the weapon in hand cannot be taken apart")
	_player.equipped_uid = ""
	_check(_kit.salvage(item.uid) and _player.inventory.get_item(item.uid) == null and _player.inventory.count_def("scrap_metal") > 0, "taking an item apart gives materials")

	var credits: int = root.get_node("Economy").credits_of(_player.owner_peer_id)
	_kit.grant({"xp": 60, "credits": 50, "items": {"energy_cell": 450}, "gear": [{"id": "armor_aegis_chest", "quality": 2}]})
	_check(_player.xp == 60 and root.get_node("Economy").credits_of(_player.owner_peer_id) == credits + 50, "a reward gives experience and credits")
	_check(_player.inventory.count_def("energy_cell") == 450, "a large reward splits into stacks")
	_check(_player.inventory.count_def("armor_aegis_chest") == 1, "a reward gives gear")
	_player.held_by = "ship"
	_kit.cooldowns = [0.0, 0.0, 0.0, 0.0]
	_kit.flux = _kit.max_flux
	_check(not _kit.use_power(0), "no powers while flying a ship")
	_player.held_by = ""


func _test_newcomer() -> void:
	var fresh: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	fresh.owner_peer_id = 6
	_world.add_child(fresh)
	var kit: Node = fresh.get_node("Kit")
	if kit.worn.is_empty():
		fresh.inventory.from_dict({"width": 8, "height": 10, "items": []})
		fresh._seed_starter_items()
	_check(kit.worn.size() == 3 and str(fresh.gear_look).contains("nomad"), "a new character starts in light armor")
	_check(fresh.inventory.get_item(fresh.equipped_uid).def_id == "arc_blade_azure", "a new character holds an energy blade")
	_check(fresh.inventory.get_item(fresh.hotbar[1]).def_id == "pulse_pistol" and fresh.inventory.count_def("energy_cell") > 0, "a new character has a loaded sidearm ready")
	fresh.class_id = "vanguard"
	kit.class_changed()
	_check(str(kit.worn.chest.def_id) == "armor_bastion_chest" and fresh.inventory.count_def("armor_nomad_chest") == 0, "the first class replaces the free armor")
	fresh.inventory.from_dict({"width": 8, "height": 10, "items": []})
	fresh.class_id = "trooper"
	kit.class_changed()
	_check(str(kit.worn.chest.def_id) == "armor_aegis_chest" and fresh.inventory.count_def("armor_bastion_chest") == 1, "a later class puts the old armor in the bag")
	fresh.queue_free()
	for id: String in Abilities.CLASSES:
		_test_class_kit(id)


## Every class must keep its tools at hand, hold a melee weapon and leave half the bag free.
func _test_class_kit(id: String) -> void:
	var fresh: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	fresh.owner_peer_id = 7
	_world.add_child(fresh)
	var kit: Node = fresh.get_node("Kit")
	fresh.inventory.from_dict({"width": 8, "height": 10, "items": []})
	fresh._seed_starter_items()
	kit.granted.clear()
	fresh.class_id = id
	kit.class_changed()
	var bar := []
	for uid: String in fresh.hotbar:
		var held: ItemInstance = fresh.inventory.get_item(uid)
		bar.append(held.def_id if held else "")
	var melee := false
	var used := 0
	for uid: String in fresh.inventory.items:
		var def: ItemDef = Items.catalog().get_def(fresh.inventory.items[uid].item.def_id)
		used += def.width * def.height
		melee = melee or str(Arsenal.weapon(def.id).get("kind", "")) == "blade"
	_check("primitive_axe" in bar and "primitive_pickaxe" in bar, "%s keeps the axe and pickaxe on the hotbar %s" % [id, bar])
	_check(melee, "%s has a melee weapon" % id)
	_check(fresh.inventory.get_item(fresh.equipped_uid) != null, "%s holds something" % id)
	_check(used <= 48, "%s leaves room in the bag, %d of 80 cells used" % [id, used])
	print("KIT ", id, " ", used, " cells ", bar)
	fresh.free()
