# Plan: easier ways through the hills west of Halfway

A plan only. Nothing here is built or tested. The numbers come from reading the code and from three scripted drives.

## The fault
Halfway to the copper at (-480, 296) is 598 m in a straight line. A scripted rover that got there took 191 s and got stuck 12 times.
- Wheels give up when the ground rises more than 0.72 m per metre (MAX_CLIMB in scenes/vehicles/vehicle.gd).
- The long hills (swell) are gentle. The steep part is the detail on top of them (relief 15, plus ridges), in wide_site.gd ground_at.
- Boulders are strewn without looking at the ways between hills. The one at (-440, 169) stands about 6 m high.
- No track goes this way. The second track leaves Halfway to the north-west, and Longshadow is reached only around the outside.

## 1. A trail from Halfway to Longshadow
Add one more line to `tracks` for saffra in game/wide_worlds.gd, about:
(-75, 0), (-250, 120), (-440, 255), (-760, 400), (-1130, 640).
A track already takes the detail away, keeps boulders 9 m off, colours the ground, and keeps houses off it. So this is one line of data.
It leads past the copper, and gives Longshadow a short way from the pads.
First look: does a track cut a trench? The ground goes from flat to full detail between 5 m and 28 m from the middle of a track. Beside a hill of 20 m that is a wall. If it looks like a ditch, give this trail its own wider edge, 5 m to 70 m, so that it reads as a pass between hills.

## 2. Fewer boulders where wheels go
In `_strew`, leave out the large rocks where the ground is between about 0.35 and 0.8 steep. There they turn a climb that would work into a stop. Keep them on flat ground, where a driver sees them in time, and on cliffs.

## 3. Only if 1 and 2 are not enough
Let rovers climb a little more: MAX_CLIMB from 0.72 to about 0.85. This changes driving on every world, so it comes last.

## What must not change
- Tracks 1 to 5, the places, and the deposits. Deposits come from game/strata.gd and don't depend on the ground.
- Every other world. The first two steps touch only wide worlds.
- Ground under a house that a player has already built. Before step 1 or 2 goes in, read the saved houses on Saffra. If one stands within 80 m of the trail, move the trail.

## How to tell that it worked
- tools/play_ore_run.sh: at most 3 stops, and there in under 70 s along the trail. The script has to learn to follow a track first.
- A new count without a window: 40 straight lines of 400 m around Halfway, how many are never steeper than 0.72, before and after.
- run_wide_ground_tests, run_steep_hill_tests, run_far_edge_tests, run_strata_tests.
- On screen: the trail from the pads, from above, and a drive along it. It has to look worn by wheels, not dug.

Order: 1, look at it, 2, look again. About two window turns.
