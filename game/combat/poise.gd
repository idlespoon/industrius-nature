extends RefCounted

## How firmly somebody stands. Time comes in from outside, in milliseconds.

const Tempo = preload("res://game/combat/tempo.gd")

var most := 30.0
var _left := 30.0
var _hit_at := -100000
var _steady_until := -100000


func _init(size: float) -> void:
	most = size
	_left = size


func left(now: int) -> float:
	var rested := (now - _hit_at) / 1000.0 - Tempo.POISE_WAIT
	return minf(most, _left + maxf(rested, 0.0) * Tempo.POISE_REGEN * most)


## Returns true when this hit takes the last of it.
func wear(amount: float, now: int) -> bool:
	if amount <= 0.0 or now < _steady_until:
		return false
	_left = left(now) - amount
	_hit_at = now
	if _left > 0.0:
		return false
	steady(now)
	return true


## Full again, and safe for a moment.
func steady(now: int, sec: float = Tempo.STAGGER_SEC) -> void:
	_left = most
	_steady_until = now + int((sec + Tempo.STEADY_SEC) * 1000.0)
