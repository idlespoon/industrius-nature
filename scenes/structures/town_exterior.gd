extends "res://scenes/structures/structure_exterior.gd"

## The square of a settlement that a player founded: a mast with a banner, a stall, a bank counter, two guard posts
## and lights along the border. The people who work here stand here only while they are paid.

const Fx = preload("res://scenes/combat/combat_fx.gd")
const Towns = preload("res://game/towns.gd")
const Metal = preload("res://scenes/structures/works_exterior.gd")
const PEOPLE := "res://assets/scifi_runtime/worlds/people/"
const CLOTH := Color(0.16, 0.45, 0.42)
const SEEN := 90.0
const RAMP := Vector3(4.6, 0.9, 2.2) # wide, down and long
const SHELF := [0.24, 0.82, 1.4] # heights of the boards in the stall
const BORDER := 20 # lights around the settlement

var town := {}
var _people := {} # role -> Node3D
var _down := {} # role -> true
var _border: Node3D
var _name: Label3D
var _wait := 0.0
var _turning := {} # role -> yaw a guard turns to, and for how long


func setup(structure_index: int, structure_type: String, slot: int, _ground: float, stairs := 0.0) -> void:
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
	_solid(body, Vector3(0, 1.5, -2.6), Vector3(1.5, 3.0, 1.5)) # mast
	for side: float in [-1.0, 1.0]:
		_solid(body, Vector3(side * 2.7, 0.55, -0.6), Vector3(0.8, 1.1, 3.0)) # counters
	if steps > 0.0:
		_add_stairs(body)
	else:
		var slope := CollisionShape3D.new()
		slope.shape = BoxShape3D.new()
		slope.shape.size = Vector3(RAMP.x, 0.3, Vector2(RAMP.y, RAMP.z).length())
		slope.transform = _ramp()
		body.add_child(slope)
	add_child(Console.make("Door", slot, "town_panel", "Settlement", Vector3(1.6, 2.2, 0.8), Vector3(0, 1.2, -1.6)))
	add_child(Console.make("Stall", slot, "town_stall", "Stall", Vector3(1.0, 1.8, 3.0), Vector3(-2.7, 1.1, -0.6)))
	add_child(Console.make("Bank", slot, "town_bank", "Bank", Vector3(1.0, 1.8, 3.0), Vector3(2.7, 1.1, -0.6)))
	for part in ["Door", "Stall", "Bank"]:
		get_node(part).max_range = 4.0
	set_process(DisplayServer.get_name() != "headless")


## The ramp in front: from the floor down into the ground, wherever that is.
func _ramp() -> Transform3D:
	var tilt := Basis(Vector3.RIGHT, atan(RAMP.y / RAMP.z))
	return Transform3D(tilt, Vector3(0, -RAMP.y * 0.5, Catalog.half(type).y + RAMP.z * 0.5) - tilt.y * 0.15)


func dress(paint: int, title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _art == null:
		_art = make_art(self, type)
		show_stairs(self, type, steps)
		if steps <= 0.0:
			var plate := MeshInstance3D.new()
			plate.mesh = BoxMesh.new()
			plate.mesh.size = Vector3(RAMP.x, 0.3, Vector2(RAMP.y, RAMP.z).length())
			plate.material_override = Metal.stained(Color(0.5, 0.49, 0.46), 0.0, 0.85) # as the square itself
			plate.transform = _ramp()
			_art.add_child(plate)
			for side: float in [-1.0, 1.0]: # yellow edges, so that it is seen from far
				var edge := MeshInstance3D.new()
				edge.mesh = BoxMesh.new()
				edge.mesh.size = Vector3(0.14, 0.31, plate.mesh.size.z)
				edge.material_override = Metal.stained(Color(0.85, 0.6, 0.15), 0.2, 0.7)
				edge.transform = _ramp().translated_local(Vector3(side * (RAMP.x * 0.5 - 0.07), 0.003, 0))
				_art.add_child(edge)
		var half := Catalog.half(type)
		var Worn = load("res://scenes/structures/worn_ground.gd")
		Worn.lay(self, Vector3.ZERO, Vector2(half.x * 2.0 + 7.0, half.y * 2.0 + 7.0))
		Worn.lay(self, Vector3(0, -steps * STAIRS_FALL, half.y + (PORCH + steps if steps > 0.0 else 1.0) + 4.0), Vector2(5.4, 12.0))
		_name = Label3D.new()
		_name.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_name.pixel_size = 0.012
		_name.font_size = 64
		_name.outline_size = 14
		_name.modulate = Color(0.75, 1.0, 0.92)
		_name.position = Vector3(0, 9.9, -2.6)
		_name.visibility_range_end = 260.0
		add_child(_name)
	_name.text = title
	if finish != paint:
		finish = paint
		load("res://game/furniture_models.gd").paint(_art, finish)


## Who works here and what the prompts say. Called whenever the list of structures arrives.
func show_town(now: Dictionary) -> void:
	town = now
	var staff: Dictionary = town.get("staff", {})
	get_node("Stall").prompt_text = "See what %s sells" % staff.keeper.name if staff.has("keeper") else "Stall (nobody works here)"
	get_node("Bank").prompt_text = "Ask %s for your storage" % staff.banker.name if staff.has("banker") else "Bank counter (nobody works here)"
	if DisplayServer.get_name() == "headless":
		return
	for role: String in _people.keys():
		if not staff.has(role) or str(_people[role].get_meta("who")) != str(staff[role].name):
			_people[role].queue_free()
			_people.erase(role)
			_down.erase(role)
	for role: String in staff:
		if not _people.has(role):
			_people[role] = _person(role, staff[role])
		if bool(staff[role].get("down", false)) != bool(_down.get(role, false)):
			guard_state(role, not bool(_down.get(role, false)))


func _person(role: String, who: Dictionary) -> Node3D:
	var post: Array = Catalog.POSTS[role]
	var holder := Node3D.new()
	holder.name = "Person_" + role
	holder.set_meta("who", str(who.name))
	holder.position = post[0]
	holder.rotation.y = deg_to_rad(float(post[1]))
	add_child(holder)
	var look: String = PEOPLE + str(Towns.LOOKS[role][int(who.look)]) + ".gltf"
	if ResourceLoader.exists(look):
		Art.place(holder, look, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		_pose(holder, ["Idle_Gun", "Idle_Neutral", "Idle"] if role.begins_with("guard") else ["Idle_Neutral", "Idle"])
	if role.begins_with("guard"):
		_arm(holder)
	var plate := Label3D.new()
	plate.text = "%s\n%s" % [who.name, Towns.STAFF[role].title]
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.pixel_size = 0.004
	plate.font_size = 40
	plate.outline_size = 9
	plate.modulate = Color(1.0, 0.9, 0.72)
	plate.position.y = 2.15
	plate.visibility_range_end = 8.0
	holder.add_child(plate)
	# From further away only the job, in larger letters.
	var job: Label3D = plate.duplicate()
	job.text = "Guard" if role.begins_with("guard") else str(Towns.STAFF[role].title)
	job.pixel_size = 0.007
	job.visibility_range_begin = 8.0
	job.visibility_range_end = 24.0
	holder.add_child(job)
	return holder


## A rifle that follows the right hand, see _process.
func _arm(holder: Node3D) -> void:
	for bones: Skeleton3D in holder.find_children("*", "Skeleton3D", true, false):
		for i in bones.get_bone_count():
			var label := bones.get_bone_name(i)
			if label.begins_with("Wrist") and label.ends_with("R"):
				var hand := BoneAttachment3D.new()
				hand.name = "Hand"
				bones.add_child(hand)
				hand.bone_name = label
				var gun: Node3D = Art.place_sized(hand, Art.ESSENTIALS + "Gun_Rifle.gltf", 0.95)
				gun.name = "Gun"
				gun.top_level = true
				holder.set_meta("gun", gun)
				return


func _pose(holder: Node3D, names: Array) -> void:
	load("res://scenes/places/place.gd").animate(holder, names)


# --- guards at work, told by the server ---------------------------------------------------------

func guard_shot(role: String, at: Vector3) -> void:
	var who := _people.get(role) as Node3D
	if who == null:
		return
	var way := at - who.global_position
	_turning[role] = [atan2(-way.x, -way.z) - global_rotation.y, 4.0]
	var from := who.global_position + Vector3.UP * 1.35 + Vector3(way.x, 0, way.z).normalized() * 0.6
	Fx.flash(self, from, Color(0.5, 0.95, 1.0), 0.12)
	Fx.bolt(self, from, at, Color(0.5, 0.95, 1.0), 0.04)
	Fx.impact(self, at, Color(0.5, 0.95, 1.0))
	Fx.sound("laserSmall_001", from, -8.0, 60.0)


func guard_state(role: String, down: bool) -> void:
	_down[role] = down
	var who := _people.get(role) as Node3D
	if who == null:
		return
	if down:
		for player: AnimationPlayer in who.find_children("*", "AnimationPlayer", true, false):
			for label in player.get_animation_list():
				if label.ends_with("Death"):
					player.get_animation(label).loop_mode = Animation.LOOP_NONE
					player.play(label)
					return
	else:
		_pose(who, ["Idle_Gun", "Idle_Neutral", "Idle"])


func _process(delta: float) -> void:
	for role: String in _people:
		if _people[role].has_meta("gun"):
			var gun: Node3D = _people[role].get_meta("gun")
			var facing: Basis = (_people[role] as Node3D).global_basis.orthonormalized()
			gun.visible = not bool(_down.get(role, false))
			gun.global_transform = Transform3D(facing * Basis(Vector3.UP, -PI * 0.5), (gun.get_parent() as Node3D).global_position + facing * Vector3(0, -0.04, -0.16))
	for role: String in _turning.keys():
		var turn: Array = _turning[role]
		turn[1] = float(turn[1]) - delta
		var who := _people.get(role) as Node3D
		if who == null:
			_turning.erase(role)
			continue
		var goal: float = turn[0] if float(turn[1]) > 0.0 else deg_to_rad(float(Catalog.POSTS[role][1]))
		who.rotation.y = lerp_angle(who.rotation.y, goal, minf(1.0, delta * 7.0))
		if float(turn[1]) < -2.0:
			_turning.erase(role)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 1.0
	var eye := Art.eye(self)
	if _border == null and eye != null and eye.global_position.distance_to(global_position) < Towns.RADIUS + SEEN:
		_light_border()


## Low lights on the ground around the settlement. Where the ground is not there yet, it tries again later.
func _light_border() -> void:
	var space := get_world_3d().direct_space_state
	var spots: Array[Vector3] = []
	for i in BORDER:
		var spot := global_position + Vector3(Towns.RADIUS, 0, 0).rotated(Vector3.UP, i * TAU / BORDER) + Vector3(0.013, 0, 0.017)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 60.0, spot + Vector3.DOWN * 60.0, 1))
		if not hit.is_empty() and hit.normal.y > 0.6:
			spots.append(hit.position)
	if spots.size() < BORDER / 3:
		return
	_border = Node3D.new()
	add_child(_border)
	_border.global_rotation = Vector3.ZERO
	for spot in spots:
		var post := Node3D.new()
		_border.add_child(post)
		post.global_position = spot
		Metal._tube(post, Vector3(0, -0.4, 0), Vector3(0, 1.0, 0), 0.07, Color(0.3, 0.32, 0.35))
		_lamp(post, Vector3(0, 1.06, 0), Vector3(0.16, 0.12, 0.16), Color(0.4, 1.0, 0.85))
		for mesh: MeshInstance3D in post.find_children("*", "MeshInstance3D", true, false):
			mesh.visibility_range_end = 110.0
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The look alone, also used by the preview in build mode.
static func make_art(parent: Node3D, what: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Art"
	parent.add_child(root)
	var half := Catalog.half(what)
	var teal := Color(0.4, 1.0, 0.85)
	Metal._part(root, Vector3(0, -DEPTH * 0.5 - 0.01, 0), Vector3(half.x * 2.0, DEPTH - 0.02, half.y * 2.0), Color(0.5, 0.49, 0.46), 0.0)
	var cell := (half.x * 2.0 - 0.8) / 3.0
	var deep := (half.y * 2.0 - 0.8) / 4.0
	for x in 3:
		for z in 4:
			Metal._kit(root, "Platform_Squares", Vector3((x - 1) * cell, 0.06, (z - 1.5) * deep), Vector3.ZERO, Vector3(cell / 4.0, 0.3, deep / 4.0))
	# The mast: a round foot to sit on, a tall pole and a banner on both sides.
	var foot := Vector3(0, 0.05, -2.6)
	Metal._tube(root, foot, foot + Vector3(0, 0.45, 0), 1.25, Color(0.55, 0.53, 0.5), 0.0)
	Metal._tube(root, foot + Vector3(0, 0.45, 0), foot + Vector3(0, 0.9, 0), 0.55, Color(0.33, 0.37, 0.4))
	Metal._tube(root, foot, foot + Vector3(0, 9.2, 0), 0.13, Color(0.5, 0.52, 0.55))
	_lamp(root, foot + Vector3(0, 9.3, 0), Vector3(0.3, 0.3, 0.3), teal, 3.0)
	Metal._tube(root, foot + Vector3(-1.1, 8.5, 0), foot + Vector3(1.1, 8.5, 0), 0.05, Color(0.5, 0.52, 0.55))
	for side: float in [-1.0, 1.0]:
		var cloth := MeshInstance3D.new()
		cloth.mesh = PlaneMesh.new()
		cloth.mesh.size = Vector2(0.85, 3.4)
		cloth.mesh.orientation = PlaneMesh.FACE_Z
		cloth.mesh.subdivide_depth = 12
		cloth.mesh.subdivide_width = 3
		cloth.position = foot + Vector3(side * 0.6, 6.75, 0)
		cloth.set_surface_override_material(0, _cloth())
		cloth.set_meta("keep", true)
		root.add_child(cloth)
	Metal._kit(root, "Prop_Computer", Vector3(0, 0.05, -1.35))
	# Stall on the left, bank on the right, both under a roof.
	for side: float in [-1.0, 1.0]:
		var color := Color(0.78, 0.45, 0.18) if side < 0.0 else Color(0.2, 0.42, 0.6)
		Metal._part(root, Vector3(side * 2.7, 0.55, -0.6), Vector3(0.7, 1.0, 3.0), Color(0.4, 0.3, 0.2) if side < 0.0 else Color(0.33, 0.37, 0.4), 0.0 if side < 0.0 else 0.45)
		Metal._part(root, Vector3(side * 2.62, 1.08, -0.6), Vector3(0.95, 0.08, 3.2), Color(0.55, 0.42, 0.28) if side < 0.0 else Color(0.6, 0.63, 0.66), 0.0)
		for z: float in [-2.2, 1.0]:
			Metal._tube(root, Vector3(side * 2.3, 0.05, z), Vector3(side * 2.3, 2.75, z), 0.06, Color(0.4, 0.42, 0.45))
			Metal._tube(root, Vector3(side * 4.7, 0.05, z), Vector3(side * 4.7, 3.2, z), 0.06, Color(0.4, 0.42, 0.45))
		for i in 6:
			var strip := Metal._part(root, Vector3(side * 3.45, 2.98, -2.0 + i * 0.56), Vector3(2.9, 0.05, 0.56), color if i % 2 == 0 else Color(0.8, 0.78, 0.72), 0.0)
			strip.rotation.z = side * 0.18
		# What it is, readable from the ramp, a cloth edge and a wall behind.
		Metal._part(root, Vector3(side * 3.45, 2.5, 1.1), Vector3(1.9, 0.5, 0.07), Color(0.14, 0.16, 0.19))
		var words := Label3D.new()
		words.text = "SHOP" if side < 0.0 else "BANK"
		words.font_size = 72
		words.outline_size = 0
		words.pixel_size = 0.0052
		words.modulate = Color(1.0, 0.8, 0.5) if side < 0.0 else Color(0.6, 0.88, 1.0)
		words.position = Vector3(side * 3.45, 2.5, 1.145)
		root.add_child(words)
		for i in 5:
			Metal._part(root, Vector3(side * 3.45 + (i - 2) * 0.58, 2.84 + side * (i - 2) * 0.58 * 0.18, 1.06), Vector3(0.58, 0.3, 0.04), color if i % 2 == 0 else Color(0.8, 0.78, 0.72), 0.0)
		Metal._part(root, Vector3(side * 5.03, 1.35, -0.6), Vector3(0.08, 2.6, 3.3), Color(0.42, 0.33, 0.25) if side < 0.0 else Color(0.33, 0.38, 0.43), 0.0 if side < 0.0 else 0.4)
		for z: float in [-2.1, -0.6, 0.9]: # battens on the back
			Metal._part(root, Vector3(side * 5.1, 1.35, z), Vector3(0.07, 2.6, 0.12), Color(0.3, 0.23, 0.17) if side < 0.0 else Color(0.24, 0.28, 0.32), 0.0)
		for y: float in [0.35, 2.35]:
			Metal._part(root, Vector3(side * 5.1, y, -0.6), Vector3(0.06, 0.12, 3.3), Color(0.3, 0.23, 0.17) if side < 0.0 else Color(0.24, 0.28, 0.32), 0.0)
		Metal._part(root, Vector3(side * 5.1, 1.4, 0.15), Vector3(0.05, 1.0, 0.72), color, 0.0)
		Metal._part(root, Vector3(side * 5.13, 1.4, 0.15), Vector3(0.03, 0.5, 0.36), Color(0.85, 0.82, 0.74), 0.0)
		if side > 0.0: # the door of the safe
			Metal._tube(root, Vector3(4.98, 1.45, -0.7), Vector3(4.8, 1.45, -0.7), 0.55, Color(0.55, 0.58, 0.62))
			Metal._tube(root, Vector3(4.8, 1.45, -0.7), Vector3(4.74, 1.45, -0.7), 0.4, Color(0.4, 0.43, 0.47))
			for i in 3:
				var spoke := Vector3(0, cos(i * PI / 3.0), sin(i * PI / 3.0)) * 0.27
				Metal._tube(root, Vector3(4.68, 1.45, -0.7) - spoke, Vector3(4.68, 1.45, -0.7) + spoke, 0.028, Color(0.85, 0.68, 0.3))
		_lamp(root, Vector3(side * 2.25, 2.62, -0.6), Vector3(0.05, 0.06, 2.4), Color(1.0, 0.82, 0.5) if side < 0.0 else Color(0.5, 0.85, 1.0))
		var light := OmniLight3D.new()
		light.position = Vector3(side * 2.9, 2.3, -0.6)
		light.light_color = Color(1.0, 0.8, 0.5) if side < 0.0 else Color(0.6, 0.85, 1.0)
		light.light_energy = 0.7
		light.omni_range = 5.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 40.0
		root.add_child(light)
	_model(root, Art.ESSENTIALS + "Prop_Crate.gltf", 0.8, Vector3(-3.4, 0.05, 1.5))
	_model(root, Art.ESSENTIALS + "Prop_Crate_Tarp.gltf", 1.0, Vector3(-3.5, 0.05, -2.9))
	Metal._kit(root, "Prop_Barrel_Small", Vector3(-2.75, 1.12, 0.55), Vector3.ZERO, Vector3.ONE * 0.45)
	Metal._kit(root, "Prop_Crate3", Vector3(-2.7, 1.3, -1.7), Vector3(0, 15, 0), Vector3.ONE * 0.36)
	_model(root, Art.ESSENTIALS + "Prop_Screen.gltf", 0.5, Vector3(2.75, 1.12, 0.3))
	_model(root, Art.ESSENTIALS + "Prop_Chest.gltf", 0.8, Vector3(4.3, 0.05, -0.75))
	# Shelves behind the shopkeeper, goods on the counter, a safe behind the banker.
	for z: float in [-1.7, 0.3]:
		_turned(root, "Prop_Shelves_WideTall.gltf", 2.1, Vector3(-4.75, 0.05, z), 90.0)
		for i in 6: # what the shelves hold
			var file: String = ["Prop_Crate", "Prop_Ammo_Closed", "Prop_Barrel1", "Prop_Ammo", "Prop_HealthPack_Tube", "Prop_Crate_Tarp"][(i + int(z > 0.0) * 2) % 6]
			_model(root, Art.ESSENTIALS + file + ".gltf", 0.4, Vector3(-4.75, 0.05 + SHELF[i / 2], z + (i % 2 - 0.5) * 0.85))
		_turned(root, "Prop_Locker.gltf", 1.9, Vector3(4.75, 0.05, z), -90.0)
	_model(root, Art.ESSENTIALS + "Prop_Ammo_Small.gltf", 0.3, Vector3(-2.65, 1.12, -0.7))
	_model(root, Art.ESSENTIALS + "Prop_HealthPack.gltf", 0.36, Vector3(-2.6, 1.12, -1.15))
	_model(root, Art.ESSENTIALS + "Prop_Mug.gltf", 0.14, Vector3(-2.8, 1.12, 0.1))
	_model(root, Art.ESSENTIALS + "Prop_KeyCard.gltf", 0.18, Vector3(2.5, 1.12, -1.2))
	# Benches to sit on, and warm lamps over them.
	for side: float in [-1.0, 1.0]:
		var bench := Vector3(side * 3.1, 0.05, 2.9)
		for i in 3:
			Metal._part(root, bench + Vector3(side * (i - 1) * 0.17, 0.46, 0), Vector3(0.14, 0.06, 1.9), Color(0.5, 0.34, 0.2), 0.0)
		for z: float in [-0.7, 0.7]:
			Metal._part(root, bench + Vector3(0, 0.21, z), Vector3(0.44, 0.42, 0.1), Color(0.3, 0.32, 0.35))
		var foot_of := Vector3(side * 4.6, 0.05, 2.9)
		Metal._tube(root, foot_of, foot_of + Vector3(0, 0.25, 0), 0.16, Color(0.3, 0.32, 0.35))
		Metal._tube(root, foot_of, foot_of + Vector3(0, 3.6, 0), 0.06, Color(0.3, 0.32, 0.35))
		Metal._tube(root, foot_of + Vector3(0, 3.55, 0), foot_of + Vector3(-side * 1.2, 3.75, 0), 0.045, Color(0.3, 0.32, 0.35))
		_lamp(root, foot_of + Vector3(-side * 1.2, 3.68, 0), Vector3(0.5, 0.07, 0.22), Color(1.0, 0.82, 0.55), 3.0)
		var warm := OmniLight3D.new()
		warm.position = foot_of + Vector3(-side * 1.2, 3.3, 0)
		warm.light_color = Color(1.0, 0.82, 0.58)
		warm.light_energy = 2.6
		warm.omni_range = 7.5
		warm.distance_fade_enabled = true
		warm.distance_fade_begin = 45.0
		root.add_child(warm)
	# A low wall with a lamp shows each guard's post.
	for side: float in [-1.0, 1.0]:
		var post := Vector3(side * 4.1, 0.05, half.y - 0.45)
		for wing: float in [-1.0, 0.0, 1.0]: # an armoured shield in three parts
			var turn := Basis(Vector3.UP, wing * 0.55)
			var middle := post + Vector3(wing * 0.86, 0, -absf(wing) * 0.13)
			var wide := 1.2 if wing == 0.0 else 0.62
			Metal._part(root, middle + Vector3(0, 0.06, 0), Vector3(wide, 0.12, 0.34), Color(0.2, 0.22, 0.25)).basis = turn
			Metal._part(root, middle + Vector3(0, 0.55, 0), Vector3(wide, 0.92, 0.1), Color(0.4, 0.44, 0.47)).basis = turn * Basis(Vector3.RIGHT, -0.16)
			Metal._part(root, middle + Vector3(0, 0.5, 0.09), Vector3(wide * 0.8, 0.12, 0.06), Color(0.85, 0.6, 0.15)).basis = turn * Basis(Vector3.RIGHT, -0.16)
			Metal._part(root, middle + Vector3(0, 1.02, -0.08), Vector3(wide + 0.04, 0.08, 0.16), Color(0.2, 0.22, 0.25)).basis = turn
		_lamp(root, post + Vector3(0, 1.08, -0.08), Vector3(1.0, 0.05, 0.08), teal)
		_model(root, Art.ESSENTIALS + "Prop_Ammo_Closed.gltf", 0.55, post + Vector3(side * 0.55, 0, -1.25))
		var watch := OmniLight3D.new()
		watch.position = post + Vector3(-side * 0.7, 2.3, 0.9)
		watch.light_color = Color(1.0, 0.88, 0.7)
		watch.light_energy = 1.3
		watch.omni_range = 4.5
		watch.distance_fade_enabled = true
		watch.distance_fade_begin = 40.0
		root.add_child(watch)
	_join(root, what)
	return root


static func _turned(root: Node3D, file: String, longest: float, at: Vector3, yaw: float) -> void:
	if ResourceLoader.exists(Art.ESSENTIALS + file):
		Art.place_sized(root, Art.ESSENTIALS + file, longest, at, yaw)


static var _banners := {}


static func _cloth(color := CLOTH) -> ShaderMaterial:
	if not _banners.has(color):
		var _banner := ShaderMaterial.new()
		_banners[color] = _banner
		_banner.shader = Shader.new()
		_banner.shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform vec3 cloth : source_color = vec3(0.16, 0.45, 0.42);
void vertex() {
	float loose = UV.y; // fixed at the bar, free below
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(TIME * 2.1 + UV.y * 4.0 + at.x * 0.7) * 0.16 + sin(TIME * 3.7 + UV.y * 7.0 + UV.x * 2.0) * 0.05;
	VERTEX.z += wave * loose;
	NORMAL = normalize(NORMAL + vec3(0.0, wave * 1.5 * loose, 0.0));
}
void fragment() {
	vec2 p = (UV - vec2(0.5, 0.3)) * vec2(1.0, 4.0);
	float ring = smoothstep(0.03, 0.0, abs(length(p) - 0.3) - 0.035);
	float star = smoothstep(0.02, 0.0, abs(p.x) + abs(p.y) - 0.15);
	float hem = step(0.93, abs(UV.x - 0.5) * 2.0) + step(0.97, UV.y);
	float weave = 0.93 + 0.07 * sin(UV.x * 240.0) * sin(UV.y * 900.0);
	ALBEDO = mix(cloth, vec3(0.85, 0.78, 0.6), clamp(ring + star + hem, 0.0, 1.0)) * weave;
	ROUGHNESS = 0.9;
}
"""
		_banner.set_shader_parameter("cloth", color)
	return _banners[color]
