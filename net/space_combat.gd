extends Node

## Asteroids, raiders and ship weapons. The server decides every hit; clients draw what they are told.
## Asteroid positions come from a seed, so only the broken ones need to be sent.

const Galaxy = preload("res://game/galaxy.gd")

signal shot_fired(system: String, from: Vector3, to: Vector3, hostile: bool, hit: bool)
## Server only: what a ship's crew achieved, for contracts and quests.
signal raider_down(ship_slot: int, system: String)
signal rock_mined(ship_slot: int, system: String, def_id: String, qty: int)
signal burst(system: String, at: Vector3, size: float)

const LASER_RANGE := 1100.0
const LASER_SEC := 0.22
const LASER_DAMAGE := 9.0
const AIM_HELP := 0.035
const ROCK_RESPAWN_SEC := 240.0
const RAIDER_RESPAWN_SEC := 75.0
const RAIDER_SIGHT := 1500.0
const AMBUSH_REST_MSEC := 150000
const RAIDER_FIRE_RANGE := 620.0
const RAIDER_SHIPS := ["Spitfire", "Striker", "Executioner"]
const SYNC_SEC := 0.1

var fleet: Node
var raiders := {} # id -> {system, model, pos, rot, speed, hp, max_hp, cd, side, target}
var broken := {} # "system:index" -> seconds until it is back
var _rock_hp := {}
var _rocks := {} # system -> Array of {at, radius}
var _next_id := 1
var _spawn_wait := {} # system -> seconds
var _cooldown := {} # slot -> seconds
var _sync_left := 0.0
var _rng := RandomNumberGenerator.new()


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet


func reset() -> void:
	raiders.clear()
	broken.clear()
	_rock_hp.clear()
	_spawn_wait.clear()
	_cooldown.clear()


func rocks(system: String) -> Array:
	if _rocks.has(system):
		return _rocks[system]
	var list := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("rocks " + system)
	var bodies: Dictionary = Galaxy.SYSTEMS[system].bodies
	for id: String in bodies:
		if str(bodies[id].kind) != "belt":
			continue
		var reach := float(bodies[id].radius)
		for _i in int(bodies[id].rocks):
			var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.35, 0.35), rng.randf_range(-1, 1))
			list.append({"at": (bodies[id].at as Vector3) + way * reach, "radius": rng.randf_range(16.0, 46.0), "ore": str(bodies[id].ore)})
	_rocks[system] = list
	return list


func rock_there(system: String, index: int) -> bool:
	return not broken.has("%s:%d" % [system, index])


# --- server ------------------------------------------------------------------------------------

func step(delta: float) -> void:
	for key: String in broken.keys():
		broken[key] = float(broken[key]) - delta
		if float(broken[key]) <= 0.0:
			broken.erase(key)
			_rock_hp.erase(key)
			if _online():
				_rock_state.rpc(key, false)
	var busy := {}
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		_cooldown[slot] = maxf(0.0, float(_cooldown.get(slot, 0.0)) - delta)
		if str(data.mode) != "flying":
			continue
		busy[str(data.system)] = true
		if bool(data.firing) and float(_cooldown[slot]) <= 0.0:
			_cooldown[slot] = LASER_SEC
			fire(data)
	for system: String in busy:
		_keep_raiders(system, delta)
	for id: int in raiders.keys():
		if not busy.has(str(raiders[id].system)):
			raiders.erase(id)
			continue
		_step_raider(id, raiders[id], delta)
	_sync_left -= delta
	if _sync_left <= 0.0:
		_sync_left = SYNC_SEC
		_send_raiders()


func fire(data: Dictionary) -> String:
	var rot: Quaternion = data.rot
	var from: Vector3 = data.pos
	var ahead := rot * Vector3.FORWARD
	var system := str(data.system)
	var best := ""
	var best_d := LASER_RANGE
	for id: int in raiders:
		if str(raiders[id].system) == system:
			var d := _aim_distance(from, ahead, raiders[id].pos, 16.0)
			if d < best_d:
				best_d = d
				best = "raider:%d" % id
	var field := rocks(system)
	for i in field.size():
		if rock_there(system, i):
			var d := _aim_distance(from, ahead, field[i].at, field[i].radius)
			if d < best_d:
				best_d = d
				best = "rock:%d" % i
	var end := from + ahead * best_d
	var amount: float = LASER_DAMAGE * float(fleet.hull_spec(data).damage) * (1.0 + 0.25 * fleet.upgrade(data, "lasers") + fleet.Crew.adds(data, "damage"))
	if best.begins_with("raider:"):
		var id := int(best.get_slice(":", 1))
		end = raiders[id].pos
		_hurt_raider(id, amount, data)
	elif best.begins_with("rock:"):
		_hurt_rock(system, int(best.get_slice(":", 1)), amount, data)
	_show_shot(system, from + rot * Vector3(0, -3, 0), end, false, not best.is_empty())
	return best


## Distance to a target if the beam, with a little aim help, passes through it.
func _aim_distance(from: Vector3, ahead: Vector3, at: Vector3, radius: float) -> float:
	var way := at - from
	var along := way.length()
	if along < radius:
		return along
	var angle := ahead.angle_to(way)
	return maxf(0.0, along - radius) if angle < asin(clampf(radius / along, 0.0, 1.0)) + AIM_HELP else INF


func _hurt_rock(system: String, index: int, amount: float, data: Dictionary) -> void:
	var key := "%s:%d" % [system, index]
	var rock: Dictionary = rocks(system)[index]
	var left := float(_rock_hp.get(key, float(rock.radius) * 1.6)) - amount
	_rock_hp[key] = left
	if left > 0.0:
		return
	broken[key] = ROCK_RESPAWN_SEC
	_show_burst(system, rock.at, float(rock.radius))
	if _online():
		_rock_state.rpc(key, true)
	var amount_of_ore := 2 + int(float(rock.radius) / 10.0)
	_load_cargo(data, str(rock.ore), amount_of_ore)
	rock_mined.emit(int(data.slot), system, str(rock.ore), amount_of_ore)


func _load_cargo(data: Dictionary, def_id: String, qty: int) -> void:
	var item: ItemInstance = Items.catalog().make_instance(def_id, qty)
	var title: String = Items.catalog().get_def(def_id).display_name
	var hold: Node = fleet.world.cargo_hold(int(data.slot)) if fleet.world != null and fleet.world.has_method("cargo_hold") else null
	var left := qty
	if hold != null:
		var rest: ItemInstance = hold.inventory.add_or_stack(item)
		left = rest.quantity if rest != null else 0
		Persist.mark_world_dirty()
	if left >= qty:
		fleet._event(data, "alert", "Cargo hold is full.")
	else:
		fleet._event(data, "cargo", "+%d %s to the cargo hold" % [qty - left, title])


func raider_near(system: String, at: Vector3) -> bool:
	for id: int in raiders:
		if str(raiders[id].system) == system and at.distance_to(raiders[id].pos) < RAIDER_SIGHT:
			return true
	return false


## Raiders also lie in wait on the long way between the planets, where a system has any.
func cruising(data: Dictionary, delta: float) -> void:
	var many := int(Galaxy.SYSTEMS[str(data.system)].pirates)
	if many <= 0 or _rng.randf() > delta * many / 240.0 or Time.get_ticks_msec() < int(data.get("calm_until", 0)):
		return
	data.calm_until = Time.get_ticks_msec() + AMBUSH_REST_MSEC
	for old: int in raiders.keys(): # those that lost their prey have gone home
		if raiders[old].has("stray") and not fleet.ships.values().any(func(other: Dictionary) -> bool: return str(other.system) == str(raiders[old].system) and (other.pos as Vector3).distance_to(raiders[old].pos) < 4000.0):
			raiders.erase(old)
	var ahead: Vector3 = (data.rot as Quaternion) * Vector3.FORWARD
	var side: Vector3 = (data.rot as Quaternion) * Vector3.RIGHT
	var id := spawn_raider(str(data.system), (data.pos as Vector3) + ahead * RAIDER_SIGHT * 0.9 + side * _rng.randf_range(-350, 350))
	raiders[id].stray = true
	fleet._event(data, "alert", "A raider pulls you out of cruise.")


func _keep_raiders(system: String, delta: float) -> void:
	var wanted := int(Galaxy.SYSTEMS[system].pirates)
	if wanted <= 0:
		return
	var here := 0
	for id: int in raiders:
		if str(raiders[id].system) == system and not raiders[id].has("stray"):
			here += 1
	if here >= wanted:
		_spawn_wait[system] = RAIDER_RESPAWN_SEC
		return
	_spawn_wait[system] = float(_spawn_wait.get(system, 14.0)) - delta
	if float(_spawn_wait[system]) > 0.0:
		return
	_spawn_wait[system] = 6.0 if here + 1 < wanted else RAIDER_RESPAWN_SEC
	# They wait at the asteroid belt, away from the usual approach.
	for id: String in Galaxy.SYSTEMS[system].bodies:
		var spec: Dictionary = Galaxy.SYSTEMS[system].bodies[id]
		if str(spec.kind) == "belt":
			spawn_raider(system, (spec.at as Vector3) + Vector3(_rng.randf_range(-300, 300), _rng.randf_range(-80, 160), _rng.randf_range(-300, 300)))
			return


func spawn_raider(system: String, at: Vector3) -> int:
	var id := _next_id
	_next_id += 1
	var tough := 1.0 + 0.35 * int(Galaxy.SYSTEMS[system].pirates)
	raiders[id] = {
		"system": system, "model": RAIDER_SHIPS[id % RAIDER_SHIPS.size()], "pos": at, "rot": Quaternion.IDENTITY,
		"speed": 60.0, "hp": 45.0 * tough, "max_hp": 45.0 * tough, "cd": 2.0, "side": 1.0 if id % 2 else -1.0, "home": at, "away": 0.0,
	}
	return id


func _step_raider(id: int, raider: Dictionary, delta: float) -> void:
	var prey := {}
	var best := RAIDER_SIGHT
	for slot: int in fleet.ships:
		var data: Dictionary = fleet.ships[slot]
		if str(data.system) == str(raider.system) and str(data.mode) == "flying":
			var d: float = (data.pos as Vector3).distance_to(raider.pos)
			if d < best:
				best = d
				prey = data
	var goal: Vector3 = raider.home
	var speed := 70.0
	if not prey.is_empty():
		goal = prey.pos
		speed = 210.0 if best > 420.0 else 130.0
		raider.away = maxf(0.0, float(raider.away) - delta)
		var off := ((raider.rot as Quaternion) * Vector3.FORWARD).angle_to((prey.pos as Vector3) - (raider.pos as Vector3))
		# Too close, or beside the prey where it would only fly circles and never aim.
		if best < 130.0 or (best < 300.0 and off > 0.7):
			raider.away = 5.0
		elif best > 460.0:
			raider.away = 0.0
		if float(raider.away) > 0.0:
			# Flies out to one side after a pass, then comes round again.
			var out := ((raider.pos as Vector3) - (prey.pos as Vector3)).normalized()
			var side: Vector3 = out.cross(Vector3.UP).normalized() * float(raider.side) if absf(out.y) < 0.95 else Vector3.RIGHT
			goal = (raider.pos as Vector3) + (out + side * 0.5 + Vector3.UP * 0.15) * 400.0
			speed = 190.0
	elif (raider.pos as Vector3).distance_to(goal) < 90.0:
		raider.home = goal + Vector3(_rng.randf_range(-300, 300), _rng.randf_range(-60, 60), _rng.randf_range(-300, 300))
	var way := goal - (raider.pos as Vector3)
	var rot: Quaternion = raider.rot
	if way.length() > 1.0:
		var dir := way.normalized()
		var wanted := Quaternion(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT))
		var angle := rot.angle_to(wanted)
		if angle > 0.001:
			rot = rot.slerp(wanted, minf(1.0, 1.25 * delta / angle)).normalized()
	raider.rot = rot
	raider.speed = move_toward(float(raider.speed), speed, delta * 120.0)
	raider.pos = (raider.pos as Vector3) + rot * Vector3.FORWARD * float(raider.speed) * delta
	raider.cd = float(raider.cd) - delta
	if prey.is_empty() or best > RAIDER_FIRE_RANGE or float(raider.cd) > 0.0 or float(raider.away) > 0.0:
		return
	if (rot * Vector3.FORWARD).angle_to((prey.pos as Vector3) - (raider.pos as Vector3)) > 0.16:
		return
	raider.cd = _rng.randf_range(0.7, 1.3)
	# Fast ships are harder to hit.
	var hit := _rng.randf() < clampf(0.85 - float(prey.speed) / 900.0, 0.25, 0.85)
	var miss := Vector3.ZERO if hit else Vector3(_rng.randf_range(-40, 40), _rng.randf_range(20, 40), _rng.randf_range(-40, 40))
	_show_shot(str(raider.system), raider.pos, (prey.pos as Vector3) + miss, true, hit)
	if hit:
		fleet.damage_ship(prey, 7.0 + 1.5 * int(Galaxy.SYSTEMS[str(raider.system)].pirates))


func _hurt_raider(id: int, amount: float, by: Dictionary) -> void:
	var raider: Dictionary = raiders[id]
	raider.hp = float(raider.hp) - amount
	if float(raider.hp) > 0.0:
		return
	raiders.erase(id)
	_spawn_wait[str(raider.system)] = RAIDER_RESPAWN_SEC
	_show_burst(str(raider.system), raider.pos, 40.0)
	var bounty := 40 + 20 * int(Galaxy.SYSTEMS[str(raider.system)].pirates)
	_load_cargo(by, "scrap_metal", 3)
	raider_down.emit(int(by.slot), str(raider.system))
	for node in fleet.get_tree().get_nodes_in_group("player"):
		if Galaxy.ship_slot_at(node.global_position) == int(by.slot):
			var peer_id := int(node.owner_peer_id)
			Economy.add_credits(peer_id, bounty)
			node._push_credits()
			node.server_add_xp(25)
			fleet.tell(peer_id, "Raider destroyed. Bounty: %d credits." % bounty)


# --- telling clients ---------------------------------------------------------------------------

func _online() -> bool:
	return fleet._online()


func sync_peer(peer_id: int) -> void:
	if fleet._remote(peer_id):
		_receive_broken.rpc_id(peer_id, broken.keys())


@rpc("authority", "reliable", "call_remote")
func _receive_broken(keys: Array) -> void:
	broken.clear()
	for key in keys:
		broken[str(key)] = 1.0


@rpc("authority", "reliable", "call_remote")
func _rock_state(key: String, gone: bool) -> void:
	if gone:
		broken[key] = 1.0
	else:
		broken.erase(key)


func _send_raiders() -> void:
	if not _online():
		return
	var rows := []
	for id: int in raiders:
		var raider: Dictionary = raiders[id]
		rows.append([id, raider.system, raider.model, raider.pos, raider.rot, raider.speed, float(raider.hp) / float(raider.max_hp)])
	_receive_raiders.rpc(rows)


@rpc("authority", "unreliable_ordered", "call_remote")
func _receive_raiders(rows: Array) -> void:
	var seen := {}
	for row: Array in rows:
		var id := int(row[0])
		seen[id] = true
		raiders[id] = {"system": row[1], "model": row[2], "pos": row[3], "rot": row[4], "speed": row[5], "hp": row[6], "max_hp": 1.0}
	for id: int in raiders.keys():
		if not seen.has(id):
			raiders.erase(id)


func _show_shot(system: String, from: Vector3, to: Vector3, hostile: bool, hit: bool) -> void:
	shot_fired.emit(system, from, to, hostile, hit)
	if _online():
		_receive_shot.rpc(system, from, to, hostile, hit)


@rpc("authority", "unreliable", "call_remote")
func _receive_shot(system: String, from: Vector3, to: Vector3, hostile: bool, hit: bool) -> void:
	shot_fired.emit(system, from, to, hostile, hit)


func _show_burst(system: String, at: Vector3, size: float) -> void:
	burst.emit(system, at, size)
	if _online():
		_receive_burst.rpc(system, at, size)


@rpc("authority", "reliable", "call_remote")
func _receive_burst(system: String, at: Vector3, size: float) -> void:
	burst.emit(system, at, size)
