extends SceneTree

## Rifts: every number gives a rift that can be walked and solved, groups end up together, and nobody is
## ever stuck, whether they fall, drop out, or the server starts again.

const Layout = preload("res://game/quests/rift_layout.gd")
var _failures := 0
var _journal: Node
var _rifts: Node
var _folk := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_journal = root.get_node("Journal")
	_rifts = _journal.rifts
	_test_plans()
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 40:
		await physics_frame
	_journal.set_process(false)
	_journal.company.set_process(false)
	_journal.anomalies.set_process(false)
	_rifts.set_process(false)
	for i in 3:
		_join("p%d" % i, 10 + i)
	await physics_frame
	await _test_run()
	await _test_restart()
	print("OK" if _failures == 0 else "FAIL %d" % _failures)
	quit(0 if _failures == 0 else 1)


func _join(cid: String, peer: int) -> Node3D:
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	player.owner_peer_id = peer
	player.character_id = cid
	player.display_name = cid.to_upper()
	current_scene.add_child(player)
	player.set_physics_process(false)
	player.set_process(false)
	_folk[cid] = player
	_journal.state_of(cid)
	return player


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		print("FAIL ", what)


func _test_plans() -> void:
	var families := {}
	var lengths := {}
	for number in 600:
		var depth := number % 21
		var danger: float = [1.0, 1.4, 1.8, 2.3][number % 4]
		var plan := Layout.make(number, danger, depth)
		_check(not plan.is_empty(), "rift %d can be made" % number)
		if number % 20 == 0:
			_test_skin(plan, number)
		if plan.is_empty():
			continue
		if number < 40:
			_check(str(plan) == str(Layout.make(number, danger, depth)), "the same number is the same rift")
		families[plan.family] = true
		lengths[plan.rooms.size()] = true
		_check(plan.rooms[0].kind == "start" and plan.rooms[1].kind == "fight" and plan.rooms.back().kind == "boss", "first and last rooms")
		_check(_reaches(plan, -1), "rift %d: every room can be reached" % number)
		# With a gate shut, nobody gets past it, and the loose plate is on the near side.
		for i in plan.rooms.size() - 1:
			var near := _flood(plan, i)
			for j in plan.rooms.size():
				_check(near.has(_cell(plan.rooms[j].at)) == (j <= i), "rift %d: gate %d keeps room %d" % [number, i, j])
			_check(not near.has(_cell(plan.vault.at)), "rift %d: the vault is shut" % number)
			if i == int(plan.panel_room):
				_check(near.has(_cell(plan.panel[0])), "rift %d: the plate is in reach" % number)
		_check(int(plan.panel_room) <= int(plan.vault.host), "the plate comes before the vault")
		var fit := Layout.orders().filter(func(o: Array) -> bool: return plan.clues.all(func(c: Array) -> bool: return Layout.fits(o, c)))
		_check(fit.size() == 1 and fit[0] == plan.order, "rift %d: one answer to the riddle, %s" % [number, fit])
		_check(plan.clues.size() >= 2 and plan.clues.size() <= 6, "few lines: %d" % plan.clues.size())
		for clue: Array in plan.clues:
			_check(not Layout.say(clue).is_empty(), "a line")
		for i in range(1, plan.rooms.size()):
			var last := 0
			for people in range(1, 6):
				var many := Layout.crowd(plan.rooms[i], people)
				_check(many >= last and many >= 1 and many <= 12, "more people, not fewer foes")
				last = many
			for entry: String in plan.rooms[i].foes:
				_check(load("res://game/combat/bestiary.gd").KINDS.has(entry.get_slice(":", 0)), "known foe " + entry)
	_check(families.size() == 3 and lengths.size() >= 3, "variety: %s, lengths %s" % [families.keys(), lengths.keys()])


## The dark layer behind the walls hides no wall and no room.
func _test_skin(plan: Dictionary, number: int) -> void:
	var rooms: Node3D = load("res://scenes/quests/rift_rooms.gd").new()
	rooms.plan = plan
	var slabs: Array = rooms._skin()
	rooms.free()
	_check(slabs.size() >= 40, "rift %d has a skin" % number)
	var clear := true
	for slab: Array in slabs:
		var box := AABB(slab[0] - slab[1] * 0.5, slab[1])
		for cell: Vector2i in plan.cells:
			# A cell with the depth of the art in its walls.
			for deep: Vector3 in [Vector3(2.34, 0, 1.99), Vector3(1.99, 0, 2.34)]:
				var at := Vector3(cell.x, 0, cell.y) * Layout.CELL
				if box.intersects(AABB(at - deep, deep * 2.0 + Vector3(0, Layout.HEIGHT, 0))):
					clear = false
	_check(clear, "rift %d: the skin stays behind the walls" % number)


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / Layout.CELL), roundi(at.z / Layout.CELL))


## Walks over the floor with the doors after a room shut, and the vault too.
func _flood(plan: Dictionary, shut: int) -> Dictionary:
	var blocked := {}
	var bars := [[plan.rooms[plan.vault.host], plan.vault_way]]
	if shut >= 0:
		bars.append([plan.rooms[shut], plan.rooms[shut].way])
	else:
		bars.clear()
	for bar: Array in bars:
		var edge: Vector2i = (bar[0].square as Vector2i) * Layout.SPAN + (bar[1] as Vector2i) * int((absi(bar[1].x) * bar[0].size.x + absi(bar[1].y) * bar[0].size.y - 1) / 2)
		blocked[[edge, edge + bar[1]]] = true
		blocked[[edge + bar[1], edge]] = true
	var seen := {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if plan.cells.has(cell + way) and not seen.has(cell + way) and not blocked.has([cell, cell + way]):
				seen[cell + way] = true
				open.append(cell + way)
	return seen


func _reaches(plan: Dictionary, shut: int) -> bool:
	var seen := _flood(plan, shut)
	return seen.size() == plan.cells.size()


func _open_door(site: String, turn: int, depth := 0) -> Vector3:
	var at: Vector3 = _journal.Galaxy.SITES[site].at + Vector3(70, 3, 70)
	_journal.anomalies.here[site] = {"slot": turn, "at": at, "kind": "hold", "lights": PackedVector3Array(), "left": [], "charge": 1.0, "done": true, "calmed": true, "depth": depth}
	return at


func _clear(run: Dictionary) -> void:
	for camp: Node in run.rooms.camps:
		for foe: Variant in camp._alive.values():
			if is_instance_valid(foe):
				foe.server_receive_damage(1000000.0, 10)


func _stand(cid: String, at: Vector3) -> void:
	_folk[cid].global_position = at


func _test_run() -> void:
	var at := _open_door("cinder", 77, 2)
	for cid: String in _folk:
		_stand(cid, at)
		_folk[cid].set("_respawn_at", Vector3(5, 2001, 5))
	_check(not _rifts.enter(_folk.p0, "rustfall").is_empty(), "no door, no way in")
	_journal.company.act(_folk.p0, "invite", "p1")
	_journal.company.act(_folk.p1, "accept")
	_check(_rifts.enter(_folk.p0, "cinder").is_empty() and _rifts.enter(_folk.p1, "cinder").is_empty() and _rifts.enter(_folk.p2, "cinder").is_empty(), "everybody gets in")
	_check(_rifts.runs.size() == 2, "a group shares one rift, a stranger has another: %d" % _rifts.runs.size())
	var run: Dictionary = _rifts.run_at(_folk.p0.global_position)
	_check(run == _rifts.run_at(_folk.p1.global_position) and run != _rifts.run_at(_folk.p2.global_position), "together")
	_check(_journal.Galaxy.site_at(_folk.p0.global_position) == "cinder" and _journal.Galaxy.ship_slot_at(_folk.p0.global_position) < 0, "a rift hangs over its own world")
	await physics_frame
	var space: PhysicsDirectSpaceState3D = _folk.p0.get_world_3d().direct_space_state
	for room: Dictionary in run.plan.rooms:
		var from: Vector3 = run.rooms.position + room.at + Vector3.UP
		_check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3, 1)).is_empty() and not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 8, 1)).is_empty(), "floor and ceiling in %s" % room.kind)
	_rifts.step(0.25)
	_check((_folk.p0.get("_respawn_at") as Vector3).distance_to(_folk.p0.global_position) < 4.0, "people wake at the threshold")
	_rifts.step(5.0)
	_rifts.step(0.25)
	await physics_frame
	_check(_rifts.living(run) == Layout.crowd(run.plan.rooms[1], 2), "foes for two people: %d" % _rifts.living(run))
	var camp: Node3D = run.rooms.camps[1]
	for foe: Node3D in camp._alive.values():
		_check(foe.global_position.distance_to(camp.global_position) < 11.0 and absf(foe.global_position.y - camp.global_position.y) < 1.5, "inside their room: %s" % (foe.global_position - camp.global_position))
		_check(foe.level == 5, "at the depth's level: %d" % foe.level)
	# Everybody falls: the room starts over, and the pay is less.
	for cid: String in ["p0", "p1"]:
		_folk[cid].server_receive_damage(100000.0, 0)
	_rifts.step(0.25)
	_check(int(run.falls) == 2 and is_equal_approx(_rifts.pay_share(run), 0.8), "two fell: %d" % run.falls)
	for i in 150:
		await physics_frame
	_check(_folk.p0.is_alive() and _rifts.run_at(_folk.p0.global_position) == run, "and got up inside")
	_rifts.step(0.25)
	_check(_rifts.living(run) == 0 and int(run.sent) == 0, "the room starts over")
	# Through all the rooms.
	var steps := 0
	while not run.done and steps < 400:
		steps += 1
		var room: Dictionary = run.plan.rooms[run.at]
		var middle: Vector3 = run.rooms.position + room.at
		match str(room.kind):
			"hold":
				_stand("p0", middle)
				_stand("p1", middle)
			"lock":
				if run.wrong == 0:
					_rifts.use(_folk.p0, "lamp", run.id, "", (int(run.plan.order[0]) + 1) % 4)
					_check(run.lit.is_empty() and int(run.wrong) == 1, "a wrong lamp puts them out")
				for lamp: int in run.plan.order:
					_rifts.use(_folk.p0, "lamp", run.id, "", lamp)
		var before := int(run.at)
		_rifts.step(1.1)
		await physics_frame
		_clear(run)
		for i in 2:
			await physics_frame
		if int(run.at) > before:
			_check(run.rooms.gates[before].collision_layer == 0, "the gate opens")
	_check(run.done, "the keeper falls, at room %d after %d looks" % [run.at, steps])
	# Shares: one each, once.
	var xp: int = _folk.p0.xp + int(_folk.p0.level) * 100000
	_journal.state_of("p0").goals = {"daily": {"d_rift": 0}, "weekly": {}, "day": _journal.Pursuits.day(), "week": _journal.Pursuits.week()}
	_rifts.use(_folk.p0, "vault_hoard", run.id, "", 0)
	_check(_folk.p0.xp + int(_folk.p0.level) * 100000 == xp, "the vault is still shut")
	_rifts.use(_folk.p0, "hoard", run.id, "", 0)
	var after: int = _folk.p0.xp + int(_folk.p0.level) * 100000
	_check(after > xp and int(_journal.state_of("p0").rifts.count) == 1, "a share of the hoard")
	_check(int(_journal.state_of("p0").goals.daily.d_rift) == 1, "counts for the goal of the day")
	_rifts.use(_folk.p0, "hoard", run.id, "", 0)
	_check(_folk.p0.xp + int(_folk.p0.level) * 100000 == after, "only one")
	_rifts.use(_folk.p1, "panel", run.id, "", 0)
	_check(run.vault and run.rooms.vault_gate.collision_layer == 0, "the hidden room opens")
	_rifts.use(_folk.p0, "vault_hoard", run.id, "", 0)
	_check(_journal.state_of("p0").codex.has("rift_1") and _journal.Story.CODEX.has("rift_1"), "and has something to read")
	# The last door: only after five pages, and then keepers sit down.
	_rifts.use(_folk.p0, "knock", run.id, "", 0)
	_check(run.knocks.is_empty(), "a wall is a wall")
	for page: String in _rifts.LORE:
		if not _journal.state_of("p0").codex.has(page):
			_journal.state_of("p0").codex.append(page)
	for i in 4:
		_check(not _journal.state_of("p0").codex.has("rift_6"), "not before the fourth knock")
		_rifts.use(_folk.p0, "knock", run.id, "", 0)
	_check(_journal.state_of("p0").codex.has("rift_6"), "somebody opens")
	run.done = false
	run.at = run.plan.rooms.size() - 1
	run.sent = 0
	run.pause = 0.0
	_rifts.step(0.1)
	await physics_frame
	var keeper: Array = run.rooms.camps[run.at]._alive.values().filter(func(f: Variant) -> bool: return is_instance_valid(f) and not f.is_queued_for_deletion() and f.health.current > 0.0)
	_check(run.friend and keeper.size() == 1 and keeper[0].calm, "the keeper sits: %s" % [keeper])
	for i in 4:
		_rifts.use(_folk.p0, "knock", run.id, "", 0)
	_check(run.done, "knocking opens the hoard")
	_rifts.use(_folk.p2, "hoard", run.id, "", 0)
	_check(not _journal.state_of("p2").rifts.has("count"), "nothing for people from outside")
	# Out, and in again: the same rift, and no second share.
	_rifts.use(_folk.p0, "leave", run.id, "", 0)
	_check(_folk.p0.global_position.distance_to(at) < 1.0 and _folk.p0.get("_respawn_at") == Vector3(5, 2001, 5), "back at the door, and home is home: %s" % _folk.p0.get("_respawn_at"))
	_check(_rifts.enter(_folk.p0, "cinder").is_empty() and _rifts.run_at(_folk.p0.global_position) == run, "the same rift again")
	_rifts.use(_folk.p0, "leave", run.id, "", 0)
	_rifts.use(_folk.p1, "leave", run.id, "", 0)
	_rifts.step(61.0)
	_check(not _rifts.runs.has(run.id), "a finished rift goes when it is empty")


func _test_restart() -> void:
	var run: Dictionary = _rifts.run_at(_folk.p2.global_position)
	_check(not run.is_empty(), "the stranger is still in their own")
	var at: Vector3 = _folk.p2.global_position
	# Dropping out: the rift waits.
	var kept := JSON.stringify(_journal.save_blob("p2"))
	_folk.p2.free()
	_rifts.step(300.0)
	_check(_rifts.runs.has(run.id), "a rift waits for somebody who dropped out")
	_join("p2", 22)
	_stand("p2", at)
	_rifts.step(0.25)
	_check(_folk.p2.global_position == at, "who finds it as it was")
	# A restart: no rift, but the way back is known.
	_rifts._close(run)
	_journal.states.erase("p2")
	_journal.load_blob("p2", JSON.parse_string(kept))
	_folk.p2.set("_respawn_at", Vector3(5, 2001, 5))
	_rifts.step(0.25)
	_check(_folk.p2.global_position.distance_to(_journal.Galaxy.SITES.cinder.at + Vector3(70, 3, 70)) < 1.0, "after a restart people stand where they went in: %s" % _folk.p2.global_position)
	_check(_folk.p2.get("_respawn_at") == Vector3(5, 2001, 5), "and wake at home")
	# Without a way back there is always the ship or the valley.
	_stand("p2", at)
	_rifts.step(0.25)
	_check(not _rifts.up_here(_folk.p2.global_position), "never left in the sky")
	await physics_frame
