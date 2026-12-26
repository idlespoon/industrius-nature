extends Node

## Improving, painting and repairing vehicles. Lives under the Vehicles autoload. The server decides everything.

const Tuning = preload("res://game/vehicle_tuning.gd")
const Catalog = preload("res://game/vehicle_catalog.gd")

const KIT := "repair_kit"
const KIT_SHARE := 0.4
const KIT_WAIT_MSEC := 4000
## Damaged vehicles that stand near a terminal are repaired for free.
const BAY_RANGE := 13.0
const BAY_SHARE := 0.05

## Improvements people bought: character id -> {vehicle kind: tune}. Saved with the world.
var tunes := {}
## What the server last told this player about their own vehicles.
var mine := {}
var _kit_at := {} # peer -> msec
var _tick := 0.0


func tune_of(who: String, kind: String) -> Dictionary:
	return (tunes.get(who, {}) as Dictionary).get(kind, {})


func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless" or multiplayer.multiplayer_peer == null or multiplayer.is_server():
		return
	if not Input.is_action_just_pressed("reload"):
		return
	var me := multiplayer.get_unique_id()
	var player := Vehicles.player_of(me)
	if Vehicles.vehicle_of(me) and player and not player.ui_blocks_driving():
		use_kit.rpc_id(1)


func _physics_process(delta: float) -> void:
	_tick += delta
	if _tick < 1.0:
		return
	_tick = 0.0
	if not Vehicles._serving():
		return
	var terminals := get_tree().get_nodes_in_group("vehicle_terminal")
	for vehicle: Node3D in Vehicles.all():
		if vehicle.is_wrecked() or vehicle.is_queued_for_deletion() or vehicle.hull >= float(vehicle.def.hull) or vehicle.velocity.length() > 2.0:
			continue
		for terminal: Node3D in terminals:
			if (terminal.bay as Vector3).distance_to(vehicle.global_position) < BAY_RANGE:
				_mend(vehicle, BAY_SHARE)
				break


func _mend(vehicle: Node3D, share: float) -> void:
	vehicle.hull = minf(float(vehicle.def.hull), vehicle.hull + float(vehicle.def.hull) * share)
	Vehicles.server_sync(vehicle)


# --- repair kits -------------------------------------------------------------------------------

@rpc("any_peer", "reliable", "call_remote")
func use_kit() -> void:
	if not Vehicles._serving():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var text := server_use_kit(peer_id)
	var player := Vehicles.player_of(peer_id)
	if player and not text.is_empty():
		player.client_build_message.rpc_id(peer_id, text)


## Anyone aboard can repair. Returns what to tell them.
func server_use_kit(peer_id: int) -> String:
	var vehicle: Node3D = Vehicles.vehicle_of(peer_id)
	var player := Vehicles.player_of(peer_id)
	if vehicle == null or player == null or vehicle.is_wrecked():
		return ""
	if vehicle.hull >= float(vehicle.def.hull) - 0.5:
		return "The hull is whole."
	if Time.get_ticks_msec() < int(_kit_at.get(peer_id, 0)):
		return "Still repairing."
	if player.inventory.count_def(KIT) < 1:
		return "You need a Repair Kit."
	player.inventory.consume_def(KIT, 1)
	player._push_inventory()
	_kit_at[peer_id] = Time.get_ticks_msec() + KIT_WAIT_MSEC
	_mend(vehicle, KIT_SHARE)
	return "Hull repaired."


# --- the terminal's workshop -------------------------------------------------------------------

@rpc("authority", "reliable", "call_remote")
func show_tunes(list: Dictionary) -> void:
	mine = list
	if is_instance_valid(Vehicles._panel):
		Vehicles._panel.tunes_changed()


func send_tunes(peer_id: int) -> void:
	var player := Vehicles.player_of(peer_id)
	if player and multiplayer.get_peers().has(peer_id):
		show_tunes.rpc_id(peer_id, tunes.get(str(player.get("character_id")), {}))


@rpc("any_peer", "reliable", "call_remote")
func request_improve(key: String, kind: String, what: String, choice: int) -> void:
	if not Vehicles._serving():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var player := Vehicles.player_of(peer_id)
	if player == null:
		return
	var result := server_improve(key, kind, what, choice, peer_id)
	send_tunes(peer_id)
	Vehicles._to(peer_id, "terminal_reply", [result.ok, result.text, Vehicles.owned.get(str(player.get("character_id")), []), Economy.credits_of(peer_id)])


## `what` is a part, which goes up by one level, or "paint" with the number of the finish.
func server_improve(key: String, kind: String, what: String, choice: int, peer_id: int) -> Dictionary:
	var from: Node3D = Vehicles.terminal(key)
	var player := Vehicles.player_of(peer_id)
	if from == null or player == null or not from.can_reach(player.global_position):
		return {"ok": false, "text": "Step up to the terminal."}
	var who := str(player.get("character_id"))
	if not Catalog.has_kind(kind) or not (from.domains as Array).has(str(Catalog.def(kind).domain)) or not Vehicles.owns(who, kind):
		return {"ok": false, "text": "Buy the vehicle first."}
	var tune := tune_of(who, kind).duplicate()
	var credits := 0
	var text := ""
	if what == "paint":
		if choice < 0 or choice >= Tuning.PAINTS.size() or choice == Tuning.paint(tune):
			return {"ok": false, "text": "It already has that finish."}
		credits = int(Tuning.PAINTS[choice].price)
		tune["paint"] = choice
		text = "%s finish applied." % Tuning.PAINTS[choice].label
	else:
		var cost := Tuning.cost(kind, what, Tuning.level(tune, what))
		if cost.is_empty():
			return {"ok": false, "text": "Nothing more to improve there."}
		credits = int(cost.credits)
		var short: int = int(cost.count) - player.inventory.count_def(cost.item)
		if short > 0:
			return {"ok": false, "text": "You need %d more %s." % [short, ItemCatalog.get_def(cost.item).display_name]}
		if Economy.can_afford(peer_id, credits):
			player.inventory.consume_def(cost.item, int(cost.count))
			player._push_inventory()
		tune[what] = Tuning.level(tune, what) + 1
		text = "%s is now level %d." % [Tuning.PARTS[what].label, tune[what]]
	if not Economy.can_afford(peer_id, credits):
		return {"ok": false, "text": "You need %d more credits." % (credits - Economy.credits_of(peer_id))}
	if credits > 0:
		Economy.add_credits(peer_id, -credits)
		player._push_credits()
	(tunes.get_or_add(who, {}) as Dictionary)[kind] = tune
	for vehicle: Node3D in Vehicles.all():
		if vehicle.pad_key == "call:" + who and vehicle.kind == kind and not vehicle.is_queued_for_deletion():
			vehicle.set_tune(tune)
			Vehicles.server_sync(vehicle)
	if Persist:
		Persist.mark_peer_dirty(peer_id)
		Persist.mark_world_dirty()
	return {"ok": true, "text": text}
