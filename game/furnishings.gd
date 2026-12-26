extends RefCounted

## Furniture, equipment and prefab buildings that can be placed freely, and the finishes for them.
## Sizes are the real sizes of the models, in metres, so collision and preview match what is drawn.

const ESS := "res://assets/scifi_runtime/essentials/"
const KIT := "res://assets/scifi_runtime/kit/"
const ENV := "res://assets/scifi_runtime/spacekit/env/"

const Homestead = preload("res://game/quests/homestead.gd")
const CATEGORIES := ["living", "stores", "lighting", "displays", "trophies", "tech", "outpost"]
const LABELS := {
	"foundation": "Foundations", "wall": "Walls", "floor": "Floors and roofs", "access": "Doors and stairs",
	"utility": "Crates", "industrial": "Machines", "living": "Furniture", "stores": "Storage",
	"lighting": "Lighting", "displays": "Displays", "trophies": "Trophies", "tech": "Technology", "outpost": "Prefabs", "structures": "Structures",
}

## Preset finishes. Tier 1 is free, tier 2 and 3 add a material to the price of the piece.
const FINISHES: Array[Dictionary] = [
	{"name": "Factory", "tier": 1, "color": Color(1, 1, 1)},
	{"name": "Graphite", "tier": 1, "color": Color(0.36, 0.38, 0.42)},
	{"name": "Sandstone", "tier": 1, "color": Color(0.95, 0.76, 0.52)},
	{"name": "Cobalt", "tier": 2, "color": Color(0.24, 0.44, 0.95), "metallic": 0.35, "roughness": 0.45},
	{"name": "Ember", "tier": 2, "color": Color(1.0, 0.36, 0.16), "metallic": 0.35, "roughness": 0.45},
	{"name": "Verdant", "tier": 2, "color": Color(0.3, 0.75, 0.42), "metallic": 0.35, "roughness": 0.45},
	{"name": "Gilded", "tier": 3, "color": Color(1.0, 0.72, 0.24), "metallic": 0.85, "roughness": 0.25},
	{"name": "Obsidian", "tier": 3, "color": Color(0.24, 0.21, 0.32), "metallic": 0.5, "roughness": 0.25},
	{"name": "Aurora", "tier": 3, "color": Color(0.62, 0.4, 1.0), "metallic": 0.8, "roughness": 0.22, "glow": 0.12},
]
const FINISH_COST := {1: {}, 2: {"def_id": "copper_wire", "qty": 1}, 3: {"def_id": "circuit_board", "qty": 1}}

## id, name, category, model, size, scrap, extra cost, options
const PIECES: Array[Array] = [
	["command_chair", "Command Chair", "living", ESS + "Prop_Chair.gltf", Vector3(0.88, 1.64, 1.12), 3, {}, {}],
	["desk_small", "Small Desk", "living", ESS + "Prop_Desk_Small.gltf", Vector3(2.06, 0.94, 1.03), 3, {}, {}],
	["desk_medium", "Desk", "living", ESS + "Prop_Desk_Medium.gltf", Vector3(2.84, 0.94, 1.03), 4, {}, {}],
	["desk_corner", "Corner Desk", "living", ESS + "Prop_Desk_L.gltf", Vector3(2.22, 0.94, 2.22), 5, {}, {}],
	["table_briefing", "Briefing Table", "living", ESS + "Prop_Desk_Large.gltf", Vector3(4.05, 1.0, 2.0), 7, {}, {}],
	["bunk", "Bunk", "living", "make:bunk", Vector3(1.1, 0.75, 2.2), 4, {}, {"does": "rest"}],
	["sofa", "Lounge Seat", "living", "make:sofa", Vector3(2.2, 0.85, 0.95), 4, {}, {}],
	["stool", "Stool", "living", "make:stool", Vector3(0.5, 0.55, 0.5), 1, {}, {}],
	["rug", "Deck Rug", "living", "make:rug", Vector3(3.0, 0.04, 2.0), 1, {}, {"soft": true}],
	["planter", "Hydroponic Planter", "living", "make:planter", Vector3(1.6, 1.5, 0.6), 3, {"copper_wire": 1}, {"makes": ["ration_pack", 1, 600, 4]}],
	["mug", "Mug", "living", ESS + "Prop_Mug.gltf", Vector3(0.18, 0.17, 0.13), 1, {}, {"soft": true}],
	["med_kit_wall", "Wall Med Kit", "living", ESS + "Prop_HealthPack.gltf", Vector3(0.43, 0.6, 0.17), 2, {}, {"mount": "wall", "does": "heal"}],

	["teleporter", "Teleporter Pad", "living", "make:teleporter", Vector3(1.7, 0.08, 1.7), 8, {"circuit_board": 2, "copper_wire": 4}, {"soft": true, "does": "teleport"}],

	["locker", "Locker", "stores", ESS + "Prop_Locker.gltf", Vector3(0.98, 2.67, 0.5), 4, {}, {"holds": [8, 6]}],
	["supply_chest", "Supply Chest", "stores", ESS + "Prop_Chest.gltf", Vector3(1.84, 0.94, 0.98), 5, {}, {"holds": [10, 6]}],
	["ammo_box", "Ammo Box", "stores", ESS + "Prop_Ammo_Closed.gltf", Vector3(0.57, 0.41, 0.72), 2, {}, {"holds": [5, 4]}],
	["shelf_low", "Low Shelf", "stores", ESS + "Prop_Shelves_WideShort.gltf", Vector3(1.98, 1.21, 0.54), 3, {}, {"holds": [8, 4]}],
	["shelf_tall", "Tall Shelf", "stores", ESS + "Prop_Shelves_WideTall.gltf", Vector3(1.98, 2.67, 0.54), 5, {}, {"holds": [8, 8]}],
	["cargo_crate", "Cargo Crate", "stores", ESS + "Prop_Crate.gltf", Vector3(1.57, 1.5, 1.5), 6, {}, {"holds": [10, 8]}],
	["cargo_crate_large", "Long Cargo Crate", "stores", ESS + "Prop_Crate_Large.gltf", Vector3(3.47, 1.5, 1.5), 9, {"steel_component": 1}, {"holds": [12, 12]}],
	["crate_tarp", "Covered Crate", "stores", ESS + "Prop_Crate_Tarp.gltf", Vector3(1.72, 1.57, 1.71), 5, {}, {"holds": [10, 7]}],

	["lamp_floor", "Floor Lamp Bar", "lighting", KIT + "Prop_Light_Floor.gltf", Vector3(1.33, 0.21, 0.52), 2, {"copper_wire": 1}, {"light": [Color(0.8, 0.92, 1.0), 1.6, 6.0]}],
	["lamp_ceiling", "Ceiling Light", "lighting", KIT + "Prop_Light_Wide.gltf", Vector3(2.64, 0.18, 0.45), 2, {"copper_wire": 1}, {"mount": "ceiling", "light": [Color(0.85, 0.94, 1.0), 2.2, 9.0]}],
	["lamp_ceiling_warm", "Warm Ceiling Light", "lighting", KIT + "Prop_Light_Small.gltf", Vector3(1.72, 0.18, 0.45), 2, {"copper_wire": 1}, {"mount": "ceiling", "light": [Color(1.0, 0.74, 0.45), 2.0, 8.0]}],
	["neon_blue", "Blue Light Strip", "lighting", "make:neon", Vector3(2.0, 0.08, 0.06), 1, {"copper_wire": 1}, {"mount": "wall", "light": [Color(0.25, 0.65, 1.0), 1.2, 5.0]}],
	["neon_red", "Red Light Strip", "lighting", "make:neon", Vector3(2.0, 0.08, 0.06), 1, {"copper_wire": 1}, {"mount": "wall", "light": [Color(1.0, 0.2, 0.15), 1.2, 5.0]}],
	["neon_violet", "Violet Light Strip", "lighting", "make:neon", Vector3(2.0, 0.08, 0.06), 1, {"copper_wire": 1}, {"mount": "wall", "light": [Color(0.75, 0.3, 1.0), 1.2, 5.0]}],
	["lamp_pillar", "Light Pillar", "lighting", "make:pillar", Vector3(0.36, 1.9, 0.36), 2, {"copper_wire": 1}, {"light": [Color(0.45, 0.95, 0.85), 1.6, 6.5]}],

	["holo_map", "Holographic Map", "displays", ESS + "Prop_HologramMap2.gltf", Vector3(3.6, 1.1, 1.58), 4, {"circuit_board": 1}, {"light": [Color(0.2, 0.8, 1.0), 0.8, 4.0]}],
	["holo_planet", "Hologram Globe", "displays", ESS + "Prop_HologramHexagonPlanet.gltf", Vector3(1.43, 1.44, 1.42), 3, {"circuit_board": 1}, {"light": [Color(0.2, 0.8, 1.0), 0.9, 4.0]}],
	["screen", "Desk Screen", "displays", ESS + "Prop_Screen.gltf", Vector3(0.74, 0.57, 0.39), 2, {"copper_wire": 1}, {"soft": true}],
	["poster_nebula", "Nebula Print", "displays", "make:poster", Vector3(1.8, 1.1, 0.05), 2, {}, {"mount": "wall"}],
	["poster_planet", "Planet Print", "displays", "make:poster", Vector3(1.2, 1.2, 0.05), 2, {}, {"mount": "wall"}],
	["specimen_oculus", "Specimen: Oculus", "displays", KIT + "Alien_Oculichrysalis.gltf", Vector3(0.81, 1.53, 0.82), 6, {"circuit_board": 1}, {}],
	["specimen_cyclop", "Specimen: Cyclop", "displays", KIT + "Alien_Cyclop.gltf", Vector3(1.07, 2.01, 1.22), 6, {"circuit_board": 1}, {}],
	["model_ship", "Model Starship", "displays", "res://assets/scifi_runtime/ships/Zenith.gltf", Vector3(0.9, 0.35, 0.9), 3, {}, {"soft": true, "fit": true}],

	["computer", "Computer Terminal", "tech", ESS + "Prop_Computer.gltf", Vector3(0.74, 1.63, 0.56), 3, {"circuit_board": 1}, {}],
	["specimen_pod", "Stasis Pod", "tech", KIT + "Prop_Pod.gltf", Vector3(2.13, 4.13, 2.13), 10, {"steel_component": 1, "circuit_board": 1}, {"light": [Color(0.3, 0.8, 1.0), 1.0, 4.0]}],
	["teleport_pad", "Pad Projector", "tech", KIT + "Prop_Teleporter.gltf", Vector3(4.38, 0.8, 4.38), 10, {"steel_component": 1, "circuit_board": 1}, {"light": [Color(0.3, 0.8, 1.0), 1.2, 5.0]}],
	["fan_big", "Deck Fan", "tech", KIT + "Prop_Fan_Small.gltf", Vector3(1.68, 0.44, 1.68), 3, {"copper_wire": 1}, {"soft": true}],
	["barrel_fuel", "Fuel Barrel", "tech", ESS + "Prop_Barrel1.gltf", Vector3(0.72, 1.11, 0.65), 2, {}, {}],
	["barrel_coolant", "Coolant Barrel", "tech", ESS + "Prop_Barrel2_Closed.gltf", Vector3(0.54, 0.77, 0.54), 2, {}, {}],
	["rail", "Rail", "tech", KIT + "Prop_Rail_2.gltf", Vector3(0.07, 0.86, 1.95), 1, {}, {}],
	["column", "Column", "tech", KIT + "Column_Pipes.gltf", Vector3(0.87, 5.0, 0.87), 5, {}, {}],
	["crew_workbench", "Crew Workbench", "tech", "make:bench", Vector3(2.0, 1.15, 0.9), 6, {"circuit_board": 1}, {"station": "workbench"}],
	["crew_furnace", "Plasma Furnace", "tech", "make:furnace", Vector3(1.2, 1.8, 1.0), 6, {"iron_plate": 2}, {"station": "furnace", "light": [Color(1.0, 0.45, 0.15), 1.0, 4.0]}],
	["crew_fabricator", "Matter Fabricator", "tech", "make:fabricator", Vector3(1.8, 1.9, 1.1), 8, {"machine_frame": 1}, {"station": "fabricator", "light": [Color(0.3, 1.0, 0.7), 0.9, 4.0]}],

	["hab_dome", "Habitat Dome", "outpost", ENV + "GeodesicDome.gltf", Vector3(8.53, 5.28, 8.53), 20, {"steel_component": 2}, {"ground": true}],
	["hab_single", "Habitat Module", "outpost", ENV + "House_Single.gltf", Vector3(3.99, 4.0, 3.8), 12, {"iron_plate": 2}, {"ground": true}],
	["hab_long", "Long Habitat", "outpost", ENV + "House_Long.gltf", Vector3(3.99, 4.31, 7.79), 18, {"iron_plate": 4}, {"ground": true}],
	["hab_open", "Open Habitat", "outpost", ENV + "House_Open.gltf", Vector3(3.99, 4.0, 3.61), 10, {"iron_plate": 2}, {"ground": true, "hollow": true}],
	["hab_cylinder", "Silo", "outpost", ENV + "House_Cylinder.gltf", Vector3(5.61, 4.32, 5.61), 16, {"steel_component": 1}, {"ground": true}],
	["hab_base", "Command Base", "outpost", ENV + "Base_Large.gltf", Vector3(8.53, 4.97, 8.53), 24, {"steel_component": 3}, {"ground": true}],
	["solar_small", "Solar Panel", "outpost", ENV + "SolarPanel_Ground.gltf", Vector3(1.29, 1.1, 1.67), 4, {"copper_wire": 2}, {"ground": true, "makes": ["energy_cell", 10, 300, 60]}],
	["solar_array", "Solar Array", "outpost", ENV + "SolarPanel_Structure.gltf", Vector3(4.0, 3.07, 4.0), 10, {"copper_wire": 4}, {"ground": true, "makes": ["energy_cell", 30, 300, 180]}],
	["ore_drill", "Ore Drill", "outpost", "make:drill", Vector3(1.8, 2.6, 1.8), 8, {"steel_component": 2, "circuit_board": 1}, {"ground": true, "makes": ["ore", 3, 300, 18]}],
	["dish", "Satellite Dish", "outpost", ESS + "Prop_SatelliteDish.gltf", Vector3(1.84, 5.79, 2.78), 10, {"circuit_board": 2}, {"ground": true}],
	["antenna", "Antenna Mast", "outpost", ENV + "Roof_Antenna.gltf", Vector3(1.41, 3.54, 1.43), 5, {"copper_wire": 2}, {"ground": true}],
	["radar", "Radar", "outpost", ENV + "Roof_Radar.gltf", Vector3(1.63, 2.71, 1.65), 5, {"circuit_board": 1}, {"ground": true}],
	["cargo_stack", "Cargo Stack", "outpost", ESS + "Prop_Crate_Tarp_Large.gltf", Vector3(3.22, 1.57, 1.72), 8, {}, {"ground": true, "holds": [12, 14]}],
]


## What an ore drill brings up on each world.
const DRILL_ORE := {"industria": "iron_ore", "cinder": "copper_ore", "rustfall": "scrap_metal", "frosthollow": "cobalt_ore", "glowmire": "lunite_ore", "tidewater": "copper_ore", "nocturne": "scrap_metal", "zephyr": "cobalt_ore"}
const MED_KIT_SECONDS := 180
const MED_KIT_HEALS := 60.0


## What a working piece has ready, how far its clock moves when that is taken, and the seconds until more is ready.
static func ready(makes: Array, since: int, now: int) -> Dictionary:
	var every := int(makes[2])
	var most := int(makes[3]) / int(makes[1])
	var rounds := maxi(0, now - since) / every
	if rounds >= most:
		return {"qty": most * int(makes[1]), "since": now, "wait": 0}
	return {"qty": rounds * int(makes[1]), "since": since + rounds * every, "wait": every - maxi(0, now - since) % every}


static func pieces() -> Array:
	return PIECES + Homestead.furniture()


static func definitions() -> Array[Dictionary]:
	var angles := []
	for step in 24:
		angles.append(step * 15)
	var out: Array[Dictionary] = []
	for row: Array in pieces():
		var options: Dictionary = row[7]
		var costs := [{"def_id": "scrap_metal", "qty": int(row[5])}] if int(row[5]) > 0 else []
		for id: String in row[6]:
			costs.append({"def_id": id, "qty": int(row[6][id])})
		var size: Vector3 = row[4]
		out.append({
			"id": row[0], "display_name": row[1], "description": "", "category": row[2], "icon_id": "item.scrap_metal",
			"scene": "res://scenes/build/building_piece.tscn", "mesh": "box", "costs": costs, "size": size,
			"snap_points": ["center"], "rotations": angles, "max_health": 100, "tier": 1, "support": "decor",
			"color": Color(0.6, 0.65, 0.7), "role": "decor", "refund_ratio": 1.0, "model": row[3],
			"mount": str(options.get("mount", "floor")), "holds": options.get("holds", []), "light": options.get("light", []),
			"station_type": str(options.get("station", "")), "soft": bool(options.get("soft", false)),
			"hollow": bool(options.get("hollow", false)), "ground": bool(options.get("ground", false)), "fit": bool(options.get("fit", false)),
			"makes": options.get("makes", []), "does": str(options.get("does", "")),
			"range": 6.0 + maxf(size.x, size.z) * 0.6,
		})
	return out


static func finish(index: int) -> Dictionary:
	return FINISHES[clampi(index, 0, FINISHES.size() - 1)]


## What a piece costs in a finish.
static func costs(def: Dictionary, finish_index: int) -> Array:
	var out: Array = (def.get("costs", []) as Array).duplicate(true)
	var extra: Dictionary = FINISH_COST[int(finish(finish_index).tier)]
	if extra.is_empty():
		return out
	for cost: Dictionary in out:
		if cost.def_id == extra.def_id:
			cost.qty = int(cost.qty) + int(extra.qty)
			return out
	out.append(extra.duplicate())
	return out
