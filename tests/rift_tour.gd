extends "res://tests/company_tour.gd"

## Two people in one rift. One drops out in the middle and comes back. Later the server starts again with
## somebody inside. Run tests/rift.sh <port>.


func _door() -> Node3D:
	return journal.rifts.doors.cinder


func _at_door() -> bool:
	await _ready_up()
	await until(func() -> bool: return not journal.mine.is_empty(), 10.0)
	_began = Time.get_ticks_msec()
	return await until(func() -> bool: return _door().ready_to_use and me.global_position.distance_to(_door().global_position) < 9.0, 200.0)


func part_first() -> void:
	note(await _at_door(), "both stand at a door")
	await until(func() -> bool: return not (_view().get("people", []) as Array).is_empty(), 60.0)
	company.request.rpc_id(1, "invite", str(_view().people[0].id), 0)
	note(await until(func() -> bool: return _view().group.size() == 2, 30.0), "a group of two")
	await wait(1.0)
	await _road(_door().global_position, 1.8, true, 15.0)
	await _through_rift(_door(), false)
	note(_view().group.size() == 2, "still a group")
	print("at falls ", journal.rifts.mine.falls)
	# Stay inside until the server goes.
	await wait(4.0)


func part_second() -> void:
	note(await _at_door(), "stands at the door")
	note(await until(func() -> bool: return not _view().get("invite", {}).is_empty(), 60.0), "invited")
	company.request.rpc_id(1, "accept", "", 0)
	await until(func() -> bool: return _view().group.size() == 2, 5.0)
	var mate := _friend()
	note(await until(func() -> bool: return journal.rifts.up_here(mate.global_position), 60.0), "the other went in")
	await _road(_door().global_position, 1.8, true, 15.0)
	_door().request_interact.rpc_id(1)
	note(await until(func() -> bool: return not journal.rifts.mine.is_empty() and me.global_position.distance_to(mate.global_position) < 40.0, 6.0), "the same rift")
	await _follow(func() -> bool: return int(journal.rifts.mine.at) >= 3, 240.0)
	print("at leaving in room ", journal.rifts.mine.at, " number ", journal.rifts.mine.number)


func part_again() -> void:
	journal = root.get_node("Journal")
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 10.0)
	note(await until(func() -> bool: return not journal.rifts.mine.is_empty() and is_instance_valid(journal.rifts.mine.rooms), 10.0), "back in the rift, at %s" % me.global_position)
	if journal.rifts.mine.is_empty():
		return
	print("at back in room ", journal.rifts.mine.at, " number ", journal.rifts.mine.number)
	await wait(1.0)
	note(me.global_position.y > journal.rifts.mine.rooms.position.y - 1.0, "with a floor under the feet")
	await _follow(func() -> bool: return bool(journal.rifts.mine.done), 400.0)
	note(bool(journal.rifts.mine.done), "saw the keeper fall")
	var hoard: Node3D = journal.rifts.mine.rooms._things.Hoard
	for tries in 20:
		if me.global_position.distance_to(hoard.global_position) < 2.2:
			break
		await _step_after(hoard.global_position)
	hoard.request_interact.rpc_id(1)
	note(await until(func() -> bool: return int(journal.mine.rifts.get("count", 0)) == 1, 4.0), "a share of their own: %s" % journal.mine.rifts)


func part_restarted() -> void:
	journal = root.get_node("Journal")
	_began = Time.get_ticks_msec()
	await until(func() -> bool: return not journal.mine.is_empty(), 10.0)
	await wait(2.0)
	note(not journal.rifts.up_here(me.global_position) and journal.rifts.mine.is_empty() and Galaxy.site_at(me.global_position) == "cinder", "after a restart stands outside, at %s" % me.global_position)
	var was := me.global_position
	await wait(2.0)
	note(me.global_position.distance_to(was) < 1.5 and me.is_alive(), "on firm ground")
	print("at kept ", journal.mine.rifts)


func _friend() -> Node3D:
	for mate: Node3D in get_nodes_in_group("player"):
		if mate != me:
			return mate
	return null


## Walks from room to room towards a point.
func _step_after(goal: Vector3) -> void:
	var plan: Dictionary = journal.rifts.mine.plan
	var middle: Vector3 = journal.rifts.mine.rooms.position
	var room := func(at: Vector3) -> int:
		var best := 0
		for i in plan.rooms.size():
			if (middle + plan.rooms[i].at).distance_to(at) < (middle + plan.rooms[best].at).distance_to(at):
				best = i
		return best
	var here: int = room.call(me.global_position)
	var there: int = room.call(goal)
	if here == there:
		await _road(goal, 2.0, true, 6.0)
		return
	var step := signi(there - here)
	var from: Dictionary = plan.rooms[mini(here, here + step)]
	await _road(middle + plan.rooms[here].at, 2.5, true, 8.0)
	await _road(middle + Layout.doorway(from, from.way), 1.0, true, 10.0)
	await _road(middle + plan.rooms[here + step].at, 3.0, true, 12.0)


func _follow(over: Callable, seconds: float) -> void:
	var stop := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not over.call() and Time.get_ticks_msec() < stop:
		var mate := _friend()
		if not me.is_alive() or mate == null or me.global_position.distance_to(mate.global_position) < 4.0:
			await wait(0.4)
			continue
		await _step_after(mate.global_position)
	Input.action_release("move_forward")
