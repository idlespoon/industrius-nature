extends RefCounted

## Strips of open ground on the planets, where no rocks, plants or ore stand. Vehicle jobs use the points along
## them as stops. They have to stay as they are, or everything that is scattered over these worlds would move.

const Galaxy = preload("res://game/galaxy.gd")
## Points relative to the middle of the site.
const TRACKS := {
	"nocturne": [Vector2(0, -14), Vector2(0, -39), Vector2(0, -62), Vector2(-4, -85), Vector2(-30, -86), Vector2(-56, -84), Vector2(-59, -62), Vector2(-56, -41), Vector2(-28, -39), Vector2(0, -39), Vector2(28, -39), Vector2(51, -41), Vector2(52, -63), Vector2(50, -84), Vector2(27, -86), Vector2(3, -85), Vector2(0, -62), Vector2(0, -39), Vector2(0, -14)],
	"cinder": [Vector2(-36, 29), Vector2(-57, 13), Vector2(-57, -13), Vector2(-55, -44), Vector2(-30, -63), Vector2(8, -61), Vector2(15, -50), Vector2(-6, -40), Vector2(-28, -41), Vector2(-36, -30), Vector2(-56, -27), Vector2(-58, -10), Vector2(-57, 13), Vector2(-36, 29)],
	"rustfall": [Vector2(-36, 29), Vector2(-45, 10), Vector2(-45, -10), Vector2(-41, -32), Vector2(-30, -63), Vector2(0, -70), Vector2(30, -63), Vector2(45, -36), Vector2(57, -13), Vector2(51, 12), Vector2(36, 29), Vector2(20, 41), Vector2(0, 46), Vector2(-20, 41), Vector2(-36, 29)],
	"glowmire": [Vector2(-36, 29), Vector2(-45, 10), Vector2(-45, -10), Vector2(-50, -40), Vector2(-30, -63), Vector2(0, -70), Vector2(28, -58), Vector2(45, -36), Vector2(45, -10), Vector2(45, 10), Vector2(36, 29), Vector2(20, 41), Vector2(0, 46), Vector2(-20, 41), Vector2(-36, 29)],
}


## Circles (x, z, radius) that stay open.
static func clear_spots(site: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var points: Array = TRACKS.get(site, [])
	for i in points.size() - 1:
		var steps := ceili(points[i].distance_to(points[i + 1]) / 6.0)
		for k in steps:
			var at: Vector2 = points[i].lerp(points[i + 1], float(k) / steps)
			out.append(Vector3(at.x, at.y, 9.0))
	return out


## The points of the track on a site, in the world. world is the galaxy, which knows how high the ground is.
static func stops(world: Node, site: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var points: Array = TRACKS.get(site, [])
	if Galaxy.SITES.has(site) and Galaxy.SITES[site].get("wide", false):
		points = []
		for road: Array in load("res://game/wide_worlds.gd").WORLDS[site].tracks:
			points.append_array(road)
	for at: Vector2 in points:
		var base: Vector3 = Galaxy.SITES[site].at
		out.append(Vector3(base.x + at.x, world.ground_height(site, base.x + at.x, base.z + at.y) + 1.0, base.z + at.y))
	return out
