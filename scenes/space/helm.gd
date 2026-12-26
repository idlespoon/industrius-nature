extends Node3D

## The dashboard round the pilot: a hood against glare, a slanted panel with three working screens, switches, and
## a throttle that moves with the engines. Its middle is the pilot's eye, forward is -Z.

const Screen = preload("res://scenes/space/helm_screen.gd")

const HALF_ARC := 78.0 ## Degrees to each side.
const STEPS := 52
const FACE_TILT := 33.0 ## How far the panel leans back from lying flat, in degrees.
const FACE_R := 1.335
const FACE_Y := -0.715
## The cut through the dashboard, from the panel's lower edge over the hood to the floor: [away from the eye, height].
const PANEL := [Vector2(1.12, -0.85), Vector2(1.5, -0.6)]
const HOOD := [Vector2(1.5, -0.6), Vector2(1.49, -0.535), Vector2(1.47, -0.515), Vector2(1.48, -0.5), Vector2(1.53, -0.49), Vector2(1.72, -0.5), Vector2(1.95, -0.58), Vector2(2.1, -0.75), Vector2(2.12, -1.78)]
const SKIRT := [Vector2(1.5, -1.78), Vector2(1.46, -1.05), Vector2(1.16, -0.93), Vector2(1.115, -0.9), Vector2(1.11, -0.87), Vector2(1.12, -0.85)]
const LIP := [Vector2(1.478, -0.53), Vector2(1.462, -0.518)]

var slot := -1
var _lever: Node3D
var _screens := []
var _ports := []
var _wait := 0.0


func _ready() -> void:
	var shell := _material(Color(0.055, 0.062, 0.075), 0.42, 0.62, 5.0)
	var hood := _material(Color(0.022, 0.023, 0.026), 0.0, 0.92, 14.0)
	_sweep(PANEL, shell)
	_sweep(HOOD, hood)
	_sweep(SKIRT, shell)
	_sweep(LIP, _glow(Color(0.25, 0.75, 1.0), 1.3), 74.0)
	_cap(shell)
	for i in 3:
		_screen(["engines", "course", "ship"][i], [-34.0, 0.0, 34.0][i])
	_switches()
	_build_lever()
	var light := OmniLight3D.new()
	light.position = Vector3(0, -0.42, -1.0)
	light.light_color = Color(0.45, 0.8, 1.0)
	light.light_energy = 0.22
	light.omni_range = 1.7
	add_child(light)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not Fleet.ships.has(slot):
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(global_position) > 9.0:
		return
	var data: Dictionary = Fleet.ships[slot]
	_lever.rotation.x = lerpf(_lever.rotation.x, lerpf(0.55, -0.55, clampf(_screens[0].thrust(data), 0.0, 1.0)), 1.0 - exp(-9.0 * delta))
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.066
	for i in 3:
		_screens[i].data = data
		_screens[i].queue_redraw()
		_ports[i].render_target_update_mode = SubViewport.UPDATE_ONCE


# --- parts -------------------------------------------------------------------------------------

func _material(color: Color, metal: float, rough: float, grain: float) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = color
	out.metallic = metal
	out.roughness = rough
	out.uv1_triplanar = true
	out.uv1_scale = Vector3.ONE * grain
	var noise := FastNoiseLite.new()
	noise.frequency = 0.09
	var texture := NoiseTexture2D.new()
	texture.seamless = true
	texture.width = 256
	texture.height = 256
	texture.as_normal_map = true
	texture.bump_strength = 1.6
	texture.noise = noise
	out.normal_enabled = true
	out.normal_scale = 0.35
	out.normal_texture = texture
	return out


func _glow(color: Color, energy: float) -> StandardMaterial3D:
	var out := StandardMaterial3D.new()
	out.albedo_color = Color.BLACK
	out.emission_enabled = true
	out.emission = color
	out.emission_energy_multiplier = energy
	return out


func _at(angle: float, cut: Vector2) -> Vector3:
	return Vector3(sin(angle) * cut.x, cut.y, -cos(angle) * cut.x)


## Draws a cut round the pilot. Edges stay sharp where the cut turns by more than 40 degrees.
func _sweep(cut: Array, material: Material, half := HALF_ARC) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := []
	for i in cut.size() - 1:
		var way: Vector2 = (cut[i + 1] - cut[i]).normalized()
		faces.append(Vector2(-way.y, way.x))
	for i in faces.size():
		var normals := [faces[i], faces[i]]
		if i > 0 and faces[i].dot(faces[i - 1]) > 0.766:
			normals[0] = (faces[i] + faces[i - 1]).normalized()
		if i < faces.size() - 1 and faces[i].dot(faces[i + 1]) > 0.766:
			normals[1] = (faces[i] + faces[i + 1]).normalized()
		for k in STEPS:
			var a := deg_to_rad(lerpf(-half, half, float(k) / STEPS))
			var b := deg_to_rad(lerpf(-half, half, float(k + 1) / STEPS))
			for corner: Array in [[a, 0], [a, 1], [b, 1], [a, 0], [b, 1], [b, 0]]:
				tool.set_normal(_at(corner[0], normals[corner[1]]))
				tool.add_vertex(_at(corner[0], cut[i + corner[1]]))
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	part.material_override = material
	add_child(part)


## Closes both ends.
func _cap(material: Material) -> void:
	var edge := PackedVector2Array()
	for point: Vector2 in HOOD + SKIRT.slice(0, -1):
		edge.append(point)
	edge.append(PANEL[0])
	var index := Geometry2D.triangulate_polygon(edge)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var angle := deg_to_rad(HALF_ARC * side)
		for i in index:
			tool.set_normal(Vector3(cos(angle), 0, sin(angle)) * side)
			tool.add_vertex(_at(angle, edge[i]))
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	var both := material.duplicate() as StandardMaterial3D
	both.cull_mode = BaseMaterial3D.CULL_DISABLED
	part.material_override = both
	add_child(part)


## A frame that lies on the panel, facing the eye.
func _on_panel(angle_deg: float, along := 0.0, lift := 0.0) -> Transform3D:
	var angle := deg_to_rad(angle_deg)
	var turn := Basis(Vector3.UP, -angle) * Basis(Vector3.RIGHT, deg_to_rad(FACE_TILT))
	var spot := _at(angle, Vector2(FACE_R, FACE_Y))
	return Transform3D(turn, spot + turn * Vector3(0, lift, -along))


func _screen(kind: String, angle: float) -> void:
	var port := SubViewport.new()
	port.size = Screen.SIZE
	port.disable_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face: Control = Screen.new()
	face.kind = kind
	face.size = Screen.SIZE
	port.add_child(face)
	add_child(port)
	_ports.append(port)
	_screens.append(face)
	var frame := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.63, 0.1, 0.385)
	frame.mesh = box
	frame.material_override = _material(Color(0.1, 0.11, 0.13), 0.7, 0.38, 8.0)
	frame.transform = _on_panel(angle, 0.0, 0.0)
	add_child(frame)
	var glass := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.595, 0.35)
	glass.mesh = plane
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.004, 0.006, 0.01)
	paint.roughness = 0.12
	paint.metallic_specular = 0.6
	paint.emission_enabled = true
	paint.emission_texture = port.get_texture()
	paint.emission_energy_multiplier = 1.15
	glass.material_override = paint
	glass.transform = _on_panel(angle, 0.0, 0.0515)
	add_child(glass)


## Rows of small lit keys and a pair of dials between the screens.
func _switches() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var keys := MultiMesh.new()
	keys.transform_format = MultiMesh.TRANSFORM_3D
	keys.use_colors = true
	var cap := BoxMesh.new()
	cap.size = Vector3(0.026, 0.014, 0.018)
	keys.mesh = cap
	var spots := []
	for side: float in [-1.0, 1.0]:
		for column: float in [15.3, 17.0, 18.7]:
			for row in 7:
				if side < 0.0 and row < 4: # the throttle stands here
					continue
				spots.append(_on_panel(side * column, -0.13 + row * 0.042, 0.006))
		for column: float in [50.5, 52.5, 54.5, 56.5, 58.5]:
			for row in 7:
				spots.append(_on_panel(side * column, -0.13 + row * 0.042, 0.006))
	keys.instance_count = spots.size()
	for i in spots.size():
		keys.set_instance_transform(i, spots[i])
		var luck := rng.randf()
		keys.set_instance_color(i, Color(0.05, 0.055, 0.065) if luck < 0.62 else (Color(0.25, 0.8, 1.0) if luck < 0.85 else (Color(1.0, 0.62, 0.2) if luck < 0.95 else Color(1.0, 0.25, 0.2))))
	var part := MultiMeshInstance3D.new()
	part.multimesh = keys
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = "shader_type spatial;\nvoid fragment() {\n\tvec3 c = COLOR.rgb;\n\tALBEDO = c * 0.5 + 0.02;\n\tROUGHNESS = 0.45;\n\tEMISSION = c * smoothstep(0.15, 0.3, max(c.r, max(c.g, c.b))) * 0.7;\n}\n"
	part.material_override = paint
	add_child(part)


func _build_lever() -> void:
	var foot := Node3D.new()
	foot.transform = _on_panel(-17.0, -0.05, 0.0)
	add_child(foot)
	var steel := _material(Color(0.3, 0.32, 0.35), 0.9, 0.35, 10.0)
	var slotted := MeshInstance3D.new()
	slotted.mesh = BoxMesh.new()
	slotted.mesh.size = Vector3(0.075, 0.02, 0.17)
	slotted.material_override = _material(Color(0.015, 0.015, 0.017), 0.2, 0.8, 8.0)
	foot.add_child(slotted)
	_lever = Node3D.new()
	foot.add_child(_lever)
	var arm := MeshInstance3D.new()
	arm.mesh = CylinderMesh.new()
	arm.mesh.top_radius = 0.008
	arm.mesh.bottom_radius = 0.011
	arm.mesh.height = 0.1
	arm.position.y = 0.05
	arm.material_override = steel
	_lever.add_child(arm)
	var grip := MeshInstance3D.new()
	grip.mesh = CapsuleMesh.new()
	grip.mesh.radius = 0.017
	grip.mesh.height = 0.085
	grip.rotation.z = PI * 0.5
	grip.position.y = 0.105
	grip.material_override = _material(Color(0.03, 0.03, 0.034), 0.0, 0.7, 20.0)
	_lever.add_child(grip)
