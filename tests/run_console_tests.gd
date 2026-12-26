extends SceneTree

## The admin console without a network: where every place on the tp list puts the player, player buildings,
## and quests that must survive being skipped, stepped back and reset. tests/console.sh plays the rest.

const Catalog = preload("res://game/structure_catalog.gd")
const Water = preload("res://game/water.gd")

# Loaded late: these need the autoloads, which this script comes before.
var Story: GDScript
var failed := 0
var checks := 0
var me: Node3D
var commands: Node
var fleet: Node
var land: Node


func ok(good: bool, text: String) -> void:
	checks += 1
	if not good:
		failed += 1
		print("FAIL ", text)


func run(line: String) -> Dictionary:
	return commands.run(me, line)


func _initialize() -> void:
	await process_frame
	Story = load("res://game/quests/story.gd")
	change_scene_to_file("res://scenes/world/galaxy.tscn")
	for i in 60:
		await physics_frame
	fleet = root.get_node("Fleet")
	land = fleet.structures
	commands = root.get_node("DevConsole").commands
	me = load("res://scenes/player/player.tscn").instantiate()
	me.owner_peer_id = 4
	me.character_id = "alpha"
	me.display_name = "Alpha"
	current_scene.add_child(me)
	me.set_physics_process(false)
	me.set_process(false)
	root.get_node("Journal").set_process(false)
	fleet.create_ship("alpha", "Test ship")
	await physics_frame
	_key()
	_time()
	_homes()
	_places()
	_buildings()
	await _machines()
	_towns()
	_quests()
	print("%s run_console_tests checks=%d failed=%d" % ["OK" if failed == 0 else "FAIL", checks, failed])
	quit(1 if failed else 0)


## The game's own clock is what the console turns, so lamps and people follow as well.
func _time() -> void:
	var Day: GDScript = load("res://scenes/places/day.gd")
	ok(run("time night").ok and Day.is_night(), "time night is night for the game itself")
	ok(run("time").text.contains("00:00"), "time says how late it is")
	ok(run("time noon").ok and Day.hour() == 12.0 and not Day.is_night(), "time noon after night is day")
	ok(run("time 24").ok and Day.hour() == 0.0, "24 is midnight")
	ok(run("time 6:30").ok and Day.hour() == 6.5, "half past six")
	var off := run("time off")
	ok(off.ok and Day.forced < 0.0 and off.text.contains(commands._clock(Day.hour())), "time off gives the clock back and tells the real hour: " + off.text)
	for number in range(1, fleet.Galaxy.SYSTEM_ORDER.size() + 1):
		var text: String = run("systems %d" % number).text
		ok(not text.contains("tp  "), "systems %d only offers worlds that have a name to type" % number)


## Every class with a world of its own can go there and begin again, however far it was.
func _homes() -> void:
	if not ResourceLoader.exists("res://game/class_homes.gd"):
		ok(not run("home").ok, "home says that there are none yet")
		return
	var homes: Dictionary = load("res://game/class_homes.gd").HOMES
	var state: Dictionary = root.get_node("Journal").state_of("alpha")
	for class_id: String in homes:
		if load("res://game/class_homes.gd").home(class_id).is_empty():
			var none := run("home " + class_id)
			ok(not none.ok and not none.text.get_slice("These do:", 1).contains(class_id), "home %s says that it is not there yet: %s" % [class_id, none.text])
			continue
		for again in 2:
			var said := run("home " + class_id)
			ok(said.ok and str(me.class_id) == class_id, "home %s: %s" % [class_id, said.text])
			ok(fleet.Galaxy.site_at(me.global_position) == str(homes[class_id].site), "home %s is on its world" % class_id)
			var qid := str(state.tracked)
			ok(state.active.has(qid) and int(state.active[qid].stage) == 0 and str(Story.QUESTS[qid].get("class", "")) == class_id, "home %s starts its first mission: %s" % [class_id, qid])
			run("quest next")


## The key can be changed like any other.
func _key() -> void:
	var keys: GDScript = load("res://game/keys.gd")
	var console: Node = root.get_node("DevConsole")
	keys.reset()
	keys.take_in()
	var tilde := InputEventKey.new()
	tilde.physical_keycode = KEY_QUOTELEFT
	var other := InputEventKey.new()
	other.physical_keycode = KEY_F6
	ok(keys.name_of("admin_console") == "~", "the keys page shows ~, not %s" % keys.name_of("admin_console"))
	ok(console.is_console_key(tilde) and not console.is_console_key(other), "~ opens the console")
	keys.set_key("admin_console", other)
	ok(console.is_console_key(other) and not console.is_console_key(tilde), "another key can be chosen")
	keys.reset()


## Nobody may end up in a wall, in a rock or in the air.
func _places() -> void:
	me.global_position = Vector3(0, 900, 0) # out of the way
	var space := me.get_world_3d().direct_space_state
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = CapsuleShape3D.new()
	room.shape.radius = 0.35
	room.shape.height = 1.7
	room.collision_mask = 1
	room.exclude = [me.get_rid()]
	for id: String in commands._names("place"):
		var at: Vector3 = commands._where_is(id)
		if not at.is_finite() or id == "alpha":
			continue
		var to: Vector3 = commands._beside(me, at)
		if Water.depth(self, to) > 0.0:
			continue
		room.transform.origin = to + Vector3.UP * 0.97
		var inside := []
		for hit: Dictionary in space.intersect_shape(room, 4):
			inside.append(str(hit.collider.get_path()).right(60))
		ok(inside.is_empty(), "tp %s ends inside %s" % [id, inside])
		var under := PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.5, to + Vector3.DOWN * 1.0, 1, [me.get_rid()])
		ok(not space.intersect_ray(under).is_empty(), "tp %s ends in the air: %s for %s" % [id, to, at])


func _buildings() -> void:
	var index: int = land.raise("alpha", "Alpha", "workshop", land.find_spot("workshop", fleet.world.pad_position("cinder", 0)), 0)
	ok(index >= 0, "a workshop stands")
	var rooms: Node3D = land.inside_of(index)
	var station: Node = rooms.stations[0]
	var recipes: Node = root.get_node("RecipeRegistry")
	var recipe: Dictionary = recipes.recipes_for_station(str(station.station_type))[0]
	for i in 3:
		station.queue.append({"job_id": "t%d" % i, "recipe_id": str(recipe.id), "character_id": "alpha", "request_id": "r%d" % i, "status": "queued", "duration_sec": 600.0, "queued_unix": 1.0, "started_unix": 0.0, "completes_unix": 0.0, "output_created": false})
	root.get_node("Production")._start_head_if_idle(station, root.get_node("Production").now())
	var said := run("building finish %d" % index)
	ok(said.ok and station.queue.is_empty(), "three waiting jobs are finished: %s, %d left" % [said.text, station.queue.size()])
	ok(station.output_inventory.count_def(str(recipe.outputs[0].def_id)) >= 3 * int(recipe.outputs[0].qty), "and what they made is there")
	for row: Array in Catalog.SAMPLES["workshop"]:
		root.get_node("Construction").furnish("alpha", row[0], land.origin(index) + row[1], row[2], row[3])
	said = run("building clear %d" % index)
	ok(not said.ok and land.structures.has(index), "a furnished one is not cleared by accident: %s" % said.text)
	said = run("building clear %d all" % index)
	ok(said.ok and not land.structures.has(index), "unless all is said: %s" % said.text)
	ok(get_nodes_in_group("building").is_empty(), "nothing of it stays behind")
	var other: int = land.raise("bravo", "Bravo", "cabin", land.find_spot("cabin", fleet.world.pad_position("cinder", 0)), 0)
	ok(not run("building clear %d all" % other).ok and land.structures.has(other), "nobody clears the building of somebody else")


## A factory works through its order when time is moved on. Only where the game has machines outdoors.
func _machines() -> void:
	if land.get("works") == null:
		return
	var made := {}
	var near: Vector3 = fleet.world.pad_position("cinder", 0)
	for type: String in ["generator", "factory"]:
		made[type] = land.raise("alpha", "Alpha", type, land.find_spot(type, near), 0)
		ok(made[type] >= 0, "a %s stands" % type)
		await physics_frame
		await physics_frame
		near = land.at(land.structures[made[type]]) # they share power only within 60 m
	print("SAYS the factory is %.0f m from its generator" % land.at(land.structures[made.factory]).distance_to(land.at(land.structures[made.generator])))
	for material: String in ["crude_oil", "iron_ore", "water"]:
		var there := run("prospect " + material)
		print("SAYS ", there.text)
		ok(there.ok, "prospect finds room over %s: %s" % [material, there.text])
	ok(run("prospect rank 3").ok and not run("prospect rank 11").ok and not run("prospect nonsense").ok, "prospect rank and wrong words")
	var work: Dictionary = land.structures[made.factory].work
	work.recipe = "bench_iron_plate"
	work.left = 20
	work.inputs = {"iron_ingot": 30, "water": 40}
	var said := run("building finish %d" % made.factory)
	ok(said.ok and int(work.store.get("iron_plate", 0)) == 15 and int(work.left) == 5, "a factory works through what it has: %s, %s" % [said.text, work])
	for type: String in made:
		run("building clear %d all" % made[type])
	ok(not land.structures.has(made.factory), "and is cleared with everything in it")


## A settlement with everybody hired, whose days can pass. Only where the game has them.
func _towns() -> void:
	if land.get("towns") == null:
		return
	ok(run("tp cinder").ok and run("settlement").ok, "settlement lists them")
	var said := run("settlement new Hope Falls")
	var own: Array = land.towns.all().filter(func(index: int) -> bool: return str(land.structures[index].owner) == "alpha")
	ok(said.ok and own.size() == 1, "settlement new founds one: " + said.text)
	if own.is_empty():
		return
	var town: Dictionary = land.structures[own[0]].town
	ok(str(land.structures[own[0]].name) == "Hope Falls" and town.staff.size() == land.towns.Towns.STAFF.size(), "with its name and everybody at work")
	ok(not run("settlement new Second").ok, "nobody founds two")
	var wages: int = land.towns.Towns.wages(town)
	var before := int(town.money)
	ok(run("settlement days 3").ok and int(town.money) == before - 3 * wages, "three days cost three days of pay: %d, %d" % [before, town.money])
	ok(run("settlement days 30").ok and town.staff.is_empty(), "they leave when the chest is empty")
	ok(run("settlement staff").ok and town.staff.size() == land.towns.Towns.STAFF.size(), "and can be hired again")
	ok(run("tp industria").ok and run("settlement go").ok and fleet.Galaxy.site_at(me.global_position) == "cinder", "settlement go returns there")
	ok(run("building clear %d all" % own[0]).ok and not land.structures.has(own[0]), "and it can be given up")


## Every quest can be left half way, set to any step, reset and played again.
func _quests() -> void:
	var journal: Node = root.get_node("Journal")
	var state: Dictionary = journal.state_of("alpha")
	for qid: String in Story.QUESTS:
		var def: Dictionary = Story.QUESTS[qid]
		var size: int = def.stages.size()
		for step in range(1, size + 1):
			ok(run("quest step %s %d" % [qid, step]).ok and state.active.has(qid) and int(state.active[qid].stage) == step - 1, "quest step %s %d" % [qid, step])
			ok((state.active.get(qid, {"have": []}).have as Array).size() == (def.stages[step - 1].do as Array).size(), "%s keeps count of step %d" % [qid, step])
		ok(run("quest reset " + qid).ok and not state.active.has(qid) and not state.done.has(qid), "quest reset " + qid)
		run("quest start " + qid)
		for i in size:
			if state.active.has(qid) and not journal.ready_to_finish(state, qid):
				run("quest next " + qid)
		if not state.done.has(qid):
			run("quest finish %s%s" % [qid, " " + str(def.options[0].id) if def.has("options") else ""])
		ok(state.done.has(qid), "%s can be finished after a reset" % qid)
