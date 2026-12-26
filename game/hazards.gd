extends RefCounted

## Heat, cold and bad air. at() answers for any point in the world, on the server and on clients. net/wilds.gd
## uses it to warn people and then to hurt them slowly.
##
## A suit protects by giving the player a method hazard_guard(kind: String) -> float, from 0 (nothing) to 1 (safe).

const Galaxy = preload("res://game/galaxy.gd")
const Day = preload("res://scenes/places/day.gd")
const WORDS := {"heat": "EXTREME HEAT", "cold": "EXTREME COLD", "toxic": "TOXIC AIR"}
const SECONDS := 100.0 ## How long an unprotected suit holds out at power 1.
const HURT := 3.0 ## Health lost each second once it gives out.


## {} where the air is fine, else {"kind": "heat", "cold" or "toxic", "power": about 0.3 to 3}.
static func at(tree: SceneTree, point: Vector3) -> Dictionary:
	if point.y < -20.0 or point.y > 600.0: # rooms below the ground, and ships
		return {}
	var spec: Dictionary = Galaxy.SITES.get(Galaxy.site_at(point), {})
	var kind := str(spec.get("hazard", ""))
	if kind.is_empty() or sheltered(tree, point):
		return {}
	var light := Day.light()
	var power: float = {"heat": lerpf(0.4, 1.0, light), "cold": lerpf(1.25, 0.55, light), "toxic": 0.85}[kind]
	return {"kind": kind, "power": power}


## Nodes in the group "shelter" keep the weather out within their meta "radius".
static func sheltered(tree: SceneTree, point: Vector3) -> bool:
	for node in tree.get_nodes_in_group("shelter"):
		if (node as Node3D).global_position.distance_to(point) < float(node.get_meta("radius", 6.0)):
			return true
	return false


static func guard(player: Node, kind: String) -> float:
	return clampf(float(player.hazard_guard(kind)), 0.0, 1.0) if player.has_method("hazard_guard") else 0.0
