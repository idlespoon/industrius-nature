extends SceneTree

## Companions on the server: catching, following, fighting, resting, getting unstuck, naming and saving.

const Companions = preload("res://game/combat/companions.gd")

var _failures := 0
var _world: Node3D
var _player: CharacterBody3D
var _kit: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	seed(5)
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.owner_peer_id = 4
	_player.position = Vector3(0, 0.05, 0)
	_world.add_child(_player)
	await _ticks(3)
	_kit = _player.get_node("Kit")
	_test_rules()
	await _test_catch()
	await _test_follow()
	await _test_fight()
	await _test_rest()
	await _test_saving()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_rules() -> void:
	for id: String in Companions.SPECIES:
		_check(not Companions.Bestiary.kind(id).is_empty() and Companions.Bestiary.kind(id).name != "", "%s is a real kind" % id)
	_check(Companions.clean_name("[b]Rex\n the 2nd[/b]", "raptor") == "bRex the 2ndb", "names lose markup")
	_check(Companions.clean_name("  ", "raptor") == "Razor Raptor", "an empty name becomes the species")
	var one := Companions.make("skitter")
	for i in 500:
		Companions.win(one, 4)
	_check(int(one.level) == 4, "a companion never outgrows its owner")


func _test_catch() -> void:
	var item: ItemInstance = Items.catalog().make_instance("bond_snare", 10)
	_player.inventory.add_or_stack(item)
	_player.equipped_uid = item.uid
	var foe := _enemy("skitter", Vector3(0, 0.05, -4))
	await _ticks(2)
	_use()
	_check(_kit.companions.is_empty() and item.quantity == 10, "a healthy one cannot be caught, and the snare is kept")
	foe.health.current = foe.health.max_health * 0.2
	var tries := 0
	while _kit.companions.is_empty() and tries < 9:
		foe.global_position = Vector3(0, 0.05, -4)
		await _ticks(1)
		_use()
		tries += 1
	_check(_kit.companions.size() == 1 and item.quantity == 10 - tries, "a weak one is caught, and each try costs a snare (%d)" % tries)
	await _ticks(70)
	_check(not is_instance_valid(foe) and is_instance_valid(_kit._companion), "the wild one is gone and walks with the player")
	var elite := _enemy("skitter", Vector3(0, 0.05, -4), "elite")
	await _ticks(1)
	elite.health.current = 1.0
	_check(not Companions.refusal(elite, 9, 0).is_empty(), "an elite cannot be caught")
	elite.queue_free()
	_check(_kit._companion.collision_layer == 0 and not _kit._companion.is_in_group("enemy"), "a companion blocks nobody and is not a target for players")


func _test_follow() -> void:
	_player.global_position = Vector3(14, 0.05, 0)
	await _ticks(150)
	_check(_gap() < 4.0, "it follows (%.1f m)" % _gap())
	_player.global_position = Vector3(-60, 0.05, 30)
	await _ticks(30)
	_check(_gap() < 5.0, "it comes back when left behind (%.1f m)" % _gap())
	# Shut in a box, eight metres away.
	for side: Vector3 in [Vector3(1.5, 1.5, 0), Vector3(-1.5, 1.5, 0), Vector3(0, 1.5, 1.5), Vector3(0, 1.5, -1.5)]:
		_box(Vector3(-60, 0, 38) + side, Vector3(0.3 if side.x != 0.0 else 3.3, 3, 0.3 if side.z != 0.0 else 3.3))
	_kit._companion.global_position = Vector3(-60, 0.1, 38)
	await _ticks(420)
	_check(_gap() < 5.0, "it frees itself from a closed room (%.1f m)" % _gap())


func _test_fight() -> void:
	var calm := _enemy("trilobite", _player.global_position + Vector3(0, 0, -10))
	calm.calm = true
	await _ticks(60)
	_check(calm.health.current == calm.health.max_health, "it leaves an enemy alone that nobody fights")
	_kit.deal(calm, 5.0)
	var before: float = calm.health.current
	await _ticks(240)
	_check(calm.health.current < before - 5.0, "it joins its owner's fight (%d damage)" % roundi(before - calm.health.current))
	calm.queue_free()
	await _ticks(2)
	for i in Companions.need(1):
		_kit.note_deed("defeats")
	_player.level = 5
	for i in Companions.need(1):
		_kit.note_deed("defeats")
	_check(int(_kit.companions[0].level) >= 2, "wins make it grow")


func _test_rest() -> void:
	_kit._companion.server_receive_damage(99999.0, 0)
	await _ticks(10)
	_check(_kit._companion == null and _kit._companion_rest > 20.0 and _kit.companion_out == 0, "a beaten companion rests")
	_kit._companion_rest = 0.0
	await _ticks(5)
	_check(is_instance_valid(_kit._companion) and _kit._companion.is_alive(), "and comes back by itself")
	_player._health.alive = false
	await _ticks(3)
	_check(_kit._companion == null, "it is away while its owner is down")
	_player._health.alive = true
	await _ticks(3)


func _test_saving() -> void:
	_kit.companions[0].name = "Pip"
	var saved: Dictionary = _kit.to_dict()
	_kit.from_dict({})
	await _ticks(3)
	_check(_kit.companions.is_empty() and _kit._companion == null, "an old save starts without companions")
	_kit.from_dict(saved)
	await _ticks(3)
	_check(_kit.companions.size() == 1 and _kit.companions[0].name == "Pip" and is_instance_valid(_kit._companion), "companions are saved and come out again")
	_kit.companions.append(Companions.make("watcher"))
	_kit.call_companion(1)
	_kit.release_companion(0)
	await _ticks(3)
	_check(_kit.companion_out == 0 and _kit.companions[0].kind == "watcher" and _kit._companion.one.kind == "watcher", "releasing one keeps the other beside its owner")
	_check(Companions.from_save([{"kind": "warden"}, 4, {"kind": "raptor", "level": 900}]) == [{"kind": "raptor", "name": "Razor Raptor", "level": 20, "xp": 0}], "a broken save is cleaned")


func _use() -> void:
	_player._attack_cd = 0.0
	_kit.use(_player._equipped_def(), Vector3(0, 0.4, -4))


func _gap() -> float:
	return _kit._companion.global_position.distance_to(_player.global_position)


func _enemy(id: String, at: Vector3, rank: String = "normal") -> Node3D:
	var foe: Node3D = load("res://scenes/enemies/robot.gd").new()
	foe.kind_id = id
	foe.rank_id = rank
	foe.position = at
	_world.add_child(foe)
	return foe


func _box(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.position = at
	body.add_child(shape)
	_world.add_child(body)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ") + message)
	if not condition:
		_failures += 1
