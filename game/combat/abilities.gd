extends RefCounted

## Classes and the three powers each one carries. combat_kit.gd reads "do" to decide what happens on the server.

const KEYS := ["Q", "6", "7", "8"]

const CLASSES := {
	"survivor": {"title": "Drifter", "icon_id": "item.scrap_metal", "summary": "Self-reliant all-rounder.", "color": Color(0.75, 0.72, 0.6), "mods": {}, "powers": ["second_wind", "frag_toss", "adrenaline"],
		"loadout": {"pulse_pistol": 1, "shock_baton": 1, "energy_cell": 200, "med_gel": 2}, "armor": "nomad"},
	"vanguard": {"title": "Vanguard", "icon_id": "item.iron_plate", "summary": "Front line. More health and shield, hits hard up close.", "color": Color(1.0, 0.5, 0.2), "mods": {"health": 60.0, "shield": 40.0, "melee": 0.2, "speed": -0.03}, "powers": ["bulwark", "ground_slam", "charge"],
		"loadout": {"scatter_cannon": 1, "gravity_maul": 1, "scatter_shell": 80, "med_gel": 2}, "armor": "bastion"},
	"trooper": {"title": "Trooper", "icon_id": "item.steel_component", "summary": "Rifle specialist with steady firepower.", "color": Color(0.4, 0.8, 1.0), "mods": {"gun": 0.12, "health": 20.0}, "powers": ["overcharge", "missile_swarm", "frag_toss"],
		"loadout": {"pulse_rifle": 1, "pulse_pistol": 1, "energy_cell": 400, "frag_grenade": 4}, "armor": "aegis"},
	"ghost": {"title": "Ghost", "icon_id": "weapon.combat_knife", "summary": "Unseen sniper. Attacks from cloak hit twice as hard.", "color": Color(0.7, 0.45, 1.0), "mods": {"crit": 0.5, "speed": 0.06, "health": -10.0}, "powers": ["cloak", "phase_dash", "deadeye"],
		"loadout": {"rail_lance": 1, "mono_katana": 1, "rail_slug": 40, "proximity_mine": 2, "med_gel": 1}, "armor": "shade"},
	"scout": {"title": "Pathfinder", "icon_id": "item.ration_pack", "summary": "Fast explorer with a jump jet and a scanner.", "color": Color(1.0, 0.82, 0.3), "mods": {"speed": 0.12, "health": 15.0, "shield": 25.0}, "powers": ["jet_leap", "pulse_scan", "overdrive"],
		"loadout": {"plasma_smg": 1, "ember_pistol": 1, "energy_cell": 600, "med_gel": 2}, "armor": "nomad"},
	"medic": {"title": "Medic", "icon_id": "item.repair_kit", "summary": "Heals allies and drains enemies.", "color": Color(0.4, 1.0, 0.55), "mods": {"heal": 0.3, "flux": 20.0}, "powers": ["nano_cloud", "stim_field", "toxin_burst"],
		"loadout": {"plasma_smg": 1, "shock_baton": 1, "energy_cell": 300, "med_gel": 6}, "armor": "lifeline"},
	"builder": {"title": "Engineer", "icon_id": "item.machine_frame", "summary": "Deploys sentries and shield domes.", "color": Color(1.0, 0.65, 0.15), "mods": {"shield": 20.0}, "powers": ["sentry", "shield_dome", "shock_field"],
		"loadout": {"arc_revolver": 1, "shock_baton": 1, "energy_cell": 200, "proximity_mine": 3}, "armor": "voidwalker"},
	"smith": {"title": "Demolisher", "icon_id": "item.iron_gear", "summary": "Explosives expert. Wider, stronger blasts.", "color": Color(1.0, 0.35, 0.15), "mods": {"blast": 0.35, "health": 20.0}, "powers": ["cluster_barrage", "missile_swarm", "rocket_jump"],
		"loadout": {"nova_launcher": 1, "sunfire_revolver": 1, "nova_core": 24, "energy_cell": 120, "frag_grenade": 6}, "armor": "bastion"},
	"luminar": {"title": "Luminar", "icon_id": "weapon.basic_melee", "summary": "Resonance in balance. Guards, throws the blade, bends motion.", "color": Color(0.35, 0.65, 1.0), "mods": {"melee": 0.25, "flux": 40.0, "speed": 0.05, "health": 20.0}, "powers": ["blade_throw", "resonant_push", "resonant_leap"],
		"loadout": {"arc_blade_azure": 1, "arc_blade_verdant": 1, "flux_syringe": 3, "med_gel": 2}, "armor": "luminar"},
	"umbral": {"title": "Umbral", "icon_id": "weapon.iron_blade", "summary": "Resonance as a weapon. Lightning, crushing grip, stolen life.", "color": Color(1.0, 0.15, 0.2), "mods": {"melee": 0.15, "flux": 40.0, "power": 0.2}, "powers": ["storm", "crushing_grip", "resonant_pull"],
		"loadout": {"arc_blade_crimson": 1, "arc_staff": 1, "flux_syringe": 3, "med_gel": 1}, "armor": "umbral"},
}

## cost is flux, cool is seconds. "buff" entries last "time" seconds.
const POWERS := {
	"second_wind": {"name": "Second Wind", "text": "Recover 45 health.", "do": "heal_self", "amount": 45.0, "cost": 30, "cool": 18.0},
	"frag_toss": {"name": "Frag Toss", "text": "Throw a grenade without equipping one.", "do": "throw", "item": "frag_grenade", "count": 1, "cost": 25, "cool": 8.0},
	"adrenaline": {"name": "Adrenaline", "text": "Move and attack faster for 8 seconds.", "do": "buff", "buff": "haste", "time": 8.0, "cost": 30, "cool": 22.0},
	"bulwark": {"name": "Bulwark", "text": "Take 75% less damage for 6 seconds.", "do": "buff", "buff": "bulwark", "time": 6.0, "cost": 35, "cool": 20.0},
	"ground_slam": {"name": "Ground Slam", "text": "Stun and throw back everything near you.", "do": "wave", "radius": 7.0, "damage": 40.0, "knock": 11.0, "stun": 1.6, "cost": 35, "cool": 11.0},
	"charge": {"name": "Charge", "text": "Rush forward through the enemy.", "do": "dash", "speed": 24.0, "lift": 2.0, "damage": 35.0, "knock": 8.0, "cost": 25, "cool": 9.0},
	"overcharge": {"name": "Overcharge", "text": "40% more damage and faster fire for 8 seconds.", "do": "buff", "buff": "overcharge", "time": 8.0, "cost": 40, "cool": 24.0},
	"missile_swarm": {"name": "Missile Swarm", "text": "Six seekers hunt enemies in front of you.", "do": "missiles", "count": 6, "damage": 26.0, "cost": 45, "cool": 16.0},
	"cloak": {"name": "Cloak", "text": "Enemies lose you for 10 seconds. Attacking ends it.", "do": "buff", "buff": "cloak", "time": 10.0, "cost": 40, "cool": 20.0},
	"phase_dash": {"name": "Phase Dash", "text": "Blink forward in an instant.", "do": "dash", "speed": 30.0, "lift": 1.0, "cost": 20, "cool": 6.0},
	"deadeye": {"name": "Deadeye", "text": "Every shot is a critical hit for 6 seconds.", "do": "buff", "buff": "deadeye", "time": 6.0, "cost": 40, "cool": 24.0},
	"jet_leap": {"name": "Jet Leap", "text": "A long jump on thrusters.", "do": "dash", "speed": 13.0, "lift": 13.0, "cost": 20, "cool": 5.0},
	"pulse_scan": {"name": "Pulse Scan", "text": "Show enemies through walls. They take 25% more damage.", "do": "scan", "radius": 45.0, "time": 10.0, "cost": 20, "cool": 14.0},
	"overdrive": {"name": "Overdrive", "text": "Run 45% faster for 8 seconds.", "do": "buff", "buff": "overdrive", "time": 8.0, "cost": 25, "cool": 18.0},
	"nano_cloud": {"name": "Nano Cloud", "text": "Heal every ally near you for 70.", "do": "heal_area", "radius": 10.0, "amount": 70.0, "cost": 40, "cool": 12.0},
	"stim_field": {"name": "Stim Field", "text": "Nearby allies move and attack faster.", "do": "buff_area", "buff": "haste", "radius": 10.0, "time": 8.0, "cost": 35, "cool": 20.0},
	"toxin_burst": {"name": "Toxin Burst", "text": "Poison nearby enemies and heal from it.", "do": "wave", "radius": 8.0, "damage": 22.0, "burn": 9.0, "drain": 0.5, "cost": 30, "cool": 10.0},
	"sentry": {"name": "Sentry Turret", "text": "A turret that fires at enemies for 30 seconds.", "do": "deploy", "item": "sentry", "time": 30.0, "cost": 45, "cool": 18.0},
	"shield_dome": {"name": "Shield Dome", "text": "Allies inside take 70% less damage.", "do": "deploy", "item": "dome", "time": 14.0, "cost": 45, "cool": 24.0},
	"shock_field": {"name": "Shock Field", "text": "Stun every enemy around you.", "do": "wave", "radius": 8.0, "damage": 18.0, "stun": 2.6, "cost": 30, "cool": 13.0},
	"cluster_barrage": {"name": "Cluster Barrage", "text": "Throw a fan of five grenades.", "do": "throw", "item": "frag_grenade", "count": 5, "cost": 45, "cool": 14.0},
	"rocket_jump": {"name": "Blast Jump", "text": "Launch off your own explosion.", "do": "dash", "speed": 8.0, "lift": 16.0, "damage": 45.0, "knock": 9.0, "cost": 25, "cool": 8.0},
	"blade_throw": {"name": "Blade Throw", "text": "The blade flies out, cuts everything on its path and returns.", "do": "blade_throw", "damage": 48.0, "reach": 16.0, "cost": 25, "cool": 6.0},
	"resonant_push": {"name": "Resonant Push", "text": "Throw back everything in front of you and restore 45 shield.", "do": "cone", "mend": 45.0, "radius": 13.0, "damage": 22.0, "knock": 17.0, "stun": 1.0, "cost": 25, "cool": 6.0},
	"resonant_leap": {"name": "Resonant Leap", "text": "Leap far and land without harm.", "do": "dash", "speed": 15.0, "lift": 12.0, "cost": 15, "cool": 4.0},
	"storm": {"name": "Storm", "text": "Lightning jumps between up to five enemies.", "do": "lightning", "radius": 18.0, "damage": 44.0, "count": 5, "stun": 0.7, "cost": 30, "cool": 5.0},
	"crushing_grip": {"name": "Crushing Grip", "text": "Lift one enemy and crush it. Heals you.", "do": "grip", "radius": 18.0, "damage": 75.0, "time": 2.2, "drain": 0.4, "cost": 35, "cool": 10.0},
	"resonant_pull": {"name": "Resonant Pull", "text": "Drag everything in front of you into reach.", "do": "cone", "radius": 16.0, "damage": 12.0, "knock": -15.0, "stun": 1.2, "cost": 20, "cool": 7.0},
}

## One per class, unlocked by class mastery.
const ULTIMATES := {
	"survivor": {"id": "salvage_storm", "name": "Salvage Storm", "text": "Fourteen seekers rain on everything ahead.", "do": "missiles", "count": 14, "damage": 30.0, "cost": 80, "cool": 70.0},
	"vanguard": {"id": "juggernaut", "name": "Juggernaut", "text": "Take 60% less damage, hit 40% harder and run faster for 12 seconds.", "do": "buff", "buff": "juggernaut", "time": 12.0, "cost": 80, "cool": 75.0},
	"trooper": {"id": "orbital_strike", "name": "Orbital Strike", "text": "Eight beams fall from orbit where you aim.", "do": "orbital", "count": 8, "spread": 7.0, "radius": 5.0, "damage": 85.0, "cost": 80, "cool": 75.0},
	"ghost": {"id": "phantom_volley", "name": "Phantom Volley", "text": "Strike up to eight enemies near you at once.", "do": "lightning", "radius": 26.0, "damage": 120.0, "count": 8, "stun": 1.0, "cost": 80, "cool": 70.0},
	"scout": {"id": "strafing_run", "name": "Strafing Run", "text": "A drone wing rakes a long line ahead of you.", "do": "orbital", "count": 12, "spread": 2.5, "line": 26.0, "radius": 3.5, "damage": 60.0, "cost": 80, "cool": 70.0},
	"medic": {"id": "genesis_field", "name": "Genesis Field", "text": "Heal every ally nearby for 220 and restore their shields.", "do": "heal_area", "radius": 20.0, "amount": 220.0, "shields": true, "cost": 80, "cool": 75.0},
	"builder": {"id": "fortress", "name": "Fortress", "text": "Raise a shield dome with three sentries around it.", "do": "fortress", "time": 24.0, "cost": 80, "cool": 80.0},
	"smith": {"id": "star_core", "name": "Star Core", "text": "Drop a collapsing star where you aim.", "do": "orbital", "count": 1, "spread": 0.0, "radius": 12.0, "damage": 320.0, "cost": 85, "cool": 80.0},
	"luminar": {"id": "radiant_cyclone", "name": "Radiant Cyclone", "text": "Spin a storm of light around you for 4 seconds.", "do": "cyclone", "radius": 7.0, "damage": 34.0, "count": 8, "cost": 80, "cool": 70.0},
	"umbral": {"id": "singularity", "name": "Singularity", "text": "Tear a hole that drags enemies in and crushes them.", "do": "singularity", "radius": 14.0, "damage": 30.0, "count": 8, "cost": 80, "cool": 75.0},
}

const BUFFS := {
	"juggernaut": {"flag": 128, "resist": 0.6, "damage": 0.4, "speed": 0.15, "color": Color(1.0, 0.4, 0.15)},
	"overkill": {"flag": 256, "damage": 0.25, "color": Color(1.0, 0.3, 0.2)},
	"haste": {"flag": 1, "speed": 0.25, "rate": 0.3, "color": Color(1.0, 0.8, 0.3)},
	"bulwark": {"flag": 2, "resist": 0.75, "color": Color(1.0, 0.55, 0.2)},
	"overcharge": {"flag": 4, "damage": 0.4, "rate": 0.35, "color": Color(0.4, 0.85, 1.0)},
	"cloak": {"flag": 8, "color": Color(0.6, 0.5, 1.0)},
	"deadeye": {"flag": 16, "color": Color(1.0, 0.25, 0.3)},
	"overdrive": {"flag": 32, "speed": 0.45, "color": Color(1.0, 0.85, 0.35)},
	"guard": {"flag": 64, "color": Color(0.5, 0.8, 1.0)},
}


static func class_def(id: String) -> Dictionary:
	return CLASSES.get(id, CLASSES.survivor)


static func power_of(class_id: String, index: int) -> Dictionary:
	if index == 3:
		return (ULTIMATES.get(class_id, ULTIMATES.survivor) as Dictionary).duplicate()
	var ids: Array = class_def(class_id).powers
	if index < 0 or index >= ids.size():
		return {}
	var power: Dictionary = (POWERS[ids[index]] as Dictionary).duplicate()
	power.id = ids[index]
	return power


## A power at a trained rank: 12% stronger and 5% quicker to recharge for each rank.
static func ranked(power: Dictionary, rank: int) -> Dictionary:
	for key: String in ["damage", "amount", "time"]:
		if power.has(key):
			power[key] = float(power[key]) * (1.0 + 0.12 * rank)
	power.cool = float(power.get("cool", 1.0)) * (1.0 - 0.05 * rank)
	return power
