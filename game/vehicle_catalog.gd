extends RefCounted

## Every vehicle players can drive. The model is scaled so that its longest side along the nose is `length`.
## Models under assets/scifi_runtime stay out of the public repository; `fallback` is used without them.

const GROUND := "ground"
const SKY := "sky"
const WATER := "water"

const LOCAL := "res://assets/scifi_runtime/vehicles/"
## Hover cars by Papptimus, CC BY 4.0.
const CARS := "res://art/vehicles/hovercars/"
const OPEN := "res://art/vehicles/kenney/"
const SOUND := "res://art/vehicles/sounds/"

## drive: wheels, hover, flyer, boat or sub. turn_model: degrees that point the model's nose to -Z.
## body: collision box size. clear: gap between the box and the ground. ride: height of the origin above the ground.
## gun: fired by the driver. A turret turns all the way round, other guns point ahead. `blast` hurts what stands near.
## seats: driver first, in metres from the origin. seated players are hidden when `closed`.
const DEFS := {
	"scout_rover": {
		"label": "Scout Rover", "price": 0, "domain": GROUND, "drive": "wheels",
		"model": LOCAL + "Rover_1.gltf", "fallback": OPEN + "craft_miner.glb", "turn_model": 180.0, "length": 4.6,
		"body": Vector3(3.6, 2.2, 4.2), "clear": 0.7, "ride": 0.0,
		"top": 21.0, "reverse": 8.0, "accel": 11.0, "brake": 24.0, "turn": 1.7, "grip": 6.0, "hull": 200.0,
		"seats": [Vector3(-0.45, 1.3, -0.1), Vector3(0.45, 1.3, -0.1)], "closed": true, "camera": 9.0,
		"gun": {"turret": true, "damage": 9.0, "every": 0.28, "reach": 90.0, "color": Color(1.0, 0.75, 0.3), "sound": "laserSmall_001"},
		"sound": "spaceEngineSmall_001.ogg", "about": "Quick all-terrain rover for two.",
	},
	"hauler": {
		"label": "Heavy Hauler", "price": 500, "domain": GROUND, "drive": "wheels",
		"model": LOCAL + "Rover_2.gltf", "fallback": OPEN + "craft_cargoB.glb", "turn_model": 180.0, "length": 8.2,
		"body": Vector3(5.0, 3.2, 7.6), "clear": 0.9, "ride": 0.0,
		"top": 14.0, "reverse": 6.0, "accel": 6.0, "brake": 16.0, "turn": 1.05, "grip": 8.0, "hull": 420.0,
		"seats": [Vector3(-0.8, 1.9, -1.4), Vector3(0.8, 1.9, -1.4), Vector3(-0.8, 1.9, 0.6), Vector3(0.8, 1.9, 0.6)], "closed": true, "camera": 14.0,
		"gun": {"turret": true, "damage": 46.0, "every": 1.5, "reach": 110.0, "blast": 4.0, "width": 0.26, "color": Color(1.0, 0.45, 0.2), "sound": "laserLarge_002"},
		"sound": "spaceEngineLow_001.ogg", "about": "Slow, tough six-wheeler for four.",
	},
	"hover_bike": {
		"label": "Hover Bike", "price": 0, "domain": GROUND, "drive": "hover",
		"model": OPEN + "craft_racer.glb", "fallback": OPEN + "craft_racer.glb", "turn_model": 0.0, "length": 3.2,
		"body": Vector3(1.3, 0.9, 2.8), "clear": 0.1, "ride": 0.75,
		"top": 32.0, "reverse": 7.0, "accel": 19.0, "brake": 20.0, "turn": 2.3, "grip": 2.6, "hull": 110.0,
		"seats": [Vector3(0.0, 0.25, 0.35)], "closed": false, "camera": 6.5,
		"sound": "spaceEngineSmall_003.ogg", "about": "The fastest thing on land. Skims over water too.",
	},
	"strider": {
		"label": "Strider Mech", "price": 1000, "domain": GROUND, "drive": "legs",
		"model": LOCAL + "Mech_RaeTheRedPanda.gltf", "fallback": OPEN + "craft_miner.glb", "turn_model": 180.0, "length": 2.5,
		"body": Vector3(3.0, 3.0, 2.0), "clear": 0.6, "ride": 0.0,
		"top": 13.0, "reverse": 7.0, "accel": 22.0, "brake": 34.0, "turn": 2.4, "grip": 9.0, "climb": 11.0, "fuel": 1.5, "stride": 7.0, "hull": 420.0,
		"seats": [Vector3(0.0, 2.15, 0.4)], "closed": false, "armored": true, "camera": 10.5,
		"gun": {"at": Vector3(1.1, 3.0, -0.9), "damage": 10.0, "every": 0.15, "reach": 100.0, "color": Color(1.0, 0.6, 0.25), "sound": "laserSmall_002"},
		"sound": "spaceEngineLow_001.ogg", "about": "Quick on its feet. Jumps on jets and lands on whatever is below.",
	},
	"bulwark": {
		"label": "Bulwark Mech", "price": 2400, "domain": GROUND, "drive": "legs",
		"model": LOCAL + "Mech_FinnTheFrog.gltf", "fallback": OPEN + "craft_cargoB.glb", "turn_model": 180.0, "length": 3.0,
		"body": Vector3(4.0, 3.7, 2.4), "clear": 0.7, "ride": 0.0,
		"top": 9.0, "reverse": 5.0, "accel": 14.0, "brake": 26.0, "turn": 1.7, "grip": 10.0, "climb": 9.0, "fuel": 1.1, "stride": 7.5, "hull": 900.0,
		"seats": [Vector3(0.0, 2.65, 0.25)], "closed": false, "armored": true, "camera": 13.0,
		"gun": {"at": Vector3(1.8, 3.9, -1.0), "damage": 34.0, "every": 0.55, "reach": 120.0, "blast": 3.5, "width": 0.24, "color": Color(0.5, 1.0, 0.45), "sound": "laserLarge_003"},
		"sound": "spaceEngineLow_002.ogg", "about": "A walking fortress with four cannons. Nothing stops it.",
	},
	"hover_jet": {
		"label": "Hover Jet", "price": 900, "domain": SKY, "drive": "flyer",
		"model": LOCAL + "Striker.gltf", "fallback": OPEN + "craft_speederA.glb", "turn_model": 180.0, "length": 7.6,
		"body": Vector3(4.2, 1.7, 6.6), "clear": 0.25, "ride": 0.2,
		"top": 46.0, "reverse": 10.0, "accel": 20.0, "brake": 22.0, "turn": 1.5, "grip": 1.8, "climb": 13.0, "hull": 180.0,
		"seats": [Vector3(0.0, 0.8, -0.6)], "closed": true, "camera": 13.0,
		"gun": {"damage": 12.0, "every": 0.16, "reach": 170.0, "color": Color(0.4, 0.9, 1.0), "sound": "laserSmall_003"},
		"sound": "spaceEngine_002.ogg", "about": "Fast single-seat jet that takes off straight up.",
	},
	"shuttle": {
		"label": "Shuttle", "price": 1200, "domain": SKY, "drive": "flyer",
		"model": LOCAL + "Dispatcher.gltf", "fallback": OPEN + "craft_cargoA.glb", "turn_model": 180.0, "length": 11.0,
		"body": Vector3(4.6, 2.8, 9.8), "clear": 0.3, "ride": 0.2,
		"top": 30.0, "reverse": 8.0, "accel": 10.0, "brake": 13.0, "turn": 0.95, "grip": 1.6, "climb": 9.0, "hull": 380.0,
		"seats": [Vector3(-0.6, 1.2, -2.6), Vector3(0.6, 1.2, -2.6), Vector3(-0.6, 1.2, 0.0), Vector3(0.6, 1.2, 0.0)], "closed": true, "camera": 17.0,
		"sound": "spaceEngineLarge_001.ogg", "about": "Carries four people anywhere.",
	},
	"wave_runner": {
		"label": "Wave Runner", "price": 0, "domain": WATER, "drive": "boat",
		"model": OPEN + "boat-speed-j.glb", "fallback": OPEN + "boat-speed-j.glb", "turn_model": 0.0, "length": 7.0,
		"body": Vector3(2.7, 1.3, 6.4), "clear": 0.1, "ride": 0.1, "draft": 0.4,
		"top": 27.0, "reverse": 6.0, "accel": 11.0, "brake": 9.0, "turn": 1.35, "grip": 1.5, "hull": 170.0,
		"seats": [Vector3(-0.4, 0.75, 0.6), Vector3(0.4, 0.75, 0.6)], "closed": false, "camera": 10.0,
		"sound": "spaceEngineSmall_000.ogg", "about": "Speed boat for two.",
	},
	"cutter": {
		"label": "Harbor Cutter", "price": 500, "domain": WATER, "drive": "boat",
		"model": OPEN + "boat-tug-a.glb", "fallback": OPEN + "boat-tug-a.glb", "turn_model": 0.0, "length": 12.0,
		"body": Vector3(5.6, 2.4, 11.0), "clear": 0.1, "ride": 0.1, "draft": 0.9,
		"top": 14.0, "reverse": 5.0, "accel": 4.5, "brake": 5.0, "turn": 0.7, "grip": 1.6, "hull": 450.0,
		"seats": [Vector3(0.0, 2.2, -1.0), Vector3(-1.0, 2.0, 3.0), Vector3(1.0, 2.0, 3.0), Vector3(0.0, 2.0, 4.0)], "closed": false, "camera": 18.0,
		"gun": {"turret": true, "damage": 40.0, "every": 1.3, "reach": 140.0, "blast": 4.0, "width": 0.26, "color": Color(0.4, 1.0, 0.8), "sound": "laserLarge_000"},
		"sound": "spaceEngineLow_002.ogg", "about": "Heavy work boat with room for a crew.",
	},
	"deep_diver": {
		"label": "Deep Diver", "price": 700, "domain": WATER, "drive": "sub",
		"model": LOCAL + "Spaceship_BarbaraTheBee.gltf", "fallback": OPEN + "craft_speederD.glb", "turn_model": 180.0, "length": 5.6,
		"body": Vector3(3.8, 3.0, 5.0), "clear": 0.2, "ride": 0.2, "draft": 1.6,
		"top": 12.0, "reverse": 5.0, "accel": 6.0, "brake": 7.0, "turn": 1.1, "grip": 1.9, "climb": 5.0, "hull": 260.0,
		"seats": [Vector3(-0.4, 1.2, -0.2), Vector3(0.4, 1.2, -0.2)], "closed": true, "camera": 11.0,
		"sound": "spaceEngineLow_003.ogg", "about": "Submarine. Dives to the sea floor.",
	},
	"sedan": {
		"label": "Meridian Sedan", "price": 150, "domain": GROUND, "drive": "hover",
		"model": CARS + "sedan.glb", "fallback": OPEN + "craft_speederA.glb", "turn_model": 90.0, "length": 4.8,
		"body": Vector3(2.2, 1.0, 4.6), "clear": 0.1, "ride": 0.55,
		"top": 27.0, "reverse": 8.0, "accel": 13.0, "brake": 18.0, "turn": 1.9, "grip": 3.2, "hull": 180.0,
		"seats": [Vector3(-0.45, 0.4, 0.0), Vector3(0.45, 0.4, 0.0), Vector3(-0.45, 0.4, 1.0), Vector3(0.45, 0.4, 1.0)], "closed": true, "camera": 8.5,
		"sound": "spaceEngineSmall_001.ogg", "about": "Quiet, comfortable, and seats four.",
	},
	"taxi": {
		"label": "Skycab", "price": 200, "domain": GROUND, "drive": "hover",
		"model": CARS + "taxi.glb", "fallback": OPEN + "craft_speederA.glb", "turn_model": 90.0, "length": 4.8,
		"body": Vector3(2.2, 1.2, 4.6), "clear": 0.1, "ride": 0.55,
		"top": 28.0, "reverse": 8.0, "accel": 14.0, "brake": 18.0, "turn": 1.9, "grip": 3.2, "hull": 190.0,
		"seats": [Vector3(-0.45, 0.4, 0.0), Vector3(0.45, 0.4, 0.0), Vector3(-0.45, 0.4, 1.0), Vector3(0.45, 0.4, 1.0)], "closed": true, "camera": 8.5,
		"sound": "spaceEngineSmall_001.ogg", "about": "A retired cab. The meter still runs.",
	},
	"coupe": {
		"label": "Halo Coupe", "price": 650, "domain": GROUND, "drive": "hover",
		"model": CARS + "coupe.glb", "fallback": OPEN + "craft_speederA.glb", "turn_model": 90.0, "length": 4.9,
		"body": Vector3(2.2, 1.0, 4.7), "clear": 0.1, "ride": 0.55,
		"top": 38.0, "reverse": 8.0, "accel": 20.0, "brake": 18.0, "turn": 1.9, "grip": 3.2, "hull": 150.0,
		"seats": [Vector3(-0.45, 0.4, 0.0), Vector3(0.45, 0.4, 0.0)], "closed": true, "camera": 8.5,
		"sound": "spaceEngineSmall_003.ogg", "about": "Low, loud and very fast.",
	},
	"van": {
		"label": "Drift Van", "price": 300, "domain": GROUND, "drive": "hover",
		"model": CARS + "van.glb", "fallback": OPEN + "craft_speederA.glb", "turn_model": 90.0, "length": 5.2,
		"body": Vector3(2.4, 1.8, 5.0), "clear": 0.1, "ride": 0.55,
		"top": 24.0, "reverse": 8.0, "accel": 11.0, "brake": 18.0, "turn": 1.9, "grip": 3.2, "hull": 260.0,
		"seats": [Vector3(-0.45, 0.4, 0.0), Vector3(0.45, 0.4, 0.0), Vector3(-0.45, 0.4, 1.0), Vector3(0.45, 0.4, 1.0)], "closed": true, "camera": 10.0,
		"sound": "spaceEngineSmall_001.ogg", "about": "Room for a crew and everything they own.",
	},
	"box_truck": {
		"label": "Box Truck", "price": 400, "domain": GROUND, "drive": "hover",
		"model": CARS + "box_truck.glb", "fallback": OPEN + "craft_speederA.glb", "turn_model": 90.0, "length": 6,
		"body": Vector3(2.9, 2.2, 5.8), "clear": 0.1, "ride": 0.55,
		"top": 21.0, "reverse": 8.0, "accel": 9.0, "brake": 18.0, "turn": 1.9, "grip": 3.2, "hull": 380.0,
		"seats": [Vector3(-0.45, 0.4, 0.0), Vector3(0.45, 0.4, 0.0)], "closed": true, "camera": 12.0,
		"sound": "spaceEngineLow_001.ogg", "about": "A freight truck that floats.",
	},
	"rescue_van": {
		"label": "Rescue Van", "price": 450, "domain": GROUND, "drive": "hover",
		"model": CARS + "ambulance.glb", "fallback": OPEN + "craft_speederA.glb", "turn_model": 90.0, "length": 5.2,
		"body": Vector3(2.4, 1.9, 5.0), "clear": 0.1, "ride": 0.55,
		"top": 30.0, "reverse": 8.0, "accel": 15.0, "brake": 18.0, "turn": 1.9, "grip": 3.2, "hull": 300.0,
		"seats": [Vector3(-0.45, 0.4, 0.0), Vector3(0.45, 0.4, 0.0), Vector3(-0.45, 0.4, 1.0), Vector3(0.45, 0.4, 1.0)], "closed": true, "camera": 10.0,
		"sound": "spaceEngineSmall_001.ogg", "about": "Built to get there first.",
	},
	"patrol_cruiser": {
		"label": "Patrol Cruiser", "price": 800, "domain": GROUND, "drive": "hover",
		"model": CARS + "police.glb", "fallback": OPEN + "craft_speederA.glb", "turn_model": 90.0, "length": 4.9,
		"body": Vector3(2.2, 1.1, 4.7), "clear": 0.1, "ride": 0.55,
		"top": 36.0, "reverse": 8.0, "accel": 18.0, "brake": 18.0, "turn": 1.9, "grip": 3.2, "hull": 320.0,
		"seats": [Vector3(-0.45, 0.4, 0.0), Vector3(0.45, 0.4, 0.0), Vector3(-0.45, 0.4, 1.0), Vector3(0.45, 0.4, 1.0)], "closed": true, "camera": 9.0,
		"gun": {"damage": 11.0, "every": 0.2, "reach": 110.0, "color": Color(0.35, 0.6, 1.0), "sound": "laserSmall_000"},
		"sound": "spaceEngineSmall_003.ogg", "about": "Armored, quick, and nobody asks where you got it.",
	},
	"interceptor": {
		"label": "Interceptor", "price": 2000, "domain": SKY, "drive": "flyer",
		"model": LOCAL + "Spitfire.gltf", "fallback": OPEN + "craft_speederC.glb", "turn_model": 180.0, "length": 9.0,
		"body": Vector3(5.6, 2.0, 7.6), "clear": 0.3, "ride": 0.2,
		"top": 68.0, "reverse": 8.0, "accel": 26.0, "brake": 26.0, "turn": 1.25, "grip": 2.2, "climb": 20.0, "hull": 260.0,
		"seats": [Vector3(0.0, 0.9, -0.4)], "closed": true, "camera": 15.0,
		"gun": {"damage": 17.0, "every": 0.13, "reach": 220.0, "color": Color(0.75, 0.5, 1.0), "sound": "laserSmall_004"},
		"sound": "spaceEngineLarge_001.ogg", "about": "The fastest thing in any sky.",
	},
	"sky_skiff": {
		"label": "Sky Skiff", "price": 350, "domain": SKY, "drive": "flyer",
		"model": LOCAL + "Spaceship_FinnTheFrog.gltf", "fallback": OPEN + "craft_speederB.glb", "turn_model": 180.0, "length": 5.0,
		"body": Vector3(3.2, 2.0, 4.4), "clear": 0.2, "ride": 0.2,
		"top": 30.0, "reverse": 9.0, "accel": 13.0, "brake": 16.0, "turn": 1.7, "grip": 2.4, "climb": 9.0, "hull": 140.0,
		"seats": [Vector3(0.0, 0.9, 0.0)], "closed": true, "camera": 10.0,
		"sound": "spaceEngineSmall_001.ogg", "about": "A first flyer. Slow, forgiving and cheap.",
	},
}

const KEYS := {
	"wheels": "{move_forward}/{move_back} drive   {move_left}/{move_right} steer   {sprint} boost   {jump} brake   {interact} get out",
	"hover": "{move_forward}/{move_back} drive   {move_left}/{move_right} steer   {sprint} boost   {jump} brake   {interact} get off",
	"legs": "{move_forward}/{move_back} walk   {move_left}/{move_right} turn   {sprint} run   {jump} jump jets   {walk} slam down   {interact} climb out",
	"flyer": "{move_forward}/{move_back} throttle   {move_left}/{move_right} turn   {jump} up   {walk} down   {sprint} boost   {interact} get out",
	"boat": "{move_forward}/{move_back} throttle   {move_left}/{move_right} steer   {sprint} boost   {interact} get out",
	"sub": "{move_forward}/{move_back} throttle   {move_left}/{move_right} turn   {jump} rise   {walk} dive   {sprint} boost   {interact} get out",
}


## Crates a vehicle can carry on a job.
const CARGO := {
	"scout_rover": 4, "hauler": 12, "strider": 2, "bulwark": 6, "hover_bike": 1, "sedan": 2, "taxi": 2, "coupe": 1, "van": 6, "box_truck": 10, "rescue_van": 6, "patrol_cruiser": 2,
	"hover_jet": 1, "interceptor": 1, "sky_skiff": 4, "shuttle": 8, "wave_runner": 2, "cutter": 10, "deep_diver": 4,
}


static func cargo(kind: String) -> int:
	return int(CARGO.get(kind, 0))


static func has_kind(kind: String) -> bool:
	return DEFS.has(kind)


static func def(kind: String) -> Dictionary:
	return DEFS.get(kind, {})


static func kinds(domain: String = "") -> Array[String]:
	var out: Array[String] = []
	for kind: String in DEFS:
		if domain.is_empty() or str(DEFS[kind].domain) == domain:
			out.append(kind)
	return out


static func model_path(kind: String) -> String:
	for key in ["model", "fallback"]:
		var path := str(def(kind).get(key, ""))
		if ResourceLoader.exists(path):
			return path
	return ""


static func keys(kind: String) -> String:
	return str(KEYS.get(str(def(kind).get("drive", "")), ""))
