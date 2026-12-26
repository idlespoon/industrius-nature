extends SceneTree

## Fast drives over the steep hill west of Halfway, where a rover once ended under the ground with its driver in it.
## Run: godot --headless --path . -s res://tests/run_steep_hill_tests.gd

const PEER := 5
const HILL := Vector2(-440, 255)

var _failures := 0
var _site: Node3D
var _base: Vector3
var _player: Node3D


func _initialize() -> void:
	call_deferred("_run")


func _check(fine: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if fine else "FAIL", what])
	_failures += int(not fine)


func _over(at: Vector3) -> float:
	return at.y - _base.y - _site.height(at.x - _base.x, at.z - _base.z)


func _run() -> void:
	var world: Node3D = load("res://scenes/world/galaxy.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for _i in 90:
		await physics_frame
	_site = world.sites.saffra
	_base = _site.global_position
	_player = load("res://scenes/player/player.tscn").instantiate()
	_player.name = str(PEER)
	_player.owner_peer_id = PEER
	_player.character_id = "driver"
	world.get_node("Players").add_child(_player)
	var vehicles := root.get_node("Vehicles")
	for kind: String in ["scout_rover", "patrol_cruiser", "hauler"]:
		for i in 8:
			var way := Vector2.from_angle(TAU * i / 8.0 + 0.72)
			var from := HILL - way * 150.0
			_player.global_position = _base + Vector3(from.x, _site.height(from.x, from.y) + 0.3, from.y)
			for _k in 40:
				await physics_frame
			var craft: Node3D = vehicles.spawn_vehicle(kind, _base + Vector3(from.x, _site.height(from.x, from.y) + 1.0, from.y), atan2(-way.x, -way.y))
			_player.global_position = craft.global_position
			vehicles.server_enter(craft, PEER)
			var lowest := INF
			var where := Vector3.ZERO
			var under := 0
			var top := 0.0
			for _k in 780:
				craft.server_input(craft._seq, Vector3(0, 1, 0), true)
				await physics_frame
				var off := _over(craft.global_position)
				top = maxf(top, craft.velocity.length())
				under = under + 1 if off < -0.5 else 0
				if off < lowest:
					lowest = off
					where = craft.global_position - _base
			_check(under < 5 and lowest > -1.2, "%s way %d: at most %.0f m/s, lowest %.2f m at %s, ends %.2f m over the ground" % [kind, i, top, lowest, where.snappedf(0.1), _over(craft.global_position)])
			for _k in 150:
				craft.server_input(craft._seq, Vector3(0, 0, 1), false)
				await physics_frame
			var said: String = vehicles.server_leave(PEER)
			_check(said.is_empty() and _over(_player.global_position) > -0.15, "  its driver gets out on the ground (%s, %.2f m)" % [said, _over(_player.global_position)])
			vehicles.server_leave(PEER, true)
			vehicles.remove_vehicle(craft)
	# Pushed under the ground, as it was found.
	var craft: Node3D = vehicles.spawn_vehicle("scout_rover", _base + Vector3(-471.6, _site.height(-471.6, 283.5) + 1.0, 283.5), 0.7)
	_player.global_position = craft.global_position
	vehicles.server_enter(craft, PEER)
	for _k in 60:
		await physics_frame
	craft.global_position.y -= 3.5
	craft._still = 0.0
	for _k in 60:
		await physics_frame
	_check(_over(craft.global_position) > -0.2, "a rover under the ground comes back up (%.2f m)" % _over(craft.global_position))
	craft.global_position.y -= 3.5
	var said: String = vehicles.server_leave(PEER)
	_check(said.is_empty() and _over(_player.global_position) > -0.15, "getting out of one under the ground leads to the surface (%s, %.2f m)" % [said, _over(_player.global_position)])
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)
