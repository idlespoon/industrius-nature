extends RefCounted

## Holds a swimming body at the right height and tips it the way it goes. The swimming clips turn around the
## middle of the body, while every other clip stands on the feet, so without this a swimmer hangs far too low.

const Water = preload("res://game/water.gd")
const Waves = preload("res://scenes/world/water_waves.gd")
## Where the middle of the body is above the feet of the capsule.
const TREADING := 1.12
const SWIMMING := 1.02
const RATE := 7.0


static func pose(host: CharacterBody3D, swimming: bool, moving: bool, delta: float) -> void:
	if host == null or delta <= 0.0:
		return
	var visual := host.get_node_or_null("Visual") as Node3D
	if visual == null:
		return
	var weight := 1.0 - exp(-RATE * delta)
	if not swimming:
		host.remove_meta("swim_y") if host.has_meta("swim_y") else null
		if visual.rotation.x != 0.0:
			visual.rotation.x = lerpf(visual.rotation.x, 0.0, weight) if absf(visual.rotation.x) > 0.005 else 0.0
		return
	var y := host.global_position.y
	# Remote bodies have no velocity, so the way up or down comes from the height itself.
	var climb := (y - float(host.get_meta("swim_y", y))) / delta
	climb = lerpf(float(host.get_meta("swim_climb", 0.0)), clampf(climb, -8.0, 8.0), weight)
	host.set_meta("swim_y", y)
	host.set_meta("swim_climb", climb)
	var tip := 0.0
	if moving:
		tip = clampf(atan2(climb, 2.6), -1.1, 1.1)
	elif climb < -1.0:
		tip = -1.0 # head first
	visual.rotation.x = lerpf(visual.rotation.x, tip, weight)
	var height := SWIMMING if moving else TREADING
	var wet := Water.surface(host.get_tree(), host.global_position)
	if not is_nan(wet) and wet - y < 1.7:
		height += Waves.height(host.global_position)
	visual.position.y = lerpf(visual.position.y, height, weight)
