extends RefCounted

## What lies where on the worlds that are kilometres across. Everything is relative to the middle of the site.
## places: flat is the radius of level ground. tracks: lines that wheels follow from place to place.

const WORLDS := {
	"saffra": {
		"swell": 80.0, "rocks": 7, "plants": 15, "track_color": Color(0.5, 0.36, 0.22),
		"places": [
			{"id": "windbreak", "name": "Windbreak", "at": Vector2(560, -640), "flat": 44.0},
			{"id": "saltglass", "name": "Saltglass Works", "at": Vector2(-820, -540), "flat": 50.0},
			{"id": "longshadow", "name": "Longshadow", "at": Vector2(-1130, 640), "flat": 40.0},
			{"id": "ferrys_end", "name": "Ferry's End", "at": Vector2(180, 1390), "flat": 46.0},
			{"id": "red_antenna", "name": "The Red Antenna", "at": Vector2(1310, 520), "flat": 36.0},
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
