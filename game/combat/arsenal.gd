extends RefCounted

## Sci-fi weapons, throwables, field supplies and armor. Data only; combat_kit.gd runs them on the server.

const Relics = preload("res://game/combat/relics.gd")

const GUNS := "res://assets/scifi_runtime/essentials/"
const MODULAR := "res://assets/scifi_runtime/arms/guns/"
const BLADES := "res://art/weapons/"
const SLOTS := ["head", "chest", "arms", "legs"]
const SLOT_LABELS := {"head": "Helmet", "chest": "Chest", "arms": "Gauntlets", "legs": "Greaves"}

const CYAN := Color(0.25, 0.85, 1.0)
const ORANGE := Color(1.0, 0.45, 0.12)
const VIOLET := Color(0.66, 0.38, 1.0)
const GREEN := Color(0.35, 1.0, 0.45)
const WHITE := Color(0.85, 0.95, 1.0)
const RED := Color(1.0, 0.16, 0.14)
const GOLD := Color(1.0, 0.78, 0.25)

## muzzle and fore are measured from the pistol grip, in the gun model's own space (the barrel points along -X,
## or along +X for the modular pack).
## style: bolt (instant), rail (instant, pierces), orb and rocket (travel, then burst).
const WEAPONS := {
	"pulse_pistol": {"name": "Pulse Pistol", "text": "A reliable energy sidearm.", "model": "Gun_Pistol", "kind": "gun", "size": [3, 2], "weight": 1.1, "damage": 16.0, "cooldown": 0.24, "range": 45.0, "ammo": "energy_cell", "mag": 14, "color": CYAN, "sound": "laserSmall_000", "muzzle": Vector3(-0.38, 0.11, 0), "tier": 1},
	"ember_pistol": {"name": "Ember Pistol", "text": "Superheated shots leave the target burning.", "model": "Gun_Pistol_Red", "kind": "gun", "size": [3, 2], "weight": 1.1, "damage": 13.0, "cooldown": 0.3, "range": 40.0, "ammo": "energy_cell", "mag": 12, "color": ORANGE, "sound": "laserSmall_002", "muzzle": Vector3(-0.38, 0.11, 0), "burn": 5.0, "tier": 1},
	"arc_revolver": {"name": "Arc Revolver", "text": "Heavy shots that jump to a second target.", "model": "Gun_Revolver", "kind": "gun", "size": [3, 2], "weight": 1.6, "damage": 38.0, "cooldown": 0.55, "range": 55.0, "ammo": "energy_cell", "mag": 6, "color": VIOLET, "sound": "laserRetro_002", "muzzle": Vector3(-0.46, 0.1, 0), "chain": 1, "tier": 2},
	"sunfire_revolver": {"name": "Sunfire Revolver", "text": "Each hit bursts into flame.", "model": "Gun_Revolver_Red", "kind": "gun", "size": [3, 2], "weight": 1.6, "damage": 30.0, "cooldown": 0.6, "range": 50.0, "ammo": "energy_cell", "mag": 6, "color": ORANGE, "sound": "laserRetro_004", "muzzle": Vector3(-0.46, 0.1, 0), "burn": 8.0, "splash": 2.2, "tier": 3},
	"plasma_smg": {"name": "Plasma SMG", "text": "Hold the trigger. Fast and loose.", "model": "Gun_SMG", "kind": "gun", "size": [3, 3], "weight": 1.9, "damage": 8.5, "cooldown": 0.085, "range": 32.0, "ammo": "energy_cell", "mag": 36, "color": GREEN, "sound": "laserSmall_001", "muzzle": Vector3(-0.41, 0.12, 0), "auto": true, "spread": 2.4, "tier": 2},
	"cinder_smg": {"name": "Cinder SMG", "text": "A stream of burning rounds.", "model": "Gun_SMG_Red", "kind": "gun", "size": [3, 3], "weight": 1.9, "damage": 7.0, "cooldown": 0.09, "range": 28.0, "ammo": "energy_cell", "mag": 32, "color": ORANGE, "sound": "laserSmall_003", "muzzle": Vector3(-0.41, 0.12, 0), "auto": true, "spread": 3.0, "burn": 2.0, "tier": 2},
	"pulse_rifle": {"name": "Pulse Rifle", "text": "Automatic rifle for every range.", "model": "Gun_Rifle", "kind": "gun", "size": [5, 2], "weight": 3.0, "damage": 15.0, "cooldown": 0.13, "range": 70.0, "ammo": "energy_cell", "mag": 30, "color": CYAN, "sound": "laserSmall_004", "muzzle": Vector3(-0.76, 0.11, 0), "fore": Vector3(-0.42, 0.03, 0), "auto": true, "spread": 1.1, "zoom": 45.0, "tier": 2},
	"burst_rifle": {"name": "Hydra Rifle", "text": "Fires three heavy bolts with each pull.", "model": "Gun_Rifle_Red", "kind": "gun", "size": [5, 2], "weight": 3.1, "damage": 17.0, "cooldown": 0.46, "range": 75.0, "ammo": "energy_cell", "mag": 27, "color": RED, "sound": "laserRetro_000", "muzzle": Vector3(-0.76, 0.11, 0), "fore": Vector3(-0.42, 0.03, 0), "burst": 3, "spread": 0.6, "zoom": 42.0, "tier": 3},
	"scatter_cannon": {"name": "Scatter Cannon", "text": "Nine bolts at once. Get close.", "model": "Gun_Shotgun", "kind": "gun", "size": [4, 2], "weight": 3.2, "damage": 10.0, "cooldown": 0.8, "range": 20.0, "ammo": "scatter_shell", "mag": 6, "color": GOLD, "sound": "laserLarge_000", "muzzle": Vector3(-0.55, 0.1, 0), "fore": Vector3(-0.34, 0.02, 0), "pellets": 9, "spread": 5.5, "knock": 5.0, "tier": 2},
	"cryo_scatter": {"name": "Cryo Scatter", "text": "Freezing bolts slow whatever survives.", "model": "Gun_Shotgun_Red", "kind": "gun", "size": [4, 2], "weight": 3.2, "damage": 8.0, "cooldown": 0.85, "range": 18.0, "ammo": "scatter_shell", "mag": 6, "color": WHITE, "sound": "laserLarge_002", "muzzle": Vector3(-0.55, 0.1, 0), "fore": Vector3(-0.34, 0.02, 0), "pellets": 9, "spread": 6.0, "slow": 3.0, "tier": 3},
	"rail_lance": {"name": "Rail Lance", "text": "A long rifle. Pierces everything in line. {aim} for the scope.", "model": "Gun_Sniper", "kind": "gun", "size": [5, 2], "weight": 4.4, "damage": 95.0, "cooldown": 1.3, "range": 180.0, "ammo": "rail_slug", "mag": 4, "color": CYAN, "sound": "laserLarge_004", "muzzle": Vector3(-1.28, 0.09, 0), "fore": Vector3(-0.42, 0.01, 0), "style": "rail", "zoom": 16.0, "scale": 0.86, "tier": 3},
	"nova_launcher": {"name": "Nova Launcher", "text": "Throws an unstable star. Mind the blast.", "model": "Gun_Sniper_Red", "kind": "gun", "size": [5, 2], "weight": 5.0, "damage": 90.0, "cooldown": 1.1, "range": 120.0, "ammo": "nova_core", "mag": 3, "color": ORANGE, "sound": "laserLarge_003", "muzzle": Vector3(-1.28, 0.09, 0), "fore": Vector3(-0.42, 0.01, 0), "style": "orb", "speed": 34.0, "splash": 5.0, "knock": 9.0, "zoom": 40.0, "scale": 0.8, "tier": 4},
	"vector_pistol": {"name": "Vector Pistol", "text": "Two quick bolts with every pull.", "model": "Pistol_2", "modular": true, "kind": "gun", "size": [3, 2], "weight": 1.0, "damage": 11.0, "cooldown": 0.3, "range": 42.0, "ammo": "energy_cell", "mag": 20, "color": WHITE, "sound": "laserSmall_002", "muzzle": Vector3(0.82, 0.17, 0), "burst": 2, "spread": 0.8, "scale": 0.36, "tier": 1},
	"wasp_smg": {"name": "Wasp SMG", "text": "Cheap, light and never quiet.", "model": "SMG_1", "modular": true, "kind": "gun", "size": [3, 3], "weight": 1.8, "damage": 6.5, "cooldown": 0.075, "range": 26.0, "ammo": "energy_cell", "mag": 40, "color": GOLD, "sound": "laserSmall_001", "muzzle": Vector3(0.67, 0.3, 0), "fore": Vector3(0.42, 0.0, 0), "auto": true, "spread": 3.2, "scale": 0.44, "tier": 1},
	"ranger_carbine": {"name": "Ranger Carbine", "text": "The frontier's favourite. Steady at any range.", "model": "AR_4", "modular": true, "kind": "gun", "size": [4, 2], "weight": 2.6, "damage": 12.0, "cooldown": 0.15, "range": 60.0, "ammo": "energy_cell", "mag": 24, "color": GREEN, "sound": "laserSmall_004", "muzzle": Vector3(0.89, 0.29, 0), "fore": Vector3(0.6, 0.1, 0), "auto": true, "spread": 1.0, "zoom": 48.0, "scale": 0.5, "tier": 1},
	"drum_cannon": {"name": "Drum Cannon", "text": "A hand cannon that throws small, angry charges.", "model": "Pistol_1", "modular": true, "kind": "gun", "size": [3, 2], "weight": 2.2, "damage": 42.0, "cooldown": 0.7, "range": 60.0, "ammo": "scatter_shell", "mag": 5, "color": ORANGE, "sound": "laserLarge_000", "muzzle": Vector3(0.82, 0.32, 0), "style": "orb", "speed": 46.0, "splash": 2.6, "knock": 5.0, "scale": 0.38, "tier": 2},
	"longreach_rifle": {"name": "Longreach Rifle", "text": "One careful shot at a time. {aim} for the scope.", "model": "Sniper_2", "modular": true, "kind": "gun", "size": [5, 2], "weight": 3.8, "damage": 58.0, "cooldown": 0.62, "range": 150.0, "ammo": "rail_slug", "mag": 6, "color": GOLD, "sound": "laserRetro_002", "muzzle": Vector3(1.63, 0.3, 0), "fore": Vector3(0.6, 0.08, 0), "spread": 0.1, "zoom": 20.0, "scale": 0.5, "tier": 2},
	"arc_crossbow": {"name": "Arc Crossbow", "text": "Its bolt goes through a crowd and leaves everyone in it stunned.", "model": "Crossbow_1", "modular": true, "kind": "gun", "size": [4, 3], "weight": 2.4, "damage": 60.0, "cooldown": 1.0, "range": 70.0, "ammo": "rail_slug", "mag": 1, "color": CYAN, "sound": "laserRetro_004", "muzzle": Vector3(0.95, 0.25, 0), "fore": Vector3(0.45, 0.1, 0), "style": "rail", "stun": 1.4, "zoom": 45.0, "scale": 0.42, "tier": 2},
	"siphon_pistol": {"name": "Siphon", "text": "Gives back a third of the harm it does as health.", "model": "Pistol_3", "modular": true, "kind": "gun", "size": [3, 2], "weight": 1.3, "damage": 17.0, "cooldown": 0.27, "range": 34.0, "ammo": "energy_cell", "mag": 12, "color": RED, "sound": "laserSmall_003", "muzzle": Vector3(0.59, 0.2, 0), "drain": 0.33, "scale": 0.4, "tier": 3},
	"tesla_carbine": {"name": "Tesla Carbine", "text": "Every bolt looks for a second target.", "model": "SMG_2", "modular": true, "kind": "gun", "size": [4, 2], "weight": 2.5, "damage": 11.0, "cooldown": 0.13, "range": 40.0, "ammo": "energy_cell", "mag": 32, "color": VIOLET, "sound": "laserSmall_000", "muzzle": Vector3(1.27, 0.25, 0), "fore": Vector3(0.7, 0.0, 0), "auto": true, "spread": 1.6, "chain": 1, "scale": 0.42, "tier": 3},
	"rime_rifle": {"name": "Rime Rifle", "text": "Automatic frost. What it hits slows to a crawl.", "model": "AR_6", "modular": true, "kind": "gun", "size": [5, 2], "weight": 3.0, "damage": 13.0, "cooldown": 0.14, "range": 60.0, "ammo": "energy_cell", "mag": 28, "color": WHITE, "sound": "laserSmall_004", "muzzle": Vector3(0.76, 0.28, 0), "fore": Vector3(0.45, 0.08, 0), "auto": true, "spread": 1.1, "slow": 1.6, "zoom": 45.0, "scale": 0.5, "tier": 3},
	"bulwark_repeater": {"name": "Bulwark Repeater", "text": "Eighty rounds that push the enemy back.", "model": "AR_2", "modular": true, "kind": "gun", "size": [5, 3], "weight": 5.2, "damage": 14.0, "cooldown": 0.1, "range": 48.0, "ammo": "energy_cell", "mag": 80, "color": GOLD, "sound": "laserRetro_000", "muzzle": Vector3(0.5, 0.25, 0), "fore": Vector3(0.3, 0.05, 0), "auto": true, "spread": 2.8, "knock": 1.2, "scale": 0.58, "tier": 3},
	"glacier_launcher": {"name": "Glacier Launcher", "text": "Freezes a whole room solid for a moment.", "model": "Grenade_3", "modular": true, "kind": "gun", "size": [5, 2], "weight": 4.4, "damage": 34.0, "cooldown": 1.1, "range": 90.0, "ammo": "nova_core", "mag": 4, "color": WHITE, "sound": "laserLarge_002", "muzzle": Vector3(0.57, 0.3, 0), "fore": Vector3(0.35, 0.05, 0), "style": "orb", "speed": 36.0, "splash": 5.0, "slow": 5.0, "stun": 1.6, "scale": 0.55, "tier": 3},
	"helios_rifle": {"name": "Helios Rifle", "text": "Bolts of sunlight that burst into fire.", "model": "AR_5", "modular": true, "kind": "gun", "size": [5, 2], "weight": 3.6, "damage": 24.0, "cooldown": 0.24, "range": 75.0, "ammo": "energy_cell", "mag": 24, "color": ORANGE, "sound": "laserRetro_004", "muzzle": Vector3(0.52, 0.3, 0), "fore": Vector3(0.32, 0.08, 0), "auto": true, "spread": 0.8, "burn": 6.0, "splash": 1.8, "zoom": 42.0, "scale": 0.55, "tier": 4},
	"storm_lance": {"name": "Storm Lance", "text": "Lightning on a leash. Pierces, then leaps to three more.", "model": "Sniper_1", "modular": true, "kind": "gun", "size": [5, 2], "weight": 4.2, "damage": 105.0, "cooldown": 1.4, "range": 170.0, "ammo": "rail_slug", "mag": 4, "color": VIOLET, "sound": "laserLarge_004", "muzzle": Vector3(1.53, 0.2, 0), "fore": Vector3(0.5, 0.05, 0), "style": "rail", "chain": 3, "stun": 0.8, "zoom": 16.0, "scale": 0.54, "tier": 4},
	"hornet_launcher": {"name": "Hornet Launcher", "text": "Three small stars with one pull.", "model": "Grenade_2", "modular": true, "kind": "gun", "size": [5, 3], "weight": 5.4, "damage": 40.0, "cooldown": 1.2, "range": 100.0, "ammo": "nova_core", "mag": 9, "color": RED, "sound": "laserLarge_003", "muzzle": Vector3(1.25, 0.3, 0), "fore": Vector3(0.55, 0.08, 0), "style": "orb", "speed": 42.0, "splash": 3.0, "knock": 5.0, "burst": 3, "scale": 0.5, "tier": 4},
	"arc_blade_azure": {"name": "Arc Blade, Azure", "text": "A blade of held light. {aim} to guard and turn shots back. Swings turn some back too. {reload} lights it or puts it out.", "model": "arc_blade_azure", "kind": "blade", "size": [1, 4], "weight": 0.9, "damage": 34.0, "cooldown": 0.42, "range": 2.6, "color": Color(0.2, 0.55, 1.0), "guard": true, "tier": 3},
	"arc_blade_verdant": {"name": "Arc Blade, Verdant", "text": "A calm green edge. {aim} to guard and turn shots back. Swings turn some back too. {reload} lights it or puts it out.", "model": "arc_blade_verdant", "kind": "blade", "size": [1, 4], "weight": 0.9, "damage": 34.0, "cooldown": 0.42, "range": 2.6, "color": Color(0.2, 1.0, 0.35), "guard": true, "tier": 3},
	"arc_blade_violet": {"name": "Arc Blade, Violet", "text": "Rare violet light. {aim} to guard and turn shots back. Swings turn some back too. {reload} lights it or puts it out.", "model": "arc_blade_violet", "kind": "blade", "size": [1, 4], "weight": 0.9, "damage": 36.0, "cooldown": 0.42, "range": 2.6, "color": Color(0.7, 0.25, 1.0), "guard": true, "tier": 3},
	"arc_blade_solar": {"name": "Arc Blade, Solar", "text": "Burns gold. {aim} to guard and turn shots back. Swings turn some back too. {reload} lights it or puts it out.", "model": "arc_blade_solar", "kind": "blade", "size": [1, 4], "weight": 0.9, "damage": 34.0, "cooldown": 0.42, "range": 2.6, "color": Color(1.0, 0.7, 0.15), "guard": true, "burn": 3.0, "tier": 3},
	"arc_blade_crimson": {"name": "Arc Blade, Crimson", "text": "An unstable red edge with a crossguard. {reload} lights it or puts it out.", "model": "arc_blade_crimson", "kind": "blade", "size": [1, 4], "weight": 1.0, "damage": 40.0, "cooldown": 0.48, "range": 2.6, "color": Color(1.0, 0.1, 0.08), "guard": true, "tier": 3},
	"arc_staff": {"name": "Twin Arc Staff", "text": "Two blades, one grip. Every swing hits all around you. {reload} lights it or puts it out.", "model": "arc_staff", "kind": "blade", "size": [1, 5], "weight": 1.5, "damage": 30.0, "cooldown": 0.5, "range": 2.9, "color": Color(1.0, 0.1, 0.08), "guard": true, "sweep": true, "tier": 4},
	"shock_baton": {"name": "Shock Baton", "text": "Stuns on contact.", "model": "shock_baton", "kind": "blade", "size": [1, 3], "weight": 1.0, "damage": 16.0, "cooldown": 0.4, "range": 2.0, "color": CYAN, "stun": 0.9, "tier": 1},
	"plasma_axe": {"name": "Plasma Axe", "text": "Slow, wide and white hot.", "model": "plasma_axe", "kind": "blade", "size": [2, 4], "weight": 2.8, "damage": 52.0, "cooldown": 0.85, "range": 2.4, "color": ORANGE, "burn": 5.0, "sweep": true, "tier": 3},
	"gravity_maul": {"name": "Gravity Maul", "text": "The hit throws targets through the air.", "model": "gravity_maul", "kind": "blade", "size": [2, 4], "weight": 4.0, "damage": 46.0, "cooldown": 0.95, "range": 2.3, "color": VIOLET, "knock": 12.0, "stun": 0.6, "tier": 3},
	"mono_katana": {"name": "Mono Katana", "text": "An edge one molecule wide.", "model": "mono_katana", "kind": "blade", "size": [1, 4], "weight": 1.2, "damage": 27.0, "cooldown": 0.32, "range": 2.3, "color": Color(0.7, 1.0, 0.95), "tier": 2},
	"frag_grenade": {"name": "Frag Grenade", "text": "Equip and throw with {attack}.", "model": "Prop_Grenade", "kind": "throw", "size": [1, 1], "weight": 0.35, "stack": 8, "damage": 75.0, "cooldown": 0.8, "range": 30.0, "color": GOLD, "splash": 5.0, "knock": 8.0, "fuse": 1.6, "length": 0.17, "tier": 1},
	"cryo_grenade": {"name": "Cryo Grenade", "text": "Freezes everything near the blast.", "model": "Prop_Grenade", "kind": "throw", "size": [1, 1], "weight": 0.35, "stack": 8, "damage": 25.0, "cooldown": 0.8, "range": 30.0, "color": WHITE, "splash": 5.5, "slow": 6.0, "stun": 1.5, "fuse": 1.4, "length": 0.17, "tier": 2},
	"proximity_mine": {"name": "Proximity Mine", "text": "Arms itself where it lands and waits.", "model": "Prop_Mine", "kind": "throw", "size": [2, 2], "weight": 0.9, "stack": 4, "damage": 110.0, "cooldown": 1.0, "range": 12.0, "color": RED, "splash": 5.0, "knock": 9.0, "mine": true, "length": 0.3, "tier": 2},
	"bond_snare": {"name": "Bond Snare", "text": "Weaken a small creature or drone, aim at it and use this to win it over. It then fights beside you.", "model": "Prop_Mine", "icon": "proximity_mine", "kind": "snare", "size": [1, 1], "weight": 0.3, "stack": 10, "damage": 0.0, "cooldown": 1.0, "range": 14.0, "color": CYAN, "length": 0.2, "tier": 1},
	"med_gel": {"name": "Med Gel", "text": "Equip and use to heal 60 health.", "model": "Prop_HealthPack", "kind": "heal", "size": [2, 2], "weight": 0.4, "stack": 6, "damage": 0.0, "cooldown": 1.2, "range": 1.0, "color": GREEN, "heal": 60.0, "length": 0.26, "tier": 1},
	"flux_syringe": {"name": "Flux Syringe", "text": "Equip and use to refill your flux.", "model": "Prop_Syringe", "kind": "heal", "size": [1, 2], "weight": 0.15, "stack": 6, "damage": 0.0, "cooldown": 1.2, "range": 1.0, "color": VIOLET, "flux": 100.0, "length": 0.24, "tier": 1},
}

## Older tools and weapons that borrow a sci-fi model. They keep their own numbers; only the look is here.
const LOOKS := {
	"basic_firearm": {"kind": "gun", "model": "Pistol_2", "modular": true, "scale": 0.36},
	"hunting_rifle": {"kind": "gun", "model": "Sniper_3", "modular": true, "scale": 0.5, "fore": Vector3(0.55, 0.06, 0)},
	"pump_shotgun": {"kind": "gun", "model": "AR_1", "modular": true, "scale": 0.52, "fore": Vector3(0.5, 0.08, 0)},
	"hunting_bow": {"kind": "gun", "model": "Crossbow_2", "modular": true, "scale": 0.42, "fore": Vector3(0.6, 0.1, 0)},
	"basic_melee": {"kind": "blade", "model": "scrap_blade"},
	"iron_blade": {"kind": "blade", "model": "scrap_blade"},
	"nail_bat": {"kind": "blade", "model": "spike_bat"},
	"primitive_axe": {"kind": "blade", "model": "field_axe", "scale": 0.8},
	"iron_axe": {"kind": "blade", "model": "field_axe", "scale": 0.86},
	"steel_axe": {"kind": "blade", "model": "field_axe", "scale": 0.92},
	"alloy_axe": {"kind": "blade", "model": "field_axe", "scale": 0.96},
	"primitive_pickaxe": {"kind": "blade", "model": "field_pick", "scale": 0.8},
	"iron_pickaxe": {"kind": "blade", "model": "field_pick", "scale": 0.86},
	"steel_pickaxe": {"kind": "blade", "model": "field_pick", "scale": 0.92},
	"alloy_pickaxe": {"kind": "blade", "model": "field_pick", "scale": 0.96},
	"wrench": {"kind": "blade", "model": "power_wrench"},
}

const AMMO := {
	"energy_cell": {"name": "Energy Cell", "size": [1, 1], "weight": 0.01, "stack": 200, "color": CYAN, "model": "Gun_SMG_Ammo"},
	"scatter_shell": {"name": "Scatter Shell", "size": [1, 1], "weight": 0.04, "stack": 40, "color": GOLD, "model": "Gun_SMG_Ammo_Red"},
	"rail_slug": {"name": "Rail Slug", "size": [1, 1], "weight": 0.08, "stack": 24, "color": CYAN, "model": "Gun_Sniper_Ammo"},
	"nova_core": {"name": "Nova Core", "size": [1, 1], "weight": 0.3, "stack": 12, "color": ORANGE, "model": "Gun_Sniper_Ammo_Red"},
}

## resist is the share of damage removed; shield is the pool that recharges; speed is added to movement speed.
## Numbers are for the full set. Each slot carries its share.
const SETS := {
	"nomad": {"name": "Nomad", "text": "Light explorer weave.", "resist": 0.12, "shield": 25.0, "speed": 0.08, "flux": 10.0, "weight": 4.0, "base": Color(0.27, 0.25, 0.21), "plate": Color(0.62, 0.52, 0.36), "glow": GOLD, "thick": 0.012, "helmet": "mask", "tier": 1},
	"aegis": {"name": "Aegis", "text": "Standard trooper plate.", "resist": 0.24, "shield": 60.0, "speed": 0.0, "flux": 0.0, "weight": 9.0, "base": Color(0.09, 0.1, 0.12), "plate": Color(0.82, 0.85, 0.88), "glow": CYAN, "thick": 0.022, "helmet": "visor", "tier": 2},
	"bastion": {"name": "Bastion", "text": "Heavy plate. Slow, very hard to stop.", "resist": 0.4, "shield": 90.0, "speed": -0.1, "flux": 0.0, "weight": 16.0, "base": Color(0.08, 0.08, 0.09), "plate": Color(0.42, 0.16, 0.12), "glow": ORANGE, "thick": 0.036, "helmet": "bucket", "tier": 3},
	"shade": {"name": "Shade", "text": "Stealth suit. Quick and quiet.", "resist": 0.14, "shield": 35.0, "speed": 0.12, "flux": 20.0, "weight": 4.0, "base": Color(0.035, 0.04, 0.05), "plate": Color(0.1, 0.11, 0.14), "glow": VIOLET, "thick": 0.01, "helmet": "mask", "tier": 2},
	"lifeline": {"name": "Lifeline", "text": "Field medic suit that slowly heals you.", "resist": 0.18, "shield": 50.0, "speed": 0.04, "flux": 20.0, "regen": 1.6, "weight": 6.0, "base": Color(0.16, 0.19, 0.2), "plate": Color(0.88, 0.9, 0.88), "glow": GREEN, "thick": 0.017, "helmet": "visor", "tier": 2},
	"luminar": {"name": "Luminar", "text": "Channels flux for users of resonance.", "resist": 0.16, "shield": 45.0, "speed": 0.05, "flux": 50.0, "weight": 5.0, "base": Color(0.32, 0.27, 0.2), "plate": Color(0.86, 0.8, 0.66), "glow": Color(0.3, 0.65, 1.0), "thick": 0.014, "helmet": "hood", "tier": 3},
	"umbral": {"name": "Umbral", "text": "Dark plate that feeds on flux.", "resist": 0.26, "shield": 45.0, "speed": 0.02, "flux": 40.0, "weight": 8.0, "base": Color(0.03, 0.03, 0.035), "plate": Color(0.09, 0.085, 0.09), "glow": RED, "thick": 0.022, "helmet": "bucket", "tier": 3},
	"voidwalker": {"name": "Voidwalker", "text": "Sealed vacuum suit with a clear dome.", "resist": 0.2, "shield": 80.0, "speed": -0.02, "flux": 20.0, "weight": 9.0, "base": Color(0.7, 0.72, 0.74), "plate": Color(0.68, 0.36, 0.13), "glow": WHITE, "thick": 0.026, "helmet": "dome", "tier": 2},
}
const SLOT_SHARE := {"head": 0.2, "chest": 0.4, "arms": 0.15, "legs": 0.25}
const SLOT_SIZE := {"head": [2, 2], "chest": [3, 3], "arms": [2, 2], "legs": [2, 3]}


static func item_dicts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in WEAPONS:
		var w: Dictionary = WEAPONS[id]
		out.append({
			"id": id, "display_name": w.name, "category": "weapon" if w.kind in ["gun", "blade"] else "supply",
			"width": w.size[0], "height": w.size[1], "weight": w.weight, "max_stack": w.get("stack", 1),
			"color": _rgba(w.color), "icon_id": "arms." + str(w.get("icon", id)), "equip_slot": {"gun": "firearm", "blade": "melee", "throw": "throwable", "snare": "throwable", "heal": "usable"}[w.kind],
			"damage": w.damage, "attack_cooldown": w.cooldown, "range_m": w.range,
			"ammo_def": w.get("ammo", ""), "magazine_size": w.get("mag", 0),
		})
	for id: String in AMMO:
		var a: Dictionary = AMMO[id]
		out.append({"id": id, "display_name": a.name, "category": "ammo", "width": a.size[0], "height": a.size[1], "weight": a.weight, "max_stack": a.stack, "color": _rgba(a.color), "icon_id": "arms." + id})
	for set_id: String in SETS:
		for slot: String in SLOTS:
			var s: Dictionary = SETS[set_id]
			out.append({
				"id": armor_id(set_id, slot), "display_name": "%s %s" % [s.name, SLOT_LABELS[slot]], "category": "armor",
				"width": SLOT_SIZE[slot][0], "height": SLOT_SIZE[slot][1], "weight": float(s.weight) * SLOT_SHARE[slot],
				"max_stack": 1, "color": _rgba(s.plate), "icon_id": "arms." + armor_id(set_id, slot), "equip_slot": "armor",
			})
	return out


static func craft_recipes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in WEAPONS:
		var w: Dictionary = WEAPONS[id]
		var tier := int(w.tier)
		var inputs: Array = []
		match str(w.kind):
			"gun":
				inputs = [["iron_plate", tier], ["circuit_board", tier], ["copper_wire", tier + 1]]
			"blade":
				inputs = [["steel_component", tier], ["circuit_board", maxi(1, tier - 1)], ["copper_coil", 1]] if tier >= 3 else [["iron_plate", 2], ["circuit_board", 1]]
			_:
				inputs = [["scavenger_parts", 1 + tier], ["copper_wire", 1]]
		out.append(_recipe("arms_" + id, "fabricator" if tier >= 3 else "workbench", inputs, id, 1 if w.kind in ["gun", "blade"] else 2))
	out.append(_recipe("arms_energy_cell", "inventory", [["scrap_metal", 1], ["copper_wire", 1]], "energy_cell", 60))
	out.append(_recipe("arms_scatter_shell", "workbench", [["scrap_metal", 2], ["charcoal", 1]], "scatter_shell", 16))
	out.append(_recipe("arms_rail_slug", "workbench", [["iron_plate", 1], ["copper_wire", 1]], "rail_slug", 8))
	out.append(_recipe("arms_nova_core", "fabricator", [["circuit_board", 1], ["charcoal", 2]], "nova_core", 4))
	for set_id: String in SETS:
		var tier := int(SETS[set_id].tier)
		for slot: String in SLOTS:
			var plates := tier + (2 if slot == "chest" else 0)
			out.append(_recipe("armor_%s_%s" % [set_id, slot], "fabricator" if tier >= 3 else "workbench", [["iron_plate", plates], ["wildlife_hide", 1], ["circuit_board", maxi(1, tier - 1)]], armor_id(set_id, slot), 1))
	return out


static func _recipe(id: String, station: String, inputs: Array, output: String, qty: int) -> Dictionary:
	var needs: Array = []
	for pair: Array in inputs:
		needs.append({"def_id": pair[0], "qty": pair[1]})
	return {"id": id, "station_type": station, "duration_sec": 0.0, "inputs": needs, "outputs": [{"def_id": output, "qty": qty}]}


static func _rgba(c: Color) -> Array:
	return [c.r, c.g, c.b, 1.0]


static func weapon(def_id: String) -> Dictionary:
	return WEAPONS.get(def_id, {})


## How a gun is handled, for its reload and empty sounds.
static func handling(w: Dictionary) -> String:
	return {"scatter_shell": "shell", "nova_core": "heavy", "rail_slug": "rail"}.get(str(w.get("ammo", "")), "cell")


## What a shot or blow sounds like where it lands.
static func landing(def_id: String) -> String:
	var w := weapon(def_id)
	if def_id.begins_with("arc_blade") or def_id == "arc_staff":
		return "blade_hit"
	if str(w.get("kind", "")) == "blade":
		return "hit_arc" if def_id == "shock_baton" else ("hit_blunt" if w.has("knock") else "hit_sharp")
	if float(w.get("slow", 0.0)) > 0.0:
		return "hit_ice"
	if float(w.get("burn", 0.0)) > 0.0:
		return "hit_fire"
	if w.has("chain"):
		return "hit_arc"
	return "hit_heavy" if float(w.get("damage", 0.0)) > 40.0 else "hit_bolt"


## How an item looks in hand: its own model, or the one an older item borrows.
static func look(def_id: String) -> Dictionary:
	return WEAPONS.get(def_id, LOOKS.get(def_id, {}))


static func is_gun(def_id: String) -> bool:
	return str(weapon(def_id).get("kind", "")) == "gun"


static func armor_id(set_id: String, slot: String) -> String:
	return "armor_%s_%s" % [set_id, slot]


## {set, slot} for an armor item, or an empty dictionary.
static func armor_info(def_id: String) -> Dictionary:
	if not def_id.begins_with("armor_"):
		return {}
	var parts := def_id.split("_")
	if parts.size() != 3 or not SETS.has(parts[1]) or not parts[2] in SLOTS:
		return {}
	return {"set": parts[1], "slot": parts[2]}


## The armor id in a slot. worn holds saved items; plain ids also work.
static func worn_id(worn: Dictionary, slot: String) -> String:
	var entry: Variant = worn.get(slot, "")
	return str(entry.get("def_id", "")) if entry is Dictionary else str(entry)


## Totals for worn armor. Wearing all four pieces of one set adds a quarter to its shield.
## How many pieces of each set are worn.
static func set_pieces(worn: Dictionary) -> Dictionary:
	var out := {}
	for slot: String in worn:
		var info := armor_info(worn_id(worn, slot))
		if not info.is_empty() and info.slot == slot:
			out[info.set] = int(out.get(info.set, 0)) + 1
	return out


static func armor_totals(worn: Dictionary) -> Dictionary:
	var out := {"resist": 0.0, "shield": 0.0, "speed": 0.0, "flux": 0.0, "regen": 0.0}
	var pieces := {}
	for slot: String in worn:
		var info := armor_info(worn_id(worn, slot))
		if info.is_empty() or info.slot != slot:
			continue
		var s: Dictionary = SETS[info.set]
		pieces[info.set] = int(pieces.get(info.set, 0)) + 1
		var traits: Dictionary = worn[slot].get("traits", {}) if worn[slot] is Dictionary else {}
		var strength := 1.0 + 0.08 * int(traits.get("q", 0)) + 0.05 * int(traits.get("up", 0))
		for key: String in out:
			var value := float(s.get(key, 0.0)) * float(SLOT_SHARE[slot])
			out[key] += value * (strength if value > 0.0 else 1.0)
	for set_id: String in pieces:
		if pieces[set_id] == SLOTS.size():
			out.shield += float(SETS[set_id].shield) * 0.25
	return out


static func model_path(def_id: String) -> String:
	if AMMO.has(def_id):
		return GUNS + str(AMMO[def_id].model) + ".gltf"
	var w := look(def_id)
	if w.is_empty():
		return ""
	if w.kind == "blade":
		return BLADES + str(w.model) + ".tscn"
	return (MODULAR if w.has("modular") else GUNS) + str(w.model) + ".gltf"


## Where the model sits in the closed fist. Every model here has its grip at the origin.
static func hold_transform(def_id: String, fist: Vector3, axis: Vector3, knuckles: Vector3, barrel: Vector3, barrel_up: Vector3) -> Transform3D:
	var w := look(def_id)
	var size := float(w.get("scale", 1.0))
	var basis: Basis
	match str(w.kind):
		"gun":
			# Model -X is the barrel, +Y is up.
			# The modular pack points the other way.
			var along := barrel if w.has("modular") else -barrel
			basis = Basis(along.normalized(), barrel_up.normalized(), along.cross(barrel_up).normalized())
		"blade":
			# Model +Y is the blade, +Z is the edge.
			basis = Basis(axis.cross(knuckles).normalized(), axis.normalized(), knuckles.normalized())
		_:
			basis = Basis(axis.cross(knuckles).normalized(), axis.normalized(), knuckles.normalized())
			size = 0.7 if def_id != "proximity_mine" else 0.36
			if w.kind == "snare":
				size = 0.24
			if w.kind == "heal":
				size = 0.42
	return Transform3D(basis.scaled(Vector3.ONE * size), fist)


## Lines for the item details pane.
static func describe(def_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var info := armor_info(def_id)
	if not info.is_empty():
		var s: Dictionary = SETS[info.set]
		var share := float(SLOT_SHARE[info.slot])
		out.append(str(s.text))
		out.append("Armor %d%%" % roundi(float(s.resist) * share * 100.0))
		out.append("Shield +%d" % roundi(float(s.shield) * share))
		if absf(float(s.speed)) > 0.001:
			out.append("Speed %+.1f%%" % (float(s.speed) * share * 100.0))
		if float(s.flux) > 0.0:
			out.append("Flux +%d" % roundi(float(s.flux) * share))
		for need: int in Relics.SETS.get(info.set, {}):
			out.append("%d %s pieces: %s" % [need, s.name, Relics.SETS[info.set][need].text])
		out.append("{class_menu} to wear")
		return out
	var w := weapon(def_id)
	if w.is_empty():
		return out
	out.append(str(w.text))
	if w.kind in ["gun", "blade"]:
		var shots := int(w.get("pellets", 1)) * int(w.get("burst", 1))
		out.append("Damage %d%s" % [roundi(float(w.damage)), " x%d" % shots if shots > 1 else ""])
		out.append("%.1f per second" % (1.0 / float(w.cooldown)))
	if w.has("ammo"):
		out.append("Uses %s, holds %d" % [str(AMMO[w.ammo].name).to_lower() + "s", int(w.mag)])
	return out
