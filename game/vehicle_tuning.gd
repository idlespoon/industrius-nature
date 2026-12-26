extends RefCounted

## What players can improve on the vehicles they call: parts with three levels each, and finishes.
## A tune is {"engine": 0..3, "hull": 0..3, "gun": 0..3, "paint": index into PAINTS}.

const Catalog = preload("res://game/vehicle_catalog.gd")

const MAX_LEVEL := 3
const PARTS := {
	"engine": {"label": "Engine", "item": "circuit_board", "gain": "+8% speed, +15% pull"},
	"hull": {"label": "Plating", "item": "steel_component", "gain": "+30% hull"},
	"gun": {"label": "Weapon", "item": "circuit_board", "gain": "+20% damage"},
}
## tint multiplies the model's own colors. shine: metallic and roughness, for the costly finishes.
const PAINTS: Array[Dictionary] = [
	{"label": "Factory", "price": 0, "tint": Color(1, 1, 1)},
	{"label": "Ember", "price": 60, "tint": Color(1.0, 0.48, 0.34)},
	{"label": "Ocean", "price": 60, "tint": Color(0.42, 0.68, 1.0)},
	{"label": "Moss", "price": 60, "tint": Color(0.52, 0.86, 0.5)},
	{"label": "Violet", "price": 60, "tint": Color(0.74, 0.52, 1.0)},
	{"label": "Midnight", "price": 120, "tint": Color(0.24, 0.27, 0.36)},
	{"label": "Chrome", "price": 300, "tint": Color(0.92, 0.95, 1.0), "shine": [0.95, 0.16]},
	{"label": "Gold", "price": 600, "tint": Color(1.0, 0.76, 0.3), "shine": [0.95, 0.24]},
]


static func level(tune: Dictionary, part: String) -> int:
	return clampi(int(tune.get(part, 0)), 0, MAX_LEVEL)


static func paint(tune: Dictionary) -> int:
	return clampi(int(tune.get("paint", 0)), 0, PAINTS.size() - 1)


static func fits(kind: String, part: String) -> bool:
	return PARTS.has(part) and (part != "gun" or Catalog.def(kind).has("gun"))


## Credits and materials for the next level of a part. Empty when there is none.
static func cost(kind: String, part: String, now: int) -> Dictionary:
	if now >= MAX_LEVEL or not fits(kind, part):
		return {}
	var next := now + 1
	return {"credits": roundi((80.0 + 0.2 * float(Catalog.def(kind).price)) * next / 10.0) * 10, "item": str(PARTS[part].item), "count": next}


## The vehicle's numbers with its improvements worked in.
static func apply(kind: String, tune: Dictionary) -> Dictionary:
	var base := Catalog.def(kind)
	var engine := level(tune, "engine")
	var plates := level(tune, "hull")
	var gun := level(tune, "gun")
	if engine + plates + gun == 0:
		return base
	var out := base.duplicate(true)
	out.top = float(base.top) * (1.0 + 0.08 * engine)
	out.accel = float(base.accel) * (1.0 + 0.15 * engine)
	out.hull = float(base.hull) * (1.0 + 0.3 * plates)
	if out.has("gun"):
		out.gun.damage = float(base.gun.damage) * (1.0 + 0.2 * gun)
	return out
