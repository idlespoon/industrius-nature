extends Node

## Guns on vehicles. The driver's computer says where it aims; the server checks the gun's rhythm and reach,
## decides what is hit and tells everyone what to draw. Lives under the Vehicles autoload.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Rays = preload("res://game/combat_rays.gd")
const Fx = preload("res://scenes/combat/combat_fx.gd")

## How far a gun without a turret turns away from the nose. Wide enough to hit the ground from the air.
const SWING := 1.05

## Set by tests instead of holding the attack button.
var scripted_fire := false
## Shots drawn on this computer. Tests read it.
var drawn := 0
var _wait := 0.0
var _ready_at := {} # vehicle id -> msec
var _side := 1.0


func _physics_process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	if DisplayServer.get_name() == "headless" and not scripted_fire:
		return
	if multiplayer.multiplayer_peer == null or multiplayer.is_server() or _wait > 0.0:
		return
	var me := multiplayer.get_unique_id()
	var vehicle: Node3D = Vehicles.vehicle_of(me)
	if vehicle == null or vehicle.driver() != me or vehicle.is_wrecked() or not vehicle.def.has("gun"):
		return
	if not scripted_fire:
		var player := Vehicles.player_of(me)
		if not Input.is_action_pressed("attack") or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or (player and player.ui_blocks_driving()):
			return
	_wait = float(vehicle.def.gun.every)
	fire.rpc_id(1, int(vehicle.vehicle_id), aim_point(vehicle))


## What the middle of the screen points at.
func aim_point(vehicle: Node3D) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var reach := float(vehicle.def.gun.reach)
	if camera == null:
		return vehicle.global_position - Basis(Vector3.UP, vehicle.yaw).z * reach
	var from := camera.global_position
	var dir := -camera.global_basis.z
	# Start beyond the vehicle, so that nothing behind it catches the aim.
	from += dir * from.distance_to(vehicle.global_position)
	var end := from + dir * reach
	var hit := vehicle.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, Rays.WORLD_MASK, [vehicle.get_rid()]))
	if not hit.is_empty():
		end = hit.position
	# The whole line counts, so that aiming at an enemy also points the gun at its distance.
	var struck := Rays.shot_targets(null, from, end, get_tree().get_nodes_in_group("enemy"))
	return end if struck.is_empty() else struck[0].point


@rpc("any_peer", "unreliable", "call_remote")
func fire(id: int, at: Vector3) -> void:
	if multiplayer.is_server():
		var vehicle: Node3D = Vehicles.find(id)
		if vehicle and vehicle.driver() == multiplayer.get_remote_sender_id():
			server_fire(vehicle, at)


## Returns true when the gun fired.
func server_fire(vehicle: Node3D, at: Vector3) -> bool:
	if not vehicle.def.has("gun") or vehicle.is_wrecked() or not at.is_finite():
		return false
	var gun: Dictionary = vehicle.def.gun
	var now := Time.get_ticks_msec()
	# A little early is fine: messages do not arrive evenly.
	if now < int(_ready_at.get(vehicle.vehicle_id, 0)) - 40:
		return false
	_ready_at[vehicle.vehicle_id] = maxi(now, int(_ready_at.get(vehicle.vehicle_id, 0))) + roundi(float(gun.every) * 1000.0)
	var body := vehicle.def.body as Vector3
	var nose := -vehicle.global_basis.z.normalized()
	var from := vehicle.global_position
	if gun.has("at"):
		# Arms or shoulders that take turns.
		_side = -_side
		from += vehicle.global_basis * (gun.at * Vector3(_side, 1.0, 1.0))
	elif bool(gun.get("turret", false)):
		from += vehicle.global_basis.y * (body.y + 0.6)
	else:
		_side = -_side
		from += vehicle.global_basis.y * body.y * 0.5 + nose * (body.z * 0.5 + 0.7) + vehicle.global_basis.x * _side * body.x * 0.28
	var dir := (at - from).normalized()
	if at.distance_to(from) < 1.0 or (not bool(gun.get("turret", false)) and dir.angle_to(nose) > SWING):
		dir = nose
	var space := vehicle.get_world_3d().direct_space_state
	var end := from + dir * float(gun.reach)
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, Rays.WORLD_MASK, [vehicle.get_rid()]))
	if not wall.is_empty():
		end = wall.position
	var enemies := get_tree().get_nodes_in_group("enemy")
	# Shots at speed get more help than shots on foot.
	# The line is already cut short at walls, and the vehicle's own body must not count as one.
	var struck := Rays.shot_targets(null, from, end, enemies, 1.1).filter(func(one: Dictionary) -> bool:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, one.point, Rays.WORLD_MASK, [vehicle.get_rid()])).is_empty()
	)
	var hurt := []
	if not struck.is_empty():
		end = struck[0].point
		hurt.append(struck[0].enemy)
		var blast := float(gun.get("blast", 0.0))
		if blast > 0.0:
			for enemy: Node3D in enemies:
				if enemy != struck[0].enemy and Rays.is_living(enemy) and enemy.global_position.distance_to(end) < blast:
					hurt.append(enemy)
	var player := Vehicles.player_of(vehicle.driver())
	var level: Variant = player.get("level") if player else null
	var harm := float(gun.damage) * (1.0 + 0.1 * maxf(0.0, float(level if level != null else 1) - 1.0))
	for enemy: Node3D in hurt:
		enemy.server_receive_damage(harm, vehicle.driver())
	for peer: int in Vehicles._listeners:
		shown.rpc_id(peer, vehicle.vehicle_id, vehicle.to_local(from), end, harm if not hurt.is_empty() else 0.0, not wall.is_empty())
	return true


@rpc("authority", "unreliable", "call_remote")
func shown(id: int, muzzle: Vector3, to: Vector3, harm: float, wall: bool) -> void:
	var vehicle: Node3D = Vehicles.find(id)
	if vehicle == null or not Fx.shown():
		return
	# From where the gun is on this screen, which is ahead of the server at speed.
	var from: Vector3 = vehicle.to_global(muzzle)
	drawn += 1
	if vehicle.look and vehicle.look.has_method("fired"):
		vehicle.look.fired()
	var world := get_tree().current_scene
	var gun: Dictionary = vehicle.def.gun
	var color: Color = gun.color
	Fx.bolt(world, from, to, color, float(gun.get("width", 0.13)))
	# Bolts are quick. A fading line keeps them readable from behind a fast vehicle.
	Fx.line(world, from, to, color, float(gun.get("width", 0.13)) * 0.7, 0.2)
	Fx.flash(world, from, color, 0.45)
	Fx.sound(str(gun.sound), from, -6.0, 200.0)
	# The shot itself gives the beam its weight.
	if vehicle.look:
		vehicle.look.sounds.play("cannon" if float(gun.damage) > 25.0 else "gun", -8.0 if float(gun.damage) > 25.0 else -14.0)
	if float(gun.get("blast", 0.0)) > 0.0 and (harm > 0.0 or wall):
		Fx.burst(world, to, color, float(gun.blast))
	elif harm > 0.0 or wall:
		Fx.impact(world, to, color)
	if harm > 0.0 and vehicle.driver() == multiplayer.get_unique_id():
		Fx.number(world, to, harm, false)
