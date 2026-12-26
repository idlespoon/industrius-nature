extends RefCounted

## What pods and pod stations look like: turned shapes from a few outlines, so they stay sharp up close.

const Art = preload("res://game/art.gd")
const R := 0.84 ## A pod's widest radius.
const TOP := 2.62

static var _made := {}


static func paint(id: String, color: Color, metal := 0.25, rough := 0.5) -> StandardMaterial3D:
	if not _made.has(id):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.metallic = metal
		made.roughness = rough
		_made[id] = made
	return _made[id]


static func shine(id: String, color: Color, energy: float) -> StandardMaterial3D:
	if not _made.has(id):
		_made[id] = Art.tint(color, energy)
	return _made[id]


static func glass() -> StandardMaterial3D:
	if not _made.has("glass"):
		var made := StandardMaterial3D.new()
		made.albedo_color = Color(0.5, 0.78, 0.9, 0.13)
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.roughness = 0.06
		made.metallic_specular = 0.8
		_made.glass = made
	return _made.glass


## Turns an outline round the Y axis. points are (radius, height) from bottom to top. from and to are angles, 0 at +Z.
## inside turns the faces inwards. Sharp bends in the outline stay sharp.
static func turned(points: Array, from := 0.0, to := TAU, inside := false, sides := 40) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := maxi(2, ceili(sides * absf(to - from) / TAU))
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var normals: Array[Vector2] = []
		for end in 2:
			var here := (b - a).normalized()
			var next_from: Vector2 = points[i + end - 1] if i + end - 1 >= 0 else a
			var next_to: Vector2 = points[i + end] if i + end < points.size() else b
			if end == 1 and i + 2 < points.size():
				next_from = b
				next_to = points[i + 2]
			var other := (next_to - next_from).normalized() if next_to != next_from else here
			var along := (here + other).normalized() if here.dot(other) > 0.78 else here
			normals.append(Vector2(along.y, -along.x))
		for s in steps:
			var w0 := lerpf(from, to, float(s) / steps)
			var w1 := lerpf(from, to, float(s + 1) / steps)
			var quad := [[a, w0, 0], [b, w0, 1], [b, w1, 1], [a, w0, 0], [b, w1, 1], [a, w1, 0]]
			if inside:
				quad.reverse()
			for corner: Array in quad:
				var p: Vector2 = corner[0]
				var n: Vector2 = normals[corner[2]] * (-1.0 if inside else 1.0)
				tool.set_normal(Vector3(sin(corner[1]) * n.x, n.y, cos(corner[1]) * n.x))
				tool.add_vertex(Vector3(sin(corner[1]) * p.x, p.y, cos(corner[1]) * p.x))
	return tool.commit()


static func add(parent: Node3D, mesh: Mesh, material: Material, at := Transform3D.IDENTITY, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transform = at
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


static func box(parent: Node3D, size: Vector3, at: Vector3, material: Material, yaw := 0.0) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return add(parent, mesh, material, Transform3D(Basis(Vector3.UP, yaw), at))


static func shape(id: String, make: Callable) -> Mesh:
	if not _made.has(id):
		_made[id] = make.call()
	return _made[id]


## The outside of a pod. Its origin is the middle of the floor it stands on and its door is at +Z.
static func pod() -> Node3D:
	var out := Node3D.new()
	var white := paint("pod white", Color(0.82, 0.84, 0.85), 0.15, 0.42)
	var dark := paint("pod dark", Color(0.075, 0.085, 0.1), 0.5, 0.45)
	var orange := paint("pod orange", Color(0.95, 0.42, 0.1), 0.1, 0.45)
	var window := paint("pod window", Color(0.03, 0.06, 0.085), 0.6, 0.08)
	add(out, shape("pod shield", func() -> Mesh: return turned([Vector2(0.0, 0.1), Vector2(0.34, 0.12), Vector2(0.62, 0.2), Vector2(0.78, 0.34), Vector2(0.8, 0.42), Vector2(0.74, 0.44)])), dark)
	add(out, shape("pod hull", func() -> Mesh: return turned([Vector2(0.72, 0.44), Vector2(0.8, 0.46), Vector2(0.835, 0.7), Vector2(R, 1.0), Vector2(R, 1.12)])), white)
	add(out, shape("pod belt", func() -> Mesh: return turned([Vector2(R, 1.12), Vector2(R + 0.015, 1.125), Vector2(R + 0.015, 1.195), Vector2(R, 1.2)])), orange)
	add(out, shape("pod glass", func() -> Mesh: return turned([Vector2(R - 0.02, 1.2), Vector2(R - 0.025, 1.4), Vector2(0.78, 1.7), Vector2(0.7, 1.95)])), window)
	add(out, shape("pod cap", func() -> Mesh: return turned([Vector2(0.71, 1.94), Vector2(0.7, 1.99), Vector2(0.58, 2.2), Vector2(0.4, 2.36), Vector2(0.3, 2.4), Vector2(0.28, 2.5), Vector2(0.18, 2.52), Vector2(0.0, 2.53)])), white)
	add(out, shape("pod ring", func() -> Mesh: return turned([Vector2(0.32, 2.38), Vector2(0.335, 2.385), Vector2(0.335, 2.43), Vector2(0.31, 2.44)])), shine("pod lamp", Color(0.5, 0.88, 1.0), 2.6), Transform3D.IDENTITY, false)
	# Posts over the glass, and fins that carry the thrusters.
	for i in 6:
		var way := TAU * (i + 0.5) / 6.0
		var post := box(out, Vector3(0.085, 0.8, 0.05), Vector3(sin(way) * 0.795, 1.56, cos(way) * 0.795), white, way)
		post.rotate_object_local(Vector3.RIGHT, -0.17)
	for i in 3: # none of them in front of the door
		var way := TAU * i / 3.0 + PI / 3.0
		var arm := Vector3(sin(way), 0, cos(way))
		box(out, Vector3(0.16, 0.62, 0.14), arm * 0.86 + Vector3(0, 0.62, 0), dark, way)
		add(out, shape("pod nozzle", func() -> Mesh: return turned([Vector2(0.09, 0.0), Vector2(0.075, 0.16), Vector2(0.05, 0.2)])), dark, Transform3D(Basis.IDENTITY, arm * 0.86 + Vector3(0, 0.16, 0)))
	# Warm light in the front window, behind it a seat back and the two consoles.
	add(out, shape("pod inside", func() -> Mesh: return turned([Vector2(0.835, 1.26), Vector2(0.83, 1.42), Vector2(0.795, 1.7), Vector2(0.735, 1.88)], -0.43, 0.43)), shine("pod inside", Color(1.0, 0.72, 0.42), 0.55), Transform3D.IDENTITY, false)
	var seat := box(out, Vector3(0.3, 0.36, 0.02), Vector3(0, 1.42, 0.83), dark)
	seat.rotation.x = -0.12
	for side: float in [-0.23, 0.23]:
		box(out, Vector3(0.12, 0.13, 0.02), Vector3(side, 1.31, 0.815), dark, side)
	# A step, and a handle by the door.
	box(out, Vector3(0.5, 0.05, 0.2), Vector3(0, 0.4, 0.86), dark)
	box(out, Vector3(0.05, 0.22, 0.05), Vector3(0.3, 0.86, 0.85), orange, 0.33)
	# The door: a raised frame with a lit edge.
	add(out, shape("pod door", func() -> Mesh: return turned([Vector2(0.815, 0.5), Vector2(0.86, 0.75), Vector2(0.868, 1.02), Vector2(0.866, 1.11)], -0.42, 0.42)), white)
	for side in [-0.44, 0.44]:
		add(out, shape("pod seam %.2f" % side, func() -> Mesh: return turned([Vector2(0.822, 0.5), Vector2(0.866, 0.75), Vector2(0.872, 1.02), Vector2(0.87, 1.11)], side - 0.018, side + 0.018)), shine("pod lamp", Color(0.5, 0.88, 1.0), 2.6), Transform3D.IDENTITY, false)
	return out


## Flames under a pod, a lamp and its sound. Give it to burn() with a power from 0 to 1.
static func dress(pod_node: Node3D) -> void:
	var flames := []
	for i in 4:
		var way := TAU * i / 3.0 + PI / 3.0
		var arm := Vector3(sin(way), 0, cos(way)) * 0.86 if i < 3 else Vector3.ZERO
		var flame := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.13 if i < 3 else 0.62
		cone.bottom_radius = 0.0
		cone.height = 1.0
		cone.cap_top = false
		cone.radial_segments = 16
		flame.mesh = cone
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		glow.albedo_color = Color.WHITE
		flame.material_override = fire(Color(1.0, 0.82, 0.55), Color(1.0, 0.36, 0.08), 0.95 if i < 3 else 0.7)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.set_meta("root", arm + Vector3(0, 0.17 if i < 3 else 0.14, 0))
		flame.set_meta("long", 2.2 if i < 3 else 4.0)
		pod_node.add_child(flame)
		flames.append(flame)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.6, 0.28)
	lamp.omni_range = 14.0
	lamp.position = Vector3(0, -0.6, 0)
	lamp.light_energy = 0.0
	pod_node.add_child(lamp)
	pod_node.add_child(_smoke())
	pod_node.set_meta("smoke", pod_node.get_child(-1))
	pod_node.set_meta("flames", flames)
	pod_node.set_meta("lamp", lamp)


## A flame that is white where it leaves the nozzle, coloured along the way and gone at its end.
static func fire(hot: Color, cool: Color, strength: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	if not _made.has("fire"):
		var code := Shader.new()
		code.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;\nuniform vec3 hot : source_color;\nuniform vec3 cool : source_color;\nuniform float strength;\nvarying float down;\nvoid vertex() { down = 0.5 - VERTEX.y; }\nvoid fragment() {\n\tfloat face = abs(dot(normalize(NORMAL), normalize(VIEW)));\n\tfloat edge = smoothstep(0.05, 0.75, face);\n\tfloat ripple = 0.85 + 0.15 * sin(down * 26.0 - TIME * 60.0);\n\tALBEDO = mix(hot, cool, smoothstep(0.0, 0.55, down)) * (2.4 - down * 1.6);\n\tALPHA = strength * edge * ripple * pow(1.0 - clamp(down, 0.0, 1.0), 1.3);\n}\n"
		_made.fire = code
	made.shader = _made.fire
	made.set_shader_parameter("hot", hot)
	made.set_shader_parameter("cool", cool)
	made.set_shader_parameter("strength", strength)
	return made


## Puffs that stay behind a pod near the ground.
static func _smoke() -> GPUParticles3D:
	var out := GPUParticles3D.new()
	out.amount = 36
	out.lifetime = 2.2
	out.local_coords = false
	out.emitting = false
	out.visibility_aabb = AABB(Vector3(-20, -60, -20), Vector3(40, 80, 40))
	var how := ParticleProcessMaterial.new()
	how.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	how.emission_sphere_radius = 0.4
	how.direction = Vector3(0, -1, 0)
	how.spread = 40.0
	how.initial_velocity_min = 2.5
	how.initial_velocity_max = 5.5
	how.damping_min = 2.0
	how.damping_max = 3.5
	how.gravity = Vector3(0, 0.5, 0)
	how.scale_min = 0.8
	how.scale_max = 1.6
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	how.scale_curve = CurveTexture.new()
	(how.scale_curve as CurveTexture).curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.86, 0.72, 0.5))
	fade.set_color(1, Color(0.8, 0.8, 0.82, 0.0))
	how.color_ramp = GradientTexture1D.new()
	(how.color_ramp as GradientTexture1D).gradient = fade
	out.process_material = how
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	var puff := StandardMaterial3D.new()
	puff.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	puff.vertex_color_use_as_albedo = true
	puff.proximity_fade_enabled = true
	puff.proximity_fade_distance = 0.8
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	soft.gradient = Gradient.new()
	soft.gradient.set_color(0, Color(1, 1, 1, 1))
	soft.gradient.set_color(1, Color(1, 1, 1, 0))
	puff.albedo_texture = soft
	quad.material = puff
	out.draw_pass_1 = quad
	out.position.y = 0.2
	return out


## What a pod docks at: a lit ring on the stern of a ship with lamps that show the way in. It is seen from +Z.
static func hatch() -> Node3D:
	var out := Node3D.new()
	var steel := paint("station steel", Color(0.24, 0.27, 0.31), 0.6, 0.42)
	var dark := paint("pod dark", Color(0.075, 0.085, 0.1), 0.5, 0.45)
	var flat := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	add(out, shape("hatch collar", func() -> Mesh: return turned([Vector2(1.95, -1.2), Vector2(1.95, 0.0), Vector2(1.85, 0.16), Vector2(1.45, 0.16), Vector2(1.38, 0.0), Vector2(1.38, -0.5)])), steel, flat)
	add(out, shape("hatch ring", func() -> Mesh: return turned([Vector2(1.66, 0.162), Vector2(1.64, 0.2), Vector2(1.52, 0.2), Vector2(1.5, 0.162)])), shine("hatch ring", Color(0.7, 0.96, 1.0), 3.0), flat, false)
	add(out, shape("hatch door", func() -> Mesh: return turned([Vector2(1.38, -0.4), Vector2(0.9, -0.3), Vector2(0.0, -0.3)])), dark, flat)
	for i in 6:
		box(out, Vector3(0.05, 1.3, 0.04), Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0) * 0.68 + Vector3(0, 0, -0.29), steel).rotation.z = TAU * i / 6.0 + PI * 0.5
	add(out, shape("hatch eye", func() -> Mesh: return turned([Vector2(0.3, -0.27), Vector2(0.0, -0.25)])), shine("hatch eye", Color(0.4, 1.0, 0.65), 2.2), flat, false)
	var lamps := []
	for i in 4:
		var way := TAU * (i + 0.5) / 4.0
		var lamp := box(out, Vector3(0.5, 0.16, 0.16), Vector3(cos(way), sin(way), 0) * 2.2 + Vector3(0, 0, 0.1), shine("hatch lamp %d" % (i % 2), Color(1.0, 0.62, 0.15), 3.5))
		lamp.rotation.z = way + PI * 0.5
		lamps.append(lamp)
	var light := OmniLight3D.new()
	light.position = Vector3(0, 0, 2.2)
	light.light_color = Color(0.75, 0.93, 1.0)
	light.light_energy = 1.6
	light.omni_range = 9.0
	out.add_child(light)
	out.set_meta("lamps", lamps)
	return out


static func blink(node: Node3D, time: float) -> void:
	for i in 4:
		(node.get_meta("lamps")[i] as Node3D).visible = fposmod(time * 1.6 + (i % 2) * 0.5, 1.0) < 0.55


static func burn(pod_node: Node3D, power: float) -> void:
	var smoke: GPUParticles3D = pod_node.get_meta("smoke", null)
	if smoke != null:
		smoke.emitting = power > 0.05 and pod_node.is_visible_in_tree()
	for flame: MeshInstance3D in pod_node.get_meta("flames", []):
		flame.visible = power > 0.02
		var long := maxf(0.05, float(flame.get_meta("long")) * power * randf_range(0.9, 1.08))
		flame.scale = Vector3(1, long, 1)
		flame.position = (flame.get_meta("root") as Vector3) - Vector3(0, long * 0.5, 0)
	var lamp: OmniLight3D = pod_node.get_meta("lamp", null)
	if lamp != null:
		lamp.light_energy = power * randf_range(6.0, 8.0)


# --- the station -------------------------------------------------------------------------------

static func dress_station(station: Node3D) -> void:
	var white := paint("pod white", Color(0.82, 0.84, 0.85), 0.15, 0.42)
	var steel := paint("station steel", Color(0.24, 0.27, 0.31), 0.6, 0.42)
	var dark := paint("pod dark", Color(0.075, 0.085, 0.1), 0.5, 0.45)
	var orange := paint("pod orange", Color(0.95, 0.42, 0.1), 0.1, 0.45)
	var lit := shine("pod lamp", Color(0.5, 0.88, 1.0), 2.6)
	var tall: float = station.TALL
	for x: float in station.tubes:
		var tube := Node3D.new()
		tube.position = Vector3(x, 0, station.tube_z)
		station.add_child(tube)
		# Foot and collar, a back of steel, glass round the rest, and three rails that throw the pod.
		add(tube, shape("tube foot", func() -> Mesh: return turned([Vector2(1.12, -0.4), Vector2(1.12, 0.05), Vector2(1.06, 0.12), Vector2(0.96, 0.12), Vector2(0.94, 0.02), Vector2(0.94, -0.4)])), steel)
		add(tube, shape("tube well", func() -> Mesh: return turned([Vector2(0.94, -3.2), Vector2(0.94, 0.05)], 0.0, TAU, true)), dark, Transform3D.IDENTITY, false)
		add(tube, shape("tube step", func() -> Mesh: return turned([Vector2(1.065, 0.122), Vector2(1.0, 0.124)], -0.5, 0.5)), lit, Transform3D.IDENTITY, false)
		add(tube, shape("tube back", func() -> Mesh: return turned([Vector2(1.06, 0.12), Vector2(1.06, tall)], 2.1, TAU - 2.1)), white)
		add(tube, shape("tube back in", func() -> Mesh: return turned([Vector2(1.02, 0.12), Vector2(1.02, tall)], 2.1, TAU - 2.1, true)), steel)
		for half: Array in [[0.56, 2.1], [TAU - 2.1, TAU - 0.56]]:
			add(tube, shape("tube glass %.1f" % half[0], func() -> Mesh: return turned([Vector2(1.03, 0.12), Vector2(1.03, tall - 0.3)], half[0], half[1])), glass(), Transform3D.IDENTITY, false)
		add(tube, shape("tube over door", func() -> Mesh: return turned([Vector2(1.03, 2.75), Vector2(1.03, tall - 0.3)], -0.56, 0.56)), glass(), Transform3D.IDENTITY, false)
		add(tube, shape("tube lintel", func() -> Mesh: return turned([Vector2(0.99, 2.62), Vector2(1.1, 2.64), Vector2(1.1, 2.86), Vector2(0.99, 2.88)], -0.6, 0.6)), white)
		add(tube, shape("tube collar", func() -> Mesh: return turned([Vector2(1.0, tall - 0.34), Vector2(1.12, tall - 0.3), Vector2(1.15, tall - 0.05), Vector2(1.1, tall), Vector2(1.0, tall)])), white)
		add(tube, shape("tube collar in", func() -> Mesh: return turned([Vector2(1.0, tall - 0.34), Vector2(1.0, tall)], 0.0, TAU, true)), dark)
		add(tube, shape("tube band", func() -> Mesh: return turned([Vector2(1.137, tall - 0.24), Vector2(1.158, tall - 0.23), Vector2(1.162, tall - 0.16), Vector2(1.145, tall - 0.15)])), orange)
		for way: float in [0.6, PI, TAU - 0.6]:
			box(tube, Vector3(0.13, tall - 0.2, 0.1), Vector3(sin(way) * 1.04, tall * 0.5, cos(way) * 1.04), steel, way)
		var rail := box(tube, Vector3(0.05, tall - 0.5, 0.03), Vector3(0, tall * 0.5, -0.985), shine("rail", Color(1.0, 0.62, 0.25), 1.6))
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The door slides round the tube.
		var door := Node3D.new()
		tube.add_child(door)
		add(door, shape("tube door", func() -> Mesh: return turned([Vector2(0.985, 0.13), Vector2(0.985, 2.63)], -0.57, 0.57)), glass(), Transform3D.IDENTITY, false)
		for side: float in [-0.55, 0.55]:
			box(door, Vector3(0.06, 2.5, 0.05), Vector3(sin(side) * 0.985, 1.38, cos(side) * 0.985), white, side)
		var lamp := add(tube, shape("tube sign", func() -> Mesh: return turned([Vector2(1.112, 2.69), Vector2(1.118, 2.7), Vector2(1.118, 2.8), Vector2(1.112, 2.81)], -0.34, 0.34)), Art.tint(Color(0.35, 1.0, 0.6), 2.4), Transform3D.IDENTITY, false)
		var ready_pod := pod()
		tube.add_child(ready_pod)
		ready_pod.position.y = 0.12
		station.looks.append({"door": door, "lamp": lamp, "pod": ready_pod, "open": 1.0})
	# A beam ties the tubes of a side together, with a light underneath.
	if station.tubes.size() > 2:
		for side: float in [-1.0, 1.0]:
			box(station, Vector3(4.2, 0.28, 0.34), Vector3(side * 4.75, 3.35, station.tube_z - 1.12), steel)
			box(station, Vector3(4.2, 0.5, 0.5), Vector3(side * 4.75, 0.25, station.tube_z - 1.2), steel)
	for x: float in station.desks():
		_desk(station, x, white, steel, orange)
	var name_board := Label3D.new()
	name_board.text = "PODS TO ORBIT"
	name_board.font_size = 96
	name_board.pixel_size = 0.0042
	name_board.modulate = Color(0.75, 0.95, 1.0)
	name_board.outline_size = 0
	var over := 4.95
	if station.tubes.size() > 2:
		box(station, Vector3(3.5, 0.72, 0.16), Vector3(0, over, station.tube_z), dark)
		for side: float in [-1.0, 1.0]:
			box(station, Vector3(0.14, over + 0.5, 0.2), Vector3(side * 1.45, (over + 0.3) * 0.5, station.tube_z - 0.1), steel)
		name_board.position = Vector3(0, over, station.tube_z + 0.09)
	else:
		box(station, Vector3(2.7, 0.6, 0.14), Vector3(0, over, station.tube_z), dark)
		name_board.pixel_size = 0.0034
		name_board.position = Vector3(0, over, station.tube_z + 0.08)
	station.add_child(name_board)


static func _desk(station: Node3D, x: float, white: Material, steel: Material, orange: Material) -> void:
	var desk := Node3D.new()
	desk.position = Vector3(x, 0, station.desk_z)
	station.add_child(desk)
	add(desk, shape("desk foot", func() -> Mesh: return turned([Vector2(0.44, 0.0), Vector2(0.42, 0.06), Vector2(0.2, 0.12), Vector2(0.15, 0.3), Vector2(0.15, 0.86), Vector2(0.26, 0.96)])), white)
	add(desk, shape("desk band", func() -> Mesh: return turned([Vector2(0.155, 0.5), Vector2(0.165, 0.51), Vector2(0.165, 0.57), Vector2(0.155, 0.58)])), orange)
	# Steep enough to be read over somebody's shoulder.
	var slab := box(desk, Vector3(1.0, 0.07, 0.66), Vector3(0, 1.17, 0.0), steel)
	slab.rotation.x = 0.87
	add(desk, shape("desk neck", func() -> Mesh: return turned([Vector2(0.15, 0.9), Vector2(0.12, 1.16)])), white)
	# A little pod of light turns above it.
	var sign := Node3D.new()
	sign.position = Vector3(0, 1.62, -0.12)
	desk.add_child(sign)

	add(sign, shape("desk sign", func() -> Mesh: return turned([Vector2(0.0, 0.0), Vector2(0.12, 0.05), Vector2(0.155, 0.18), Vector2(0.155, 0.28), Vector2(0.12, 0.42), Vector2(0.05, 0.5), Vector2(0.0, 0.51)], 0.0, TAU, false, 20)), Art.tint(Color(0.45, 0.95, 1.0, 0.5), 1.6), Transform3D.IDENTITY, false)
	for i in 3:
		add(sign, shape("desk arrow", func() -> Mesh: return turned([Vector2(0.0, 0.62), Vector2(0.07, 0.56), Vector2(0.0, 0.58)], 0.0, TAU, false, 3)), Art.tint(Color(1.0, 0.7, 0.3), 2.0), Transform3D(Basis.IDENTITY, Vector3(0, i * 0.09, 0)), false)
	var screen := PlaneMesh.new()
	screen.size = Vector2(0.82, 0.5)
	screen.size = Vector2(0.92, 0.58)
	var face := add(desk, screen, shine("desk screen", Color(0.04, 0.34, 0.46), 1.3), Transform3D(Basis(Vector3.RIGHT, 0.87), Vector3(0, 1.17 + 0.0365 * cos(0.87), 0.0365 * sin(0.87))), false)
	var words := Label3D.new()
	words.text = "CALL A POD"
	words.font_size = 72
	words.pixel_size = 0.0021
	words.position = Vector3(0, 0.004, -0.06)
	words.rotation.x = -PI * 0.5
	words.modulate = Color(0.7, 0.97, 1.0)
	face.add_child(words)
	var sub := words.duplicate() as Label3D
	sub.text = str(station.title).to_upper() + "  >  ORBIT"
	sub.font_size = 34
	sub.position.z = 0.1
	sub.modulate = Color(1.0, 0.72, 0.38)
	face.add_child(sub)


## Moves doors and waiting pods. rides are the ones of this station: a pod that waits sinks out of the way before
## another one comes down, and the next one rises when a pod has left.
static func step_station(station: Node3D, rides: Array, now: float, delta: float, Path: GDScript) -> void:
	for i in station.looks.size():
		var part: Dictionary = station.looks[i]
		var low := 0.0
		var shown := true
		var open := 1.0
		for ride: Dictionary in rides:
			if int(ride.tube) != i:
				continue
			var begin := float(ride.start)
			if bool(ride.up):
				if now < begin + 1.0:
					shown = shown and false
				else:
					low = minf(low, -3.0 * (1.0 - smoothstep(begin + 1.0, begin + 1.9, now)))
				if now < begin + 1.7:
					open = 0.0
			else:
				var end: float = begin + Path.DOWN_SEC
				if now > end - 1.6 and now < end:
					shown = false
				elif now > end - 2.8 and now < end:
					low = minf(low, -3.0 * smoothstep(end - 2.8, end - 1.7, now))
				if now > end - 3.6 and now < end:
					open = 0.0
		part.open = move_toward(float(part.open), open, delta * 1.5)
		var turn: float = smoothstep(0.0, 1.0, float(part.open))
		(part.door as Node3D).rotation.y = turn * 1.14
		(part.pod as Node3D).visible = shown and low > -2.95
		(part.pod as Node3D).position.y = 0.12 + low
		var color := Color(0.35, 1.0, 0.6) if open > 0.5 else Color(1.0, 0.5, 0.15)
		var glow := (part.lamp as MeshInstance3D).material_override as StandardMaterial3D
		if glow.emission != color:
			glow.emission = color
			glow.albedo_color = color


# --- inside ------------------------------------------------------------------------------------

## The windows from inside: only seen at a flat angle, so they never tint what is outside.
static func _pane() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = Shader.new()
	made.shader.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;\nvoid fragment() {\n\tfloat edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);\n\tALBEDO = vec3(0.55, 0.8, 1.0);\n\tALPHA = edge * 0.22;\n}\n"
	return made


## The cabin round a rider. They look along -Z from (0, 1.45, 0.3).
static func cabin() -> Node3D:
	var out := Node3D.new()
	var pale := paint("cabin pale", Color(0.62, 0.65, 0.68), 0.1, 0.6)
	var dark := paint("cabin dark", Color(0.1, 0.115, 0.135), 0.2, 0.7)
	var pad := paint("cabin pad", Color(0.2, 0.125, 0.09), 0.0, 0.85)
	var lit := shine("cabin lamp", Color(0.6, 0.9, 1.0), 1.7)
	add(out, turned([Vector2(0.0, 0.32), Vector2(0.86, 0.32), Vector2(0.98, 0.5)], 0.0, TAU, true, 56), dark)
	add(out, turned([Vector2(0.98, 0.5), Vector2(1.03, 0.78), Vector2(1.03, 0.9), Vector2(0.97, 0.94), Vector2(0.97, 0.99)], 0.0, TAU, true, 56), pale)
	add(out, turned([Vector2(0.97, 0.99), Vector2(1.03, 1.005)], 0.0, TAU, true, 56), lit)
	# Behind the rider there is no window but a padded wall.
	add(out, turned([Vector2(1.03, 1.0), Vector2(1.02, 1.5), Vector2(0.92, 1.95)], -1.0, 1.0, true, 56), pale)
	add(out, turned([Vector2(0.95, 0.9), Vector2(0.94, 1.5), Vector2(0.88, 1.85)], -0.5, 0.5, true, 56), pad)
	add(out, turned([Vector2(0.92, 1.95), Vector2(0.86, 1.97), Vector2(0.84, 2.03), Vector2(0.62, 2.24), Vector2(0.0, 2.36)], 0.0, TAU, true, 56), pale)
	add(out, turned([Vector2(0.6, 2.235), Vector2(0.56, 2.26)], 0.0, TAU, true, 56), lit)
	for way: float in [1.0, 1.72, 2.52, TAU - 2.52, TAU - 1.72, TAU - 1.0]:
		var post := box(out, Vector3(0.075, 0.98, 0.075), Vector3(sin(way) * 0.985, 1.48, cos(way) * 0.985), pale, way)
		post.rotate_object_local(Vector3.RIGHT, -0.1)
	# Panes with a little shine, seams in the wall, and an orange band like the one outside.
	add(out, turned([Vector2(1.0, 1.0), Vector2(0.99, 1.5), Vector2(0.9, 1.95)], 1.02, TAU - 1.02, true, 56), _pane(), Transform3D.IDENTITY, false)
	var orange := paint("cabin orange", Color(0.86, 0.36, 0.09), 0.1, 0.55)
	var steel := paint("station steel", Color(0.24, 0.27, 0.31), 0.6, 0.42)
	var keys := StandardMaterial3D.new() # one of its own: it changes with the ride
	keys.emission_enabled = true
	keys.albedo_color = Color(1.0, 0.6, 0.2)
	keys.emission = keys.albedo_color
	keys.emission_energy_multiplier = 1.5
	out.set_meta("keys", keys)
	add(out, turned([Vector2(1.022, 0.7), Vector2(1.024, 0.735)], 0.0, TAU, true, 56), orange)
	for i in 14:
		var seam := TAU * (i + 0.5) / 14.0
		box(out, Vector3(0.012, 0.19, 0.012), Vector3(sin(seam) * 1.024, 0.84, cos(seam) * 1.024), dark, seam)
	for way: float in [1.0, 1.72, 2.52, TAU - 2.52, TAU - 1.72, TAU - 1.0]: # where the frame is bolted to the wall
		box(out, Vector3(0.15, 0.07, 0.05), Vector3(sin(way) * 0.975, 1.02, cos(way) * 0.975), dark, way)
		box(out, Vector3(0.13, 0.06, 0.05), Vector3(sin(way) * 0.9, 1.93, cos(way) * 0.9), dark, way)
	# A console and a grip on both sides, and a rail to hold on to overhead.
	for side: float in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * 0.7, 0.96, -0.5)
		arm.rotation = Vector3(0.18, side * -0.85, 0)
		out.add_child(arm)
		box(arm, Vector3(0.24, 0.05, 0.3), Vector3.ZERO, dark)
		box(arm, Vector3(0.26, 0.02, 0.32), Vector3(0, -0.03, 0), pale)
		for row in 3:
			for column in 3:
				var color: Color = [Color(0.4, 0.95, 1.0), Color(1.0, 0.6, 0.2), Color(0.4, 1.0, 0.6)][(row * 2 + column + int(side > 0.0)) % 3]
				if side > 0.0 and column == 2: # a lever on the right instead of a third row of keys
					continue
				box(arm, Vector3(0.034, 0.012, 0.024), Vector3((column - 1) * 0.06, 0.03, (row - 1) * 0.055 - 0.05), keys if (row + column) % 2 == 0 else shine("cabin key %d" % ((row * 2 + column) % 3), color, 0.3))
		if side > 0.0:
			box(arm, Vector3(0.012, 0.004, 0.17), Vector3(0.075, 0.027, -0.03), pale)
			box(arm, Vector3(0.018, 0.07, 0.018), Vector3(0.075, 0.055, -0.07), steel)
			box(arm, Vector3(0.05, 0.026, 0.026), Vector3(0.075, 0.095, -0.07), orange)
		# The belts that hold the rider, seen at the lower edge.
		var belt := box(out, Vector3(0.055, 0.008, 0.62), Vector3(side * 0.135, 1.08, 0.02), pad)
		belt.rotation = Vector3(0.5, side * 0.16, 0)
		var clip := box(out, Vector3(0.075, 0.02, 0.06), Vector3(side * 0.115, 1.0, -0.13), steel)
		clip.rotation = belt.rotation
		box(arm, Vector3(0.12, 0.016, 0.02), Vector3(0, 0.034, 0.12), orange)
		# A grip between two sockets on the ceiling.
		for end: float in [-0.52, -0.16]:
			box(out, Vector3(0.06, 0.14, 0.05), Vector3(side * 0.52, 2.08, end), dark, side * -0.35)
		box(out, Vector3(0.032, 0.032, 0.36), Vector3(side * 0.52, 2.03, -0.34), orange)
	# Seams in the ceiling and a warning over the window.
	for i in 6:
		var seam := box(out, Vector3(0.01, 0.006, 0.3), Vector3(sin(TAU * i / 6.0) * 0.72, 2.135, cos(TAU * i / 6.0) * 0.72), dark, TAU * i / 6.0)
		seam.rotate_object_local(Vector3.RIGHT, 0.76)
	var notice := Label3D.new()
	notice.text = "KEEP BELTS CLOSED UNTIL THE LAMP IS GREEN"
	notice.font_size = 32
	notice.pixel_size = 0.0007
	notice.position = Vector3(0, 1.985, -0.845)
	notice.rotation.x = 0.35
	notice.outline_size = 0
	notice.modulate = Color(0.95, 0.5, 0.15)
	out.add_child(notice)
	# The panel under the front window.
	var slab := box(out, Vector3(0.62, 0.05, 0.24), Vector3(0, 0.99, -0.78), dark)
	slab.rotation.x = 0.5
	var screen := PlaneMesh.new()
	screen.size = Vector2(0.54, 0.18)
	var face := add(out, screen, shine("cabin screen", Color(0.02, 0.1, 0.14), 0.7), Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 1.018, -0.766)), false)
	for row: Array in [["title", -0.052, 30, Color(1.0, 0.72, 0.38)], ["big", -0.004, 72, Color(0.75, 0.97, 1.0)], ["small", 0.044, 22, Color(0.6, 0.8, 0.88)]]:
		var words := Label3D.new()
		words.font_size = row[2]
		words.pixel_size = 0.0011
		words.position = Vector3(0, 0.003, row[1])
		words.rotation.x = -PI * 0.5
		words.modulate = row[3]
		words.outline_size = 0
		face.add_child(words)
		out.set_meta(row[0], words)
	# From the world on the left to the ship on the right, and where the pod is.
	box(face, Vector3(0.42, 0.001, 0.003), Vector3(0, 0.003, 0.072), shine("cabin way", Color(0.35, 0.6, 0.7), 0.6))
	for end: float in [-0.21, 0.21]:
		box(face, Vector3(0.008, 0.001, 0.014), Vector3(end, 0.003, 0.072), shine("cabin way", Color(0.35, 0.6, 0.7), 0.6))
	out.set_meta("dot", box(face, Vector3(0.018, 0.002, 0.012), Vector3(-0.21, 0.004, 0.072), shine("cabin dot", Color(1.0, 0.7, 0.3), 2.2)))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.0, 0.1)
	light.light_color = Color(0.8, 0.92, 1.0)
	light.light_energy = 0.55
	light.omni_range = 2.2
	out.add_child(light)
	return out
