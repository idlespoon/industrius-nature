extends RefCounted

## The way a ship takes between its landing pad and space. Everybody computes it from the same clock, so the pilot,
## the passengers and the people beside the pad see the same launch. A landing is a launch run backwards, only the
## ship comes in from behind its pad instead of leaving forwards.

const LAUNCH_SEC := 10.0
const LAND_SEC := 10.0
const SPOOL := 1.5 ## Seconds the engines need before the ship lifts, and to die down after it stands.
const SITE_SEC := 6.5 ## How long the landing site stays in view. After that there are only stars and the planet.
const CLEAR_SEC := 1.6 ## How long the haze takes to clear once in space.
const HIGH := 377.0 ## Metres above the pad when the site is left behind.
const SKIP_TO := 1.4 ## Seconds that are left when the pilot skips the sequence.


static func height(u: float) -> float:
	return 0.6 * u * u + 2.896 * u * u * u


## Metres per second on the way, for the helm. It ends at the speed the ship has when the helm is free.
static func speed(mode: String, since: float) -> float:
	var left := LAND_SEC - since if mode == "landing" else since
	if left < SITE_SEC:
		var u := maxf(0.0, left - SPOOL)
		return 1.2 * u + 8.688 * u * u
	var top := SITE_SEC - SPOOL
	return lerpf(1.2 * top + 8.688 * top * top, 40.0, clampf((left - SITE_SEC) / (LAUNCH_SEC - SITE_SEC), 0.0, 1.0))


## launching or landing, and the seconds since it began. Gives:
## site: whether the landing site is still what there is to see
## lift, ahead: metres above the pad and along the ship's nose
## pitch: how far the nose points up, haze: 0 clear to 1 nothing to see, power: how hard the engines burn
## space: how far the ship is on its way between the edge of the air (0) and its orbit (1)
static func pose(mode: String, since: float) -> Dictionary:
	var landing := mode == "landing"
	var left := LAND_SEC - since if landing else since # the clock of a launch
	var u := maxf(0.0, left - SPOOL)
	var site := left < SITE_SEC
	var lift := height(u)
	var out := {
		"site": site, "lift": lift, "ahead": lift * (-0.55 if landing else 0.45),
		"pitch": smoothstep(0.6, 4.5, u) * (-0.2 if landing else 0.6),
		"haze": smoothstep(120.0, HIGH - 20.0, lift) if site else 1.0 - smoothstep(0.0, CLEAR_SEC, left - SITE_SEC),
		"space": clampf((left - SITE_SEC) / (LAUNCH_SEC - SITE_SEC), 0.0, 1.0),
	}
	if landing:
		out.power = smoothstep(0.2, SPOOL, left) * (0.55 + 0.6 * smoothstep(3.5, 0.0, u))
	else:
		out.power = smoothstep(0.0, SPOOL, left) * (1.5 if site else lerpf(1.5, 0.4, out.space))
	return out
