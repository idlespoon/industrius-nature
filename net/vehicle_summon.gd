extends Node

## Calls a player's own vehicle to where they stand, on any planet, under open sky. It drives itself over, which
## takes longer the farther away it was. The vehicle is the one they called last, or the best they own.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Galaxy = preload("res://game/galaxy.gd")
const ACTION := "call_vehicle"
const AGAIN := 30.0 ## Seconds between two calls.
const SPEED := 90.0 ## Metres a second that it comes closer, unseen.
const SOONEST := 3.0
const LATEST := 14.0
const FROM := 9.0 ## How far beside the player it stops.

## Server: peer -> {left, kind, mark}
var _coming := {}
var _rest := {}


func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless" or not InputMap.has_action(ACTION) or not Input.is_action_just_pressed(ACTION):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or Vehicles.blocks_input() or multiplayer.multiplayer_peer == null:
		return
	var me: Node3D = Vehicles.player_of(multiplayer.get_unique_id())
	if me != null and str(me.get("held_by")).is_empty() and me.get("riding") == null and not bool(me._build.get("active") if me.get("_build") else false):
		ask.rpc_id(1)


@rpc("any_peer", "reliable", "call_local")
func ask() -> void:
	if not Vehicles._serving():
		return
	var peer := multiplayer.get_remote_sender_id()
	_say(peer, server_ask(peer if peer > 0 else multiplayer.get_unique_id()))


func server_ask(peer: int) -> String:
	var player: Node3D = Vehicles.player_of(peer)
	if player == null or not str(player.get("held_by")).is_empty() or (player.has_method("is_alive") and not player.is_alive()):
		return ""
	if _coming.has(peer):
		return "Your vehicle is on its way."
	if float(_rest.get(peer, 0.0)) > 0.0:
		return "Your vehicle needs %d more seconds before it can come again." % ceili(_rest[peer])
	var who := str(player.get("character_id"))
	var last := _last(who)
	if last != null and last.occupied():
		return "Someone is driving your vehicle."
	var kind := str(last.kind) if last != null else _best(who)
	var why := _refusal(player, kind)
	if not why.is_empty():
		return why
	var far := 1000.0 if last == null else last.global_position.distance_to(player.global_position)
	if last != null and far < 25.0 and not last.is_wrecked():
		return "Your vehicle is right here."
	var wait := clampf(far / SPEED, SOONEST, LATEST)
	_coming[peer] = {"left": wait, "kind": kind}
	return "%s is on its way, %d seconds." % [Catalog.def(kind).label, ceili(wait)]


func _last(who: String) -> Node3D:
	for vehicle: Node3D in Vehicles.all():
		if vehicle.pad_key == "call:" + who and not vehicle.is_queued_for_deletion():
			return vehicle
	return null


## The dearest one that does not need water.
func _best(who: String) -> String:
	var best := "scout_rover"
	for kind: String in Vehicles.owned.get(who, []):
		if Catalog.has_kind(kind) and str(Catalog.def(kind).domain) != Catalog.WATER and int(Catalog.def(kind).price) > int(Catalog.def(best).price):
			best = kind
	return best


func _refusal(player: Node3D, kind: String) -> String:
	var at := player.global_position
	if str(Catalog.def(kind).domain) == Catalog.WATER:
		return "Your %s can't leave the water. Call another vehicle at a terminal." % str(Catalog.def(kind).label).to_lower()
	if Galaxy.ship_slot_at(at) >= 0 or at.y > 1000.0:
		return "Your vehicle can't come in here."
	var space := player.get_world_3d().direct_space_state
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.2, at + Vector3.UP * 60.0, 1)).is_empty():
		return "Step out under the open sky first."
	if not player.is_on_floor():
		return "Stand on the ground first."
	return ""


func _physics_process(delta: float) -> void:
	for peer: int in _rest.keys():
		_rest[peer] = float(_rest[peer]) - delta
		if float(_rest[peer]) <= 0.0:
			_rest.erase(peer)
	for peer: int in _coming.keys():
		_coming[peer].left = float(_coming[peer].left) - delta
		if float(_coming[peer].left) <= 0.0:
			var order: Dictionary = _coming[peer]
			_coming.erase(peer)
			if Vehicles._serving():
				_say(peer, _bring(peer, order.kind))


func _bring(peer: int, kind: String) -> String:
	var player: Node3D = Vehicles.player_of(peer)
	if player == null or not str(player.get("held_by")).is_empty():
		return ""
	var why := _refusal(player, kind)
	if not why.is_empty():
		return why
	var spot := _place(player, kind)
	if not spot.is_finite():
		return "There is no room for your vehicle here. Try more open ground."
	var who := str(player.get("character_id"))
	var last := _last(who)
	if last != null and last.occupied():
		return "Someone is driving your vehicle."
	var hull := float(last.hull) if last != null and not last.is_wrecked() else -1.0
	var yaw: float = Vehicles.open_yaw(spot, float(player.rotation.y))
	why = Vehicles.swap_pad_vehicle("call:" + who, kind, spot, yaw)
	if not why.is_empty() and Vehicles._drop_oldest_call():
		why = Vehicles.swap_pad_vehicle("call:" + who, kind, spot, yaw)
	if not why.is_empty():
		return why
	if hull > 0.0:
		# Being called is no repair.
		last = _last(who)
		last.hull = hull
		Vehicles.server_sync(last)
	_rest[peer] = AGAIN
	Persist.mark_world_dirty()
	return "%s has arrived." % Catalog.def(kind).label


## Level, free and dry ground beside the player.
func _place(player: Node3D, kind: String) -> Vector3:
	var space := player.get_world_3d().direct_space_state
	var half := (Catalog.def(kind).body as Vector3) * 0.5
	var box := BoxShape3D.new()
	box.size = Vector3(half.x * 2.0 + 1.0, half.y * 2.0, half.z * 2.0 + 1.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1 | 2 | 4
	for ring in 4:
		for i in 10:
			var side := Vector3.FORWARD.rotated(Vector3.UP, player.rotation.y + TAU * i / 10.0 + 0.6)
			var at := player.global_position + side * (FROM + half.z + ring * 5.0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 14.0, at + Vector3.DOWN * 14.0, 1))
			if hit.is_empty() or (hit.normal as Vector3).y < 0.93 or Vehicles.jobs._wet(hit.position):
				continue
			query.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3.UP * (half.y + 1.1))
			if space.intersect_shape(query, 1).is_empty():
				return hit.position + Vector3.UP * 0.3
	return Vector3.INF


func _say(peer: int, text: String) -> void:
	if text.is_empty():
		return
	if multiplayer.get_peers().has(peer):
		told.rpc_id(peer, text)
	elif peer == multiplayer.get_unique_id():
		told(text)


@rpc("authority", "reliable", "call_remote")
func told(text: String) -> void:
	var me: Node3D = Vehicles.player_of(multiplayer.get_unique_id())
	if me != null and me.has_method("show_build_message"):
		me.show_build_message(text)
