extends SceneTree

## Pictures of structures on a bare stage beside a person of normal height, without a server: quick to look at while
## changing them. Needs a window: only with the turn from tests/turn.sh. Pictures go to tests/results/stage.
## SHOW=generator,mine picks types, FRAMES=8 adds that many pictures one tenth of a second apart.

var cam := Camera3D.new()
var out := "res://tests/results/stage/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_SKY
	air.environment.sky = Sky.new()
	air.environment.sky.sky_material = ProceduralSkyMaterial.new()
	air.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	air.environment.glow_enabled = true
	world.add_child(air)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	floor_mesh.mesh.size = Vector2(400, 400)
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.33, 0.4, 0.25)
	floor_mesh.material_override = grass
	floor_mesh.position.y = -0.3
	world.add_child(floor_mesh)
	cam.fov = 60
	world.add_child(cam)
	cam.make_current()
	var catalog: GDScript = load("res://game/structure_catalog.gd")
	if not OS.get_environment("FIRST").is_empty():
		await _first(world, catalog)
		quit()
		return
	if not OS.get_environment("MANY").is_empty():
		await _street(world, catalog, int(OS.get_environment("MANY")))
		quit()
		return
	var show := OS.get_environment("SHOW").split(",", false)
	if show.is_empty():
		show = PackedStringArray(catalog.WORKS)
	for type in show:
		if type == "signs": # the desks beside the landing pads
			var Art: GDScript = load("res://game/art.gd")
			var words := [["TRADE", Color(1.0, 0.8, 0.4)], ["HOMES", Color(0.5, 0.9, 1.0)], ["LAND OFFICE", Color(0.4, 0.9, 0.5)]]
			for i in 3:
				var desk := Node3D.new()
				desk.position = Vector3((i - 1) * 3.5, -0.3, 0)
				world.add_child(desk)
				Art.place(desk, Art.ESSENTIALS + "Prop_Computer.gltf", Transform3D.IDENTITY)
				load("res://scenes/space/sign_post.gd").add(desk, words[i][0], Vector3(-0.95, 0, 0), words[i][1])
			await _view("signs", Vector3(2.0, 1.6, 6.5), Vector3(0, 1.3, 0), 60)
			sun.light_energy = 0.04
			air.environment.background_energy_multiplier = 0.06
			await _view("signs_night", Vector3(-3.0, 1.6, -5.5), Vector3(0, 1.3, 0), 10)
			sun.light_energy = 1.3
			air.environment.background_energy_multiplier = 1.0
			continue
		var thing: Node3D = load("res://scenes/structures/%s.gd" % ("works_exterior" if catalog.WORKS.has(type) else ("town_exterior" if type == "settlement" else "structure_exterior"))).new()
		thing.setup(900, type, 0, -0.3)
		world.add_child(thing)
		thing.dress(0, "Mara's %s" % str(catalog.spec(type).name))
		if thing.has_method("show_town"):
			thing.show_town({"staff": {"keeper": {"name": "Marta Quill", "look": 0}, "banker": {"name": "Silas Ardmore", "look": 1}, "guard_1": {"name": "Dagny Holt", "look": 0}, "guard_2": {"name": "Bram Castellan", "look": 0}}})
		if thing.has_method("show_sign"):
			thing.show_sign(["", 42])
		var half: Vector2 = catalog.half(type)
		var person := _person(world, Vector3(1.6, -0.3, half.y + 0.7))
		var size := maxf(half.x, half.y)
		for i in 90:
			await process_frame
		await _view(type + "_front", Vector3(size * 0.9, 1.7, half.y + size * 1.7 + 3.0), Vector3(0, 2.2, 0))
		await _view(type + "_side", Vector3(-half.x - size * 1.4 - 3.0, 4.5, size * 0.8), Vector3(0, 1.8, 0))
		await _view(type + "_close", Vector3(-1.8, 1.7, half.y + 2.4), Vector3(0.4, 1.4, 0))
		# The same place at night.
		sun.light_energy = 0.04
		air.environment.background_energy_multiplier = 0.06
		load("res://scenes/structures/structure_exterior.gd").set_dark(1.0)
		await _view(type + "_night", Vector3(size * 0.9, 1.7, half.y + size * 1.0 + 2.0), Vector3(0, 2.2, 0))
		sun.light_energy = 1.3
		air.environment.background_energy_multiplier = 1.0
		load("res://scenes/structures/structure_exterior.gd").set_dark(0.0)
		for i in int(OS.get_environment("FRAMES")):
			await _view("%s_t%d" % [type, i], Vector3(size * 0.6, 2.2, half.y + size + 2.0), Vector3(0, 2.4, 0), 6)
		thing.queue_free()
		person.queue_free()
		await process_frame
	quit()


## FIRST=1: how long the picture stands still when the first and the second building of each type go up.
## FIRST=ahead reads the models in the background before that, as the game does.
func _first(world: Node3D, catalog: GDScript) -> void:
	cam.position = Vector3(0, 6, 34)
	cam.look_at(Vector3(0, 2, 0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 60:
		await process_frame
	var Outside: GDScript = load("res://scenes/structures/structure_exterior.gd")
	var Rooms: GDScript = load("res://scenes/structures/structure_interior.gd")
	if OS.get_environment("FIRST") == "ahead":
		var Ahead: GDScript = load("res://scenes/structures/models_ahead.gd")
		var began := Time.get_ticks_msec()
		var worst := 0
		var turn := 0
		while not Ahead.ready() and Time.get_ticks_msec() - began < 60000:
			var from := Time.get_ticks_usec()
			if Time.get_ticks_msec() - began > turn * 100:
				turn += 1
				var own := Time.get_ticks_usec()
				Ahead.step(Outside.models, Outside.prepare)
				if Time.get_ticks_usec() - own > 30000:
					print("FIRST step %d took %d ms" % [turn, (Time.get_ticks_usec() - own) / 1000.0])
			await process_frame
			worst = maxi(worst, Time.get_ticks_usec() - from)
		print("FIRST models read ahead in %.1f s, longest frame meanwhile %.0f ms, ready %s" % [(Time.get_ticks_msec() - began) / 1000.0, worst / 1000.0, Ahead.ready()])
	for time in 2:
		for i in catalog.ORDER.size():
			var type: String = catalog.ORDER[i]
			var t0 := Time.get_ticks_usec()
			var house: Node3D = Outside.new()
			house.setup(900 + i + time * 10, type, 0, -0.3)
			house.position = Vector3((i % 3 - 1) * 26.0, 0, -floori(i / 3.0) * 26.0 - time * 60.0)
			world.add_child(house)
			house.dress(i % 4, "House %d" % i)
			var t1 := Time.get_ticks_usec()
			var rooms: Node3D = Rooms.new()
			rooms.setup(900 + i + time * 10, type, 0)
			rooms.position = Vector3(i * 60.0, 1000, time * 60.0)
			world.add_child(rooms)
			rooms.visible = false
			var t2 := Time.get_ticks_usec()
			var longest := 0
			for k in 40:
				var from := Time.get_ticks_usec()
				await process_frame
				longest = maxi(longest, Time.get_ticks_usec() - from)
			print("FIRST %s %s: outside %.0f ms, rooms %.0f ms, longest frame after it %.0f ms" % ["first" if time == 0 else "second", type, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, longest / 1000.0])


## MANY=40: that many buildings of all types in rows, the time to put them up and what a frame costs.
func _street(world: Node3D, catalog: GDScript, many: int) -> void:
	cam.position = Vector3(0, 9, 30)
	cam.look_at(Vector3(0, 2, -60))
	cam.far = 600.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for i in 60:
		await process_frame
	_cost("nothing", await _frames())
	var worst := 0
	var all := 0
	for i in many:
		var type: String = catalog.ORDER[i % catalog.ORDER.size()]
		var from := Time.get_ticks_usec()
		var house: Node3D = load("res://scenes/structures/structure_exterior.gd").new()
		house.setup(900 + i, type, 0, -0.3)
		house.position = Vector3((i % 5 - 2) * 30.0, 0, -floori(i / 5.0) * 26.0)
		world.add_child(house)
		house.dress(i % 4, "House %d" % i)
		var took := Time.get_ticks_usec() - from
		all += took
		worst = maxi(worst, took if i >= catalog.ORDER.size() else 0)
		await process_frame
	print("STREET %d buildings, %.1f ms each, at most %.1f ms once a type is known" % [many, all / 1000.0 / many, worst / 1000.0])
	for i in 60:
		await process_frame
	_cost("the street", await _frames())
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "street.png")


func _frames() -> float:
	var from := Time.get_ticks_usec()
	for i in 200:
		await process_frame
	return (Time.get_ticks_usec() - from) / 200000.0


func _cost(what: String, frame: float) -> void:
	print("STREET %s: %.2f ms a frame, %d draw calls, %d objects, %d nodes" % [what, frame, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])


func _person(world: Node3D, at: Vector3) -> Node3D:
	var root_node := Node3D.new()
	world.add_child(root_node)
	root_node.position = at
	var body: Node3D = load("res://assets/scifi_runtime/worlds/people/M_Worker.gltf").instantiate()
	root_node.add_child(body)
	load("res://scenes/places/place.gd").animate(body, ["Idle_Neutral", "Idle"])
	return root_node


func _view(label: String, from: Vector3, to: Vector3, wait := 12) -> void:
	cam.look_at_from_position(from, to)
	for i in wait:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(out + label + ".png"))
	print("SHOT ", label)
