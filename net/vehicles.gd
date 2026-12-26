extends Node

## Creates vehicles in whichever world is loaded and carries every vehicle message. The server decides who
## sits where and where each vehicle is. A world gets vehicles from nodes in the group "vehicle_pad" with the
## metadata "kind", from the lists in game/vehicle_layout.gd, or from spawn_vehicle().

const Catalog = preload("res://game/vehicle_catalog.gd")
const Layout = preload("res://game/vehicle_layout.gd")
const Vehicle = preload("res://scenes/vehicles/vehicle.gd")
const Workshop = preload("res://net/vehicle_workshop.gd")
const Jobs = preload("res://net/vehicle_jobs.gd")
const Skyfall = preload("res://net/skyfall.gd")
const Summon = preload("res://net/vehicle_summon.gd")
const Hud = preload("res://scenes/vehicles/vehicle_hud.gd")
const Terminal = preload("res://scenes/vehicles/vehicle_terminal.gd")
const Panel_ = preload("res://scenes/vehicles/vehicle_panel.gd")
const Guns = preload("res://net/vehicle_guns.gd")
const Movement = preload("res://net/movement.gd")
const HOST := "Vehicles"
const SEND_EVERY := 2
const PAD_SCAN_SEC := 1.0
const OPEN_ROAD := 45.0
const MAX_VEHICLES := 88
## Longest drop, in metres, from which people may step out of a flyer.
const SAFE_DROP := 4.0

var _scene: Node
var _host: Node3D
var _next := 1
var _listeners := {}
var _saved: Array = []
var _pads := {}
var _tick := 0
var _scan := 0.0
var _hud: CanvasLayer
var _camera_was := {}
## Set by tests that drive without a keyboard: x steer, y throttle, z lift, w boost.
var scripted := Vector4.ZERO
var use_scripted := false
## Vehicles people bought: character id -> [kind, ...]. Saved with the world. Free kinds are not listed.
var owned := {}
var _panel: CanvasLayer
var guns: Node
var workshop: Node
var jobs: Node
var falls: Node
var summon: Node


func _ready() -> void:
	process_physics_priority = -10
	guns = Guns.new()
	guns.name = "Guns"
	add_child(guns)
	workshop = Workshop.new()
	workshop.name = "Workshop"
	add_child(workshop)
	jobs = Jobs.new()
	jobs.name = "Jobs"
	add_child(jobs)
	falls = Skyfall.new()
	falls.name = "Falls"
	add_child(falls)
	summon = Summon.new()
	summon.name = "Summon"
	add_child(summon)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	Session.client_connected.connect(_ask_again)


## The connection is opened again once the world has loaded.
func _ask_again() -> void:
	if is_instance_valid(_host):
		request_vehicles.rpc_id(1)


func all() -> Array[Node]:
	return get_tree().get_nodes_in_group("vehicle")


func find(id: int) -> Node3D:
	return _host.get_node_or_null("v%d" % id) as Node3D if is_instance_valid(_host) else null


func player_of(peer_id: int) -> Node3D:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node as Node3D
	return null


func _physics_process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene != _scene:
		_enter(scene)
	if not is_instance_valid(_host) or not _serving():
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = PAD_SCAN_SEC
		_stock_pads()
	_tick += 1
	if _tick % SEND_EVERY == 0:
		_send_states()


func _serving() -> bool:
	return multiplayer.multiplayer_peer != null and multiplayer.is_server()


func _enter(scene: Node) -> void:
	_scene = scene
	_host = null
	_listeners.clear()
	_pads.clear()
	jobs.clear()
	falls.clear()
	_leave_seat()
	if is_instance_valid(_panel):
		_panel.queue_free()
		_panel = null
	if scene == null or not scene.has_node("Spawner"):
		return
	_host = Node3D.new()
	_host.name = HOST
	scene.add_child(_host)
	_add_terminals()
	falls.add_camps(_host)
	if _serving():
		# Walls can only be felt after the world has been through a few steps.
		_scan = 0.1
	elif multiplayer.multiplayer_peer != null:
		request_vehicles.rpc_id(1)


# --- stocking the world ------------------------------------------------------------------------

func _stock_pads() -> void:
	for spec: Dictionary in Layout.for_scene(str(_scene.scene_file_path)):
		_stock(str(spec.key), str(spec.kind), spec.at, float(spec.get("yaw", 0.0)))
	for pad: Node3D in get_tree().get_nodes_in_group("vehicle_pad"):
		if pad.is_inside_tree():
			_stock("pad:" + str(_scene.get_path_to(pad)), str(pad.get_meta("kind", "scout_rover")), pad.global_position, pad.global_rotation.y)
	for blob: Dictionary in _saved:
		var mark := str(blob.get("pad", ""))
		if mark.is_empty() or mark.begins_with("call:"):
			var left := spawn_vehicle(str(blob.get("kind", "")), _blob_position(blob), float(blob.get("yaw", 0.0)), mark)
			if left:
				left.hull = clampf(float(blob.get("hull", left.hull)), 1.0, float(left.def.hull))
	_saved = _saved.filter(func(blob: Dictionary) -> bool: return not str(blob.get("pad", "")).is_empty() and not str(blob.pad).begins_with("call:"))


func _stock(key: String, kind: String, at: Vector3, yaw: float) -> void:
	if _pads.has(key) or not Catalog.has_kind(kind):
		return
	_pads[key] = true
	if not str(Catalog.def(kind).domain) == Catalog.WATER:
		at = open_spot(kind, at, yaw)
		yaw = open_yaw(at, yaw)
	var spot := at
	var turn := yaw
	var hull := -1.0
	for blob: Dictionary in _saved:
		if str(blob.get("pad", "")) == key and Catalog.has_kind(str(blob.get("kind", ""))):
			kind = str(blob.kind)
			spot = _blob_position(blob)
			turn = float(blob.get("yaw", yaw))
			hull = float(blob.get("hull", -1.0))
			if spot.distance_to(at) > 1300.0: # an uncharted world that lies somewhere else this time
				spot = at
				turn = yaw
	var vehicle := spawn_vehicle(kind, spot, turn, key)
	if vehicle:
		vehicle.home = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.6)
		if hull > 0.0:
			vehicle.hull = minf(hull, float(vehicle.def.hull))


## Server only, when an uncharted world closes: its own vehicles go with it. One that somebody called goes back to
## its owner's garage, which is the list in owned, and anything else goes home.
func clear_site(root: Node3D, at: Vector3, reach: float) -> void:
	if not is_instance_valid(_scene) or not is_instance_valid(root):
		return
	var mine := "pad:%s/" % _scene.get_path_to(root)
	for vehicle: Node3D in all():
		if vehicle.is_queued_for_deletion():
			continue
		if str(vehicle.pad_key).begins_with(mine):
			remove_vehicle(vehicle)
		elif vehicle.global_position.distance_to(at) < reach:
			if str(vehicle.pad_key).begins_with("call:"):
				remove_vehicle(vehicle)
			else:
				server_restore(vehicle)
	for key: String in _pads.keys():
		if key.begins_with(mine):
			_pads.erase(key)


## The nearest place around a parking spot where the vehicle fits, in case something was built there.
func open_spot(kind: String, at: Vector3, yaw: float) -> Vector3:
	var space := _scene.get_viewport().world_3d.direct_space_state
	var body := Catalog.def(kind).body as Vector3
	var box := BoxShape3D.new()
	box.size = Vector3(body.x + 1.0, body.y, body.z + 1.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	for ring in 5:
		for i in (1 if ring == 0 else 8):
			var spot := at + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * ring * 4.0
			if ring > 0:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 5.0, spot + Vector3.DOWN * 6.0, 1))
				if hit.is_empty() or absf(hit.position.y - at.y) > 1.6:
					continue
				spot.y = hit.position.y + 0.1
			query.transform = Transform3D(Basis(Vector3.UP, yaw), spot + Vector3.UP * (body.y * 0.5 + 0.8))
			if space.intersect_shape(query, 1).is_empty():
				return spot
	return at


## Turns a parked vehicle so that it can simply drive off: the wanted way if that is free, or the way with
## the most room. Towns grow around the parking places.
func open_yaw(at: Vector3, wanted: float) -> float:
	var space := _scene.get_viewport().world_3d.direct_space_state
	var best := wanted
	var most := -1.0
	for i in 8:
		var turn := wanted + TAU * i / 8.0
		var ahead := Basis(Vector3.UP, turn) * Vector3.FORWARD
		var side := ahead.cross(Vector3.UP) * 1.6
		var room := OPEN_ROAD
		for off: Vector3 in [Vector3.ZERO, side, -side, Vector3.DOWN * 0.75, Vector3.DOWN * 1.05]:
			# From beyond the vehicle itself, a little above low bumps.
			var from := at + ahead * 4.5 + off + Vector3.UP * 1.3
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + ahead * OPEN_ROAD, 1))
			var inside := PhysicsPointQueryParameters3D.new()
			inside.position = from
			inside.collision_mask = 1
			if not space.intersect_point(inside, 1).is_empty():
				room = 0.0
			elif not hit.is_empty() and (hit.normal as Vector3).y < 0.7:
				room = minf(room, from.distance_to(hit.position))
		if room >= OPEN_ROAD:
			return turn
		if room > most + 1.0:
			most = room
			best = turn
	return best


func _blob_position(blob: Dictionary) -> Vector3:
	return Vector3(float(blob.get("x", 0.0)), float(blob.get("y", 0.0)), float(blob.get("z", 0.0)))


## Server only. Adds a vehicle and shows it to everyone.
func spawn_vehicle(kind: String, at: Vector3, yaw: float = 0.0, pad_key: String = "") -> Node3D:
	if not _serving() or not is_instance_valid(_host) or not Catalog.has_kind(kind) or all().size() >= MAX_VEHICLES:
		return null
	var tune: Dictionary = workshop.tune_of(pad_key.trim_prefix("call:"), kind) if pad_key.begins_with("call:") else {}
	var vehicle := _make(kind, _next, tune)
	_next += 1
	vehicle.pad_key = pad_key
	vehicle.home = Transform3D(Basis(Vector3.UP, yaw), at + Vector3.UP * 0.6)
	vehicle.place(at + Vector3.UP * 0.6, yaw)
	for peer: int in _listeners:
		add_vehicles.rpc_id(peer, [_describe(vehicle)])
	if Persist:
		Persist.mark_world_dirty()
	return vehicle


## Server only. Refuses while someone is aboard.
func remove_vehicle(vehicle: Node3D) -> bool:
	if not _serving() or vehicle == null or vehicle.occupied():
		return false
	for peer: int in _listeners:
		drop_vehicle.rpc_id(peer, vehicle.vehicle_id)
	# Out of the world at once, so that a replacement does not land on top of it.
	vehicle.get_parent().remove_child(vehicle)
	vehicle.queue_free()
	return true


## Server only. Swaps the empty vehicle that belongs to a pad for another kind.
func swap_pad_vehicle(pad_key: String, kind: String, at: Vector3, yaw: float) -> String:
	if not Catalog.has_kind(kind):
		return "Unknown vehicle."
	for vehicle in all():
		if vehicle.is_queued_for_deletion() or str(vehicle.pad_key) != pad_key:
			continue
		if vehicle.occupied():
			return "Someone is using this pad's vehicle."
		remove_vehicle(vehicle)
	_pads[pad_key] = true
	return "" if spawn_vehicle(kind, at, yaw, pad_key) else "There are too many vehicles here."


func _make(kind: String, id: int, tune: Dictionary = {}) -> Node3D:
	var vehicle := Vehicle.new()
	vehicle.setup(kind, id, tune)
	_host.add_child(vehicle)
	return vehicle


# --- saving ------------------------------------------------------------------------------------

func capture() -> Array:
	var out: Array = []
	for vehicle in all():
		if vehicle.is_queued_for_deletion():
			continue
		var at: Vector3 = vehicle.global_position
		out.append({"kind": vehicle.kind, "pad": vehicle.pad_key, "x": at.x, "y": at.y, "z": at.z, "yaw": vehicle.yaw, "hull": vehicle.hull})
	# Saved vehicles whose pads have not been stocked yet must not be lost by an early save.
	return out + _saved.filter(func(blob: Dictionary) -> bool: return not _pads.has(str(blob.get("pad", ""))))


## Called while a saved world loads, before its vehicles exist.
func restore(blobs: Variant) -> void:
	_saved = (blobs as Array).filter(func(blob: Variant) -> bool: return blob is Dictionary) if blobs is Array else []


# --- messages to players -----------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func request_vehicles() -> void:
	if not _serving():
		return
	var peer := multiplayer.get_remote_sender_id()
	_listeners[peer] = true
	var list: Array = []
	for vehicle in all():
		if not vehicle.is_queued_for_deletion():
			list.append(_describe(vehicle))
	add_vehicles.rpc_id(peer, list)
	falls.send_all(peer)


func _describe(vehicle: Node3D) -> Dictionary:
	return {
		"id": vehicle.vehicle_id, "kind": vehicle.kind, "at": vehicle.global_position, "yaw": vehicle.yaw,
		"seats": vehicle.seats.duplicate(), "hull": vehicle.hull, "wreck": vehicle.wreck_left, "tune": vehicle.tune,
	}


@rpc("authority", "reliable", "call_remote")
func add_vehicles(list: Array) -> void:
	if not is_instance_valid(_host):
		return
	for item: Dictionary in list:
		var vehicle := find(int(item.id))
		if vehicle == null:
			vehicle = _make(str(item.kind), int(item.id), item.tune)
			vehicle.place(item.at, float(item.yaw))
		_apply(vehicle, item)


@rpc("authority", "reliable", "call_remote")
func drop_vehicle(id: int) -> void:
	var vehicle := find(id)
	if vehicle:
		vehicle.name = "gone_%d" % id
		vehicle.queue_free()


## Seats, hull and wreck state, after any of them changed. Riders who left stand at the given places.
@rpc("authority", "reliable", "call_remote")
func update_vehicle(item: Dictionary, left: Dictionary) -> void:
	var vehicle := find(int(item.id))
	if vehicle == null:
		return
	if bool(item.get("moved", false)):
		vehicle.place(item.at, float(item.yaw))
	_apply(vehicle, item)
	for peer: int in left:
		_set_down(peer, left[peer])


func _apply(vehicle: Node3D, item: Dictionary) -> void:
	var before: Array = vehicle.seats.duplicate()
	var now: Array = item.seats
	for i in vehicle.seats.size():
		vehicle.seats[i] = int(now[i])
	if vehicle.tune != item.tune:
		vehicle.set_tune(item.tune)
	var hurt := float(item.hull) < float(vehicle.hull) - 0.5
	vehicle.hull = float(item.hull)
	vehicle.wreck_left = float(item.wreck)
	if before != now:
		vehicle.refresh_seats()
	else:
		vehicle._refresh_prompt()
	for peer: int in vehicle.seats:
		if peer != 0:
			_seat(player_of(peer), vehicle)
	if vehicle.look:
		vehicle.look.state_changed(hurt)


func server_sync(vehicle: Node3D, left: Dictionary = {}, moved: bool = false) -> void:
	var item := _describe(vehicle)
	item["moved"] = moved
	for peer: int in _listeners:
		update_vehicle.rpc_id(peer, item, left)


func _send_states() -> void:
	# A request can still arrive from a player who has just left.
	var here := multiplayer.get_peers()
	for peer: int in _listeners.keys():
		if not here.has(peer):
			_listeners.erase(peer)
	if _listeners.is_empty():
		return
	for vehicle in all():
		if vehicle.is_queued_for_deletion() or vehicle.is_wrecked():
			continue
		# A parked vehicle is repeated about once a second, in case the last message was lost.
		if vehicle._still > 0.5 and (_tick + int(vehicle.vehicle_id) * 2) % 60 != 0:
			continue
		var turn: Quaternion = vehicle.global_basis.get_rotation_quaternion()
		for peer: int in _listeners:
			state.rpc_id(peer, vehicle.vehicle_id, vehicle._seq, vehicle.global_position, turn, vehicle.yaw, vehicle.velocity if vehicle._still < 0.5 else Vector3.ZERO, vehicle.input)


@rpc("authority", "unreliable", "call_remote")
func state(id: int, sequence: int, at: Vector3, turn: Quaternion, yaw: float, motion: Vector3, wanted: Vector3) -> void:
	var vehicle := find(id)
	if vehicle:
		vehicle.receive_state(sequence, at, turn, yaw, motion, wanted)


# --- seats -------------------------------------------------------------------------------------

func server_enter(vehicle: Node3D, peer_id: int) -> bool:
	if not _serving() or peer_id < 1:
		return false
	var player := player_of(peer_id)
	if player == null or not str(player.get("held_by")).is_empty() or not vehicle.can_reach(player.global_position) or vehicle.is_wrecked():
		return false
	if player.has_method("is_alive") and not player.is_alive() or float(player.get("harvest_left")) > 0.0:
		return false
	var seat: int = vehicle.seats.find(0)
	if seat < 0:
		return false
	vehicle.seats[seat] = peer_id
	vehicle.refresh_seats()
	_seat(player, vehicle)
	server_sync(vehicle)
	return true


@rpc("any_peer", "reliable", "call_remote")
func request_leave() -> void:
	if not _serving():
		return
	var peer := multiplayer.get_remote_sender_id()
	var reason := server_leave(peer)
	if not reason.is_empty():
		var player := player_of(peer)
		if player and player.has_method("client_build_message"):
			player.client_build_message.rpc_id(peer, reason)


## Returns why the rider has to stay, or nothing once they are out.
func server_leave(peer_id: int, forced: bool = false) -> String:
	var vehicle := vehicle_of(peer_id)
	if vehicle == null:
		return ""
	if not forced and str(vehicle.def.drive) == "flyer" and not vehicle.landed():
		return "Land first."
	var spot: Vector3 = vehicle.exit_point()
	if not spot.is_finite():
		# Resting on a slope or between rocks: step out on top rather than being stuck inside. Never under water.
		var resting: bool = str(vehicle.def.domain) != Catalog.WATER and (vehicle.grounded and vehicle.velocity.length() < 1.5 or vehicle.global_position.y < vehicle.wide_ground(vehicle.global_position) + 2.0)
		if not forced and not resting:
			return "Land first." if str(vehicle.def.domain) == Catalog.SKY else "There is no room to get out here."
		spot = vehicle.global_position + Vector3.UP * (float((vehicle.def.body as Vector3).y) + 0.6)
		spot.y = maxf(spot.y, vehicle.wide_ground(spot) + 0.1)
	if not forced and vehicle.velocity.length() > 9.0:
		return "Slow down first."
	vehicle.seats[vehicle.seat_of(peer_id)] = 0
	vehicle.refresh_seats()
	_set_down(peer_id, spot)
	server_sync(vehicle, {peer_id: spot})
	if Persist:
		Persist.mark_world_dirty()
	return ""


func vehicle_of(peer_id: int) -> Node3D:
	if peer_id == 0:
		return null
	for vehicle in all():
		if vehicle.seat_of(peer_id) >= 0 and not vehicle.is_queued_for_deletion():
			return vehicle as Node3D
	return null


func _seat(player: Node3D, vehicle: Node3D) -> void:
	if player == null or player.get("riding") == vehicle:
		return
	player.set("riding", vehicle)
	player.set("held_by", "vehicle")
	player.set("locomotion", Movement.LOCO_SEAT)
	player.set("stance", Movement.STANCE_STAND)
	player.set("_stance", Movement.STANCE_STAND)
	(player.get_node("CollisionShape3D") as CollisionShape3D).set_deferred("disabled", true)
	vehicle.seat_player(player)
	if player.has_method("is_local_owner") and player.is_local_owner():
		_take_seat(player, vehicle)


func _set_down(peer_id: int, spot: Vector3) -> void:
	var player := player_of(peer_id)
	if player == null:
		return
	if player.has_method("is_local_owner") and player.is_local_owner():
		_leave_seat()
	player.set("riding", null)
	player.set("held_by", "")
	player.set("locomotion", Movement.LOCO_IDLE)
	player.set("velocity", Vector3.ZERO)
	player.set("_predicted", spot)
	player.set("_remote_have", false)
	player.global_position = spot
	(player.get_node("CollisionShape3D") as CollisionShape3D).set_deferred("disabled", false)
	var visual := player.get_node_or_null("Visual") as Node3D
	if visual:
		visual.position = Vector3.ZERO # a mech moves its driver with the cockpit
		visual.visible = true
		visual.rotation = Vector3(0.0, visual.global_rotation.y, 0.0)


func _on_peer_left(peer_id: int) -> void:
	_listeners.erase(peer_id)
	if not _serving():
		return
	var vehicle := vehicle_of(peer_id)
	if vehicle:
		vehicle.seats[vehicle.seat_of(peer_id)] = 0
		vehicle.refresh_seats()
		server_sync(vehicle)


func server_wreck(vehicle: Node3D) -> void:
	vehicle.wreck_left = Vehicle.WRECK_SECONDS
	var left := {}
	for i in vehicle.seats.size():
		var peer: int = vehicle.seats[i]
		if peer == 0:
			continue
		var spot: Vector3 = vehicle.exit_point()
		if not spot.is_finite():
			spot = vehicle.global_position + Vector3.UP * (float((vehicle.def.body as Vector3).y) + 0.6)
		left[peer] = spot
		vehicle.seats[i] = 0
		_set_down(peer, spot)
		var player := player_of(peer)
		if player and player.has_method("server_receive_damage"):
			player.server_receive_damage(25.0, 0)
	vehicle.refresh_seats()
	server_sync(vehicle, left)


func server_restore(vehicle: Node3D) -> void:
	vehicle.wreck_left = 0.0
	vehicle.hull = float(vehicle.def.hull)
	vehicle.place(vehicle.home.origin, vehicle.home.basis.get_euler().y)
	vehicle._refresh_prompt()
	server_sync(vehicle, {}, true)


# --- the driver's own computer -----------------------------------------------------------------

func send_input(vehicle: Node3D, sequence: int, wanted: Vector3, boosting: bool) -> void:
	drive.rpc_id(1, int(vehicle.vehicle_id), sequence, wanted, boosting)


@rpc("any_peer", "unreliable_ordered", "call_remote")
func drive(id: int, sequence: int, wanted: Vector3, boosting: bool) -> void:
	if not _serving():
		return
	var vehicle := find(id)
	if vehicle and vehicle.driver() == multiplayer.get_remote_sender_id():
		vehicle.server_input(sequence, wanted, boosting)


func read_input(_vehicle: Node3D) -> Vector4:
	if use_scripted:
		return scripted
	var player := player_of(multiplayer.get_unique_id())
	if player and player.has_method("ui_blocks_driving") and player.ui_blocks_driving():
		return Vector4.ZERO
	return Vector4(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_back", "move_forward"),
		Input.get_axis("walk", "jump"),
		1.0 if Input.is_action_pressed("sprint") else 0.0
	)


func _take_seat(player: Node3D, vehicle: Node3D) -> void:
	var rig := player.get_node_or_null("CameraRig")
	if rig and _camera_was.is_empty():
		var arm := rig.get_node("SpringArm3D") as SpringArm3D
		_camera_was = {"player": player, "length": arm.spring_length, "shoulder": rig.shoulder_offset, "vehicle": vehicle, "far": rig.get_node("SpringArm3D/Camera3D").far}
		arm.spring_length = float(vehicle.def.camera)
		arm.add_excluded_object(vehicle.get_rid())
		rig.shoulder_offset = 0.0
		rig.rotation.y = vehicle.yaw
	if DisplayServer.get_name() != "headless":
		_hud = Hud.new()
		add_child(_hud)
		_hud.show_for(vehicle)


func _leave_seat() -> void:
	if is_instance_valid(_hud):
		_hud.queue_free()
	_hud = null
	if _camera_was.is_empty():
		return
	var player: Variant = _camera_was.player
	if is_instance_valid(player):
		var rig: Node3D = player.get_node("CameraRig")
		var arm := rig.get_node("SpringArm3D") as SpringArm3D
		arm.spring_length = float(_camera_was.length)
		rig.shoulder_offset = float(_camera_was.shoulder)
		if is_instance_valid(_camera_was.vehicle):
			arm.remove_excluded_object(_camera_was.vehicle.get_rid())
	_camera_was.clear()


## The view turns with the vehicle, and the mouse still looks around freely.
func turn_camera(by: float) -> void:
	if _camera_was.is_empty() or not is_instance_valid(_camera_was.player):
		return
	(_camera_was.player.get_node("CameraRig") as Node3D).rotate_y(by)


# --- terminals ---------------------------------------------------------------------------------

func _add_terminals() -> void:
	for spec: Dictionary in Layout.terminals_for(str(_scene.scene_file_path)):
		var terminal := Terminal.new()
		terminal.setup(spec)
		_host.add_child(terminal)


func terminal(key: String) -> Node3D:
	return _host.get_node_or_null("terminal_" + key) if is_instance_valid(_host) else null


func owns(character_id: String, kind: String) -> bool:
	return int(Catalog.def(kind).get("price", 0)) <= 0 or (owned.get(character_id, []) as Array).has(kind)


## Server only. Shows a player what a terminal offers.
func open_terminal(key: String, peer_id: int) -> void:
	var player := player_of(peer_id)
	if player == null:
		return
	var mine: Array = owned.get(str(player.get("character_id")), [])
	workshop.send_tunes(peer_id)
	jobs.send_offers(key, peer_id)
	_to(peer_id, "show_terminal", [key, mine, Economy.credits_of(peer_id)])


@rpc("authority", "reliable", "call_remote")
func show_terminal(key: String, mine: Array, credits: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(_panel):
		_panel = Panel_.new()
		add_child(_panel)
	_panel.open(terminal(key), mine, credits)


@rpc("authority", "reliable", "call_remote")
func terminal_reply(ok: bool, text: String, mine: Array, credits: int) -> void:
	if is_instance_valid(_panel):
		_panel.reply(ok, text, mine, credits)


@rpc("any_peer", "reliable", "call_remote")
func request_vehicle(key: String, kind: String) -> void:
	if not _serving():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var result := server_call_vehicle(key, kind, peer_id)
	var player := player_of(peer_id)
	if player == null:
		return
	_to(peer_id, "terminal_reply", [result.ok, result.text, owned.get(str(player.get("character_id")), []), Economy.credits_of(peer_id)])


## Buys the vehicle if needed and puts it in the bay. Everyone has one called vehicle; a new call replaces it.
func server_call_vehicle(key: String, kind: String, peer_id: int) -> Dictionary:
	var from := terminal(key)
	var player := player_of(peer_id)
	if from == null or player == null or not from.can_reach(player.global_position) or not str(player.get("held_by")).is_empty():
		return {"ok": false, "text": "Step up to the terminal."}
	var def := Catalog.def(kind)
	if def.is_empty() or not (from.domains as Array).has(str(def.domain)):
		return {"ok": false, "text": "This terminal does not handle that."}
	var who := str(player.get("character_id"))
	var mark := "call:" + who
	var bay: Vector3 = from.bay
	if str(def.domain) == Catalog.WATER:
		bay.x += (def.body as Vector3).x * 0.5
	for vehicle: Node3D in all():
		if vehicle.is_queued_for_deletion():
			continue
		if vehicle.pad_key == mark and vehicle.occupied():
			return {"ok": false, "text": "Someone is driving your last vehicle."}
		var gap := Vector2(vehicle.global_position.x - bay.x, vehicle.global_position.z - bay.z).length()
		if vehicle.pad_key != mark and gap < 0.5 * (float(vehicle.def.length) + float(def.length)):
			if vehicle.occupied() or not str(vehicle.pad_key).begins_with("call:"):
				return {"ok": false, "text": "Something is in the way. Clear the bay first."}
			remove_vehicle(vehicle)
	var text := "%s is ready in the bay." % def.label
	if not owns(who, kind):
		var price := int(def.price)
		if not Economy.can_afford(peer_id, price):
			return {"ok": false, "text": "You need %d more credits." % (price - Economy.credits_of(peer_id))}
		Economy.add_credits(peer_id, -price)
		player._push_credits()
		var mine: Array = owned.get_or_add(who, [])
		mine.append(kind)
		text = "%s is yours. It is ready in the bay." % def.label
	var turn := float(from.bay_yaw)
	if str(def.domain) != Catalog.WATER:
		turn = open_yaw(bay, turn)
	var why := swap_pad_vehicle(mark, kind, bay, turn)
	if not why.is_empty() and _drop_oldest_call():
		why = swap_pad_vehicle(mark, kind, bay, turn)
	if Persist:
		Persist.mark_peer_dirty(peer_id)
		Persist.mark_world_dirty()
	return {"ok": why.is_empty(), "text": text if why.is_empty() else why}


## Makes room for one more by taking away an empty vehicle that someone called earlier.
func _drop_oldest_call() -> bool:
	for vehicle: Node3D in all():
		if str(vehicle.pad_key).begins_with("call:") and not vehicle.is_queued_for_deletion() and remove_vehicle(vehicle):
			return true
	return false


func _to(peer_id: int, method: String, args: Array) -> void:
	if multiplayer.get_peers().has(peer_id):
		callv("rpc_id", [peer_id, method] + args)
	elif peer_id == multiplayer.get_unique_id():
		callv(method, args)


func blocks_input() -> bool:
	return is_instance_valid(_panel) and _panel.visible


func handle_cancel() -> bool:
	if not blocks_input():
		return false
	_panel.close()
	return true
