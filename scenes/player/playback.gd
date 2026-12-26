extends RefCounted

## Shows somebody else's movement evenly, however unevenly the server's messages arrive. Each message says in which physics
## step of the server it was true; they are kept for a moment and played back a little late, in the server's own rhythm.

const SHORTEST := 0.05
const LONGEST := 0.3
const KEEP := 40
## Faster than this between two messages is a teleport and is not glided through.
const TELEPORT_SPEED := 90.0
const TELEPORT_LENGTH := 2.5

var place := Vector3.ZERO
var turn := 0.0
var late := 0.1 # how far behind the newest message is shown, in seconds

var _times := PackedFloat64Array()
var _places := PackedVector3Array()
var _turns := PackedFloat32Array()
var _clock := 0.0
var _silence := 0.0
var _gap := 0.05
var _started := false


func clear() -> void:
	_times.clear()
	_places.clear()
	_turns.clear()
	_started = false


func push(time: float, at: Vector3, facing: float) -> void:
	if not _times.is_empty():
		var newest := _times[-1]
		if time <= newest and newest - time < 2.0:
			return
		if absf(time - newest) > 2.0:
			clear()
	# The longest silence of late decides how much is held back: quickly more, slowly less.
	_gap = maxf(_silence, lerpf(_gap, _silence, 0.02))
	_silence = 0.0
	_times.append(time)
	_places.append(at)
	_turns.append(facing)
	if _times.size() > KEEP:
		_times.remove_at(0)
		_places.remove_at(0)
		_turns.remove_at(0)
	if not _started:
		_started = true
		_clock = time - late
		place = at
		turn = facing


func newest() -> float:
	return _times[-1] if not _times.is_empty() else 0.0


## The time of the server that is shown now.
func clock() -> float:
	return _clock


## Metres per second at the time that is shown.
func pace() -> float:
	for i in range(_times.size() - 1, 0, -1):
		if _times[i - 1] <= _clock or i == 1:
			return _places[i - 1].distance_to(_places[i]) / maxf(_times[i] - _times[i - 1], 0.001)
	return 0.0


## Moves on by one frame.
func advance(delta: float) -> void:
	if _times.is_empty():
		return
	_silence += delta
	late = move_toward(late, clampf(_gap * 1.25 + 0.02, SHORTEST, LONGEST), delta * 0.25)
	_clock += delta
	# Where the clock belongs, if messages came without any delay between them.
	var off := _times[-1] + _silence - late - _clock
	if absf(off) > 0.6:
		_clock += off
	else:
		_clock += clampf(off * 3.0, -0.25, 0.35) * delta
	if _clock >= _times[-1]:
		place = _places[-1]
		turn = _turns[-1]
		return
	for i in range(_times.size() - 1, 0, -1):
		if _times[i - 1] <= _clock:
			var span := _times[i] - _times[i - 1]
			var share := (_clock - _times[i - 1]) / span
			var length := _places[i - 1].distance_to(_places[i])
			if length > TELEPORT_LENGTH and length / span > TELEPORT_SPEED:
				share = 1.0
			place = _places[i - 1].lerp(_places[i], share)
			turn = lerp_angle(_turns[i - 1], _turns[i], share)
			return
	place = _places[0]
	turn = _turns[0]
