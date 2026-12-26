extends RefCounted

## Materials found on other worlds, what is made from them, and what a maker must know first.
## Fabrication rank grows with every finished job. Blueprints come from quests, traders and caches.

const RANK_XP := [0, 40, 120, 260, 480, 800, 1250, 1850, 2600, 3500]
const RANK_NAMES := ["Tinkerer", "Hand", "Maker", "Smith", "Machinist", "Engineer", "Fabricator", "Artificer", "Master", "Grandmaster"]
const TIER_XP := [5, 5, 12, 25, 40]
## The first time somebody makes a thing teaches this many times as much.
const FIRST_TIME := 4
## Rank needed for arms and armor of tier 1 to 4.
const ARMS_RANK := [1, 1, 2, 4, 6]

const PERKS := {
	3: "10% chance of an extra item",
	5: "Jobs run 15% faster",
	7: "20% chance of an extra item",
	9: "Jobs run 30% faster",
	10: "30% chance of an extra item",
}

const ITEMS := [
	{"id": "steel_ingot", "display_name": "Steel Ingot", "category": "material", "width": 2, "height": 1, "weight": 1.3, "max_stack": 20, "color": [0.66, 0.7, 0.75, 1], "icon_id": "materials.bars_silver"},
	{"id": "lunite_ore", "display_name": "Lunite Ore", "category": "material", "width": 2, "height": 2, "weight": 0.7, "max_stack": 20, "color": [0.75, 0.78, 0.85, 1], "icon_id": "resources.resource_scandium"},
	{"id": "lunite_ingot", "display_name": "Lunite Ingot", "category": "material", "width": 2, "height": 1, "weight": 0.6, "max_stack": 20, "color": [0.8, 0.84, 0.92, 1], "icon_id": "materials.bars_iron"},
	{"id": "cobalt_ore", "display_name": "Cobalt Ore", "category": "material", "width": 2, "height": 2, "weight": 1.1, "max_stack": 20, "color": [0.2, 0.35, 0.75, 1], "icon_id": "resources.gems_blue"},
	{"id": "cobalt_ingot", "display_name": "Cobalt Ingot", "category": "material", "width": 2, "height": 1, "weight": 1.2, "max_stack": 20, "color": [0.25, 0.42, 0.8, 1], "icon_id": "materials.superalloy"},
	{"id": "cryo_crystal", "display_name": "Cryo Crystal", "category": "material", "width": 1, "height": 2, "weight": 0.4, "max_stack": 20, "color": [0.45, 0.9, 1.0, 1], "icon_id": "general.gem_blue"},
	{"id": "lumen_resin", "display_name": "Lumen Resin", "category": "material", "width": 1, "height": 1, "weight": 0.2, "max_stack": 30, "color": [0.8, 0.4, 1.0, 1], "icon_id": "resources.epoxy_resin"},
	{"id": "alloy_plate", "display_name": "Alloy Plate", "category": "component", "width": 2, "height": 2, "weight": 1.0, "max_stack": 10, "color": [0.72, 0.8, 0.86, 1], "icon_id": "materials.steel_reinforcement"},
	{"id": "power_cell", "display_name": "Power Cell", "category": "component", "width": 1, "height": 2, "weight": 0.6, "max_stack": 10, "color": [0.3, 0.6, 1.0, 1], "icon_id": "items.battery"},
	{"id": "cryo_lens", "display_name": "Cryo Lens", "category": "component", "width": 2, "height": 2, "weight": 0.4, "max_stack": 5, "color": [0.6, 0.95, 1.0, 1], "icon_id": "materials.glass"},
	{"id": "lumen_gel", "display_name": "Lumen Gel", "category": "component", "width": 1, "height": 2, "weight": 0.4, "max_stack": 5, "color": [0.9, 0.5, 1.0, 1], "icon_id": "industrial.scifi_resource_canister"},
	{"id": "echo_prism", "display_name": "Echo Prism", "category": "component", "width": 1, "height": 1, "weight": 0.1, "max_stack": 20, "color": [0.55, 1.0, 0.9, 1], "icon_id": "resources.gems_blue"},
	{"id": "resonance_core", "display_name": "Resonance Core", "category": "component", "width": 3, "height": 3, "weight": 3.0, "max_stack": 1, "color": [0.75, 0.55, 1.0, 1], "icon_id": "items.atomic_sign"},
	{"id": "fuel_cell", "display_name": "Fuel Cell", "category": "consumable", "width": 2, "height": 2, "weight": 1.5, "max_stack": 5, "color": [1.0, 0.6, 0.2, 1], "icon_id": "navigation.canister_gas"},
	{"id": "choir_fragment", "display_name": "Choir Fragment", "category": "relic", "width": 1, "height": 1, "weight": 0.1, "max_stack": 50, "color": [0.75, 0.5, 1.0, 1], "icon_id": "general.gem_purple"},
	{"id": "sealed_cargo", "display_name": "Sealed Cargo", "category": "contract", "width": 3, "height": 2, "weight": 6.0, "max_stack": 4, "color": [0.7, 0.55, 0.3, 1], "icon_id": "items.crate_supply"},
	{"id": "scanner_mk2", "display_name": "Survey Scanner Mk II", "category": "device", "width": 2, "height": 2, "weight": 0.8, "max_stack": 1, "color": [0.4, 0.9, 0.8, 1], "icon_id": "industrial.matter_manipulator"},
	{"id": "scanner_mk3", "display_name": "Choir Scanner", "category": "device", "width": 2, "height": 2, "weight": 0.8, "max_stack": 1, "color": [0.8, 0.6, 1.0, 1], "icon_id": "industrial.vr_headset"},
	{"id": "titanium_ore", "display_name": "Titanium Ore", "category": "material", "width": 2, "height": 2, "weight": 0.9, "max_stack": 20, "color": [0.62, 0.7, 0.68, 1], "icon_id": "resources.resource_scandium"},
	{"id": "silica", "display_name": "Silica Sand", "category": "material", "width": 1, "height": 1, "weight": 0.4, "max_stack": 50, "color": [0.95, 0.86, 0.62, 1], "icon_id": "materials.glass"},
	{"id": "crude_oil", "display_name": "Crude Oil", "category": "material", "width": 1, "height": 1, "weight": 0.4, "max_stack": 50, "color": [0.3, 0.2, 0.34, 1], "icon_id": "resources.water_drop"},
	{"id": "raw_gas", "display_name": "Raw Gas", "category": "material", "width": 1, "height": 1, "weight": 0.1, "max_stack": 50, "color": [0.6, 0.95, 0.62, 1], "icon_id": "industrial.scifi_resource_canister"},
	{"id": "refined_fuel", "display_name": "Refined Fuel", "category": "material", "width": 1, "height": 1, "weight": 0.4, "max_stack": 50, "color": [1.0, 0.72, 0.3, 1], "icon_id": "navigation.canister_gas"},
	{"id": "polymer", "display_name": "Polymer", "category": "component", "width": 1, "height": 1, "weight": 0.2, "max_stack": 30, "color": [0.9, 0.9, 0.86, 1], "icon_id": "resources.epoxy_resin"},
	{"id": "silicon_wafer", "display_name": "Silicon Wafer", "category": "component", "width": 1, "height": 1, "weight": 0.1, "max_stack": 30, "color": [0.5, 0.6, 0.75, 1], "icon_id": "materials.glass"},
	{"id": "titanium_ingot", "display_name": "Titanium Ingot", "category": "material", "width": 2, "height": 1, "weight": 0.8, "max_stack": 20, "color": [0.74, 0.82, 0.8, 1], "icon_id": "materials.bars_silver"},
	{"id": "alloy_axe", "display_name": "Alloy Axe", "category": "tool", "width": 2, "height": 3, "weight": 1.6, "max_stack": 1, "color": [0.72, 0.8, 0.86, 1], "icon_id": "tool.steel_axe", "equip_slot": "tool", "tool_type": "axe", "damage": 24, "attack_cooldown": 0.4, "range_m": 2.1},
	{"id": "alloy_pickaxe", "display_name": "Alloy Pickaxe", "category": "tool", "width": 2, "height": 4, "weight": 1.7, "max_stack": 1, "color": [0.72, 0.8, 0.86, 1], "icon_id": "tool.steel_pickaxe", "equip_slot": "tool", "tool_type": "pickaxe", "damage": 22, "attack_cooldown": 0.45, "range_m": 2.1},
]

const RESOURCES := [
	{"id": "lunite_deposit", "display_name": "Lunite Deposit", "category": "ore", "max_durability": 110, "required_tool": "pickaxe", "yield_def_id": "lunite_ore", "yield_min": 1, "yield_max": 3, "hit_damage": 18, "respawn_sec": 80, "xp_reward": 16, "color": [0.75, 0.78, 0.85, 1], "loot_table_id": ""},
	{"id": "cobalt_deposit", "display_name": "Cobalt Deposit", "category": "ore", "max_durability": 120, "required_tool": "pickaxe", "yield_def_id": "cobalt_ore", "yield_min": 1, "yield_max": 3, "hit_damage": 18, "respawn_sec": 85, "xp_reward": 18, "color": [0.2, 0.35, 0.75, 1], "loot_table_id": ""},
	{"id": "cryo_deposit", "display_name": "Cryo Crystals", "category": "ore", "max_durability": 90, "required_tool": "pickaxe", "yield_def_id": "cryo_crystal", "yield_min": 1, "yield_max": 2, "hit_damage": 18, "respawn_sec": 90, "xp_reward": 22, "color": [0.45, 0.9, 1.0, 1], "loot_table_id": ""},
	{"id": "lumen_growth", "display_name": "Lumen Growth", "category": "plant", "max_durability": 60, "required_tool": "axe", "yield_def_id": "lumen_resin", "yield_min": 1, "yield_max": 3, "hit_damage": 20, "respawn_sec": 75, "xp_reward": 24, "color": [0.8, 0.4, 1.0, 1], "loot_table_id": ""},
]

## rank: fabrication rank needed. blueprint: must be known, or "" for none.
const RECIPES := [
	{"id": "furnace_steel_ingot", "station_type": "furnace", "tier": 1, "duration_sec": 7.0, "rank": 1, "blueprint": "steelwork", "in": [["iron_ingot", 1], ["charcoal", 2]], "out": ["steel_ingot", 1]},
	{"id": "furnace_lunite_ingot", "station_type": "furnace", "tier": 2, "duration_sec": 8.0, "rank": 2, "blueprint": "", "in": [["lunite_ore", 2], ["charcoal", 1]], "out": ["lunite_ingot", 1]},
	{"id": "furnace_cobalt_ingot", "station_type": "furnace", "tier": 2, "duration_sec": 8.0, "rank": 2, "blueprint": "", "in": [["cobalt_ore", 2], ["charcoal", 1]], "out": ["cobalt_ingot", 1]},
	{"id": "bench_iron_axe", "station_type": "workbench", "tier": 1, "duration_sec": 6.0, "rank": 2, "blueprint": "", "in": [["iron_plate", 2], ["tool_handle", 1], ["fastener", 2]], "out": ["iron_axe", 1]},
	{"id": "bench_iron_pickaxe", "station_type": "workbench", "tier": 1, "duration_sec": 6.0, "rank": 2, "blueprint": "", "in": [["iron_plate", 2], ["tool_handle", 1], ["fastener", 2]], "out": ["iron_pickaxe", 1]},
	{"id": "bench_steel_axe", "station_type": "workbench", "tier": 2, "duration_sec": 9.0, "rank": 3, "blueprint": "steelwork", "in": [["steel_ingot", 3], ["tool_handle", 1], ["steel_component", 1]], "out": ["steel_axe", 1]},
	{"id": "bench_steel_pickaxe", "station_type": "workbench", "tier": 2, "duration_sec": 9.0, "rank": 3, "blueprint": "steelwork", "in": [["steel_ingot", 3], ["tool_handle", 1], ["steel_component", 1]], "out": ["steel_pickaxe", 1]},
	{"id": "bench_alloy_plate", "station_type": "workbench", "tier": 2, "duration_sec": 8.0, "rank": 3, "blueprint": "", "in": [["steel_ingot", 1], ["lunite_ingot", 1]], "out": ["alloy_plate", 1]},
	{"id": "bench_fuel_cell", "station_type": "workbench", "tier": 2, "duration_sec": 8.0, "rank": 2, "blueprint": "fuel", "in": [["charcoal", 3], ["copper_wire", 1], ["scrap_metal", 2]], "out": ["fuel_cell", 1]},
	{"id": "bench_cryo_lens", "station_type": "workbench", "tier": 3, "duration_sec": 10.0, "rank": 4, "blueprint": "", "in": [["cryo_crystal", 2], ["steel_component", 1]], "out": ["cryo_lens", 1]},
	{"id": "fab_power_cell", "station_type": "fabricator", "tier": 3, "duration_sec": 9.0, "rank": 3, "blueprint": "", "in": [["cobalt_ingot", 1], ["circuit_board", 1], ["copper_wire", 2]], "out": ["power_cell", 1]},
	{"id": "fab_lumen_gel", "station_type": "fabricator", "tier": 3, "duration_sec": 10.0, "rank": 4, "blueprint": "", "in": [["lumen_resin", 3], ["charcoal", 1]], "out": ["lumen_gel", 1]},
	{"id": "fab_scanner_mk2", "station_type": "fabricator", "tier": 3, "duration_sec": 14.0, "rank": 4, "blueprint": "scanner", "in": [["cryo_lens", 1], ["power_cell", 1], ["circuit_board", 2]], "out": ["scanner_mk2", 1]},
	{"id": "fab_alloy_axe", "station_type": "fabricator", "tier": 3, "duration_sec": 14.0, "rank": 4, "blueprint": "alloy_tools", "in": [["alloy_plate", 2], ["tool_handle", 1], ["power_cell", 1]], "out": ["alloy_axe", 1]},
	{"id": "fab_alloy_pickaxe", "station_type": "fabricator", "tier": 3, "duration_sec": 14.0, "rank": 4, "blueprint": "alloy_tools", "in": [["alloy_plate", 2], ["tool_handle", 1], ["power_cell", 1]], "out": ["alloy_pickaxe", 1]},
	{"id": "fab_resonance_core", "station_type": "fabricator", "tier": 4, "duration_sec": 25.0, "rank": 5, "blueprint": "resonance", "in": [["alloy_plate", 2], ["power_cell", 2], ["cryo_lens", 1], ["lumen_gel", 1]], "out": ["resonance_core", 1]},
	# Slow work for a refinery outdoors. These times are the real ones, so a batch takes hours.
	{"id": "refine_fuel", "station_type": "refinery", "tier": 1, "duration_sec": 90.0, "rank": 1, "blueprint": "", "in": [["crude_oil", 2]], "out": ["refined_fuel", 1]},
	{"id": "refine_gas", "station_type": "refinery", "tier": 1, "duration_sec": 90.0, "rank": 1, "blueprint": "", "in": [["raw_gas", 2]], "out": ["refined_fuel", 1]},
	{"id": "refine_iron", "station_type": "refinery", "tier": 1, "duration_sec": 360.0, "rank": 1, "blueprint": "", "in": [["iron_ore", 4], ["refined_fuel", 1]], "out": ["iron_ingot", 2]},
	{"id": "refine_copper", "station_type": "refinery", "tier": 1, "duration_sec": 360.0, "rank": 1, "blueprint": "", "in": [["copper_ore", 4], ["refined_fuel", 1]], "out": ["copper_ingot", 2]},
	{"id": "refine_polymer", "station_type": "refinery", "tier": 2, "duration_sec": 180.0, "rank": 2, "blueprint": "", "in": [["crude_oil", 3], ["water", 1]], "out": ["polymer", 1]},
	{"id": "refine_wafer", "station_type": "refinery", "tier": 2, "duration_sec": 240.0, "rank": 2, "blueprint": "", "in": [["silica", 4], ["raw_gas", 1]], "out": ["silicon_wafer", 1]},
	{"id": "refine_titanium", "station_type": "refinery", "tier": 2, "duration_sec": 240.0, "rank": 2, "blueprint": "", "in": [["titanium_ore", 2], ["refined_fuel", 1]], "out": ["titanium_ingot", 1]},
	{"id": "refine_fuel_cell", "station_type": "refinery", "tier": 2, "duration_sec": 600.0, "rank": 2, "blueprint": "", "in": [["refined_fuel", 4], ["polymer", 1], ["copper_wire", 1]], "out": ["fuel_cell", 1]},
	{"id": "bench_titanium_alloy", "station_type": "workbench", "tier": 2, "duration_sec": 8.0, "rank": 3, "blueprint": "", "in": [["titanium_ingot", 3], ["polymer", 1]], "out": ["alloy_plate", 1]},
	{"id": "fab_wafer_cell", "station_type": "fabricator", "tier": 3, "duration_sec": 9.0, "rank": 3, "blueprint": "", "in": [["silicon_wafer", 3], ["polymer", 2], ["copper_wire", 2]], "out": ["power_cell", 1]},
	{"id": "fab_deed_pumpjack", "station_type": "fabricator", "tier": 2, "duration_sec": 20.0, "rank": 2, "blueprint": "", "in": [["machine_frame", 2], ["steel_component", 4], ["copper_coil", 2]], "out": ["deed_pumpjack", 1]},
	{"id": "fab_deed_gas_tap", "station_type": "fabricator", "tier": 2, "duration_sec": 20.0, "rank": 2, "blueprint": "", "in": [["machine_frame", 1], ["steel_component", 4], ["copper_coil", 1]], "out": ["deed_gas_tap", 1]},
	{"id": "fab_deed_refinery", "station_type": "fabricator", "tier": 2, "duration_sec": 30.0, "rank": 3, "blueprint": "", "in": [["machine_frame", 4], ["steel_component", 6], ["circuit_board", 4]], "out": ["deed_refinery", 1]},
	{"id": "fab_scanner_mk3", "station_type": "fabricator", "tier": 4, "duration_sec": 25.0, "rank": 7, "blueprint": "masterwork", "in": [["scanner_mk2", 1], ["resonance_core", 1], ["lumen_gel", 2]], "out": ["scanner_mk3", 1]},
]

const BLUEPRINTS := {
	"steelwork": {"title": "Steelwork", "hint": "Bram, for looking into the dead station"},
	"fuel": {"title": "Fuel chemistry", "hint": "Sable Vance on Meridian"},
	"alloy_tools": {"title": "Alloy tools", "hint": "Dax Brannock on Cinder"},
	"scanner": {"title": "Survey optics", "hint": "Dr. Maren on Frosthollow, or Quill on Meridian"},
	"resonance": {"title": "Resonance core", "hint": "The main story"},
	"masterwork": {"title": "Choir works", "hint": "The end of the main story"},
}

## What traders carry: [item, price, reputation rank needed]. "bp:" entries teach a blueprint.
const SHOPS := {
	"compact": [["iron_plate", 14, 0], ["fastener", 3, 0], ["concrete", 6, 0], ["steel_ingot", 26, 1], ["machine_frame", 110, 1], ["alloy_plate", 70, 2], ["bp:alloy_tools", 600, 3], ["gear:armor_bastion_chest:3", 1400, 3], ["gear:scatter_cannon:3", 1300, 3], ["gear:helios_rifle:3", 3200, 4]],
	"freehold": [["ration_pack", 8, 0], ["scrap_metal", 4, 0], ["fuel_cell", 38, 0], ["circuit_board", 24, 1], ["bp:fuel", 220, 1], ["power_cell", 85, 2], ["lumen_gel", 160, 3], ["gear:arc_revolver:3", 1200, 3], ["gear:armor_shade_chest:3", 1700, 3], ["gear:storm_lance:3", 3200, 4]],
	"wayfinders": [["copper_wire", 5, 0], ["repair_kit", 18, 0], ["cryo_crystal", 32, 1], ["bp:scanner", 420, 2], ["cryo_lens", 120, 2], ["lumen_resin", 34, 3], ["gear:longreach_rifle:3", 1300, 3], ["gear:armor_luminar_chest:3", 1900, 3], ["gear:arc_staff:3", 3200, 4]],
}

## What one unit is worth. Traders buy at this price, and contracts pay more.
const FRAGMENT_TRADERS := ["quill", "tamsin"]
const FRAGMENT_SHOP := [["fuel_cell", 1, 2], ["cryo_crystal", 1, 4], ["power_cell", 2, 1], ["lumen_gel", 3, 1], ["bp:scanner", 6, 1], ["bp:alloy_tools", 7, 1], ["gear", 8, 1], ["resonance_core", 14, 1]]

const VALUES := {
	"wood": 1, "stone": 1, "iron_ore": 2, "copper_ore": 2, "scrap_metal": 2, "charcoal": 2, "wildlife_hide": 5, "scavenger_parts": 5,
	"wood_plank": 1, "stone_brick": 2, "iron_ingot": 6, "copper_ingot": 6, "iron_plate": 10, "copper_wire": 2, "iron_gear": 20, "circuit_board": 10,
	"fastener": 2, "steel_component": 15, "machine_frame": 72, "copper_coil": 18, "steel_ingot": 15, "lunite_ore": 6, "lunite_ingot": 16,
	"cobalt_ore": 7, "cobalt_ingot": 18, "cryo_crystal": 12, "lumen_resin": 10, "alloy_plate": 40, "power_cell": 48, "cryo_lens": 56, "lumen_gel": 55, "fuel_cell": 20,
	"titanium_ore": 3, "silica": 1, "crude_oil": 1, "raw_gas": 1, "refined_fuel": 3, "polymer": 6, "silicon_wafer": 8, "titanium_ingot": 8,
	"sunroot": 4, "ashbean": 5, "rustgourd": 7, "rimeberry": 7, "lampfruit": 11, "brineleaf": 5, "nightcap": 8, "fossil_shard": 9,
	"seed_sunroot": 1, "seed_ashbean": 1, "seed_rustgourd": 1, "seed_rimeberry": 1, "seed_lampfruit": 2, "seed_brineleaf": 1, "seed_nightcap": 1,
	"meal_root_mash": 14, "meal_ash_stew": 24, "meal_harbour_broth": 24, "meal_stuffed_gourd": 26, "meal_rime_tart": 32, "meal_lantern_curry": 42, "meal_midnight_noodles": 34, "meal_surveyors_hash": 38, "meal_seven_skies": 80,
}


static func rank(xp: int) -> int:
	var out := 1
	for i in RANK_XP.size():
		if xp >= int(RANK_XP[i]):
			out = i + 1
	return out


static func recipe_row(recipe_id: String) -> Dictionary:
	for row: Dictionary in RECIPES:
		if str(row.id) == recipe_id:
			return row
	return {}


static func extra_chance(rank_now: int) -> float:
	return 0.3 if rank_now >= 10 else (0.2 if rank_now >= 7 else (0.1 if rank_now >= 3 else 0.0))


static func speed(rank_now: int) -> float:
	return 0.7 if rank_now >= 9 else (0.85 if rank_now >= 5 else 1.0)


## How much more a better tool brings home.
static func tool_bonus(def_id: String) -> int:
	if def_id.begins_with("alloy_"):
		return 2
	return 1 if def_id.begins_with("steel_") else 0


static func install() -> void:
	for data: Dictionary in ITEMS + load("res://game/quests/homestead.gd").items():
		Items.catalog().register_def(ItemDef.from_dict(data))
	preload("res://items/variety.gd").install(Items.catalog())
	for data: Dictionary in RESOURCES:
		var def := ResourceDef.from_dict(data)
		GameData.resources[def.id] = def
	for row: Dictionary in RECIPES:
		if RecipeRegistry.has_recipe(str(row.id)):
			continue
		var inputs := []
		for entry: Array in row["in"]:
			inputs.append({"def_id": entry[0], "qty": entry[1]})
		RecipeRegistry._register({"id": row.id, "station_type": row.station_type, "tier": row.tier, "duration_sec": row.duration_sec, "inputs": inputs, "outputs": [{"def_id": row.out[0], "qty": row.out[1]}]})


## A random piece of good equipment for this level, for the weapons system's grant().
static func arms_crate(level: int) -> Dictionary:
	var arsenal: GDScript = load("res://game/combat/arsenal.gd")
	var quality: GDScript = load("res://game/combat/quality.gd")
	var best := clampi(1 + int(level / 4.0), 1, 4)
	var ids := []
	for data: Dictionary in arsenal.item_dicts():
		if quality.applies(str(data.id)) and int(quality.tier(str(data.id))) in [best, maxi(1, best - 1)]:
			ids.append(str(data.id))
	return {"id": ids.pick_random() if not ids.is_empty() else "", "quality": 3 if randf() < 0.3 else 2}
