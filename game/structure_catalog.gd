extends RefCounted

## Every structure a player can put on open ground: what it is for, what it costs and how big it is.
## Data only, shared by the server and clients. A structure is an item (its deed) until it is placed.
## Its rooms are larger than its walls and lie high above the site, one set for each structure.

const CELL := 4.0
const HEIGHT := 5.0

## outer: size of the building outside, inner: size of its rooms, both in cells of 4 metres.
## kind says what the building does. limit is how many people can be on its list.
const TYPES := {
	"cabin": {
		"name": "Field Cabin", "kind": "home", "outer": Vector2i(3, 2), "inner": Vector2i(3, 3), "storeys": 1, "price": 250, "limit": 8,
		"vault": Vector2i(10, 8), "note": "A small house of your own with one room and a locked vault.",
	},
	"house": {
		"name": "Homestead", "kind": "home", "outer": Vector2i(3, 3), "inner": Vector2i(3, 5), "storeys": 2, "price": 700, "limit": 16,
		"vault": Vector2i(12, 10), "note": "A family house with a long room and a bigger vault.",
	},
	"manor": {
		"name": "Terrace Manor", "kind": "home", "outer": Vector2i(5, 3), "inner": Vector2i(5, 6), "storeys": 2, "price": 1800, "limit": 24,
		"vault": Vector2i(14, 12), "note": "The largest house. A wide hall to fill as you like.",
	},
	"shop": {
		"name": "Storefront", "kind": "shop", "outer": Vector2i(3, 2), "inner": Vector2i(5, 3), "storeys": 1, "price": 900, "limit": 16,
		"vault": Vector2i(12, 10), "note": "Put your goods on the counter with a price. They sell to other players while you are away.",
	},
	"workshop": {
		"name": "Workshop", "kind": "workshop", "outer": Vector2i(3, 3), "inner": Vector2i(5, 4), "storeys": 1, "price": 1100, "limit": 16,
		"vault": Vector2i(14, 10), "note": "A workbench, a furnace and a fabricator are built in, with room for more machines.",
	},
	"hall": {
		"name": "Company Hall", "kind": "hall", "outer": Vector2i(5, 4), "inner": Vector2i(5, 8), "storeys": 2, "price": 3200, "limit": 40,
		"vault": Vector2i(16, 14), "note": "A great hall for a company, with a notice board and a shared vault.",
	},
	"generator": {
		"name": "Field Generator", "kind": "work", "outer": Vector2i(1, 1), "inner": Vector2i.ZERO, "storeys": 1, "price": 400, "limit": 0,
		"vault": Vector2i.ZERO, "core": Vector3(3.0, 2.3, 3.0), "note": "Burns wood or charcoal and gives power to your machines within 60 metres.",
	},
	"well": {
		"name": "Deep Well", "kind": "work", "outer": Vector2i(1, 1), "inner": Vector2i.ZERO, "storeys": 1, "price": 300, "limit": 0,
		"vault": Vector2i.ZERO, "core": Vector3(4.6, 2.8, 2.6), "note": "Pumps water for your factory, also while you are away. Needs power.",
	},
	"mine": {
		"name": "Ore Mine", "kind": "work", "outer": Vector2i(1, 1), "inner": Vector2i.ZERO, "storeys": 1, "price": 900, "limit": 0,
		"vault": Vector2i.ZERO, "core": Vector3(3.2, 5.4, 3.2), "note": "Digs up what lies under it, also while you are away. Needs power.",
	},
	"factory": {
		"name": "Factory", "kind": "work", "outer": Vector2i(3, 2), "inner": Vector2i.ZERO, "storeys": 1, "price": 1500, "limit": 0,
		"vault": Vector2i.ZERO, "core": Vector3(11.8, 4.0, 6.8), "note": "Makes one thing from the materials you bring, or takes them from your machines around it. Needs power and water.",
	},
	"pumpjack": {
		"name": "Pump Jack", "kind": "work", "outer": Vector2i(1, 1), "inner": Vector2i.ZERO, "storeys": 1, "price": 700, "limit": 0,
		"vault": Vector2i.ZERO, "core": Vector3(5.2, 3.4, 4.4), "note": "Brings up crude oil. Find a deposit with the scanner first. Needs power.",
	},
	"gas_tap": {
		"name": "Gas Extractor", "kind": "work", "outer": Vector2i(1, 1), "inner": Vector2i.ZERO, "storeys": 1, "price": 500, "limit": 0,
		"vault": Vector2i.ZERO, "core": Vector3(4.6, 3.2, 4.2), "note": "Draws raw gas out of the ground. Find a deposit with the scanner first. Needs power.",
	},
	"refinery": {
		"name": "Refinery", "kind": "work", "outer": Vector2i(2, 2), "inner": Vector2i.ZERO, "storeys": 1, "price": 1300, "limit": 0,
		"vault": Vector2i.ZERO, "core": Vector3(8.4, 6.0, 6.4), "note": "Turns oil, gas, ore and sand into fuel, metal and parts. Big batches take hours. Needs power.",
	},
	"settlement": {
		"name": "Settlement Marker", "kind": "town", "outer": Vector2i(2, 3), "inner": Vector2i.ZERO, "storeys": 1, "price": 800, "limit": 0,
		"vault": Vector2i.ZERO, "note": "Founds a settlement 60 metres around it. You decide who builds there and hire a shopkeeper, a banker and guards.",
	},
}
## Machines without rooms. core is what a player bumps into, in metres; the rules are in game/works.gd.
const OTHERS := ["settlement"]
## Where the people who work in a settlement stand on its square, and their yaw.
const POSTS := {"keeper": [Vector3(-3.7, 0.05, -0.6), -90.0], "banker": [Vector3(3.7, 0.05, -0.6), 90.0], "guard_1": [Vector3(-4.1, 0.05, 6.0), 180.0], "guard_2": [Vector3(4.1, 0.05, 6.0), 180.0]}
## Kept free behind the mast of a settlement, for a pod beacon: 3 m deep and as wide as the square.
const BEACON := Vector3(0, 0.05, -5.5)
const WORKS := ["generator", "well", "mine", "factory", "pumpjack", "gas_tap", "refinery"]
const ORDER := ["cabin", "house", "manor", "shop", "workshop", "hall"]
const PREFIX := "structure_"
const DEED := "deed_"

## Where the built-in machines of a workshop stand, measured from the middle of the door sill.
const MACHINES := [
	["workbench", "crew_workbench", Vector3(-9.0, 0, -5.0), 90], ["furnace", "crew_furnace", Vector3(-9.2, 0, -8.5), 90],
	["fabricator", "crew_fabricator", Vector3(-9.0, 0, -12.0), 90],
]

## A finished room for each type, for the test menu: piece, foot, yaw, finish. Heights of hanging pieces are the ceiling.
const SAMPLES := {
	"cabin": [
		["bunk", Vector3(-4.75, 0, -9.75), 0, 0], ["rug", Vector3(0, 0, -7.0), 90, 2], ["sofa", Vector3(4.75, 0, -7.0), 270, 2],
		["desk_small", Vector3(0, 0, -11.0), 0, 2], ["lamp_ceiling_warm", Vector3(0, 5, -7.0), 0, 0], ["planter", Vector3(4.0, 0, -11.25), 0, 0],
	],
	"house": [
		["bunk", Vector3(-4.75, 0, -17.5), 0, 0], ["rug", Vector3(0, 0, -8.0), 90, 5], ["sofa", Vector3(4.75, 0, -8.0), 270, 5], ["sofa", Vector3(-4.75, 0, -8.0), 90, 5],
		["table_briefing", Vector3(0, 0, -14.0), 0, 2], ["stool", Vector3(-1.0, 0, -12.25), 0, 2], ["stool", Vector3(1.0, 0, -12.25), 0, 2],
		["holo_planet", Vector3(4.5, 0, -18.0), 0, 0], ["lamp_ceiling_warm", Vector3(0, 5, -8.0), 0, 0], ["lamp_ceiling_warm", Vector3(0, 5, -14.0), 0, 0],
	],
	"manor": [
		["rug", Vector3(0, 0, -9.0), 0, 6], ["rug", Vector3(0, 0, -12.0), 0, 6], ["sofa", Vector3(-3.5, 0, -10.0), 90, 7], ["sofa", Vector3(3.5, 0, -10.0), 270, 7],
		["holo_map", Vector3(0, 0, -17.0), 0, 6], ["command_chair", Vector3(0, 0, -20.0), 180, 6], ["bunk", Vector3(-8.75, 0, -21.5), 0, 7],
		["model_ship", Vector3(8.0, 0, -8.0), 45, 6], ["specimen_oculus", Vector3(8.5, 0, -14.0), 0, 0], ["planter", Vector3(-8.0, 0, -8.0), 90, 6],
		["lamp_pillar", Vector3(-6.0, 0, -17.0), 0, 6], ["lamp_pillar", Vector3(6.0, 0, -17.0), 0, 6], ["lamp_ceiling", Vector3(0, 5, -10.0), 0, 0],
	],
	"shop": [
		["shelf_tall", Vector3(-9.0, 0, -4.5), 90, 3], ["shelf_tall", Vector3(-9.0, 0, -7.5), 90, 3], ["shelf_low", Vector3(9.0, 0, -4.5), 270, 3],
		["holo_planet", Vector3(7.0, 0, -9.5), 0, 0], ["rug", Vector3(0, 0, -5.5), 0, 3], ["lamp_ceiling", Vector3(-5, 5, -6.0), 0, 0], ["lamp_ceiling", Vector3(5, 5, -6.0), 0, 0],
	],
	"workshop": [
		["cargo_crate", Vector3(8.5, 0, -14.0), 0, 0], ["cargo_crate_large", Vector3(3.0, 0, -14.5), 0, 4], ["barrel_fuel", Vector3(9.0, 0, -11.0), 0, 4],
		["desk_medium", Vector3(8.5, 0, -7.0), 270, 1], ["locker", Vector3(-5.0, 0, -15.25), 0, 4], ["lamp_ceiling", Vector3(0, 5, -8.0), 0, 0],
	],
	"hall": [
		["table_briefing", Vector3(0, 0, -11.0), 90, 7], ["table_briefing", Vector3(0, 0, -16.0), 90, 7], ["command_chair", Vector3(0, 0, -25.0), 180, 6],
		["stool", Vector3(-2.0, 0, -10.0), 0, 7], ["stool", Vector3(2.0, 0, -10.0), 0, 7], ["stool", Vector3(-2.0, 0, -16.0), 0, 7], ["stool", Vector3(2.0, 0, -16.0), 0, 7],
		["holo_map", Vector3(0, 0, -21.0), 0, 6], ["rug", Vector3(0, 0, -6.0), 90, 6], ["lamp_pillar", Vector3(-6, 0, -25), 0, 6], ["lamp_pillar", Vector3(6, 0, -25), 0, 6],
		["specimen_cyclop", Vector3(-8, 0, -20), 90, 0], ["specimen_oculus", Vector3(8, 0, -20), 270, 0], ["sofa", Vector3(-8.75, 0, -12), 90, 7], ["sofa", Vector3(8.75, 0, -12), 270, 7],
		["lamp_ceiling", Vector3(0, 5, -9), 0, 0], ["lamp_ceiling", Vector3(0, 5, -17), 0, 0],
	],
}


static func spec(type: String) -> Dictionary:
	return TYPES.get(type, TYPES.cabin)


## Which structure a build menu piece or a deed stands for, or "" when it is neither.
static func type_of(id: String) -> String:
	var type := id.trim_prefix(PREFIX).trim_prefix(DEED)
	return type if type != id and TYPES.has(type) else ""


## Half the size of the ground a building takes, plinth and front step included.
static func half(type: String) -> Vector2:
	var cells: Vector2i = spec(type).outer
	return Vector2(cells.x * CELL * 0.5 + 1.1, cells.y * CELL * 0.5 + 1.1)


## Pieces for the build menu. One deed is the whole price.
static func definitions() -> Array[Dictionary]:
	var angles := []
	for step in 24:
		angles.append(step * 15)
	var out: Array[Dictionary] = []
	for type: String in ORDER + WORKS + OTHERS:
		var kind: Dictionary = TYPES[type]
		var room := half(type) * 2.0
		out.append({
			"id": PREFIX + type, "display_name": kind.name, "description": kind.note, "category": "structures", "icon_id": "item.concrete",
			"scene": "", "mesh": "box", "costs": [{"def_id": DEED + type, "qty": 1}], "size": Vector3(room.x, HEIGHT * int(kind.storeys), room.y),
			"snap_points": ["center"], "rotations": angles, "max_health": 100, "tier": 1, "support": "ground", "color": Color(0.6, 0.65, 0.7),
			"role": "structure", "refund_ratio": 1.0, "range": 34.0, "structure": type,
		})
	return out


static func deed_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for type: String in ORDER + WORKS + OTHERS:
		out.append({
			"id": DEED + type, "display_name": "%s Deed" % TYPES[type].name, "category": "placeable", "width": 2, "height": 2, "weight": 1.0,
			"max_stack": 1, "color": [0.35, 0.6, 0.75, 1.0], "icon_id": "item.concrete",
		})
	# From a deep well. An ingredient: no market buys it.
	out.append({
		"id": "water", "display_name": "Water", "category": "material", "width": 1, "height": 1, "weight": 0.3,
		"max_stack": 50, "color": [0.35, 0.7, 0.95, 1.0], "icon_id": "resources.water_drop",
	})
	return out


## True when a point, measured from the middle of the door sill, is in the rooms of this type.
static func in_room(type: String, local: Vector3, margin := 0.0) -> bool:
	var cells: Vector2i = spec(type).inner
	return absf(local.x) <= cells.x * CELL * 0.5 - 0.4 + margin and local.z <= -0.4 + margin and local.z >= -cells.y * CELL + 0.4 - margin and local.y > -1.0 and local.y < HEIGHT
