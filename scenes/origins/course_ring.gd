extends Node3D

## One ring of a timed course, drawn only for whoever is running it: the next one bright, the one after it faint.

const Abilities = preload("res://game/combat/abilities.gd")
const Data = preload("res://game/quests/origins.gd")

var course := ""
var index := 0
var _look: StandardMaterial3D
var _hoop: MeshInstance3D
var _color := Color.WHITE


func _ready() -> void:
	_color = Abilities.class_def(str(Data.COURSES[course].yard)).color
	_look = StandardMaterial3D.new()
	_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_look.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var shape := TorusMesh.new()
	shape.outer_radius = float(Data.COURSES[course].wide) - 0.4
	shape.inner_radius = shape.outer_radius - 0.16
	shape.rings = 48
	shape.ring_segments = 8
	_hoop = MeshInstance3D.new()
	_hoop.mesh = shape
	_hoop.material_override = _look
	_hoop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hoop.rotation_degrees.x = 90.0
	add_child(_hoop)
	visible = false


func _process(_delta: float) -> void:
	var view: Dictionary = Journal.origins.course_view
	var ahead := index - int(view.get("next", 0)) if str(view.get("course", "")) == course else 9
	visible = ahead == 0 or ahead == 1
	if not visible:
		return
	# The ground may not have been there yet when the ring was made.
	global_position = Journal.origins.gate_at(course, index)
	var strong := (1.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)) if ahead == 0 else 0.35
	_look.albedo_color = Color(_color.r * strong, _color.g * strong, _color.b * strong, 0.9 if ahead == 0 else 0.4)
	_hoop.rotation.z += _delta * (0.8 if ahead == 0 else 0.2)
