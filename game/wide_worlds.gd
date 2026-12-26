extends RefCounted

const Galaxy = preload("res://game/galaxy.gd")

## What lies where on the worlds that are kilometres across. Everything is relative to the middle of the site.
## places: flat is the radius of level ground. tracks: lines that wheels follow from place to place.

const WORLDS := {
	"saffra": {
		"swell": 80.0, "rocks": 7, "plants": 15, "track_color": Color(0.64, 0.54, 0.4),
		"places": [
			{"id": "windbreak", "name": "Windbreak", "at": Vector2(560, -640), "flat": 44.0, "terminal": Vector2(-20, 14)},
			{"id": "saltglass", "name": "Saltglass Works", "at": Vector2(-820, -540), "flat": 50.0, "terminal": Vector2(8, 14)},
			{"id": "longshadow", "name": "Longshadow", "at": Vector2(-1130, 640), "flat": 40.0},
			{"id": "ferrys_end", "name": "Ferry's End", "at": Vector2(180, 1390), "flat": 46.0, "terminal": Vector2(-20, 20)},
			{"id": "red_antenna", "name": "The Red Antenna", "at": Vector2(1310, 520), "flat": 36.0, "terminal": Vector2(8, 22)},
			{"id": "far_gate", "name": "Far Gate", "at": Vector2(330, -1540), "flat": 48.0},
		],
		"tracks": [
			[Vector2(0, -70), Vector2(90, -230), Vector2(330, -420), Vector2(560, -640), Vector2(690, -930), Vector2(520, -1270), Vector2(330, -1540)],
			[Vector2(-75, 0), Vector2(-260, -60), Vector2(-510, -310), Vector2(-820, -540), Vector2(-1180, -330), Vector2(-1260, 150), Vector2(-1130, 640)],
			[Vector2(0, 75), Vector2(-60, 330), Vector2(130, 720), Vector2(60, 1080), Vector2(180, 1390)],
			[Vector2(75, 0), Vector2(380, 90), Vector2(760, 210), Vector2(1010, 460), Vector2(1310, 520), Vector2(1240, 40), Vector2(960, -380), Vector2(560, -640)],
			[Vector2(-1130, 640), Vector2(-830, 1010), Vector2(-340, 1180), Vector2(180, 1390), Vector2(760, 1170), Vector2(1140, 890), Vector2(1310, 520)],
		],
	},
}


## The noise behind the long hills. The same everywhere, for the ground itself and for whoever asks without it.
static func hills(id: String) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = int(Galaxy.SITES[id].seed) + 11
	noise.frequency = 1.0 / 2100.0
	noise.fractal_octaves = 3
	return noise


static func swell(id: String, noise: FastNoiseLite, x: float, z: float) -> float:
	return (noise.get_noise_2d(x, z) + 0.19) * float(WORLDS[id].swell) * smoothstep(90.0, 520.0, sqrt(x * x + z * z))


## The vehicle terminals at the far places, as game/vehicle_layout.gd lists them.
static func terminals(id: String) -> Array:
	var out := []
	var noise := hills(id)
	var here: Vector3 = Galaxy.SITES[id].at
	for place: Dictionary in WORLDS[id].places:
		if place.has("terminal"):
			var spot: Vector2 = place.at + place.terminal
			var at := here + Vector3(spot.x, swell(id, noise, place.at.x, place.at.y), spot.y)
			out.append({"key": "%s_%s" % [id, place.id], "domains": ["ground", "sky"], "at": at, "turn": 0.0, "bay": at + Vector3(8, 0.4, 0), "yaw": 0.0})
	return out


## Where no house may stand: the places, and a strip along every track. [middle, radius, why], for net/structures.gd.
static func kept_clear(id: String) -> Array:
	var out := []
	var here: Vector3 = Galaxy.SITES[id].at
	out.append([here + Vector3(0, 0, -30), 40.0, "Too close to a settlement. Go a little further out."])
	for place: Dictionary in WORLDS[id].places:
		out.append([here + Vector3(place.at.x, 0, place.at.y), float(place.flat) + 8.0, "Too close to a settlement. Go a little further out."])
	for road: Array in WORLDS[id].tracks:
		for i in road.size() - 1:
			var steps := ceili((road[i] as Vector2).distance_to(road[i + 1]) / 14.0)
			for k in steps:
				var at: Vector2 = (road[i] as Vector2).lerp(road[i + 1], float(k) / steps)
				out.append([here + Vector3(at.x, 0, at.y), 10.0, "Haulers drive here. Move off the track."])
	return out
