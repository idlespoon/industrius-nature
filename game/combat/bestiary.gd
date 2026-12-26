extends RefCounted

## Machines, aliens and raiders. robot.gd runs them; encounter.gd places them and brings them back.

const KIT := "res://assets/scifi_runtime/essentials/Enemy_"
const CREATURES := "res://assets/scifi_runtime/arms/creatures/"
const PEOPLE := "res://assets/scifi_runtime/arms/people/"

const LEAP := {"near": 6.0, "far": 17.0, "size": 4.6, "sec": 1.15, "rest": 8.0, "high": 2.6}

## leap and blink are ways to close in; trophy is what a chief or boss of this kind always drops, with its relic effect.
## height is the size on screen in metres. hover keeps flyers off the ground.
## style: melee, shoot (keeps its distance), burst (three shots), lob (slow explosive), ram (explodes on contact).
const KINDS := {
	"watcher": {"name": "Watcher Drone", "model": KIT + "EyeDrone.gltf", "height": 0.9, "radius": 0.45, "hover": 1.9, "hp": 55.0, "damage": 7.0, "speed": 4.2, "range": 15.0, "aggro": 20.0, "cooldown": 1.7, "style": "shoot", "color": Color(1.0, 0.25, 0.2), "xp": 16, "loot": "machine_small", "knock": 1.0},
	"stinger": {"name": "Stinger Drone", "model": KIT + "GunDrone.gltf", "height": 0.9, "radius": 0.45, "hover": 2.3, "hp": 75.0, "damage": 5.0, "speed": 4.8, "range": 17.0, "aggro": 22.0, "cooldown": 2.0, "style": "burst", "color": Color(1.0, 0.55, 0.15), "xp": 22, "loot": "machine_small", "knock": 0.9},
	"strider": {"name": "Strider", "model": KIT + "QuadOrb.gltf", "height": 1.9, "radius": 0.8, "hp": 150.0, "damage": 13.0, "speed": 3.8, "range": 16.0, "aggro": 20.0, "cooldown": 2.0, "style": "shoot", "color": Color(0.3, 0.8, 1.0), "xp": 34, "loot": "machine_medium", "knock": 0.5},
	"shellback": {"name": "Shellback", "model": KIT + "QuadShell.gltf", "height": 1.9, "radius": 0.9, "hp": 240.0, "damage": 24.0, "speed": 3.2, "range": 18.0, "aggro": 20.0, "cooldown": 3.2, "style": "lob", "color": Color(1.0, 0.45, 0.1), "xp": 48, "loot": "machine_medium", "knock": 0.3},
	"raptor": {"name": "Razor Raptor", "model": KIT + "Raptor.gltf", "height": 2.2, "radius": 0.8, "hp": 190.0, "damage": 20.0, "speed": 6.4, "range": 2.7, "aggro": 24.0, "cooldown": 1.2, "style": "melee", "color": Color(1.0, 0.2, 0.15), "xp": 44, "loot": "machine_medium", "knock": 0.45},
	"trilobite": {"name": "Siege Trilobite", "model": KIT + "Trilobite.gltf", "height": 2.6, "radius": 1.2, "hp": 460.0, "damage": 32.0, "speed": 3.4, "range": 3.2, "aggro": 22.0, "cooldown": 1.7, "style": "melee", "leap": LEAP, "trophy": ["storm_lance", "arc"], "color": Color(1.0, 0.35, 0.1), "xp": 90, "loot": "machine_large", "knock": 0.12},
	"skitter": {"name": "Skitter", "model": CREATURES + "Enemy_ExtraSmall.gltf", "height": 0.7, "radius": 0.4, "hp": 28.0, "damage": 6.0, "speed": 5.6, "range": 1.6, "aggro": 16.0, "cooldown": 0.9, "style": "melee", "color": Color(0.5, 1.0, 0.4), "xp": 9, "loot": "alien", "knock": 1.5},
	"gnasher": {"name": "Gnasher", "model": CREATURES + "Enemy_Small.gltf", "height": 1.2, "radius": 0.5, "hp": 70.0, "damage": 12.0, "speed": 4.6, "range": 1.9, "aggro": 16.0, "cooldown": 1.1, "style": "melee", "color": Color(0.5, 1.0, 0.4), "xp": 18, "loot": "alien", "knock": 1.0},
	"drifter_moth": {"name": "Void Moth", "model": CREATURES + "Enemy_Flying.gltf", "height": 1.3, "radius": 0.55, "hover": 2.0, "hp": 60.0, "damage": 9.0, "speed": 4.4, "range": 13.0, "aggro": 18.0, "cooldown": 2.0, "style": "shoot", "color": Color(0.7, 0.4, 1.0), "xp": 20, "loot": "alien", "knock": 1.1},
	"brood_giant": {"name": "Brood Giant", "model": CREATURES + "Enemy_Large.gltf", "height": 2.8, "radius": 1.1, "hp": 420.0, "damage": 30.0, "speed": 3.6, "range": 3.0, "aggro": 20.0, "cooldown": 1.8, "style": "melee", "leap": LEAP, "color": Color(0.5, 1.0, 0.4), "xp": 80, "loot": "alien_large", "knock": 0.15},
	"mech_scout": {"name": "Outlaw Mech", "model": KIT + "Raptor.gltf", "paint": Color(0.95, 0.5, 0.12), "height": 3.0, "radius": 1.0, "hp": 520.0, "damage": 11.0, "speed": 3.6, "range": 20.0, "aggro": 26.0, "cooldown": 1.9, "style": "burst", "color": Color(1.0, 0.7, 0.2), "xp": 110, "loot": "machine_large", "knock": 0.08},
	"mech_siege": {"name": "Siege Mech", "model": KIT + "Trilobite.gltf", "paint": Color(0.75, 0.1, 0.08), "height": 3.6, "radius": 1.2, "hp": 780.0, "damage": 34.0, "speed": 2.8, "range": 24.0, "aggro": 28.0, "cooldown": 2.6, "style": "lob", "trophy": ["nova_launcher", "pyre"], "color": Color(1.0, 0.3, 0.15), "xp": 170, "loot": "machine_large", "knock": 0.05},
	"raider": {"name": "Raider", "model": PEOPLE + "m_Punk.gltf", "height": 1.8, "radius": 0.38, "hp": 90.0, "damage": 8.0, "speed": 4.4, "range": 16.0, "aggro": 20.0, "cooldown": 1.5, "style": "shoot", "color": Color(1.0, 0.5, 0.2), "xp": 22, "loot": "raider", "knock": 1.0, "gun": "pulse_pistol"},
	"raider_gunner": {"name": "Raider Gunner", "model": PEOPLE + "w_Punk.gltf", "height": 1.75, "radius": 0.38, "hp": 105.0, "damage": 5.0, "speed": 4.2, "range": 18.0, "aggro": 22.0, "cooldown": 1.7, "style": "burst", "color": Color(1.0, 0.5, 0.2), "xp": 28, "loot": "raider", "knock": 1.0, "gun": "plasma_smg"},
	"enforcer": {"name": "Syndicate Enforcer", "model": PEOPLE + "m_Swat.gltf", "height": 1.85, "radius": 0.4, "hp": 180.0, "damage": 7.0, "speed": 4.4, "range": 20.0, "aggro": 24.0, "cooldown": 1.5, "style": "burst", "color": Color(0.3, 0.8, 1.0), "xp": 46, "loot": "syndicate", "knock": 0.8, "gun": "pulse_rifle"},
	"syndicate_trooper": {"name": "Syndicate Trooper", "model": PEOPLE + "w_Soldier.gltf", "height": 1.75, "radius": 0.38, "hp": 150.0, "damage": 16.0, "speed": 4.4, "range": 22.0, "aggro": 26.0, "cooldown": 2.0, "style": "shoot", "color": Color(0.3, 0.8, 1.0), "xp": 42, "loot": "syndicate", "knock": 0.9, "gun": "burst_rifle"},
	"scrap_hound": {"name": "Scrap Hound", "model": KIT + "QuadOrb.gltf", "paint": Color(0.36, 0.2, 0.08), "height": 1.05, "radius": 0.5, "hp": 80.0, "damage": 8.0, "speed": 6.0, "range": 2.0, "aggro": 22.0, "cooldown": 1.1, "style": "melee", "color": Color(1.0, 0.7, 0.15), "xp": 22, "loot": "machine_small", "knock": 1.2,
		"leap": {"near": 3.5, "far": 10.0, "size": 1.9, "sec": 0.8, "rest": 5.0, "high": 1.3}},
	"yard_breaker": {"name": "The Breaker", "model": KIT + "Trilobite.gltf", "paint": Color(0.45, 0.24, 0.04), "height": 2.7, "radius": 1.2, "hp": 460.0, "damage": 24.0, "speed": 3.6, "range": 3.2, "aggro": 24.0, "cooldown": 1.8, "style": "melee", "color": Color(1.0, 0.65, 0.1), "xp": 110, "loot": "machine_large", "knock": 0.3,
		"leap": LEAP, "trophy": ["gravity_maul", "static"]},
	"debt_collector": {"name": "Debt Collector", "model": PEOPLE + "w_SciFi.gltf", "height": 1.78, "radius": 0.38, "hp": 130.0, "damage": 11.0, "speed": 4.8, "range": 2.3, "aggro": 24.0, "cooldown": 1.1, "style": "melee", "color": Color(1.0, 0.2, 0.7), "xp": 48, "loot": "syndicate", "knock": 0.9, "gun": "shock_baton", "blink": true},
	"appraiser": {"name": "The Appraiser", "model": PEOPLE + "m_Adventurer.gltf", "height": 1.9, "radius": 0.4, "hp": 330.0, "damage": 8.0, "speed": 4.6, "range": 20.0, "aggro": 26.0, "cooldown": 1.7, "style": "burst", "color": Color(1.0, 0.2, 0.7), "xp": 120, "loot": "syndicate", "knock": 0.6, "gun": "tesla_carbine", "blink": true, "trophy": ["siphon_pistol", "hunger"]},
	"void_adept": {"name": "Void Adept", "model": PEOPLE + "w_SciFi.gltf", "height": 1.75, "radius": 0.38, "hp": 260.0, "damage": 18.0, "speed": 5.6, "range": 2.5, "aggro": 24.0, "cooldown": 1.0, "style": "melee", "color": Color(1.0, 0.1, 0.1), "xp": 85, "loot": "adept", "knock": 0.5, "gun": "arc_blade_crimson"},
}

## Ranks make the same model a harder fight with better loot.
const RANKS := {
	"normal": {"prefix": "", "hp": 1.0, "damage": 1.0, "size": 1.0, "xp": 1.0, "loot": 1},
	"elite": {"prefix": "Elite ", "hp": 2.6, "damage": 1.35, "size": 1.2, "xp": 2.6, "loot": 2},
	"chief": {"prefix": "", "hp": 2.2, "damage": 1.25, "size": 1.12, "xp": 3.0, "loot": 3},
	"boss": {"prefix": "Prime ", "hp": 8.0, "damage": 1.7, "size": 1.6, "xp": 9.0, "loot": 5},
}

## Every elite has one of these, so that no two camps fight the same.
const TRAITS := {
	"swift": {"tip": "Swift elite: slow it down or keep it stunned.", "prefix": "Swift ", "speed": 1.35, "cooldown": 0.72, "color": Color(1.0, 0.9, 0.25)},
	"armored": {"tip": "Armored elite: tough and hard to push. Leave it for last.", "prefix": "Armored ", "hp": 1.5, "speed": 0.9, "knock": 0.3, "color": Color(0.45, 0.65, 1.0)},
	"volatile": {"tip": "Volatile elite: it explodes when it falls. Let it fall among its friends.", "prefix": "Volatile ", "color": Color(1.0, 0.4, 0.1)},
	"leeching": {"tip": "Leeching elite: it heals with every hit. Stay out of its reach.", "prefix": "Leeching ", "color": Color(0.3, 1.0, 0.45)},
	"warding": {"tip": "Warding elite: it protects everyone inside its ring. Take it down first.", "prefix": "Warding ", "color": Color(0.75, 0.4, 1.0)},
}
const WARD_M := 11.0
const WARD_SHARE := 0.35

const LOOT := {
	"machine_small": [["energy_cell", 8, 24, 0.7], ["scavenger_parts", 1, 2, 0.8], ["copper_wire", 1, 2, 0.5], ["circuit_board", 1, 1, 0.25]],
	"machine_medium": [["energy_cell", 15, 40, 0.8], ["circuit_board", 1, 2, 0.6], ["iron_plate", 1, 2, 0.5], ["scatter_shell", 4, 10, 0.3], ["rail_slug", 2, 5, 0.25], ["frag_grenade", 1, 2, 0.2]],
	"machine_large": [["bond_snare", 1, 2, 0.35], ["energy_cell", 30, 80, 1.0], ["circuit_board", 2, 4, 1.0], ["steel_component", 1, 3, 0.8], ["nova_core", 1, 3, 0.5], ["rail_slug", 4, 10, 0.5], ["proximity_mine", 1, 2, 0.3]],
	"alien": [["bond_snare", 1, 1, 0.12], ["wildlife_hide", 1, 2, 0.6], ["ration_pack", 1, 1, 0.2], ["flux_syringe", 1, 1, 0.12]],
	"alien_large": [["bond_snare", 1, 2, 0.35], ["wildlife_hide", 2, 5, 1.0], ["flux_syringe", 1, 3, 0.7], ["med_gel", 1, 2, 0.5]],
	"raider": [["energy_cell", 10, 30, 0.8], ["scavenger_parts", 1, 3, 0.6], ["med_gel", 1, 1, 0.25], ["frag_grenade", 1, 1, 0.15]],
	"syndicate": [["energy_cell", 20, 50, 0.9], ["circuit_board", 1, 2, 0.4], ["med_gel", 1, 2, 0.35], ["frag_grenade", 1, 2, 0.25], ["cryo_grenade", 1, 1, 0.15]],
	"adept": [["flux_syringe", 1, 2, 0.9], ["circuit_board", 1, 3, 0.6], ["med_gel", 1, 2, 0.5]],
}


static func kind(id: String) -> Dictionary:
	return KINDS.get(id, KINDS.watcher)


static func rank(id: String) -> Dictionary:
	return RANKS.get(id, RANKS.normal)


static func trait_def(id: String) -> Dictionary:
	return TRAITS.get(id, {})


## Weapons and armor dropped by an enemy. Tougher ranks drop more and better.
static func roll_gear(kind_id: String, rank_id: String, level: int, luck: float) -> Array[ItemInstance]:
	var Arsenal = load("res://game/combat/arsenal.gd")
	var Quality = load("res://game/combat/quality.gd")
	var out: Array[ItemInstance] = []
	var chances: Array = {"normal": [0.1], "elite": [0.6, 0.2], "chief": [0.7], "boss": [1.0, 1.0, 0.6]}.get(rank_id, [0.1])
	if float(kind(kind_id).hp) >= 400.0 and rank_id == "normal":
		chances = [0.45]
	var best := clampi(1 + int(level / 2.0) + (1 if rank_id != "normal" else 0), 1, 4)
	for chance: float in chances:
		if randf() > chance:
			continue
		var pool: Array[String] = []
		for id: String in Arsenal.WEAPONS:
			if Arsenal.WEAPONS[id].kind in ["gun", "blade"] and int(Arsenal.WEAPONS[id].tier) <= best:
				pool.append(id)
		if randf() < 0.55:
			pool.clear()
			for set_id: String in Arsenal.SETS:
				if int(Arsenal.SETS[set_id].tier) <= best:
					for slot: String in Arsenal.SLOTS:
						pool.append(Arsenal.armor_id(set_id, slot))
		var quality: int = Quality.roll_quality(luck + {"normal": 0.0, "elite": 0.8, "chief": 1.2, "boss": 2.5}[rank_id])
		if rank_id == "boss":
			quality = maxi(quality, 2)
		out.append(Quality.make(pool.pick_random(), quality, level))
	if rank_id in ["chief", "boss"] and kind(kind_id).has("trophy"):
		var trophy: Array = kind(kind_id).trophy
		var item: ItemInstance = Quality.make(str(trophy[0]), 4 if randf() < 0.2 + 0.1 * luck else 2, level)
		if item.traits.has("relic"):
			item.traits.relic = trophy[1]
		out.append(item)
	return out


## Health grows faster than damage: higher camps should take longer, not kill in a blink.
static func damage_scale(level: int) -> float:
	return 1.0 + 0.09 * float(maxi(1, level) - 1)


## Big machines are long fights already, so their bosses grow less than small ones do.
static func rank_health(kind_id: String, rank_id: String) -> float:
	return 4.2 if rank_id == "boss" and float(kind(kind_id).hp) >= 400.0 else float(rank(rank_id).hp)


static func level_scale(level: int) -> float:
	return 1.0 + 0.14 * float(maxi(1, level) - 1)


static func roll_loot(table: String, rolls: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Array in LOOT.get(table, []):
		for i in rolls:
			if randf() <= float(entry[3]):
				out.append({"def_id": entry[0], "quantity": randi_range(int(entry[1]), int(entry[2]))})
	return out
