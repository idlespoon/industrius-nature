extends Node

const Arsenal = preload("res://game/combat/arsenal.gd")

## Data-driven defs for resources, loot, and progression.

var resources := {}
var loot_tables := {}
var xp_table: Array[int] = []


func _ready() -> void:
	_register_items()
	_register_arsenal()
	_register_resources()
	_register_loot()
	_build_xp_table()


func get_resource(id: String) -> ResourceDef:
	return resources.get(id) as ResourceDef


func get_loot(id: String) -> LootTable:
	return loot_tables.get(id) as LootTable


const MAX_LEVEL := 20


func xp_span(level: int) -> int:
	if level < 1 or level >= MAX_LEVEL:
		return 0
	return int(round(45.0 * pow(float(level), 1.75))) + 30


func xp_to_reach(level: int) -> int:
	if level <= 1:
		return 0
	var capped := mini(level, MAX_LEVEL)
	# xp_table[0] is the experience that finishes level 1, which is the cost of reaching level 2.
	var idx := capped - 2
	if idx < 0 or xp_table.is_empty():
		return 0
	return xp_table[mini(idx, xp_table.size() - 1)]


func xp_into_level(level: int, xp: int) -> int:
	return maxi(0, xp - xp_to_reach(level))


func xp_need_for_level(level: int) -> int:
	if level >= MAX_LEVEL:
		return maxi(1, xp_span(MAX_LEVEL - 1))
	return maxi(1, xp_span(level))


func _build_xp_table() -> void:
	xp_table.clear()
	var total := 0
	for level in range(1, MAX_LEVEL + 1):
		total += xp_span(level)
		xp_table.append(total)


func _register_items() -> void:
	var catalog := Items.catalog()
	for data in [
		{"id": "wood", "display_name": "Wood", "category": "material", "width": 2, "height": 1, "weight": 0.5, "max_stack": 30, "color": [0.45, 0.3, 0.15, 1], "icon_id": "item.wood"},
		{"id": "stone", "display_name": "Stone", "category": "material", "width": 2, "height": 2, "weight": 0.8, "max_stack": 30, "color": [0.55, 0.55, 0.5, 1], "icon_id": "item.stone"},
		{"id": "iron_ore", "display_name": "Iron Ore", "category": "material", "width": 2, "height": 2, "weight": 1.0, "max_stack": 20, "color": [0.45, 0.35, 0.3, 1], "icon_id": "item.iron_ore"},
		{"id": "copper_ore", "display_name": "Copper Ore", "category": "material", "width": 2, "height": 2, "weight": 0.9, "max_stack": 20, "color": [0.7, 0.45, 0.2, 1], "icon_id": "item.copper_ore"},
		{"id": "primitive_axe", "display_name": "Primitive Axe", "category": "tool", "width": 2, "height": 3, "weight": 1.5, "max_stack": 1, "color": [0.5, 0.4, 0.2, 1], "icon_id": "tool.primitive_axe", "equip_slot": "tool", "tool_type": "axe", "damage": 8, "attack_cooldown": 0.55, "range_m": 1.8},
		{"id": "primitive_pickaxe", "display_name": "Primitive Pickaxe", "category": "tool", "width": 2, "height": 4, "weight": 1.6, "max_stack": 1, "color": [0.45, 0.45, 0.5, 1], "icon_id": "tool.primitive_pickaxe", "equip_slot": "tool", "tool_type": "pickaxe", "damage": 7, "attack_cooldown": 0.6, "range_m": 1.8},
		{"id": "basic_melee", "display_name": "Basic Blade", "category": "weapon", "width": 1, "height": 4, "weight": 1.2, "max_stack": 1, "color": [0.7, 0.7, 0.75, 1], "icon_id": "weapon.basic_melee", "equip_slot": "melee", "damage": 12, "attack_cooldown": 0.45, "range_m": 1.9},
		{"id": "basic_firearm", "display_name": "Basic Sidearm", "category": "weapon", "width": 3, "height": 2, "weight": 1.4, "max_stack": 1, "color": [0.25, 0.25, 0.28, 1], "icon_id": "weapon.basic_firearm", "equip_slot": "firearm", "damage": 18, "attack_cooldown": 0.35, "range_m": 18.0, "ammo_def": "ammo_ball", "magazine_size": 6},
		{"id": "ammo_ball", "display_name": "Lead Ball", "category": "ammo", "width": 1, "height": 1, "weight": 0.05, "max_stack": 40, "color": [0.6, 0.6, 0.55, 1], "icon_id": "item.ammo_ball"},
		{"id": "wildlife_hide", "display_name": "Hide", "category": "material", "width": 3, "height": 2, "weight": 0.6, "max_stack": 10, "color": [0.55, 0.4, 0.25, 1], "icon_id": "item.wildlife_hide"},
		{"id": "scavenger_parts", "display_name": "Scavenged Parts", "category": "material", "width": 2, "height": 2, "weight": 0.35, "max_stack": 20, "color": [0.5, 0.55, 0.4, 1], "icon_id": "item.scavenger_parts"},
		{"id": "charcoal", "display_name": "Charcoal", "category": "material", "width": 1, "height": 1, "weight": 0.2, "max_stack": 30, "color": [0.15, 0.14, 0.13, 1], "icon_id": "item.charcoal"},
		{"id": "iron_ingot", "display_name": "Iron Ingot", "category": "material", "width": 2, "height": 1, "weight": 1.2, "max_stack": 20, "color": [0.55, 0.56, 0.58, 1], "icon_id": "item.iron_ingot"},
		{"id": "copper_ingot", "display_name": "Copper Ingot", "category": "material", "width": 2, "height": 1, "weight": 1.1, "max_stack": 20, "color": [0.72, 0.42, 0.22, 1], "icon_id": "item.copper_ingot"},
		{"id": "stone_brick", "display_name": "Stone Brick", "category": "material", "width": 2, "height": 1, "weight": 0.9, "max_stack": 20, "color": [0.5, 0.48, 0.44, 1], "icon_id": "item.stone_brick"},
		{"id": "iron_plate", "display_name": "Iron Plate", "category": "material", "width": 2, "height": 2, "weight": 1.4, "max_stack": 10, "color": [0.62, 0.64, 0.68, 1], "icon_id": "item.iron_plate"},
		{"id": "copper_wire", "display_name": "Copper Wire", "category": "material", "width": 2, "height": 1, "weight": 0.15, "max_stack": 40, "color": [0.8, 0.48, 0.2, 1], "icon_id": "item.copper_wire"},
		{"id": "iron_gear", "display_name": "Iron Gear", "category": "material", "width": 2, "height": 2, "weight": 0.6, "max_stack": 15, "color": [0.45, 0.46, 0.5, 1], "icon_id": "item.iron_gear"},
		{"id": "fastener", "display_name": "Fastener", "category": "material", "width": 1, "height": 1, "weight": 0.05, "max_stack": 40, "color": [0.4, 0.4, 0.42, 1], "icon_id": "item.fastener"},
		{"id": "circuit_board", "display_name": "Circuit Board", "category": "material", "width": 2, "height": 1, "weight": 0.25, "max_stack": 10, "color": [0.2, 0.45, 0.28, 1], "icon_id": "item.circuit_board"},
		{"id": "tool_handle", "display_name": "Tool Handle", "category": "material", "width": 1, "height": 3, "weight": 0.4, "max_stack": 10, "color": [0.5, 0.34, 0.18, 1], "icon_id": "item.tool_handle"},
		{"id": "repair_kit", "display_name": "Repair Kit", "category": "material", "width": 2, "height": 2, "weight": 0.5, "max_stack": 5, "color": [0.7, 0.25, 0.2, 1], "icon_id": "item.repair_kit"},
		{"id": "reinforced_plank", "display_name": "Reinforced Plank", "category": "material", "width": 3, "height": 2, "weight": 1.0, "max_stack": 10, "color": [0.42, 0.3, 0.18, 1], "icon_id": "item.reinforced_plank"},
		{"id": "machine_frame", "display_name": "Machine Frame", "category": "component", "width": 3, "height": 3, "weight": 4.0, "max_stack": 1, "color": [0.35, 0.38, 0.42, 1], "icon_id": "item.machine_frame"},
		{"id": "copper_coil", "display_name": "Copper Coil", "category": "component", "width": 2, "height": 2, "weight": 1.0, "max_stack": 5, "color": [0.75, 0.4, 0.18, 1], "icon_id": "item.copper_coil"},
		{"id": "generator_housing", "display_name": "Generator Housing", "category": "component", "width": 4, "height": 3, "weight": 5.0, "max_stack": 1, "color": [0.4, 0.4, 0.36, 1], "icon_id": "item.generator_housing"},
		{"id": "industrial_generator", "display_name": "Industrial Generator", "category": "component", "width": 5, "height": 4, "weight": 8.0, "max_stack": 1, "color": [0.25, 0.45, 0.55, 1], "icon_id": "item.industrial_generator"},
		{"id": "concrete", "display_name": "Concrete", "category": "material", "width": 2, "height": 2, "weight": 1.6, "max_stack": 20, "color": [0.62, 0.62, 0.6, 1], "icon_id": "item.concrete"},
		{"id": "steel_component", "display_name": "Steel Component", "category": "material", "width": 2, "height": 2, "weight": 1.1, "max_stack": 15, "color": [0.48, 0.52, 0.58, 1], "icon_id": "item.steel_component"},
		{"id": "iron_axe", "display_name": "Iron Axe", "category": "tool", "width": 2, "height": 3, "weight": 1.8, "max_stack": 1, "color": [0.55, 0.56, 0.58, 1], "icon_id": "tool.iron_axe", "equip_slot": "tool", "tool_type": "axe", "damage": 12, "attack_cooldown": 0.5, "range_m": 1.9},
		{"id": "steel_axe", "display_name": "Steel Axe", "category": "tool", "width": 2, "height": 3, "weight": 2.0, "max_stack": 1, "color": [0.62, 0.66, 0.7, 1], "icon_id": "tool.steel_axe", "equip_slot": "tool", "tool_type": "axe", "damage": 16, "attack_cooldown": 0.46, "range_m": 2.0},
		{"id": "iron_pickaxe", "display_name": "Iron Pickaxe", "category": "tool", "width": 2, "height": 4, "weight": 1.9, "max_stack": 1, "color": [0.5, 0.52, 0.56, 1], "icon_id": "tool.iron_pickaxe", "equip_slot": "tool", "tool_type": "pickaxe", "damage": 11, "attack_cooldown": 0.55, "range_m": 1.9},
		{"id": "steel_pickaxe", "display_name": "Steel Pickaxe", "category": "tool", "width": 2, "height": 4, "weight": 2.1, "max_stack": 1, "color": [0.6, 0.64, 0.68, 1], "icon_id": "tool.steel_pickaxe", "equip_slot": "tool", "tool_type": "pickaxe", "damage": 15, "attack_cooldown": 0.5, "range_m": 2.0},
		{"id": "iron_hammer", "display_name": "Iron Hammer", "category": "tool", "width": 2, "height": 3, "weight": 2.2, "max_stack": 1, "color": [0.45, 0.46, 0.5, 1], "icon_id": "tool.iron_hammer", "equip_slot": "tool", "tool_type": "hammer", "damage": 14, "attack_cooldown": 0.62, "range_m": 1.7},
		{"id": "combat_knife", "display_name": "Combat Knife", "category": "weapon", "width": 1, "height": 3, "weight": 0.6, "max_stack": 1, "color": [0.7, 0.72, 0.74, 1], "icon_id": "weapon.combat_knife", "equip_slot": "melee", "damage": 10, "attack_cooldown": 0.28, "range_m": 1.5},
		{"id": "iron_blade", "display_name": "Iron Blade", "category": "weapon", "width": 1, "height": 4, "weight": 1.6, "max_stack": 1, "color": [0.62, 0.64, 0.68, 1], "icon_id": "weapon.iron_blade", "equip_slot": "melee", "damage": 18, "attack_cooldown": 0.42, "range_m": 2.0},
		{"id": "nail_bat", "display_name": "Nail Bat", "category": "weapon", "width": 1, "height": 4, "weight": 1.8, "max_stack": 1, "color": [0.5, 0.34, 0.18, 1], "icon_id": "weapon.nail_bat", "equip_slot": "melee", "damage": 16, "attack_cooldown": 0.5, "range_m": 1.9},
		{"id": "hunting_bow", "display_name": "Hunting Bow", "category": "weapon", "width": 2, "height": 4, "weight": 1.1, "max_stack": 1, "color": [0.46, 0.3, 0.16, 1], "icon_id": "weapon.hunting_bow", "equip_slot": "firearm", "damage": 16, "attack_cooldown": 0.55, "range_m": 22.0, "ammo_def": "arrow", "magazine_size": 1},
		{"id": "hunting_rifle", "display_name": "Hunting Rifle", "category": "weapon", "width": 4, "height": 2, "weight": 2.8, "max_stack": 1, "color": [0.32, 0.28, 0.22, 1], "icon_id": "weapon.hunting_rifle", "equip_slot": "firearm", "damage": 28, "attack_cooldown": 0.7, "range_m": 36.0, "ammo_def": "ammo_rifle", "magazine_size": 5},
		{"id": "pump_shotgun", "display_name": "Pump Shotgun", "category": "weapon", "width": 4, "height": 2, "weight": 3.0, "max_stack": 1, "color": [0.28, 0.26, 0.24, 1], "icon_id": "weapon.pump_shotgun", "equip_slot": "firearm", "damage": 34, "attack_cooldown": 0.85, "range_m": 12.0, "ammo_def": "ammo_shell", "magazine_size": 4},
		{"id": "arrow", "display_name": "Arrow", "category": "ammo", "width": 1, "height": 2, "weight": 0.04, "max_stack": 30, "color": [0.55, 0.42, 0.22, 1], "icon_id": "item.arrow"},
		{"id": "ammo_rifle", "display_name": "Rifle Round", "category": "ammo", "width": 1, "height": 1, "weight": 0.04, "max_stack": 40, "color": [0.55, 0.5, 0.28, 1], "icon_id": "item.ammo_rifle"},
		{"id": "ammo_shell", "display_name": "Shotgun Shell", "category": "ammo", "width": 1, "height": 1, "weight": 0.05, "max_stack": 24, "color": [0.7, 0.22, 0.18, 1], "icon_id": "item.ammo_shell"},
	]:
		catalog.register_def(ItemDef.from_dict(data))


func _register_resources() -> void:
	for data in [
		{"id": "tree", "display_name": "Tree", "category": "wood", "max_durability": 80, "required_tool": "axe",
			"yield_def_id": "wood", "yield_min": 2, "yield_max": 4, "hit_damage": 20, "respawn_sec": 50, "xp_reward": 8,
			"color": [0.2, 0.45, 0.18, 1], "loot_table_id": "tree_bonus"},
		{"id": "rock", "display_name": "Rock", "category": "stone", "max_durability": 90, "required_tool": "pickaxe",
			"yield_def_id": "stone", "yield_min": 2, "yield_max": 3, "hit_damage": 18, "respawn_sec": 55, "xp_reward": 8,
			"color": [0.5, 0.5, 0.48, 1], "loot_table_id": ""},
		{"id": "iron_deposit", "display_name": "Iron Deposit", "category": "ore", "max_durability": 120, "required_tool": "pickaxe",
			"yield_def_id": "iron_ore", "yield_min": 1, "yield_max": 2, "hit_damage": 15, "respawn_sec": 70, "xp_reward": 12,
			"color": [0.4, 0.32, 0.28, 1], "loot_table_id": ""},
		{"id": "copper_deposit", "display_name": "Copper Deposit", "category": "ore", "max_durability": 110, "required_tool": "pickaxe",
			"yield_def_id": "copper_ore", "yield_min": 1, "yield_max": 3, "hit_damage": 16, "respawn_sec": 65, "xp_reward": 11,
			"color": [0.65, 0.4, 0.18, 1], "loot_table_id": ""},
		{"id": "scrap_pile", "display_name": "Scrap Pile", "category": "scrap", "max_durability": 60, "required_tool": "",
			"yield_def_id": "scrap_metal", "yield_min": 1, "yield_max": 3, "hit_damage": 20, "respawn_sec": 40, "xp_reward": 6,
			"color": [0.55, 0.55, 0.58, 1], "loot_table_id": "scrap_bonus"},
	]:
		var def := ResourceDef.from_dict(data)
		resources[def.id] = def


func _register_arsenal() -> void:
	for data in Arsenal.item_dicts():
		Items.catalog().register_def(ItemDef.from_dict(data))


func _register_loot() -> void:
	loot_tables["tree_bonus"] = LootTable.from_dict({
		"id": "tree_bonus",
		"entries": [{"def_id": "wood", "min": 1, "max": 1, "chance": 0.25}],
	})
	loot_tables["scrap_bonus"] = LootTable.from_dict({
		"id": "scrap_bonus",
		"entries": [{"def_id": "scrap_metal", "min": 1, "max": 2, "chance": 0.35}],
	})
	loot_tables["wildlife"] = LootTable.from_dict({
		"id": "wildlife",
		"entries": [
			{"def_id": "wildlife_hide", "min": 1, "max": 1, "chance": 0.8},
			{"def_id": "ration_pack", "min": 1, "max": 1, "chance": 0.2},
		],
	})
	loot_tables["scavenger"] = LootTable.from_dict({
		"id": "scavenger",
		"entries": [
			{"def_id": "scavenger_parts", "min": 1, "max": 3, "chance": 1.0},
			{"def_id": "ammo_ball", "min": 1, "max": 4, "chance": 0.45},
			{"def_id": "scrap_metal", "min": 1, "max": 2, "chance": 0.5},
		],
	})
