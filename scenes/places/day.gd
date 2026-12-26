extends RefCounted

## Day and night. Everybody reads the same clock, so all players see the same hour and nothing has to be sent.
## Use hour(), sun() and light() from anywhere; the looks below are only for the sites in scenes/places.

const LENGTH := 1440.0 ## Seconds from one sunrise to the next.
const DAY_PART := 0.625 ## How much of that the sun is up: fifteen minutes of day, nine of night.

const EAST := Vector3(0.8, 0.0, -0.6)
const NOON := Vector3(0.3, 0.866, 0.4)

static var more := {} ## Looks of worlds that nobody drew, added when they are built.

const LOOKS := {
	"cinder": {
		"day": {},
		"dusk": {"sun_color": Color(1.0, 0.86, 0.7)},
		"night": {"ambient_color": Color(0.42, 0.56, 0.85), "ambient": 0.62, "moon": 0.7, "sun_color": Color(0.5, 0.7, 1.0), "disc": 0.0},
	},
	"rustfall": {
		"day": {},
		"dusk": {"top": Color(0.24, 0.17, 0.25), "horizon": Color(0.62, 0.46, 0.5), "fog": Color(0.52, 0.36, 0.38), "sun_color": Color(0.8, 0.84, 1.0), "stars": 0.5},
		"night": {"top": Color(0.045, 0.03, 0.075), "horizon": Color(0.2, 0.115, 0.15), "fog": Color(0.17, 0.1, 0.13), "air": 0.6, "stars": 1.0, "ambient_color": Color(0.5, 0.44, 0.66), "ambient": 0.75, "moon": 0.7, "sun_color": Color(0.7, 0.74, 1.0)},
	},
	"frosthollow": {
		"day": {"top": Color(0.17, 0.4, 0.58), "horizon": Color(0.6, 0.8, 0.84), "fog": Color(0.56, 0.74, 0.8), "stars": 0.0, "air": 0.95, "sun": 1.45, "ambient": 0.68},
		"dusk": {"top": Color(0.13, 0.16, 0.34), "horizon": Color(0.86, 0.5, 0.48), "fog": Color(0.6, 0.46, 0.54), "sun_color": Color(1.0, 0.68, 0.5), "stars": 0.5},
		"night": {"top": Color(0.012, 0.045, 0.085), "horizon": Color(0.08, 0.23, 0.26), "fog": Color(0.11, 0.24, 0.29), "air": 0.65, "stars": 1.0, "ambient_color": Color(0.5, 0.68, 0.85), "ambient": 0.52, "moon": 0.5, "sun_color": Color(0.72, 0.88, 1.0)},
	},
	"zephyr": {
		"day": {},
		"dusk": {"top": Color(0.16, 0.13, 0.4), "horizon": Color(1.0, 0.46, 0.34), "fog": Color(0.86, 0.45, 0.42), "sun_color": Color(1.0, 0.6, 0.36), "stars": 0.4},
		"night": {"top": Color(0.012, 0.02, 0.07), "horizon": Color(0.1, 0.13, 0.28), "fog": Color(0.1, 0.13, 0.25), "air": 0.7, "stars": 1.0, "ambient_color": Color(0.5, 0.58, 0.9), "ambient": 0.7, "moon": 0.8, "sun_color": Color(0.72, 0.8, 1.0)},
	},
	"glowmire": {
		"day": {"top": Color(0.17, 0.08, 0.36), "horizon": Color(0.66, 0.36, 0.64), "fog": Color(0.46, 0.25, 0.52), "stars": 0.25, "sun": 1.25, "ambient": 0.78},
		"dusk": {"top": Color(0.12, 0.045, 0.24), "horizon": Color(0.85, 0.36, 0.42), "fog": Color(0.48, 0.2, 0.36), "sun_color": Color(1.0, 0.65, 0.6), "stars": 0.6},
		"night": {"top": Color(0.03, 0.014, 0.09), "horizon": Color(0.15, 0.07, 0.25), "fog": Color(0.13, 0.07, 0.22), "air": 0.65, "stars": 1.0, "ambient_color": Color(0.6, 0.55, 0.86), "ambient": 1.3, "moon": 0.85, "sun_color": Color(0.75, 0.7, 1.0)},
	},
}


## Set by the admin console for testing, on every computer. Below zero the clock decides.
static var forced := -1.0


## The time of day from 0 to 24. The sun comes up at 6 and goes down at 18.
static func hour() -> float:
	if forced >= 0.0:
		return fposmod(forced, 24.0)
	if OS.has_environment("DAY_HOUR"): # for pictures and tests
		return fposmod(float(OS.get_environment("DAY_HOUR")), 24.0)
	return hour_at(preload("res://game/clock.gd").now())


static func hour_at(seconds: float) -> float:
	var part := fposmod(seconds, LENGTH) / LENGTH
	if part < DAY_PART:
		return 6.0 + 12.0 * part / DAY_PART
	return fposmod(18.0 + 12.0 * (part - DAY_PART) / (1.0 - DAY_PART), 24.0)


## Where the sun stands, as a direction from the ground to it.
static func sun(at := hour()) -> Vector3:
	var way := (at - 6.0) / 24.0 * TAU
	return (EAST * cos(way) + NOON * sin(way)).normalized()


## 0 in the night, 1 by day, and in between around sunrise and sunset.
static func light(at := hour()) -> float:
	return smoothstep(-0.16, 0.3, sun(at).y)


static func is_night(at := hour()) -> bool:
	return light(at) < 0.3


## Everything the sky and the light of a site need at an hour. base is how the site looks without a time of day.
static func look(site: String, base: Dictionary, at := hour()) -> Dictionary:
	var spec: Dictionary = LOOKS[site] if LOOKS.has(site) else more[site]
	var day := base.merged(spec.day, true)
	var night := base.merged(spec.night, true)
	var dusk := _between(night, day, 0.5).merged(spec.dusk, true)
	var part := light(at)
	var out := _between(dusk, day, part * 2.0 - 1.0) if part > 0.5 else _between(night, dusk, part * 2.0)
	var up := sun(at)
	if up.y > -0.05:
		out.dir = up
		out.sun = float(day.sun) * smoothstep(0.0, 0.14, up.y)
		out.disc = 1.0
	else: # the moon goes round on the other side
		out.dir = -up
		out.sun = float(night.moon) * smoothstep(0.05, 0.18, -up.y)
		out.sun_color = night.sun_color
		out.disc = float(night.get("disc", 0.16))
	# While neither of them is up the sky itself gives more.
	out.ambient = float(out.ambient) + 0.4 * (1.0 - smoothstep(0.0, 0.16, absf(up.y)))
	return out


static func _between(a: Dictionary, b: Dictionary, part: float) -> Dictionary:
	var out := {}
	for key: String in b:
		out[key] = lerp(a[key], b[key], part) if a.has(key) else b[key]
	return out
