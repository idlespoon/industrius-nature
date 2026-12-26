extends SceneTree

## A server for one honest fight: brings each new player to LEVEL (6), puts them beside the camp that BOSS names
## and reports how the fight goes. Nothing is healed or made easier. Used by tools/arms/live.sh boss.


func _initialize() -> void:
	change_scene_to_file("res://scenes/boot/boot.tscn")
	_run()


func _run() -> void:
	while get_nodes_in_group("player").is_empty() or get_first_node_in_group("player")._kit.granted.is_empty():
		await create_timer(0.2).timeout
	var player: Node3D = get_first_node_in_group("player")
	var level := maxi(1, int(OS.get_environment("LEVEL")) if OS.get_environment("LEVEL") != "" else 6)
	player.server_add_xp(maxi(0, root.get_node("GameData").xp_to_reach(level) - int(player.xp)))
	var camp: Node3D
	for one: Node3D in get_nodes_in_group("encounter"):
		if str(one.name).contains(OS.get_environment("BOSS") if OS.get_environment("BOSS") != "" else "VaultKeeper"):
			camp = one
	root.get_node("Fleet").move_player(player, camp.global_position + Vector3(float(camp.radius) + 10.0, 1.0, 0.0), PI * 0.5)
	camp._wait = 0.0
	var foe: Node3D
	while foe == null:
		await create_timer(0.2).timeout
		foe = camp._alive.values()[0] if not camp._alive.is_empty() else null
	player._kit.shield = player._kit.max_shield
	print("BOSS level %d %s, health %.0f, shield %.0f, against %s with %.0f health, %.0f damage" % [player.level, player._kit.granted, player._health.max_health, player._kit.max_shield, foe.title(), foe.health.max_health, foe.attack_damage])
	while foe.health.current >= foe.health.max_health:
		await create_timer(0.1).timeout
	var clock := 0.0
	var lowest := 9999.0
	var ammo: int = player.inventory.count_def("energy_cell")
	var next := 0.0
	var seen := {"gather": 0, "reach": 0, "sees": 0, "faces": 0, "trigger": 0, "swings": 0, "boost": 0}
	var swing: int = player._kit.fight.step
	while clock < 180.0 and is_instance_valid(foe) and foe.health.alive and player.is_alive():
		lowest = minf(lowest, player._health.current)
		var kit: Node = player._kit
		var to_foe: Vector3 = foe.global_position - player.global_position
		to_foe.y = 0.0
		seen.gather += int(player.harvest_left > 0.0)
		seen.reach += int(to_foe.length() < float(kit.held().get("range", 2.0)) + foe.combat_body().radius - 0.35)
		seen.sees += int(kit._sees(foe))
		seen.faces += int(player._aim_forward().dot(to_foe.normalized()) >= 0.2)
		seen.trigger += int(kit._trigger)
		seen.boost += int(kit._boost_left > 0.0)
		seen.swings += int(kit.fight.step != swing)
		swing = kit.fight.step
		if clock >= next:
			next += 5.0
			print("BOSS %3.0f s: boss %.0f, others %d, player %.0f + %.0f shield, gap %.1f  %s" % [clock, foe.health.current, camp._alive.size() - 1, player._health.current, player._kit.shield, foe.global_position.distance_to(player.global_position), seen])
			for key: String in seen:
				seen[key] = 0
		await create_timer(0.1).timeout
		clock += 0.1
	print("BOSS RESULT %s after %.0f s, lowest health %.0f, energy cells used %d" % ["player died" if not player.is_alive() else ("time ran out" if clock >= 180.0 else "boss defeated"), clock, lowest, ammo - player.inventory.count_def("energy_cell")])
	if OS.has_environment("DIE") and is_instance_valid(player):
		await create_timer(3.0).timeout
		var at: Vector3 = player.global_position
		for i in 40:
			if player.is_alive():
				player.server_receive_damage(500.0, 0)
			else:
				break
			await physics_frame
		print("BOSS killed the player: %s, at %s" % [not player.is_alive(), at])
		await create_timer(3.0).timeout
		print("BOSS the player is alive: %s, health %.0f, at %s" % [player.is_alive(), player._health.current, player.global_position])
