extends "res://scenes/structures/structure_exterior.gd"

## The outside of a machine that works by itself: generator, well, mine or factory. It has no rooms.
## A label says what it is doing to whoever walks up. While it runs it moves, smokes and can be heard.

const Fx = preload("res://scenes/combat/combat_fx.gd")
const Extractors = preload("res://scenes/structures/extractor_art.gd") # the pump jack, gas extractor and refinery
const TINT := {"pumpjack": Color(0.8, 0.5, 1.0), "gas_tap": Color(0.6, 1.0, 0.6), "refinery": Color(1.0, 0.6, 0.35), "generator": Color(1.0, 0.72, 0.25), "well": Color(0.35, 0.75, 1.0), "mine": Color(1.0, 0.5, 0.25), "factory": Color(0.5, 1.0, 0.7)}
const SOUND := "res://assets/scifi_runtime/works/" # not in the repository: without them a machine is silent
const VOICE := {"generator": ["gen", -7.0], "well": ["well", -15.0], "mine": ["mine", -8.0], "factory": ["factory", -12.0], "pumpjack": ["well", -11.0], "gas_tap": ["gen", -17.0], "refinery": ["factory", -10.0]}
const ORE_LOOK := {"iron_ore": Color(0.45, 0.3, 0.24), "copper_ore": Color(0.62, 0.38, 0.2), "cobalt_ore": Color(0.2, 0.33, 0.62), "lunite_ore": Color(0.72, 0.74, 0.8), "cryo_crystal": Color(0.5, 0.85, 0.95), "lumen_resin": Color(0.7, 0.4, 0.85), "scrap_metal": Color(0.42, 0.42, 0.44), "titanium_ore": Color(0.55, 0.58, 0.56), "silica": Color(0.82, 0.74, 0.52)}
const FRAME := Color(0.72, 0.5, 0.16) # working yellow
const IRON := Color(0.42, 0.44, 0.47)
const DARK := Color(0.2, 0.21, 0.23)
const SEEN := 85.0 # metres from which anything moves
const PRESS_SEC := 2.6

var running := false
var _label: Label3D
var _voice: AudioStreamPlayer3D
var _time := 0.0 # of its own work: stands still when the machine does
var _speed := 0.0
var _parts := {}


func setup(structure_index: int, structure_type: String, slot: int, ground: float, stairs := 0.0) -> void:
	index = structure_index
	type = structure_type
	name = "Out_%d" % index
	steps = stairs
	var half := Catalog.half(type)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_solid(body, Vector3(0, -DEPTH * 0.5, 0), Vector3(half.x * 2.0, DEPTH, half.y * 2.0))
	var core: Vector3 = Catalog.spec(type).core
	_solid(body, Vector3(0, core.y * 0.5, -0.4), core)
	if steps > 0.0:
		_add_stairs(body)
	add_child(Console.make("Door", slot, "works_panel", "Look at the %s" % str(Catalog.spec(type).name).to_lower(), Vector3(2.2, 2.6, 0.8), Vector3(0, clampf(ground, -1.6, 0.0) + 1.4, half.y - 0.5)))
	get_node("Door").max_range = 4.0
	set_process(DisplayServer.get_name() != "headless")


## The sign says what it does, so the name is only in the prompt.
func dress(paint: int, _title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _art == null:
		_art = make_art(self, type)
		for part in ["Turns", "Beam", "Rod", "Pitman", "Drill", "Belt", "Press", "Smoke", "Dust", "Spout", "Fire"]:
			_parts[part] = _art.find_child(part, true, false)
		_parts.fans = _art.find_children("*", "AnimationPlayer", true, false)
		for fan: AnimationPlayer in _parts.fans:
			for id in fan.get_animation_list():
				fan.get_animation(id).loop_mode = Animation.LOOP_LINEAR
			if not fan.get_animation_list().is_empty():
				fan.play(fan.get_animation_list()[0])
			fan.speed_scale = 0.0
		if type == "mine" and is_inside_tree():
			_colour_ore(str(Fleet.structures.works.ground("mine", global_position).ore) if Fleet.structures != null else "iron_ore")
		show_stairs(self, type, steps)
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.pixel_size = 0.0045
		_label.font_size = 40
		_label.outline_size = 22 # dark enough before yellow steel
		_label.outline_modulate = Color(0.03, 0.05, 0.07, 0.95)
		_label.modulate = TINT[type].lightened(0.7)
		_label.position = Vector3(0, 2.75, Catalog.half(type).y - 0.4)
		_label.visibility_range_end = 22.0
		add_child(_label)
		_voice = AudioStreamPlayer3D.new()
		var path: String = SOUND + str(VOICE[type][0]) + ".ogg"
		if ResourceLoader.exists(path):
			_voice.stream = (load(path) as AudioStream).duplicate()
			_voice.stream.loop = true
		_voice.unit_size = 5.0
		_voice.max_distance = 60.0
		_voice.volume_db = -60.0
		_voice.position = Vector3(0, 1.6, 0)
		add_child(_voice)
		_time = fmod(index * 1.7, 20.0) # two beside each other do not move as one
		show_sign(Fleet.structures.works.seen.get(index, ["", 0]) if Fleet.structures != null else ["", 0])
	if finish != paint:
		finish = paint
		load("res://game/furniture_models.gd").paint(_art, finish)


## now: why it stands still, or "", and how much is in it.
func show_sign(now: Array) -> void:
	running = str(now[0]).is_empty() or str(now[0]) == "Low power"
	set_meta("slow", str(now[0]) == "Low power")
	if _label == null:
		return
	var held := "%d minutes of fuel" % int(now[1]) if type == "generator" else "%d ready" % int(now[1])
	_label.text = "%s\n%s\n%s" % [Catalog.spec(type).name, str(now[0]) if not str(now[0]).is_empty() else "Running", held]


func _process(delta: float) -> void:
	if _art == null:
		return
	var eye := Art.eye(self)
	var near := eye != null and is_visible_in_tree() and eye.global_position.distance_to(global_position) < SEEN
	# It runs up and down instead of switching.
	_speed = move_toward(_speed, (0.55 if get_meta("slow", false) else 1.0) if running and near else 0.0, delta * 0.6)
	for id in ["Smoke", "Dust", "Spout"]:
		if _parts[id] != null:
			_parts[id].emitting = _speed > 0.3
	for fan: AnimationPlayer in _parts.fans:
		fan.speed_scale = _speed * 1.6
	if _voice.stream != null:
		if _speed > 0.01 and not _voice.playing:
			_voice.play(fmod(index * 2.3, 8.0))
		elif _speed <= 0.01 and _voice.playing:
			_voice.stop()
		_voice.volume_db = float(VOICE[type][1]) + linear_to_db(maxf(_speed, 0.001))
		_voice.pitch_scale = lerpf(0.6, 1.0, _speed)
	if _speed <= 0.0:
		if type in Extractors.TYPES and _time > 0.0:
			Extractors.pose(_art, type, _time, 0.0)
		return
	var before := _time
	_time += delta * _speed
	match type:
		"pumpjack", "gas_tap", "refinery":
			Extractors.pose(_art, type, _time, _speed)
		"generator":
			(_parts.Turns as Node3D).rotation.z = -_time * 5.0
			(_parts.Fire as OmniLight3D).light_energy = _speed * (1.1 + 0.25 * sin(_time * 13.0) + 0.2 * sin(_time * 7.3))
		"well":
			_pump(_time * 1.5)
		"mine":
			var drill := _parts.Drill as Node3D
			drill.rotation.y = _time * 5.0
			drill.position.y = -0.45 + 0.45 * cos(_time * 0.5)
			_belt(0.55)
		"factory":
			var beat := fmod(_time, PRESS_SEC) / PRESS_SEC
			# Down hard, a moment of rest, up slowly; the belt moves on while the head is up.
			var down := smoothstep(0.0, 0.08, beat) - smoothstep(0.22, 0.6, beat)
			(_parts.Press as Node3D).position.y = 2.05 - 0.78 * down
			_belt(0.0, (floorf(_time / PRESS_SEC) + smoothstep(0.5, 0.95, beat)) * 1.5)
			if fmod(before, PRESS_SEC) / PRESS_SEC < 0.08 and beat >= 0.08 and eye.global_position.distance_to(global_position) < 40.0:
				Fx.sound("impactMetal_00%d" % (int(_time) % 5), (_parts.Press as Node3D).global_position, -13.0, 40.0)


## Crank, connecting rods and beam belong together, as on a real pumpjack: the beam follows the crank pin.
func _pump(angle: float) -> void:
	pose_pump(_parts.Turns, _parts.Pitman, _parts.Beam, _parts.Rod, angle)


const PIVOT := Vector3(-0.9, 2.75, -0.35) # of the beam
const CRANK := Vector3(-0.9, 1.0, -1.75)
const THROW := 0.42
const TAIL := 1.4 # from the pivot back to the connecting rods
const HEAD := 1.55 # and forward to the horse head


static func pose_pump(crank: Node3D, pitman: Node3D, beam: Node3D, rod: Node3D, angle: float) -> void:
	crank.rotation.x = angle
	var pin := CRANK + Vector3(0, cos(angle), sin(angle)) * THROW
	var long := PIVOT.y - CRANK.y
	var tilt := asin(clampf((pin.y + long - PIVOT.y) / TAIL, -0.6, 0.6)) # tail up when the pin is up
	beam.rotation.x = tilt
	var tail := PIVOT + Vector3(0, sin(tilt), -cos(tilt)) * TAIL
	pitman.position = (pin + tail) * 0.5
	pitman.rotation.x = atan2(tail.z - pin.z, tail.y - pin.y)
	rod.position.y = -sin(tilt) * HEAD


## Lumps or crates along a belt, at a speed, or at a given way along it.
func _belt(speed: float, way := -1.0) -> void:
	var belt := _parts.Belt as Node3D
	if belt == null:
		return
	var long: float = belt.get_meta("long")
	var count := belt.get_child_count()
	for i in count:
		var along := fposmod((_time * speed if way < 0.0 else way) + i * long / count, long)
		var thing := belt.get_child(i) as Node3D
		thing.position.x = along - long * 0.5
		if belt.has_meta("change"): # raw on one side of the press, finished on the other
			var done := along > float(belt.get_meta("change"))
			thing.get_child(0).visible = not done
			thing.get_child(1).visible = done
		# Out of sight at both ends, where it would jump.
		thing.scale = Vector3.ONE * maxf(0.01, minf(smoothstep(0.0, 0.25, along), 1.0 - smoothstep(long - 0.25, long, along)))


func _colour_ore(ore: String) -> void:
	var belt := _parts.Belt as Node3D
	for lump: Node in _art.find_children("Lump*", "MeshInstance3D", true, false):
		(lump as MeshInstance3D).set_surface_override_material(0, stained(ORE_LOOK.get(ore.get_slice("~", 0), ORE_LOOK.iron_ore), 0.0, 0.95))
	belt.set_meta("ore", ore)


## The look alone, also used by the preview in build mode.
static func make_art(parent: Node3D, what: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Art"
	parent.add_child(root)
	var half := Catalog.half(what)
	var glow: Color = TINT[what]
	# A concrete base that reaches down a slope, with a steel deck.
	_part(root, Vector3(0, -DEPTH * 0.5 - 0.01, 0), Vector3(half.x * 2.0, DEPTH - 0.02, half.y * 2.0), Color(0.5, 0.49, 0.46), 0.0)
	var cells := Vector2i(ceili((half.x * 2.0 - 0.7) / 4.0), ceili((half.y * 2.0 - 0.7) / 4.0))
	var size := Vector2((half.x * 2.0 - 0.7) / cells.x, (half.y * 2.0 - 0.7) / cells.y)
	for x in cells.x:
		for z in cells.y:
			_kit(root, "Platform_Metal", Vector3((x + 0.5 - cells.x * 0.5) * size.x, 0.09, (z + 0.5 - cells.y * 0.5) * size.y), Vector3.ZERO, Vector3(size.x / 4.0, 0.5, size.y / 4.0))
	# The controls, at the front of every machine.
	_kit(root, "Prop_Computer", Vector3(0, 0.08, half.y - 0.75), Vector3.ZERO, Vector3.ONE * 0.95)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_part(root, Vector3(x * (half.x - 0.3), 0.55, z * (half.y - 0.3)), Vector3(0.14, 1.1, 0.14), FRAME)
			_lamp(root, Vector3(x * (half.x - 0.3), 1.15, z * (half.y - 0.3)), Vector3(0.18, 0.1, 0.18), glow)
	match what:
		"pumpjack", "gas_tap", "refinery":
			Extractors.make(root, what, glow)
		"generator":
			_generator(root, glow)
		"well":
			_well(root, glow)
		"mine":
			_mine(root, half, glow)
		"factory":
			_factory(root, half, glow)
	return root


static func _generator(root: Node3D, glow: Color) -> void:
	# The engine lies across, with a flywheel at the left end and the alternator at the right.
	_part(root, Vector3(0, 0.3, -0.4), Vector3(3.0, 0.42, 1.7), DARK)
	_part(root, Vector3(-0.35, 1.0, -0.4), Vector3(1.7, 1.0, 1.25), Color(0.62, 0.42, 0.14))
	for i in 4:
		var x := -0.95 + i * 0.4
		_tube(root, Vector3(x, 1.5, -0.4), Vector3(x, 1.86, -0.4), 0.17, IRON)
		_tube(root, Vector3(x, 1.86, -0.4), Vector3(x, 1.94, -0.4), 0.2, DARK)
		_tube(root, Vector3(x, 1.6, -0.55), Vector3(x, 1.75, -1.15), 0.06, Color(0.5, 0.36, 0.26))
		# Glowing doors of the fire chamber.
		_part(root, Vector3(x, 0.92, 0.235), Vector3(0.3, 0.5, 0.03), DARK)
		_lamp(root, Vector3(x, 0.92, 0.255), Vector3(0.2, 0.05, 0.02), Color(1.0, 0.42, 0.1), 3.0)
		_lamp(root, Vector3(x, 0.8, 0.255), Vector3(0.2, 0.05, 0.02), Color(1.0, 0.42, 0.1), 3.0)
	_tube(root, Vector3(-1.15, 1.75, -1.15), Vector3(0.75, 1.75, -1.15), 0.12, Color(0.5, 0.36, 0.26))
	_tube(root, Vector3(0.75, 1.75, -1.15), Vector3(0.75, 3.7, -1.15), 0.14, Color(0.36, 0.3, 0.27))
	_tube(root, Vector3(0.75, 3.62, -1.15), Vector3(0.75, 3.95, -1.15), 0.2, DARK)
	_tube(root, Vector3(0.5, 1.05, -0.4), Vector3(1.5, 1.05, -0.4), 0.58, IRON)
	for i in 5:
		_tube(root, Vector3(0.62 + i * 0.19, 1.05, -0.4), Vector3(0.68 + i * 0.19, 1.05, -0.4), 0.63, DARK)
	_lamp(root, Vector3(1.0, 1.67, -0.4), Vector3(0.7, 0.03, 0.12), glow)
	var hub := Node3D.new() # turned so that its own z axis is the shaft
	hub.position = Vector3(-1.45, 1.0, -0.4)
	hub.rotation.y = PI * 0.5
	root.add_child(hub)
	var wheel := Node3D.new()
	wheel.name = "Turns"
	hub.add_child(wheel)
	var rim := MeshInstance3D.new()
	rim.mesh = TorusMesh.new()
	rim.mesh.inner_radius = 0.6
	rim.mesh.outer_radius = 0.8
	rim.mesh.rings = 32
	rim.mesh.ring_segments = 8
	rim.rotation.x = PI * 0.5
	rim.set_surface_override_material(0, worn(FRAME))
	wheel.add_child(rim)
	for i in 5:
		var spoke := _part(wheel, Vector3.ZERO, Vector3(0.1, 0.66, 0.08), IRON)
		spoke.transform = Transform3D(Basis(Vector3.BACK, i * TAU / 5.0), Vector3.ZERO) * Transform3D(Basis(), Vector3(0, 0.33, 0))
	_tube(wheel, Vector3(0, 0, -0.12), Vector3(0, 0, 0.12), 0.14, DARK)
	# Radiator with a big fan behind, fuel and cables around.
	_kit(root, "Prop_Fan_Small", Vector3(0.0, 1.35, -1.75), Vector3(-90, 0, 0), Vector3.ONE * 0.85)
	_part(root, Vector3(0, 0.45, -1.72), Vector3(1.4, 0.8, 0.3), DARK)
	for at: Vector3 in [Vector3(2.25, 0.08, -1.9), Vector3(2.4, 0.08, -1.15), Vector3(1.75, 0.08, -2.35)]:
		_kit(root, "Prop_Barrel_Large", at, Vector3(0, at.x * 70.0, 0))
	_logs(root, Vector3(-2.2, 0.08, 1.5))
	_tube(root, Vector3(1.5, 0.75, -0.4), Vector3(2.35, 0.75, -0.4), 0.07, DARK)
	_part(root, Vector3(2.45, 0.8, -0.4), Vector3(0.5, 1.45, 0.9), Color(0.33, 0.37, 0.4))
	_kit(root, "Prop_Vent_Small", Vector3(2.71, 1.0, -0.4), Vector3(0, 0, -90), Vector3(0.7, 1, 1.1))
	var fire := OmniLight3D.new()
	fire.name = "Fire"
	fire.position = Vector3(-0.35, 0.9, 0.9)
	fire.light_color = Color(1.0, 0.5, 0.18)
	fire.light_energy = 0.0
	fire.omni_range = 4.5
	fire.distance_fade_enabled = true
	fire.distance_fade_begin = 35.0
	root.add_child(fire)
	_puffs(root, "Smoke", Vector3(0.75, 4.0, -1.15), Color(0.16, 0.15, 0.15, 0.4), 22, 3.4, 1.5)


static func _logs(root: Node3D, at: Vector3) -> void:
	for spot: Vector2 in [Vector2(-0.36, 0.16), Vector2(0, 0.16), Vector2(0.36, 0.16), Vector2(-0.18, 0.46), Vector2(0.18, 0.46), Vector2(0, 0.76)]:
		_tube(root, at + Vector3(spot.x, spot.y, -0.65), at + Vector3(spot.x, spot.y, 0.65), 0.165, Color(0.33, 0.22, 0.13), 0.0)
		_tube(root, at + Vector3(spot.x, spot.y, -0.66), at + Vector3(spot.x, spot.y, 0.66), 0.13, Color(0.66, 0.49, 0.3), 0.0)


static func _well(root: Node3D, glow: Color) -> void:
	var x := PIVOT.x
	# Two trestles carry the beam.
	for side: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_bar(root, Vector3(x + side * 0.5, 0.1, PIVOT.z + z * 0.75), Vector3(x + side * 0.2, PIVOT.y - 0.05, PIVOT.z), 0.13, FRAME)
		_bar(root, Vector3(x + side * 0.4, 1.0, PIVOT.z - 0.5), Vector3(x + side * 0.4, 1.0, PIVOT.z + 0.5), 0.09, FRAME)
	_tube(root, PIVOT - Vector3(0.34, 0, 0), PIVOT + Vector3(0.34, 0, 0), 0.1, DARK)
	var beam := Node3D.new()
	beam.name = "Beam"
	beam.position = PIVOT
	root.add_child(beam)
	_part(beam, Vector3(0, 0.05, 0.05), Vector3(0.24, 0.3, 3.0), FRAME)
	_part(beam, Vector3(0, 0.22, 0.05), Vector3(0.32, 0.04, 3.0), FRAME)
	_part(beam, Vector3(0, -0.12, 0.05), Vector3(0.32, 0.04, 3.0), FRAME)
	# The horse head: an arc around the pivot, so that the rod hangs straight.
	for i in 5:
		var turn := deg_to_rad(-26.0 + i * 13.0)
		_part(beam, Vector3(0, -sin(turn) * HEAD, cos(turn) * HEAD - 0.12), Vector3(0.28, 0.4, 0.3), FRAME).rotation.x = turn
	var crank := Node3D.new()
	crank.name = "Turns"
	crank.position = CRANK
	root.add_child(crank)
	var pitman := Node3D.new()
	pitman.name = "Pitman"
	root.add_child(pitman)
	for side: float in [-1.0, 1.0]:
		_part(crank, Vector3(side * 0.36, 0.1, 0), Vector3(0.09, 0.85, 0.24), IRON)
		var weight := _part(crank, Vector3(side * 0.36, -0.42, 0), Vector3(0.18, 0.42, 0.7), DARK)
		weight.name = "Weight"
		_part(pitman, Vector3(side * 0.47, 0, 0), Vector3(0.07, PIVOT.y - CRANK.y, 0.1), IRON)
	_tube(crank, Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), 0.09, DARK)
	_part(root, Vector3(x, 0.55, CRANK.z), Vector3(0.52, 0.95, 0.95), Color(0.33, 0.37, 0.4)) # gearbox
	_part(root, Vector3(x, 0.4, CRANK.z - 0.75), Vector3(0.5, 0.55, 0.5), DARK)
	# Rod, well head and the pipe to the tank.
	var rod := Node3D.new()
	rod.name = "Rod"
	root.add_child(rod)
	var mouth := Vector3(x, 0.0, PIVOT.z + HEAD + 0.02)
	_tube(rod, mouth + Vector3(0, 0.9, 0), mouth + Vector3(0, 2.6, 0), 0.03, Color(0.75, 0.77, 0.8))
	_part(rod, mouth + Vector3(0, 1.75, 0), Vector3(0.3, 0.07, 0.09), DARK)
	_tube(root, mouth, mouth + Vector3(0, 0.75, 0), 0.17, IRON)
	_tube(root, mouth + Vector3(0, 0.3, 0), mouth + Vector3(0, 0.38, 0), 0.27, DARK)
	_tube(root, mouth + Vector3(0, 0.75, 0), mouth + Vector3(0, 1.0, 0), 0.1, FRAME)
	_tube(root, mouth + Vector3(0, 0.6, 0), Vector3(1.4, 0.6, mouth.z), 0.08, Color(0.3, 0.45, 0.55))
	_tube(root, Vector3(1.4, 0.6, mouth.z), Vector3(1.4, 0.6, 0.2), 0.08, Color(0.3, 0.45, 0.55))
	# The tank, with hoops, a gauge that glows and a ladder.
	var tank := Vector3(1.4, 0.1, -0.95)
	_tube(root, tank, tank + Vector3(0, 2.7, 0), 1.12, Color(0.47, 0.55, 0.6))
	for i in 4:
		_tube(root, tank + Vector3(0, 0.12 + i * 0.8, 0), tank + Vector3(0, 0.22 + i * 0.8, 0), 1.16, DARK)
	var lid := MeshInstance3D.new()
	lid.mesh = CylinderMesh.new()
	lid.mesh.top_radius = 0.2
	lid.mesh.bottom_radius = 1.16
	lid.mesh.height = 0.35
	lid.set_surface_override_material(0, worn(Color(0.47, 0.55, 0.6)))
	lid.position = tank + Vector3(0, 2.87, 0)
	root.add_child(lid)
	_part(root, tank + Vector3(-0.35, 1.35, 1.1), Vector3(0.2, 1.7, 0.1), DARK)
	_lamp(root, tank + Vector3(-0.35, 1.2, 1.155), Vector3(0.09, 1.3, 0.02), glow, 1.6)
	for i in 9:
		_part(root, tank + Vector3(0.45, 0.25 + i * 0.29, 1.12), Vector3(0.4, 0.035, 0.035), IRON)
	for side: float in [0.25, 0.65]:
		_part(root, tank + Vector3(side, 1.4, 1.12), Vector3(0.04, 2.75, 0.04), IRON)
	# An overflow that runs into a trough shows that water is coming.
	var trough := Vector3(1.75, 0.1, 1.55)
	for wall: Array in [[Vector3(0, 0.2, 0.4), Vector3(1.5, 0.4, 0.06)], [Vector3(0, 0.2, -0.4), Vector3(1.5, 0.4, 0.06)], [Vector3(0.75, 0.2, 0), Vector3(0.06, 0.4, 0.86)], [Vector3(-0.75, 0.2, 0), Vector3(0.06, 0.4, 0.86)]]:
		_part(root, trough + wall[0], wall[1], IRON)
	var water := MeshInstance3D.new()
	water.mesh = BoxMesh.new()
	water.mesh.size = Vector3(1.44, 0.28, 0.74)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.1, 0.27, 0.33)
	wet.roughness = 0.04
	wet.metallic_specular = 0.8
	water.set_surface_override_material(0, wet)
	water.set_meta("keep", true)
	water.position = trough + Vector3(0, 0.15, 0)
	root.add_child(water)
	_tube(root, Vector3(1.75, 0.95, 0.05), Vector3(1.75, 0.95, 1.4), 0.07, Color(0.3, 0.45, 0.55))
	_tube(root, Vector3(1.75, 0.98, 1.4), Vector3(1.75, 0.8, 1.4), 0.075, DARK)
	var spout := _puffs(root, "Spout", Vector3(1.75, 0.8, 1.4), Color(0.75, 0.88, 0.95, 0.55), 40, 0.32, 0.055)
	spout.direction = Vector3.DOWN
	spout.spread = 3.0
	spout.initial_velocity_min = 0.6
	spout.initial_velocity_max = 0.8
	spout.gravity = Vector3(0, -9.8, 0)
	spout.scale_amount_curve = null
	pose_pump(crank, pitman, beam, rod, 0.7)


static func _mine(root: Node3D, half: Vector2, glow: Color) -> void:
	var middle := Vector3(0, 0.1, -0.4)
	# Four lattice legs that lean together, tied by cross bars.
	var foot := 1.45
	var top := 0.75
	var tall := 5.6
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		_bar(root, middle + Vector3(a.x * foot, 0, a.y * foot), middle + Vector3(a.x * top, tall, a.y * top), 0.2, FRAME)
		_part(root, middle + Vector3(a.x * foot, 0.06, a.y * foot), Vector3(0.5, 0.14, 0.5), DARK)
		for level in 4:
			if i == 2 and level == 0:
				continue # the front stays open
			var low := level / 4.0
			var high := (level + 1) / 4.0
			var la := lerpf(foot, top, low)
			var lb := lerpf(foot, top, high)
			_bar(root, middle + Vector3(a.x * la, tall * low, a.y * la), middle + Vector3(b.x * lb, tall * high, b.y * lb), 0.07, FRAME)
			_bar(root, middle + Vector3(b.x * la, tall * low, b.y * la), middle + Vector3(a.x * lb, tall * high, a.y * lb), 0.07, FRAME)
			_bar(root, middle + Vector3(a.x * lb, tall * high, a.y * lb), middle + Vector3(b.x * lb, tall * high, b.y * lb), 0.1, FRAME)
	# The motor on top, with cable drum and lamp.
	_part(root, middle + Vector3(0, tall + 0.1, 0), Vector3(1.9, 0.16, 1.9), DARK)
	_part(root, middle + Vector3(0, tall + 0.55, 0), Vector3(0.95, 0.75, 1.15), Color(0.33, 0.37, 0.4))
	_tube(root, middle + Vector3(-0.8, tall + 0.5, 0), middle + Vector3(0.8, tall + 0.5, 0), 0.28, IRON)
	_kit(root, "Prop_Fan_Small", middle + Vector3(0, tall + 0.95, 0), Vector3.ZERO, Vector3.ONE * 0.5)
	_lamp(root, middle + Vector3(0.85, tall + 0.35, 0.85), Vector3(0.18, 0.3, 0.18), Color(1.0, 0.25, 0.15), 3.0)
	# String and bit. The bit goes into the hole.
	var place := Node3D.new()
	place.position = middle
	root.add_child(place)
	var string := Node3D.new()
	string.name = "Drill"
	place.add_child(string)
	_tube(string, Vector3(0, 0.3, 0), Vector3(0, tall + 0.6, 0), 0.13, IRON)
	for i in 5:
		_tube(string, Vector3(0, 1.2 + i * 1.0, 0), Vector3(0, 1.4 + i * 1.0, 0), 0.2, DARK)
	for i in 26:
		var fin := _part(string, Vector3.ZERO, Vector3(0.62, 0.05, 0.3), IRON)
		fin.transform = Transform3D(Basis(Vector3.UP, -i * 0.42) * Basis(Vector3.RIGHT, 0.34), Vector3(0, 0.1 + i * 0.05, 0)) * Transform3D(Basis(), Vector3(0.3, 0, 0))
	_tube(root, middle + Vector3(0, -0.02, 0), middle + Vector3(0, 0.03, 0), 0.72, Color(0.03, 0.03, 0.03))
	var collar := MeshInstance3D.new()
	collar.mesh = TorusMesh.new()
	collar.mesh.inner_radius = 0.7
	collar.mesh.outer_radius = 0.92
	collar.set_surface_override_material(0, worn(DARK))
	collar.position = middle + Vector3(0, 0.05, 0)
	root.add_child(collar)
	# A belt carries the ore up and drops it into a skip.
	var from := middle + Vector3(-0.75, 0.35, 0.55)
	var to := Vector3(-half.x + 0.95, 1.75, half.y - 1.35)
	var ramp := Node3D.new()
	root.add_child(ramp)
	ramp.position = (from + to) * 0.5
	ramp.basis = _along(to - from)
	var long := from.distance_to(to)
	_part(ramp, Vector3(0, -0.05, 0), Vector3(long, 0.05, 0.44), Color(0.07, 0.07, 0.08))
	for side: float in [-1.0, 1.0]:
		_part(ramp, Vector3(0, -0.03, side * 0.26), Vector3(long, 0.17, 0.05), FRAME)
	_bar(root, Vector3(to.x, 0.1, to.z), to - Vector3(0, 0.1, 0), 0.1, FRAME)
	_belt_of(ramp, long, 7, func(holder_node: Node3D, i: int) -> void: _lump(holder_node, Vector3(0, 0.08, 0), 0.13 + 0.03 * (i % 3), i))
	var skip := Vector3(-half.x + 0.75, 0.1, half.y - 0.95)
	_part(root, skip + Vector3(0, 0.12, 0), Vector3(1.0, 0.1, 1.1), DARK)
	for wall: Array in [[Vector3(0, 0.5, 0.55), Vector3(1.06, 0.8, 0.06)], [Vector3(0, 0.5, -0.55), Vector3(1.06, 0.8, 0.06)], [Vector3(0.5, 0.5, 0), Vector3(0.06, 0.8, 1.1)], [Vector3(-0.5, 0.5, 0), Vector3(0.06, 0.8, 1.1)]]:
		_part(root, skip + wall[0], wall[1], Color(0.45, 0.24, 0.16))
	for i in 16:
		_lump(root, skip + Vector3(sin(i * 2.4) * 0.3, 0.72 + 0.1 * cos(i * 1.7), cos(i * 2.4) * 0.34), 0.17 + 0.04 * (i % 3), i)
	_kit(root, "Prop_Barrel_Large", Vector3(half.x - 0.8, 0.08, half.y - 1.5), Vector3(0, 40, 0))
	_kit(root, "Prop_Crate3", Vector3(half.x - 0.95, 0.5, -half.y + 1.0), Vector3(0, 12, 0), Vector3.ONE * 0.85)
	_lamp(root, middle + Vector3(0, 3.0, 1.12), Vector3(0.5, 0.12, 0.06), glow)
	_puffs(root, "Dust", middle + Vector3(0, 0.25, 0), Color(0.48, 0.4, 0.32, 0.3), 16, 1.9, 0.9)


static func _factory(root: Node3D, half: Vector2, glow: Color) -> void:
	# The hall at the back, from the same wall pieces as the houses.
	var hall := Node3D.new()
	hall.position = Vector3(0, 0.05, -half.y + 3.0)
	root.add_child(hall)
	_storey(hall, Vector2i(3, 1), 0.0, [["WallPipe_Straight", "TopCables_Straight"], ["WallBand_Straight", "TopPlates_Straight"]], false, glow)
	for x: float in [-1.0, 1.0]:
		var at := hall.position + Vector3(x * 3.6, 5.4, -0.6)
		_tube(root, at, at + Vector3(0, 0.5, 0), 0.75, DARK)
		_tube(root, at, at + Vector3(0, 3.0, 0), 0.46, Color(0.42, 0.36, 0.33))
		for i in 3:
			_tube(root, at + Vector3(0, 0.9 + i * 0.9, 0), at + Vector3(0, 1.0 + i * 0.9, 0), 0.51, DARK)
		_tube(root, at + Vector3(0, 2.9, 0), at + Vector3(0, 3.1, 0), 0.55, DARK)
	_kit(root, "Prop_Fan_Big", hall.position + Vector3(0, 5.55, 0), Vector3.ZERO, Vector3.ONE * 0.8)
	_puffs(root, "Smoke", hall.position + Vector3(3.6, 8.5, -0.6), Color(0.62, 0.62, 0.62, 0.32), 22, 4.2, 2.2)
	# In front the belt runs through the press, in and out of the hall.
	var line := 1.35
	var long := 10.6
	_part(root, Vector3(0, 0.75, line), Vector3(long, 0.1, 0.9), Color(0.07, 0.07, 0.08))
	for side: float in [-1.0, 1.0]:
		_part(root, Vector3(0, 0.74, line + side * 0.5), Vector3(long, 0.2, 0.08), FRAME)
		for i in 7:
			_part(root, Vector3(-long * 0.5 + 0.3 + i * (long - 0.6) / 6.0, 0.38, line + side * 0.5), Vector3(0.1, 0.62, 0.1), DARK)
	for x: float in [-1.0, 1.0]:
		_part(root, Vector3(x * (long * 0.5 + 0.1), 1.2, line - 0.1), Vector3(1.0, 2.2, 1.7), Color(0.33, 0.37, 0.4))
		_lamp(root, Vector3(x * (long * 0.5 + 0.1), 2.1, line + 0.76), Vector3(0.7, 0.08, 0.03), glow)
		_kit(root, "Prop_Vent_Small", Vector3(x * (long * 0.5 + 0.1), 1.1, line + 0.75), Vector3(90, 0, 0), Vector3(0.75, 1, 1.2))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			_part(root, Vector3(x * 0.95, 1.75, line + z * 0.66), Vector3(0.24, 3.3, 0.24), FRAME)
	_part(root, Vector3(0, 3.45, line), Vector3(2.4, 0.55, 1.7), FRAME)
	_tube(root, Vector3(0, 3.7, line), Vector3(0, 4.25, line), 0.36, IRON)
	_lamp(root, Vector3(0, 3.45, line + 0.87), Vector3(1.5, 0.1, 0.03), glow)
	var press := Node3D.new()
	press.name = "Press"
	press.position = Vector3(0, 2.05, line)
	root.add_child(press)
	_part(press, Vector3(0, 0.12, 0), Vector3(1.55, 0.36, 1.05), DARK)
	_part(press, Vector3(0, -0.1, 0), Vector3(1.05, 0.12, 0.8), IRON)
	_tube(press, Vector3(0, 0.2, 0), Vector3(0, 1.7, 0), 0.17, Color(0.75, 0.77, 0.8))
	var belt := Node3D.new()
	belt.position = Vector3(0, 0.8, line)
	root.add_child(belt)
	_belt_of(belt, 10.5, 7, func(holder: Node3D, _i: int) -> void:
		var raw := Node3D.new()
		holder.add_child(raw)
		_part(raw, Vector3(0, 0.13, 0), Vector3(0.62, 0.22, 0.42), Color(0.55, 0.4, 0.3))
		var done := Node3D.new()
		holder.add_child(done)
		done.visible = false
		_part(done, Vector3(0, 0.1, 0), Vector3(0.74, 0.12, 0.54), Color(0.62, 0.66, 0.7))
		_tube(done, Vector3(0, 0.14, 0), Vector3(0, 0.26, 0), 0.15, IRON))
	(root.find_child("Belt", true, false) as Node3D).set_meta("change", 5.25)
	_model(root, Art.ESSENTIALS + "Prop_Crate_Tarp_Large.gltf", 2.2, Vector3(-half.x + 1.8, 0.1, half.y - 1.1))
	_kit(root, "Prop_Crate3", Vector3(half.x - 1.2, 0.55, half.y - 1.1), Vector3(0, 8, 0), Vector3.ONE * 0.9)
	_kit(root, "Prop_Crate4", Vector3(half.x - 2.3, 0.5, half.y - 1.0), Vector3(0, -14, 0), Vector3.ONE * 0.75)


# --- pieces ------------------------------------------------------------------------------------

static var _worn := {}


## Used metal or stone: colour over the grain, scratches and bumps of the sci-fi kit.
static func worn(color: Color, grain := 0.35, metal := 0.45) -> StandardMaterial3D:
	var key := [color, grain, metal]
	if not _worn.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color.lightened(0.25)
		made.metallic = metal
		made.roughness = 0.62
		var path := Art.KIT + "T_Trim_03_"
		if ResourceLoader.exists(path + "BaseColor.png"):
			made.albedo_texture = load(path + "BaseColor.png")
			made.normal_enabled = true
			made.normal_texture = load(path + "Normal.png")
			made.roughness_texture = load(path + "ORM.png")
			made.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			made.roughness = 1.0
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * grain
		_worn[key] = made
	return _worn[key]


## For slim beams, wood and stone, where the seams of the big panels would look like bands: colour with fine stains.
static func stained(color: Color, metal := 0.35, rough := 0.7) -> StandardMaterial3D:
	var key := [color, metal, rough, "stained"]
	if not _worn.has(key):
		if _stains == null:
			var noise := FastNoiseLite.new()
			noise.frequency = 0.012
			noise.fractal_octaves = 5
			var ramp := Gradient.new()
			ramp.set_color(0, Color(0.76, 0.74, 0.72))
			ramp.set_color(1, Color.WHITE)
			ramp.set_offset(1, 0.62)
			_stains = NoiseTexture2D.new()
			_stains.noise = noise
			_stains.color_ramp = ramp
			_stains.seamless = true
			_stains.generate_mipmaps = true
			_stains.width = 256
			_stains.height = 256
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.albedo_texture = _stains
		made.metallic = metal
		made.roughness = rough
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * 0.9
		_worn[key] = made
	return _worn[key]


static var _stains: NoiseTexture2D


static func _part(root: Node3D, at: Vector3, size: Vector3, color: Color, metal := 0.45) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = size
	var slim := size[size.min_axis_index()] < 0.5 and size[size.max_axis_index()] * size.x * size.y * size.z < 6.0
	mesh.set_surface_override_material(0, stained(color, metal) if slim else worn(color, 0.35, metal))
	mesh.position = at
	root.add_child(mesh)
	return mesh


## A round piece from one point to another.
static func _tube(root: Node3D, from: Vector3, to: Vector3, radius: float, color: Color, metal := 0.45) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = CylinderMesh.new()
	mesh.mesh.top_radius = radius
	mesh.mesh.bottom_radius = radius
	mesh.mesh.height = from.distance_to(to)
	mesh.mesh.radial_segments = 12 if radius < 0.2 else (24 if radius < 0.7 else 40)
	mesh.mesh.rings = 1
	mesh.set_surface_override_material(0, stained(color, metal) if radius < 0.3 else worn(color, 0.35, metal))
	mesh.transform = Transform3D(_along(to - from) * Basis(Vector3.BACK, PI * 0.5), (from + to) * 0.5)
	root.add_child(mesh)
	return mesh


## A square bar from one point to another.
static func _bar(root: Node3D, from: Vector3, to: Vector3, thick: float, color: Color) -> void:
	_part(root, Vector3.ZERO, Vector3(from.distance_to(to), thick, thick), color).transform = Transform3D(_along(to - from), (from + to) * 0.5)


## Turned so that x points along a way.
static func _along(way: Vector3) -> Basis:
	var x := way.normalized()
	var z := x.cross(Vector3.UP if absf(x.y) < 0.99 else Vector3.BACK).normalized()
	return Basis(x, z.cross(x), z)


static func _kit(root: Node3D, piece: String, at: Vector3, turn := Vector3.ZERO, size := Vector3.ONE) -> void:
	if ResourceLoader.exists(Art.KIT + piece + ".gltf"):
		Art.place(root, Art.KIT + piece + ".gltf", Transform3D(Basis.from_euler(turn * PI / 180.0) * Basis.from_scale(size), at))


static func _lump(root: Node3D, at: Vector3, radius: float, seed_number: int) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "Lump%d" % seed_number
	mesh.mesh = SphereMesh.new()
	mesh.mesh.radius = radius
	mesh.mesh.height = radius * 1.7
	mesh.mesh.radial_segments = 6
	mesh.mesh.rings = 3
	mesh.set_surface_override_material(0, stained(ORE_LOOK.iron_ore, 0.0, 0.95))
	mesh.position = at
	mesh.rotation = Vector3(seed_number * 1.3, seed_number * 2.1, seed_number * 0.7)
	root.add_child(mesh)


static func _belt_of(parent: Node3D, long: float, count: int, fill: Callable) -> void:
	var belt := Node3D.new()
	belt.name = "Belt"
	belt.set_meta("long", long)
	parent.add_child(belt)
	for i in count:
		var holder := Node3D.new()
		holder.position.x = i * long / count - long * 0.5
		belt.add_child(holder)
		fill.call(holder, i)


## Smoke, dust or drops: soft discs that grow and fade.
static func _puffs(root: Node3D, label: String, at: Vector3, color: Color, amount: int, life: float, size: float) -> CPUParticles3D:
	var puffs := CPUParticles3D.new()
	puffs.name = label
	puffs.position = at
	puffs.amount = amount
	puffs.lifetime = life
	puffs.emitting = false
	puffs.local_coords = false
	puffs.direction = Vector3.UP
	puffs.spread = 14.0
	puffs.initial_velocity_min = 0.7
	puffs.initial_velocity_max = 1.3
	puffs.gravity = Vector3(0.25, 0.15, 0.1) # a light wind
	puffs.angle_max = 360.0
	puffs.scale_amount_min = 0.7
	puffs.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	puffs.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(color, 0.0))
	fade.add_point(0.12, color)
	fade.set_color(fade.get_point_count() - 1, Color(color, 0.0))
	puffs.color_ramp = fade
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * size
	var paint := StandardMaterial3D.new()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	paint.billboard_keep_scale = true
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	paint.disable_receive_shadows = true
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 0.5
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color.WHITE)
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	paint.albedo_texture = soft
	disc.material = paint
	puffs.mesh = disc
	puffs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puffs.visibility_range_end = 90.0
	root.add_child(puffs)
	return puffs
