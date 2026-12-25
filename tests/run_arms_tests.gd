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
	await _test_classes()
	await _test_guns()
	await _test_blades()
	await _test_defence()
	await _test_powers()
	await _test_supplies()
	_test_saving()
	await _test_camp()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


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
		_check(is_equal_approx(_player._health.max_health, 100.0 + float(Abilities.class_def(id).mods.get("health", 0.0))), "%s has its health bonus" % id)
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
	_check(not _kit.turn_shot(foe, 10.0), "shots are not turned without a guard")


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
	camp.respawn_sec = 0.5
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


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, message: String, quiet: bool = false) -> void:
	if condition:
		if not quiet:
			print("PASS ", message)
		return
	printerr("FAIL ", message)
	_failures += 1
