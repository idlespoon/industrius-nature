extends RefCounted

## Pods between a pod terminal and a ship in orbit: how they move, and the switch for the whole system. Everybody
## computes a ride from the same clock, so the rider and the people beside the station see the same pod.

## False brings the landing pads back as they were. PODS_OFF in the environment does the same for one run.
const ON := true
static var on := ON and not OS.has_environment("PODS_OFF")

const UP_SEC := 14.0
const DOWN_SEC := 14.0
const SITE_SEC := 6.0 ## How long the ground is what there is to see, at the start of a ride up or the end of one down.
const PULL := 21.0 ## Metres per second, each second. A pod brakes as hard as it is thrown.
const HIGH := 378.0
const CLEAR_SEC := 1.6
const GAP_SEC := 2.2 ## Between two pods in the same tube.
const SEAL_SEC := 1.4 ## Between stepping in and leaving, for the door.
const OPEN_SEC := 0.9 ## How long the door takes at the end.


static func seconds(up: bool) -> float:
	return UP_SEC if up else DOWN_SEC


## since: seconds since the pod left, below zero while it waits. Gives:
## site: whether the ground is what there is to see
## lift: metres above the tube, power: how hard it burns
## haze: 0 clear to 1 nothing to see
## space: how far it is between the edge of the air (0) and the ship (1)
static func pose(up: bool, since: float) -> Dictionary:
	var left := since if up else DOWN_SEC - since # the clock of a ride up; a ride down is one backwards
	var u := clampf(left, 0.0, SITE_SEC)
	var site := left < SITE_SEC
	var lift := 0.5 * PULL * u * u
	return {
		"site": site, "lift": lift,
		"haze": smoothstep(HIGH * 0.36, HIGH - 14.0, lift) if site else 1.0 - smoothstep(0.0, CLEAR_SEC, left - SITE_SEC),
		"space": clampf((left - SITE_SEC) / (UP_SEC - SITE_SEC), 0.0, 1.0),
		"power": 0.0 if left <= 0.0 else (smoothstep(0.0, 0.5, left) * (1.0 if site else lerpf(0.8, 0.15, smoothstep(SITE_SEC, SITE_SEC + 3.0, left)))),
	}
