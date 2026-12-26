extends Node

## Work that needs a vehicle: freight, passengers, air drops and sea supplies. Lives under the Vehicles autoload.
## A terminal offers three jobs. The server picks the stops, watches the vehicle, and pays at the last stop.

const Catalog = preload("res://game/vehicle_catalog.gd")
const Tracker = preload("res://scenes/vehicles/job_tracker.gd")

const REACH := 11.0
const STOP_SPEED := 4.0
## How long a vehicle has to stand at a stop.
const HOLD_SECONDS := 1.5
const OFFERS := 3
const FREIGHT_NAMES: Array[String] = ["Machine parts", "Ration crates", "Coolant drums", "Survey probes", "Med supplies", "Drill heads", "Power cells", "Greenhouse seed"]
const PEOPLE: Array[String] = ["a survey geologist", "a relay technician", "two dock hands", "a field medic", "a prospector", "a visiting engineer"]

signal job_finished(peer_id: int, kind: String, pay: int)

## Server: terminal key -> [job, ...]
var _offers := {}
## Server: peer -> {job, next, began, vehicle, hull, held}
var _runs := {}
var _count := 0
var _tick := 0.0
## This player's own view.
var shown: Array = []
## Races near the terminal: {id, title, domain, drive, at, pars, time, medal, record, holder}. time and record are 0 when nobody finished.
var races: Array = []
var tracker: CanvasLayer


# --- offers ------------------------------------------------------------------------------------

func clear() -> void:
	_offers.clear()
	_runs.clear()
	shown = []
	races = []
	if is_instance_valid(tracker):
		tracker.queue_free()


func offers(key: String) -> Array:
	var terminal: Node3D = Vehicles.terminal(key)
	if terminal == null:
		return []
	var list: Array = _offers.get_or_add(key, [])
	for _try in 12:
		if list.size() >= OFFERS:
			break
		var job := _invent(terminal, list)
		if not job.is_empty():
			list.append(job)
	return list


func _invent(terminal: Node3D, listed: Array) -> Dictionary:
	_count += 1
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var kinds: Array[String] = []
	if (terminal.domains as Array).has("ground"):
		kinds.append_array(["freight", "passenger"])
	if (terminal.domains as Array).has("sky"):
		kinds.append("airdrop")
	if (terminal.domains as Array).has("water"):
		kinds.append_array(["buoys", "dive"])
	# One of each first.
	var fresh := kinds.filter(func(one: String) -> bool: return not listed.any(func(job: Dictionary) -> bool: return job.kind == one))
	var kind: String = (fresh if not fresh.is_empty() else kinds)[rng.randi() % (fresh if not fresh.is_empty() else kinds).size()]
	var job := {"id": _count, "kind": kind, "terminal": terminal.key, "domain": "ground", "drive": "", "cargo": 0, "seats": 1}
	var bay: Vector3 = terminal.bay
	var stops: Array[Vector3] = []
	match kind:
		"freight":
			job.cargo = [2, 4, 6, 10][rng.randi() % 4]
			stops = [bay]
			stops.append_array(_pick(_ground_spots(terminal, rng), bay, 2 if int(job.cargo) > 4 else 1, rng))
			job.title = "%s, %d crates" % [FREIGHT_NAMES[rng.randi() % FREIGHT_NAMES.size()], job.cargo]
			job.about = "Load at the bay and deliver. Damage to the vehicle lowers the pay."
		"passenger":
			job.seats = 2
			stops = _pick(_ground_spots(terminal, rng), bay, 2, rng)
			job.title = "Fetch %s" % PEOPLE[rng.randi() % PEOPLE.size()]
			job.about = "Pick them up, then bring them where they want to go. Needs a free seat."
		"airdrop":
			job.domain = "sky"
			job.cargo = [1, 2, 4][rng.randi() % 3]
			stops = [bay]
			stops.append_array(_pick(_open_spots(terminal, rng), bay, 3, rng))
			job.title = "Air drop, %s" % ("one crate" if int(job.cargo) == 1 else "%d crates" % job.cargo)
			job.about = "Load at the bay, then land at each camp in the hills."
		"buoys":
			job.domain = "water"
			job.cargo = [2, 4][rng.randi() % 2]
			stops = _pick(_course_spots(terminal, "water", ""), bay, 3, rng)
			job.title = "Service three buoys"
			job.about = "Stop beside each buoy long enough to swap its battery."
		"dive":
			job.domain = "water"
			job.drive = "sub"
			job.cargo = 2
			stops = _pick(_course_spots(terminal, "water", "sub"), bay, 2, rng)
			job.title = "Seabed samples"
			job.about = "Dive to each marker and hold still while the arm works. Needs a submarine."
	var least := {"freight": 2, "passenger": 2, "airdrop": 3, "buoys": 2, "dive": 2}
	if stops.size() < int(least[kind]):
		return {}
	job.stops = stops
	var length := 0.0
	for i in stops.size() - 1:
		length += stops[i].distance_to(stops[i + 1])
	length += bay.distance_to(stops[0])
	job.metres = roundi(length)
	job.pay = roundi((35.0 + length * 0.45 + int(job.cargo) * 7.0 + stops.size() * 8.0) / 5.0) * 5
	job.xp = roundi(20.0 + length * 0.2)
	job.seconds = roundi(20.0 + length / 9.0 + stops.size() * 7.0)
	return job


func _pick(from: Array[Vector3], bay: Vector3, count: int, rng: RandomNumberGenerator) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var left := from.duplicate()
	while out.size() < count and not left.is_empty():
		var at: Vector3 = left.pop_at(rng.randi() % left.size())
		if at.distance_to(bay) > 30.0 and out.all(func(other: Vector3) -> bool: return other.distance_to(at) > 35.0):
			out.append(at)
	return out


## Gates of the race courses around a terminal: places that can be reached by such a vehicle.
func _course_spots(terminal: Node3D, domain: String, drive: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for course: Node3D in get_tree().get_nodes_in_group("race_course"):
		if str(course.domain) != domain or (str(course.drive) == "sub") != (drive == "sub"):
			continue
		for gate: Vector3 in course.gates:
			var at: Vector3 = course.to_global(gate)
			if at.distance_to(terminal.global_position) < 420.0 and not out.any(func(other: Vector3) -> bool: return other.distance_to(at) < 10.0):
				out.append(at)
	return out


func _ground_spots(terminal: Node3D, rng: RandomNumberGenerator) -> Array[Vector3]:
	var out := _course_spots(terminal, "ground", "")
	return out if out.size() >= 3 else _open_spots(terminal, rng, true)


## Fairly level ground without anything on it. With `straight`, only what a rover reaches in a straight line.
func _open_spots(terminal: Node3D, rng: RandomNumberGenerator, straight := false) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var bay: Vector3 = terminal.bay
	for _i in 90:
		var turn := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(38.0, 95.0 if straight else 150.0)
		var hit := _ground_at(bay + Vector3(turn.x, 0, turn.y))
		if hit.is_empty() or (hit.normal as Vector3).y < 0.9 or absf(hit.position.y - bay.y) > 60.0:
			continue
		var at: Vector3 = hit.position
		if not _is_free(at) or (straight and not _drivable(bay, at)):
			continue
		out.append(at + Vector3.UP * 0.5)
		if out.size() >= 9:
			break
	return out


func _ground_at(at: Vector3) -> Dictionary:
	var hit: Dictionary = Vehicles._scene.get_viewport().world_3d.direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at + Vector3.UP * 120.0, at + Vector3.DOWN * 60.0, 1))
	if not hit.is_empty() and (_wet(hit.position) or absf(hit.position.y - at.y) > 100.0):
		return {}
	return hit


func _wet(at: Vector3) -> bool:
	var surface: float = preload("res://game/water.gd").surface(get_tree(), at)
	return not is_nan(surface) and surface > at.y - 0.2


func _is_free(at: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 3.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	query.transform.origin = at + Vector3.UP * 4.6
	return Vehicles._scene.get_viewport().world_3d.direct_space_state.intersect_shape(query, 1).is_empty()


func _drivable(from: Vector3, to: Vector3) -> bool:
	var before := _ground_at(from)
	if before.is_empty():
		return false
	var steps := ceili(from.distance_to(to) / 3.0)
	for i in range(1, steps + 1):
		var here := _ground_at(from.lerp(to, float(i) / steps))
		if here.is_empty() or absf(here.position.y - before.position.y) > 1.5 or (i > 3 and i % 2 == 0 and not _is_free(here.position)):
			return false
		before = here
	return true


# --- working on a job --------------------------------------------------------------------------

func can_do(job: Dictionary, vehicle: Node3D) -> String:
	var def: Dictionary = vehicle.def
	if str(def.domain) != str(job.domain) or (not str(job.drive).is_empty() and str(def.drive) != str(job.drive)):
		return "This job needs %s." % need(job)
	if Catalog.cargo(vehicle.kind) < int(job.cargo):
		return "This vehicle is too small. The job needs room for %d crates." % int(job.cargo)
	if (def.seats as Array).size() < int(job.seats):
		return "This job needs a free seat."
	return ""


static func need(job: Dictionary) -> String:
	if str(job.drive) == "sub":
		return "a submarine"
	var what: String = {"ground": "a ground vehicle", "sky": "an aircraft", "water": "a boat"}[str(job.domain)]
	if int(job.seats) > 1:
		return what + " with a free seat"
	return what + (" with room for %d" % int(job.cargo) if int(job.cargo) > 0 else "")


@rpc("any_peer", "reliable", "call_remote")
func request_job(key: String, id: int) -> void:
	if not Vehicles._serving():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var result := server_take(key, id, peer_id)
	send_offers(key, peer_id)
	var player := Vehicles.player_of(peer_id)
	if player:
		Vehicles._to(peer_id, "terminal_reply", [result.ok, result.text, Vehicles.owned.get(str(player.get("character_id")), []), Economy.credits_of(peer_id)])


func server_take(key: String, id: int, peer_id: int) -> Dictionary:
	var from: Node3D = Vehicles.terminal(key)
	var player := Vehicles.player_of(peer_id)
	if from == null or player == null or not from.can_reach(player.global_position):
		return {"ok": false, "text": "Step up to the terminal."}
	var list := offers(key)
	for job: Dictionary in list:
		if int(job.id) == id:
			list.erase(job)
			_runs[peer_id] = {"job": job, "next": 0, "began": 0, "vehicle": 0, "hull": 0.0, "lost": 0.0, "held": 0.0, "told": ""}
			_tell(peer_id, "follow", [job, 0, float(job.seconds)])
			return {"ok": true, "text": "The job is yours. Follow the marker in %s." % need(job)}
	return {"ok": false, "text": "Someone else took that job."}


func run_of(peer_id: int) -> Dictionary:
	return _runs.get(peer_id, {})


func _physics_process(delta: float) -> void:
	_tick += delta
	if _tick < 0.25:
		return
	var step := _tick
	_tick = 0.0
	if not Vehicles._serving():
		return
	for peer_id: int in _runs.keys():
		if Vehicles.player_of(peer_id) == null:
			_runs.erase(peer_id)
			continue
		_watch(peer_id, _runs[peer_id], step)


func _watch(peer_id: int, run: Dictionary, step: float) -> void:
	var job: Dictionary = run.job
	# Whoever carries the load has to arrive with it.
	if int(run.vehicle) != 0:
		var carrier: Node3D = Vehicles.find(int(run.vehicle))
		if carrier == null or carrier.is_wrecked():
			_end(peer_id, "The load is lost with the vehicle.")
			return
		if carrier.hull < float(run.hull):
			run.lost = float(run.lost) + (float(run.hull) - carrier.hull) / float(carrier.def.hull)
		run.hull = carrier.hull
	var vehicle: Node3D = Vehicles.vehicle_of(peer_id)
	if vehicle == null or vehicle.driver() != peer_id:
		run.held = 0.0
		return
	var goal: Vector3 = (job.stops as Array)[int(run.next)]
	var gap := vehicle.global_position - goal
	if Vector2(gap.x, gap.z).length() > REACH or absf(gap.y) > (REACH if str(job.domain) != "sky" else 5.0) or vehicle.velocity.length() > STOP_SPEED:
		run.held = 0.0
		run.told = ""
		return
	var why := can_do(job, vehicle)
	if why.is_empty() and int(run.vehicle) != 0 and int(run.vehicle) != int(vehicle.vehicle_id):
		why = "The load is in another vehicle."
	if not why.is_empty():
		if str(run.told) != why:
			run.told = why
			_say(peer_id, why)
		return
	run.held = float(run.held) + step
	if float(run.held) < HOLD_SECONDS:
		return
	run.held = 0.0
	if int(run.next) == 0:
		run.vehicle = vehicle.vehicle_id
		run.hull = vehicle.hull
		run.began = Time.get_ticks_msec()
	run.next = int(run.next) + 1
	if int(run.next) < (job.stops as Array).size():
		_tell(peer_id, "follow", [job, run.next, float(job.seconds) - _elapsed(run)])
	else:
		_pay(peer_id, run)


func _elapsed(run: Dictionary) -> float:
	return (Time.get_ticks_msec() - int(run.began)) / 1000.0 if int(run.began) > 0 else 0.0


## Full pay for an undamaged load, down to half for a battered one, and half as much again when on time.
func _pay(peer_id: int, run: Dictionary) -> void:
	var job: Dictionary = run.job
	var player := Vehicles.player_of(peer_id)
	_runs.erase(peer_id)
	var care := clampf(1.0 - float(run.lost), 0.5, 1.0)
	var on_time := _elapsed(run) <= float(job.seconds)
	var pay := roundi(float(job.pay) * care * (1.5 if on_time else 1.0))
	Economy.add_credits(peer_id, pay)
	player._push_credits()
	player.server_add_xp(int(job.xp))
	if Persist:
		Persist.mark_peer_dirty(peer_id)
	job_finished.emit(peer_id, str(job.kind), pay)
	_tell(peer_id, "done", [str(job.title), pay, int(job.xp), on_time, roundi(care * 100.0)])


func _end(peer_id: int, why: String) -> void:
	_runs.erase(peer_id)
	_tell(peer_id, "stopped", [why])


@rpc("any_peer", "reliable", "call_remote")
func give_up() -> void:
	if Vehicles._serving() and _runs.has(multiplayer.get_remote_sender_id()):
		_end(multiplayer.get_remote_sender_id(), "Job given up.")


# --- the player's own computer -----------------------------------------------------------------

func _tell(peer_id: int, method: String, args: Array) -> void:
	if multiplayer.get_peers().has(peer_id):
		callv("rpc_id", [peer_id, method] + args)


func _say(peer_id: int, text: String) -> void:
	var player := Vehicles.player_of(peer_id)
	if player and multiplayer.get_peers().has(peer_id):
		player.client_build_message.rpc_id(peer_id, text)


func send_offers(key: String, peer_id: int) -> void:
	_tell(peer_id, "show_offers", [offers(key), int(run_of(peer_id).get("job", {}).get("id", 0))])
	var player := Vehicles.player_of(peer_id)
	if player:
		_tell(peer_id, "show_races", [races_near(key, str(player.get("character_id")))])


## The races on this world, with this player's own best and the record.
func races_near(key: String, character_id: String) -> Array:
	var terminal: Node3D = Vehicles.terminal(key)
	var out := []
	if terminal == null:
		return out
	for course: Node3D in get_tree().get_nodes_in_group("race_course"):
		var start: Vector3 = course.to_global(course.gates[0])
		if start.distance_to(terminal.global_position) > 520.0:
			continue
		var table: Dictionary = Vehicles.records.get(course.course_id, {})
		var mine: Dictionary = table.get(character_id, {})
		var leader := {}
		for entry: Dictionary in table.values():
			if leader.is_empty() or float(entry.time) < float(leader.time):
				leader = entry
		out.append({"id": course.course_id, "title": course.title, "domain": course.domain, "drive": course.drive, "at": start, "pars": course.pars,
			"time": float(mine.get("time", 0.0)), "medal": int(mine.get("medal", 0)), "record": float(leader.get("time", 0.0)), "holder": str(leader.get("name", ""))})
	return out


@rpc("authority", "reliable", "call_remote")
func show_races(list: Array) -> void:
	races = list
	if is_instance_valid(Vehicles._panel):
		Vehicles._panel.jobs_changed()


## A marker at the start of a race. False while a job has the marker.
func guide_to(race: Dictionary) -> bool:
	if is_instance_valid(tracker) and tracker.busy():
		return false
	if not is_instance_valid(tracker):
		tracker = Tracker.new()
		add_child(tracker)
	tracker.follow({"title": race.title, "kind": "race", "stops": [race.at]}, 0, 0.0)
	return true


func race_started() -> void:
	if is_instance_valid(tracker) and not tracker.busy():
		tracker.queue_free()


@rpc("authority", "reliable", "call_remote")
func show_offers(list: Array, _busy: int) -> void:
	shown = list
	if is_instance_valid(Vehicles._panel):
		Vehicles._panel.jobs_changed()


@rpc("authority", "reliable", "call_remote")
func follow(job: Dictionary, next: int, seconds_left: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(tracker):
		tracker = Tracker.new()
		add_child(tracker)
	tracker.follow(job, next, seconds_left)
	AudioHooks.play_ui("click")


@rpc("authority", "reliable", "call_remote")
func done(title: String, pay: int, xp: int, on_time: bool, care: int) -> void:
	if is_instance_valid(tracker):
		tracker.finish("%s done" % title, "+%d credits   +%d XP%s%s" % [pay, xp, "\nOn time: half as much again" if on_time else "", "" if care >= 99 else "\nLoad in %d%% condition" % care])
	AudioHooks.play_ui("level_up")


@rpc("authority", "reliable", "call_remote")
func stopped(why: String) -> void:
	if is_instance_valid(tracker):
		tracker.finish("Job ended", why)
