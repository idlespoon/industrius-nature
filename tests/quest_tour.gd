extends "res://tests/space_tour.gd"

## Plays the start of the story as a real client and takes pictures. Use SCRIPT=quest_tour tests/tour.sh <port> <name> start,journal,board.

var journal: Node


func _ready_up() -> void:
	journal = root.get_node("Journal")


## Out of the airlock and over to Mara on foot, then through the first quest.
func part_start() -> void:
	_ready_up()
	note(await until(func() -> bool: return not journal.mine.is_empty(), 5.0), "the journal reached the client")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.5)
	look(PI)
	await shot("aboard")
	var origin: Vector3 = fleet.origin(ship())
	var door: Vector3 = fleet.Layout.airlock_point(fleet.hull_spec(ship()))
	await _walk([origin + door])
	use("Airlock")
	note(await until(func() -> bool: return me.global_position.y < 1000.0, 4.0), "left the ship")
	await wait(1.0)
	look(PI)
	await wait(0.4)
	await shot("valley_marker")
	await _walk([Vector3(0, 0, 56), Vector3(0, 0, 74), Vector3(2, 0, 88), Vector3(2, 0, 97.6), Vector3(4.8, 0, 98.2)])
	look(PI)
	await wait(0.4)
	await shot("near_mara")
	_talk("quartermaster")
	var panel: Node = me.get("_dialogue")
	note(await until(func() -> bool: return panel.visible, 3.0), "Mara answers")
	await wait(0.4)
	await shot("mara")
	await press("Finish: ")
	note(await until(func() -> bool: return journal.mine.done.has("wake_up"), 3.0), "the first quest can be handed in")
	await wait(0.8)
	await shot("mara_done")
	await press("Back")
	await wait(0.4)
	await press("Job: ")
	await wait(0.4)
	await shot("mara_offer")
	await press("I will do it")
	note(await until(func() -> bool: return journal.mine.active.has("honest_work"), 3.0), "the next quest was taken")
	panel.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await wait(0.6)
	await shot("after_mara")


func part_journal() -> void:
	_ready_up()
	var pages: GDScript = load("res://scenes/quests/journal_pages.gd")
	for page in ["Quests", "Codex", "Standing", "Fabrication"]:
		pages.page = page
		me._open_systems("quests")
		await wait(0.3)
		await shot("journal_" + page.to_lower())
	me._systems.close_panel()


func part_board() -> void:
	_ready_up()
	await _walk([Vector3(2, 0, 97.6), Vector3(2, 0, 88), Vector3(5.6, 0, 88.8)])
	use("ind_board")
	await wait(0.6)
	await shot("board")
	me._dialogue.close()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	journal.request_scan.rpc_id(1)
	await wait(0.5)
	await shot("scan")


func _talk(id: String) -> void:
	for npc in get_nodes_in_group("town_npc"):
		if npc.npc_id == id:
			npc.request_interact.rpc_id(1)


func press(words: String) -> void:
	for choice: Dictionary in me._dialogue._payload.get("choices", []):
		if str(choice.label).begins_with(words):
			me._dialogue._on_choice(str(choice.id))
			await wait(0.4)
			return
	note(false, "a button that starts with '%s'" % words)
