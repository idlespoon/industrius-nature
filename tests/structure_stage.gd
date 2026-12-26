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
		thing.setup(900, type, 0, 0.0)
		world.add_child(thing)
		thing.dress(0, "Stage")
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
		await _view(type + "_night", Vector3(size * 0.9, 1.7, half.y + size * 1.0 + 2.0), Vector3(0, 2.2, 0))
		sun.light_energy = 1.3
		air.environment.background_energy_multiplier = 1.0
		for i in int(OS.get_environment("FRAMES")):
			await _view("%s_t%d" % [type, i], Vector3(size * 0.6, 2.2, half.y + size + 2.0), Vector3(0, 2.4, 0), 6)
		thing.queue_free()
		person.queue_free()
		await process_frame
	quit()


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
