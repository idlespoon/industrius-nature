extends SceneTree

## Client used by run_terrain_hill_walk.gd. Joins like a normal client, then either walks the trail
## with real movement input ("walk") or stands at spawn and records the walker ("watch").
## Launch: --script res://tests/terrain_hill_walker.gd -- --client ... --result FILE, with
## TERRAIN_HILL_ROLE and TERRAIN_HILL_REPORT set in the environment.

const ROUTES := {
	"hill": [
		Vector2(0, 24), Vector2(-2, 18), Vector2(-5, 11), Vector2(-7, 6), Vector2(-9, -1), Vector2(-9, -8),
		Vector2(-8, -15), Vector2(-5, -22), Vector2(-1, -28), Vector2(5, -33), Vector2(11, -35),
		Vector2(17, -35), Vector2(22, -32), Vector2(25, -28), Vector2(24.5, -23), Vector2(23, -20),
	],
	# Arrival, garage door, workshop, office, out through the front door, store counter, building field.
	"outpost": [
		Vector2(0.6, 97), Vector2(-0.5, 88), Vector2(-6, 84.5), Vector2(-11, 83.8), Vector2(-17, 83.6), Vector2(-20, 80), Vector2(-20, 76.2),
		Vector2(-20, 74), Vector2(-20, 77.8), Vector2(-17, 78.8), Vector2(-11, 78.8), Vector2(0, 82), Vector2(6, 86.1),
		Vector2(11, 86.1), Vector2(12.6, 87.5), Vector2(13.6, 86.1), Vector2(12, 86.1), Vector2(6, 86.1), Vector2(3, 78), Vector2(6, 69), Vector2(14, 68),
	],
	# Outpost gate, past the hill, through the pass, into the lab.
	"valley": [
		Vector2(0.6, 97), Vector2(0, 88), Vector2(-0.8, 78), Vector2(0.4, 68), Vector2(2.5, 57), Vector2(3, 46), Vector2(1, 37), Vector2(0, 28),
		Vector2(-2, 18), Vector2(-7, 6), Vector2(-9.5, -6), Vector2(-13, -18), Vector2(-16, -32), Vector2(-14, -45), Vector2(-7, -57),
		Vector2(-1.5, -69), Vector2(0, -82), Vector2(0, -92), Vector2(3.5, -101), Vector2(2.5, -111), Vector2(-0.5, -120),
		Vector2(0, -130), Vector2(0, -137), Vector2(0, -143), Vector2(0, -148),
	],
	# Entrance, reception, lab, control room, back past the tank, service area, out at the back.
	"facility": [
		Vector2(2.5, -99), Vector2(2.5, -111), Vector2(-0.5, -120), Vector2(0, -130), Vector2(0, -137), Vector2(0, -143), Vector2(0, -147.6),
		Vector2(1, -150.4), Vector2(6.4, -150.8), Vector2(8.6, -152), Vector2(13, -152), Vector2(14.5, -150), Vector2(13, -152), Vector2(8.4, -152),
		Vector2(4, -151), Vector2(0, -152.2), Vector2(-2.2, -153.4), Vector2(-6, -155), Vector2(-8.5, -156), Vector2(-12.5, -156),
		Vector2(-15, -154.5), Vector2(-17, -152), Vector2(-23, -152),
	],
}
const TIME_LIMIT := {"valley": 110.0}

var _role := OS.get_environment("TERRAIN_HILL_ROLE")
var _report := OS.get_environment("TERRAIN_HILL_REPORT")
var _world := OS.get_environment("TERRAIN_HILL_WORLD")
var _route: Array = ROUTES[_world]
var _leg := 0
var _elapsed := 0.0
var _seen := false
var _last := Vector3.ZERO
var _out := {"samples": 0, "min_gap": INF, "max_gap": -INF, "max_step": 0.0, "arrived": false, "peers": 0}


func _initialize() -> void:
	call_deferred("change_scene_to_file", "res://scenes/boot/boot.tscn")


func _physics_process(delta: float) -> bool:
	var world := current_scene
	if world == null or world.get_node_or_null("Terrain3D") == null or world.get_node_or_null("Players") == null:
		return false
	var target := _find_player(world.get_node("Players"), _role == "walk")
	if target == null:
		return false
	_out.peers = maxi(_out.peers, world.get_node("Players").get_child_count())
	_elapsed += delta
	if _elapsed < 1.5:
		_last = target.global_position
		return false
	_measure(target)
	if world.has_node("Buildings"):
		_out.buildings = world.get_node("Buildings").get_child_count()
	if _role == "walk":
		_steer(target)
	if _elapsed > TIME_LIMIT.get(_world, 60.0) and not _out.has("timeout"):
		_out.timeout = true
		_write()
	return false


func _find_player(players: Node, own: bool) -> CharacterBody3D:
	for player in players.get_children():
		if player.has_method("is_local_owner") and player.is_local_owner() == own:
			return player
	return null


func _measure(target: CharacterBody3D) -> void:
	var at := target.global_position
	var gap := at.y - _ground_under(target)
	_out.samples += 1
	_out.min_gap = minf(_out.min_gap, gap)
	if gap > _out.max_gap:
		_out.max_gap = gap
		_out.max_gap_at = "%.1f, %.1f" % [at.x, at.z]
	if at.distance_to(_last) > _out.max_step:
		_out.max_step = at.distance_to(_last)
		_out.max_step_at = "%s to %s" % [_last, at]
	_last = at
	_out.x = at.x
	_out.y = at.y
	_out.z = at.z
	if _out.samples % 30 == 0:
		_write()


## Height of the solid ground straight below. Tries a nudged ray too, as one on a mesh edge can slip through.
func _ground_under(target: CharacterBody3D) -> float:
	for nudge in [Vector3.ZERO, Vector3(0.004, 0, 0.007)]:
		var from: Vector3 = target.global_position + Vector3.UP * 1.5 + nudge
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, 1, [target.get_rid()])
		var hit := root.world_3d.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			return hit.position.y
	return -INF


func _steer(player: CharacterBody3D) -> void:
	var here := Vector2(player.global_position.x, player.global_position.z)
	if _leg < _route.size() and here.distance_to(_route[_leg]) < 1.2:
		_leg += 1
	if _leg >= _route.size():
		Input.action_release("move_forward")
		if not _out.arrived:
			_out.arrived = true
			_out.seconds = _elapsed - 1.5
			_at_end(player)
			_write()
		return
	var way: Vector2 = _route[_leg] - here
	player.get_node("CameraRig").rotation.y = atan2(-way.x, -way.y)
	Input.action_press("move_forward")


## In the outpost, builds a foundation where the route ends.
func _at_end(player: CharacterBody3D) -> void:
	if _world != "outpost":
		return
	player.request_dev_cheat.rpc_id(1)
	root.get_node("Construction").request_place.rpc_id(1, "wood_foundation", 16.0, 0.125, 68.0, 0.0, "walk-test")


func _write() -> void:
	_out.leg = _leg
	var file := FileAccess.open(_report, FileAccess.WRITE)
	file.store_string(JSON.stringify(_out))
