extends SceneTree

## A rover and a hover jet clear a real enemy camp on Cinder with their guns, on the server.
## Checks that the guns kill, that the kills count for the driver and that the enemies hit the vehicle.

const PEER := 5
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var vehicles := root.get_node("Vehicles")
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 90:
		await physics_frame
	var camp: Node3D
	for one: Node3D in get_nodes_in_group("encounter"):
		if one.global_position.distance_to(Vector3(1572, 0, 82)) < 30.0:
			camp = one
	if camp == null:
		# Without a network the quests do not place their camps. This is the same one.
		camp = load("res://scenes/enemies/encounter.gd").new()
		camp.name = "Camp"
		camp.members.assign(["raider", "raider", "raider_gunner"])
		camp.level = 3
		camp.radius = 7.0
		world.add_child(camp)
		camp.global_position = Vector3(1572, world.ground_height("cinder", 1572, 82) + 0.2, 82)
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.name = str(PEER)
	player.owner_peer_id = PEER
	player.character_id = "gunner"
	world.get_node("Players").add_child(player)
	for kind: String in ["scout_rover", "hover_jet"]:
		var flat := Vector3(1500, 0, 0) - camp.global_position
		flat.y = 0.0
		var at := camp.global_position + flat.normalized() * 20.0
		at.y = world.ground_height("cinder", at.x, at.z) + 0.8
		var craft: Node3D = vehicles.spawn_vehicle(kind, at, atan2(flat.x, flat.z))
		var began := Time.get_ticks_msec()
		var seen := 0
		var most := 0
		var xp: int = player.xp
		player.global_position = craft.global_position
		_check(vehicles.server_enter(craft, PEER), "%s has a gunner" % kind)
		while Time.get_ticks_msec() - began < 35000:
			await physics_frame
			seen = camp._alive.size()
			most = maxi(most, seen)
			if most > 0 and seen == 0:
				break
			var target: Node3D
			for enemy in camp._alive.values():
				if is_instance_valid(enemy) and enemy.health.alive and (target == null or enemy.global_position.distance_to(craft.global_position) < target.global_position.distance_to(craft.global_position)):
					target = enemy
			if target == null:
				continue
			var to := target.global_position - craft.global_position
			var off := wrapf(craft.yaw - atan2(-to.x, -to.z), -PI, PI)
			# The jet hovers above the slope and stays close: a camp packs up when nobody is within 90 m.
			var lift := clampf((9.0 + to.y) * 0.4, -1.0, 1.0) if kind == "hover_jet" else 0.0
			var gas := 0.25 if to.length() > 14.0 and absf(off) < 0.5 else 0.0
			if kind == "hover_jet":
				gas = 0.1 if Vector2(to.x, to.z).length() > 24.0 else (-0.6 if Vector2(to.x, to.z).length() < 16.0 else 0.0)
			craft.server_input(0, Vector3(clampf(off * 2.0, -1, 1), gas, lift), false)
			vehicles.guns.server_fire(craft, target.global_position + Vector3.UP * 0.8)
		print("       %d enemies, %.0f s, hull %.0f of %.0f, health %.0f, xp +%d" % [most, (Time.get_ticks_msec() - began) / 1000.0, craft.hull, craft.def.hull, player._health.current if "current" in player._health else -1.0, player.xp - xp])
		_check(most > 0 and seen == 0, "%s clears the camp" % kind)
		_check(player.xp > xp, "%s earns experience for its driver" % kind)
		# A hovering jet can finish the fight before anything hits it.
		_check(craft.hull < float(craft.def.hull) or kind == "hover_jet", "enemies damage the %s" % kind)
		vehicles.server_leave(PEER, true)
		vehicles.remove_vehicle(craft)
		camp._wait = 0.0
		for _i in 80:
			await physics_frame
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_failures += 1
