extends Node3D

## A flat square of water. Its surface is at this node's height.

@export var size := Vector2(200, 200)


func _ready() -> void:
	add_to_group("water_body")


func surface_height(at: Vector3) -> float:
	var here := global_position
	if absf(at.x - here.x) > size.x * 0.5 or absf(at.z - here.z) > size.y * 0.5:
		return NAN
	# Far above or below belongs to another world.
	if absf(at.y - here.y) > 400.0:
		return NAN
	return here.y


# --- under water -------------------------------------------------------------------------------

var _murk: Environment
var _dipped: Camera3D


## Below the surface the view turns to dim blue-green haze.
func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		set_process(false)
		return
	var camera := get_viewport().get_camera_3d()
	var line := surface_height(camera.global_position) if camera else NAN
	var under := camera != null and not is_nan(line) and camera.global_position.y < line - 0.05
	if _dipped != null and (not under or camera != _dipped):
		if is_instance_valid(_dipped) and _dipped.environment == _murk:
			_dipped.environment = null
		_dipped = null
	if not under:
		return
	if _murk == null:
		_murk = Environment.new()
		_murk.background_mode = Environment.BG_COLOR
		_murk.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		_murk.ambient_light_color = Color(0.35, 0.75, 0.8)
		_murk.fog_enabled = true
		_murk.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		_murk.glow_enabled = true
	var deep := clampf((line - camera.global_position.y) / 40.0, 0.0, 1.0)
	var haze := Color(0.06, 0.36, 0.42).lerp(Color(0.01, 0.06, 0.12), deep)
	_murk.background_color = haze
	_murk.fog_light_color = haze
	_murk.fog_density = lerpf(0.016, 0.022, deep)
	_murk.ambient_light_energy = lerpf(0.9, 0.5, deep)
	camera.environment = _murk
	_dipped = camera
