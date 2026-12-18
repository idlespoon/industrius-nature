extends Node
class_name Health

signal damaged(amount: float, source_id: int)
signal died
signal revived

@export var max_health := 100.0
@export var resistance := 0.0

var current := 100.0
var alive := true


func setup(max_hp: float, resist: float = 0.0) -> void:
	max_health = maxf(1.0, max_hp)
	resistance = clampf(resist, 0.0, 0.9)
	current = max_health
	alive = true


func apply_damage(raw: float, source_id: int = 0) -> float:
	if not alive:
		return 0.0
	var amount := maxf(0.0, raw * (1.0 - resistance))
	current = maxf(0.0, current - amount)
	damaged.emit(amount, source_id)
	if current <= 0.0:
		alive = false
		died.emit()
	return amount


func heal_full() -> void:
	current = max_health
	alive = true
	revived.emit()


func to_dict() -> Dictionary:
	return {
		"max_health": max_health,
		"current": current,
		"resistance": resistance,
		"alive": alive,
	}


func from_dict(data: Dictionary) -> void:
	max_health = maxf(1.0, float(data.get("max_health", max_health)))
	current = clampf(float(data.get("current", current)), 0.0, max_health)
	resistance = clampf(float(data.get("resistance", resistance)), 0.0, 0.9)
	alive = bool(data.get("alive", current > 0.0))
