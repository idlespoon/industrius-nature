extends SceneTree

## The server for tests/camps_walk.sh. Puts the one player beside every camp in turn and checks that its
## enemies stand on the ground, reach the player, hurt them, die and pay out experience.

var _bad := 0
var _finished := 0


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _check(ok: bool, text: String) -> void:
	print(("PASS " if ok else "FAIL ") + text)
	_bad += 0 if ok else 1


func _run() -> void:
	while get_nodes_in_group("player").is_empty():
		await create_timer(0.2).timeout
	await create_timer(1.5).timeout
	var player: Node3D = get_first_node_in_group("player")
	var only := OS.get_environment("CAMPS")
	var camps := get_nodes_in_group("encounter")
	var wanted := 0
	_check(camps.size() >= 12, "the galaxy has its camps, %d" % camps.size())
	for camp: Node3D in camps:
		if only.is_empty() or _wanted(camp, only):
			wanted += 1
			await _visit(player, camp)
	if OS.get_environment("LATE") != "":
		for camp: Node3D in camps:
			if _wanted(camp, only):
				await _late(player, camp)
				break
	_check(_finished == wanted, "every visit ran to its end, %d of %d" % [_finished, wanted])
	print("CAMPS OK" if _bad == 0 else "CAMPS FAIL %d" % _bad)


func _wanted(camp: Node3D, only: String) -> bool:
	for part in only.to_lower().split(","):
		if str(camp.name).to_lower().contains(part):
			return true
	return false


## A second player joins while the camp is awake, then the camp is cleared and comes back for both.
func _late(player: Node3D, camp: Node3D) -> void:
	root.get_node("Fleet").move_player(player, camp.global_position + Vector3(float(camp.radius) + 6.0, 1.5, 0), 0.0)
	camp._wait = 0.0
	await create_timer(2.5).timeout
	var foes: Array = camp._alive.values()
	_check(foes.size() == camp.members.size(), "%s comes back, %d of %d" % [camp.name, foes.size(), camp.members.size()])
	print("READY FOR SECOND PLAYER")
	var clock := 0.0
	while get_nodes_in_group("player").size() < 2 and clock < 50.0:
		player._health.current = player._health.max_health
		await create_timer(0.2).timeout
		clock += 0.2
	# The world takes a while to load for someone who has just joined.
	var loading := 0.0
	while loading < 25.0 and not camp._alive.values().all(func(foe: Node) -> bool: return foe._known_by.size() == 2):
		player._health.current = player._health.max_health
		await create_timer(0.2).timeout
		loading += 0.2
	print("NOTE the second player had the camp after %.1f s" % loading)
	_check(get_nodes_in_group("player").size() == 2, "a second player joined during the fight")
	foes = camp._alive.values()
	_check(not foes.is_empty() and foes.all(func(foe: Node) -> bool: return foe._known_by.size() == 2), "both players have every enemy")
	for foe: Node in foes:
		foe.server_receive_damage(99999.0, int(player.owner_peer_id))
	await create_timer(3.0).timeout
	camp._wait = 0.0
	for i in 15:
		player._health.current = player._health.max_health
		await create_timer(0.2).timeout
	foes = camp._alive.values()
	_check(foes.size() == camp.members.size() and foes.all(func(foe: Node) -> bool: return foe._known_by.size() == 2), "the camp comes back for both players")


func _visit(player: Node3D, camp: Node3D) -> void:
	var space := camp.get_world_3d().direct_space_state
	var spot := camp.global_position + Vector3(float(camp.radius) + 6.0, 0, 0)
	var roof := space.intersect_ray(PhysicsRayQueryParameters3D.create(camp.global_position + Vector3.UP * 0.5, camp.global_position + Vector3.UP * 12.0, 1))
	var under := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * (30.0 if roof.is_empty() else 1.5), spot + Vector3.DOWN * 30.0, 1))
	_check(not under.is_empty(), "%s has ground beside it" % camp.name)
	if not under.is_empty():
		spot = under.position
	root.get_node("Fleet").move_player(player, spot + Vector3.UP * 0.2, 0.0)
	await create_timer(1.6).timeout
	var foes: Array[Node3D] = []
	for child in camp.get_children():
		if child.is_in_group("enemy") or child.get("kind_id") != null:
			foes.append(child)
	var label := str(camp.name)
	_check(foes.size() == camp.members.size(), "%s wakes with %d of %d" % [label, foes.size(), camp.members.size()])
	var start := {}
	for foe in foes:
		start[foe] = foe.global_position
	var hurt := 0.0
	var gone := 0.0
	var clock := 0.0
	while clock < 5.0:
		await create_timer(0.1).timeout
		clock += 0.1
		var pool: Health = player._health
		hurt += (pool.max_health - pool.current) + (float(player._kit.max_shield) - float(player._kit.shield))
		pool.current = pool.max_health
		player._kit.shield = player._kit.max_shield
	var notes := []
	for foe in foes:
		if not is_instance_valid(foe):
			gone += 1
			continue
		var drop: float = foe.global_position.y - camp.global_position.y
		notes.append("%s y%+.1f moved %.1f gap %.1f%s" % [foe.kind_id, drop, foe.global_position.distance_to(start[foe]), foe.global_position.distance_to(player.global_position), "" if foe.is_on_floor() else " IN AIR"])
		_check(absf(drop) < 7.0, "%s %s stays at the height of its camp (%+.1f m)" % [label, foe.kind_id, drop])
	print("NOTE %s player y%+.1f hurt %.0f: %s" % [label, player.global_position.y - camp.global_position.y, hurt, "; ".join(notes)])
	for foe in foes:
		if is_instance_valid(foe) and not foe._def.has("hover"):
			_check(foe.global_position.y < camp.global_position.y + 3.0 or roof.is_empty(), "%s %s is not in the roof" % [label, foe.kind_id])
	_check(hurt > 0.0, "%s hurts a player who stands beside it" % label)
	var before := int(player.get("xp")) + int(player.get("level")) * 100000
	for foe in foes:
		if is_instance_valid(foe):
			foe.server_receive_damage(99999.0, int(player.owner_peer_id))
	await create_timer(0.5).timeout
	_check(int(player.get("xp")) + int(player.get("level")) * 100000 > before, "%s pays experience" % label)
	var left := 0
	for foe in foes:
		if is_instance_valid(foe) and foe.health.alive:
			left += 1
	_check(left == 0, "%s can be cleared, %d left" % [label, left])
	_finished += 1
