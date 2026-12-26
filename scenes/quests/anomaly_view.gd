extends Node3D

## What an anomaly looks like: a tall thread of light, turning rings, and loose lights to catch.

const Art = preload("res://game/art.gd")
const Galaxy = preload("res://game/galaxy.gd")
const VIOLET := Color(0.72, 0.45, 1.0)

var site := ""
var _beam: MeshInstance3D
var _rings: Array[MeshInstance3D] = []
var _orbs: Array[Node3D] = []
var _zone: MeshInstance3D
var _light: OmniLight3D
var _time := 0.0
var _slot := -1


func _ready() -> void:
	visible = false
	_beam = _shape(CylinderMesh.new(), Color(VIOLET, 0.35), 2.2, true)
	_beam.mesh.top_radius = 0.12
	_beam.mesh.bottom_radius = 0.35
	_beam.mesh.height = 90.0
	_beam.position.y = 45.0
	for i in 3:
		var torus := TorusMesh.new()
		torus.outer_radius = 1.7 + i * 0.75
		torus.inner_radius = torus.outer_radius - 0.09
		var ring := _shape(torus, Color(VIOLET, 0.9), 2.5, true)
		ring.position.y = 7.0
		_rings.append(ring)
	var edge := TorusMesh.new()
	edge.outer_radius = Journal.anomalies.HOLD_RANGE
	edge.inner_radius = edge.outer_radius - 0.18
	_zone = _shape(edge, Color(VIOLET, 0.6), 1.5)
	_zone.position.y = 0.35
	_light = OmniLight3D.new()
	_light.light_color = VIOLET
	_light.omni_range = 26.0
	_light.light_energy = 3.0
	_light.position.y = 3.0
	add_child(_light)
	for i in Journal.anomalies.LIGHTS:
		var ball := SphereMesh.new()
		ball.radius = 0.32
		ball.height = 0.64
		_orbs.append(_shape(ball, Color(0.95, 0.85, 1.0), 4.0))
	Journal.anomalies.moved.connect(_refresh)
	_refresh()


func _shape(mesh: Mesh, color: Color, power: float, fades := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = Art.tint(color, power)
	# Clear up close, so that nobody loses sight of the fight inside.
	if fades:
		part.material_override.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		part.material_override.distance_fade_min_distance = 7.0
		part.material_override.distance_fade_max_distance = 20.0
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


func _refresh() -> void:
	var spot: Dictionary = Journal.anomalies.here.get(site, {})
	visible = spot.has("at") and not bool(spot.done)
	if not visible:
		return
	global_position = spot.at
	_zone.visible = str(spot.kind) == "hold"
	for i in _orbs.size():
		_orbs[i].visible = str(spot.kind) == "catch" and (spot.left as Array).has(i)
		_orbs[i].global_position = spot.lights[i]
	_slot = int(spot.slot)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var charge := float(Journal.anomalies.here.get(site, {}).get("charge", 0.0))
	for i in _rings.size():
		_rings[i].rotation = Vector3(_time * (0.5 + i * 0.3) * (1.0 + charge * 3.0), _time * 0.4 * (i + 1), 0.3 * i)
	_beam.scale = Vector3(1.0 + charge, 1.0, 1.0 + charge) * Vector3(1.0 + sin(_time * 5.0) * 0.08, 1.0, 1.0)
	_light.light_energy = 3.0 + charge * 5.0 + sin(_time * 7.0) * 0.4
	for i in _orbs.size():
		if _orbs[i].visible:
			_orbs[i].position.y += sin(_time * 2.0 + i) * delta * 0.4
