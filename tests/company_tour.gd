extends "res://tests/quest_tour.gd"

## Two real players in a group and a crew. Alpha has a window, bravo has none. Run tests/company.sh <port>.

var company: Node


func _view() -> Dictionary:
	company = root.get_node("Journal").company
	return company.view


func _other() -> Dictionary:
	for row: Dictionary in _view().get("group", []):
		if str(row.id) != str(_view().me):
			return row
	return {}


func _click(words: String) -> bool:
	for button: Button in me._systems.find_children("*", "Button", true, false):
		if button.text.begins_with(words) and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			await wait(0.6)
			return true
	note(false, "a button that says '%s'" % words)
	return false


func _people() -> void:
	load("res://scenes/quests/journal_pages.gd").page = "People"
	me._open_systems("quests")
	await wait(0.4)


func _close() -> void:
	me._systems.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.4)


func part_lead() -> void:
	_view()
	note(await until(func() -> bool: return not (_view().get("people", []) as Array).is_empty(), 150.0), "sees that somebody else is here")
	await _people()
	await shot("people_alone")
	await _click("Invite to group")
	note(await until(func() -> bool: return _view().group.size() == 2, 30.0), "bravo is in the group")
	await wait(0.5)
	await shot("people_group")
	await _close()
	note(await until(func() -> bool: return bool(_other().get("near", false)), 180.0), "bravo is close: %s" % _other())
	look(PI)
	await wait(0.5)
	await shot("hud_group")
	# Work for both.
	for uid: String in me.inventory.items:
		if str(me.inventory.items[uid].item.def_id) == "primitive_axe":
			me.request_equip.rpc_id(1, uid)
	var had := _wood()
	for tries in 4:
		var tree := _nearest_tree()
		if tree == null:
			break
		await _road(tree.global_position, 2.2, true, 25.0)
		for swing in 4:
			if tree.depleted:
				break
			tree.request_interact.rpc_id(1)
			await until(func() -> bool: return me.harvest_left > 0.0, 1.0)
			await until(func() -> bool: return me.harvest_left <= 0.0, 8.0)
			await wait(0.3)
		if _wood() >= had + 4:
			break
	note(_wood() > had, "alpha chopped wood, %d to %d of 8" % [had, _wood()])
	for mate: Node3D in get_nodes_in_group("player"):
		if mate != me:
			var way := mate.global_position - me.global_position
			look(atan2(-way.x, -way.z))
			await wait(0.6)
			await shot("hud_mark")
	# The crew.
	await _people()
	var line: LineEdit = me._systems.find_children("*", "LineEdit", true, false)[0]
	line.text = "Lantern Company"
	await _click("Found a company")
	note(await until(func() -> bool: return not _view().crew.is_empty(), 5.0), "founded %s" % _view().crew.get("name", "nothing"))
	await _click("Invite to company")
	note(await until(func() -> bool: return _view().crew.members.size() == 2, 30.0), "bravo joined the crew")
	await _click("Put in all materials")
	note(int(_view().crew.goods.get("wood", 0)) > 0, "the store holds %s" % _view().crew.goods)
	await _click("Put in 100")
	await _click("Promote")
	await shot("people_crew")
	await _close()
	note(await until(func() -> bool: return not _view().crew.goods.has("wood"), 40.0), "bravo took the wood")
	note(await until(func() -> bool: return not bool(_other().get("here", true)), 60.0), "bravo's connection is gone, the place is kept")
	await wait(0.5)
	await shot("hud_away")
	note(await until(func() -> bool: return bool(_other().get("here", false)), 200.0), "bravo is back in the group")
	await wait(1.0)
	await shot("hud_back")
	note(await until(func() -> bool: return _view().group.is_empty(), 60.0), "bravo left, and the group is over")
	await wait(1.0)


func _nearest_tree() -> Node3D:
	var best: Node3D = null
	for node: Node3D in get_nodes_in_group("resource_node"):
		var def: Object = root.get_node("GameData").get_resource(node.resource_id)
		if node.depleted or def == null or str(def.yield_def_id) != "wood" or Galaxy.site_at(node.global_position) != "industria":
			continue
		if best == null or node.global_position.distance_to(me.global_position) < best.global_position.distance_to(me.global_position):
			best = node
	return best


func _wood() -> int:
	var journal_state: Dictionary = root.get_node("Journal").mine
	return int(journal_state.active.honest_work.have[0]) if journal_state.active.has("honest_work") else -1


func part_mate() -> void:
	_view()
	note(await until(func() -> bool: return not _view().get("invite", {}).is_empty(), 200.0), "an invitation arrived: %s" % _view().get("invite", {}))
	company.request.rpc_id(1, "accept", "", 0)
	note(await until(func() -> bool: return _view().group.size() == 2, 5.0), "joined the group")
	note(await until(func() -> bool: return bool(_other().get("near", false)), 60.0), "alpha is close")
	var had := _wood()
	note(await until(func() -> bool: return _wood() > had, 150.0), "alpha's wood counts for bravo: %d to %d, with %d in the bag" % [had, _wood(), me.inventory.count_def("wood")])
	note(await until(func() -> bool: return str(_view().invite.get("kind", "")) == "crew", 150.0), "invited to the crew")
	company.request.rpc_id(1, "accept", "", 0)
	note(await until(func() -> bool: return not _view().crew.is_empty(), 5.0), "joined %s" % _view().crew.get("name", "nothing"))
	note(await until(func() -> bool: return int(_view().crew.rank) == 2 and int(_view().crew.goods.get("wood", 0)) > 0, 60.0), "was promoted, and sees wood in the store")
	var there := int(_view().crew.goods.get("wood", 0))
	await wait(6.0)
	company.request.rpc_id(1, "take", "wood", 50)
	note(await until(func() -> bool: return int(root.get_node("Journal").mine.get("case", {}).get("wood", 0)) == there, 5.0), "took %d wood into the case" % there)
	print("at leaving with wood progress ", _wood())
	await wait(3.0)


func part_back() -> void:
	_view()
	note(await until(func() -> bool: return _view().get("group", []).size() == 2, 20.0), "still in the group after coming back")
	note(str(_view().get("crew", {}).get("name", "")) == "Lantern Company", "and in the crew")
	print("at back with wood progress ", _wood())
	note(_wood() > 0 and int(root.get_node("Journal").mine.get("case", {}).get("wood", 0)) > 0, "progress and the wood in the case were kept")
	await wait(6.0)
	company.request.rpc_id(1, "leave", "", 0)
	note(await until(func() -> bool: return _view().group.is_empty(), 5.0), "left the group")


func part_later() -> void:
	_view()
	note(await until(func() -> bool: return not _view().is_empty(), 10.0), "people arrived")
	note(_view().group.is_empty() and str(_view().crew.get("name", "")) == "Lantern Company" and _view().crew.members.size() == 2 and int(_view().crew.credits) == 100, "after a restart the crew is there: %s" % _view().crew)
	await _people()
	await shot("people_later")
	await _close()


## With two ships about, the first one may be somebody else's.
func ship() -> Dictionary:
	return _mine() if not _mine().is_empty() else fleet.ship(0)


func use(path: String) -> void:
	super({"Airlock": "Ship_%d/Airlock", "Hatch": "Hull_%d/Hatch"}.get(path, path).replace("%d", str(int(ship().slot))))


## Nothing is ever drawn without a window, so waiting for a picture would never end.
func shot(label: String) -> void:
	if DisplayServer.get_name() != "headless":
		await super(label)


## The first quest without a window: there is no dialogue to read, so the answers go straight to the server.
func part_follow() -> void:
	await _ready_up()
	await until(func() -> bool: return not journal.mine.is_empty(), 5.0)
	await _walk([fleet.origin(ship()) + fleet.Layout.airlock_point(fleet.hull_spec(ship()))])
	use("Airlock")
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 10.0), "left the ship")
	await wait(1.0)
	await _reach("industria", func() -> Vector3: return Vector3(4.8, 0, 98.2), 1.2)
	_talk("quartermaster")
	await wait(1.0)
	journal.request_choice.rpc_id(1, "jn|quartermaster|end|wake_up")
	note(await until(func() -> bool: return journal.mine.done.has("wake_up"), 3.0), "handed in the first quest")
	journal.request_choice.rpc_id(1, "jn|quartermaster|take|honest_work")
	note(await until(func() -> bool: return journal.mine.active.has("honest_work"), 3.0), "took the next one")
