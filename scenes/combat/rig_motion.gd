extends RefCounted

## Moves a player who wears movement gear. The server and the player's own computer both run this with the same
## input, one physics step at a time, so the player feels it at once and the server still decides.

const Movement = preload("res://net/movement.gd")

const LIFT_SPEED := 7.6
const KICK_UP := 7.2
const KICK_OUT := 6.5
const KICKS := 2
const GLIDE_FALL := -2.0
const GLIDE_SPEED := 8.6
const GLIDE_SEC := 6.0
const DASH_SPEED := 17.0
const DASH_SEC := 0.2
const DASH_REST := 2.4
const TAP_SEC := 0.32

## Read by the interface and by effects: what happened in this step, "" for nothing.
var event := ""
var gliding := false
var dash_rest := 0.0

var _held := false
var _sprint := false
var _tap := 9.0
var _air := 0.0
var _lifts := 1
var _kicks := KICKS
var _glide := GLIDE_SEC
var _dash_left := 0.0
var _dash := Vector3.ZERO


func step(p: CharacterBody3D, velocity: Vector3, delta: float, worn: Dictionary) -> Vector3:
	event = ""
	gliding = false
	var pressed: bool = p._jump_held and not _held
	var tapped: bool = p._sprint and not _sprint
	_held = p._jump_held
	_sprint = p._sprint
	_tap += delta
	dash_rest = maxf(0.0, dash_rest - delta)
	if p.is_on_floor():
		_air = 0.0
		_lifts = 1
		_kicks = KICKS
		_glide = GLIDE_SEC
	else:
		_air += delta
	if worn.is_empty() or p.harvest_left > 0.0 or p._stance != Movement.STANCE_STAND or p.locomotion == Movement.LOCO_SWIM:
		_dash_left = 0.0
		return velocity
	var legs := str(worn.get("legs", ""))
	var thrust := str(worn.get("thrust", ""))
	if thrust == "burst":
		if tapped:
			if _tap < TAP_SEC and dash_rest <= 0.0:
				var way := Vector3(p._wish.x, 0.0, p._wish.y)
				way = Vector3.FORWARD if way.length() < 0.1 else way.normalized()
				_dash = Basis(Vector3.UP, p._yaw) * way * DASH_SPEED
				_dash_left = DASH_SEC
				dash_rest = DASH_REST
				event = "burst"
			_tap = 0.0
		if _dash_left > 0.0:
			_dash_left -= delta
			if p.is_on_wall():
				_dash_left = 0.0
			return Vector3(_dash.x, minf(velocity.y, 0.0) if p.is_on_floor() else 0.0, _dash.z)
	if p.is_on_floor():
		return velocity
	if pressed and _air > 0.08:
		if thrust == "grip" and _kicks > 0 and p.is_on_wall():
			_kicks -= 1
			event = "grip"
			var out := p.get_wall_normal()
			out = Vector3(out.x, 0.0, out.z).normalized() * KICK_OUT
			return Vector3(out.x, KICK_UP, out.z)
		if legs == "lift" and _lifts > 0:
			_lifts -= 1
			event = "lift"
			return Vector3(velocity.x, LIFT_SPEED, velocity.z)
	if legs == "drift" and _held and _air > 0.3 and velocity.y < 0.0 and _glide > 0.0:
		_glide -= delta
		gliding = true
		var ahead := Basis(Vector3.UP, p._yaw) * Vector3(p._wish.x, 0.0, p._wish.y)
		var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(ahead * GLIDE_SPEED, 16.0 * delta)
		return Vector3(flat.x, maxf(velocity.y, GLIDE_FALL), flat.z)
	return velocity
