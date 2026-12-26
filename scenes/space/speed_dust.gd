extends MultiMeshInstance3D

## Fine dust that a ship flies through. It stands still in space, so it shows how fast the ship goes and where it
## turns: specks when slow, long streaks with the cruise drive. Everything is relative to the ship.

const COUNT := 170
const REACH := 150.0 ## Metres ahead and behind.
const NEAR := 16.0
const FAR := 85.0

var _at := PackedVector3Array()
var _turn := Quaternion.IDENTITY
var _paint := ShaderMaterial.new()


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for _i in COUNT:
		_at.append(_spot(rng.randf_range(-REACH, REACH), rng))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	var speck := BoxMesh.new()
	speck.size = Vector3(0.05, 0.05, 1.0)
	multimesh.mesh = speck
	multimesh.instance_count = COUNT
	_paint.shader = load("res://scenes/space/shaders/speed_dust.gdshader")
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)


func _spot(z: float, rng: RandomNumberGenerator = null) -> Vector3:
	var angle := rng.randf() * TAU if rng else randf() * TAU
	var wide := lerpf(NEAR, FAR, sqrt(rng.randf() if rng else randf()))
	return Vector3(cos(angle) * wide, sin(angle) * wide, z)


func step(speed: float, turn: Quaternion, shown: float, delta: float) -> void:
	var turned := (turn.inverse() * _turn).normalized() # how the world went round the ship
	_turn = turn
	# Real cruise speeds would only flicker, so the dust passes slower than that.
	var pace := 150.0 * (1.0 - exp(-speed / 260.0)) + minf(speed, 4000.0) * 0.03
	var strength := shown * smoothstep(6.0, 90.0, speed) * lerpf(0.35, 0.8, smoothstep(300.0, 2500.0, speed))
	visible = strength > 0.01
	if not visible:
		return
	_paint.set_shader_parameter("strength", strength)
	var long := 0.25 + pace * 0.045
	for i in COUNT:
		var at := turned * _at[i]
		at.z += pace * delta
		if at.z > REACH:
			at = _spot(at.z - 2.0 * REACH)
		elif absf(at.z) > REACH * 1.2 or Vector2(at.x, at.y).length() < NEAR * 0.7 or Vector2(at.x, at.y).length() > FAR * 1.5:
			at = _spot(randf_range(-REACH, REACH * 0.2))
		_at[i] = at
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, 1, long)), at))
