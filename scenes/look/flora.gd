extends RefCounted

## Which plants of the nature pack grow on which kind of world, in that world's colours: two or three kinds of
## tree from one family of colours, and low growth at their feet.

const Trees = preload("res://scenes/look/trees.gd")

## trees and low: [first part of the name, how many there are of it, height in metres]. glow lights the leaves.
const KINDS := {
	"verdant": {"trees": [["CommonTree", 5, 8.5], ["TwistedTree", 5, 7.0], ["CommonTree", 5, 6.0]], "low": [["Bush_Common", 0, 1.1], ["Fern", 2, 0.8], ["Bush_Common", 0, 0.8]]},
	"scorched": {"trees": [["DeadTree", 5, 6.0], ["DeadTree", 5, 4.0]], "low": [], "bark": Color(0.22, 0.17, 0.15)},
	"glacial": {"trees": [["Pine", 5, 9.0], ["Pine", 5, 6.0], ["DeadTree", 5, 5.0]], "low": [], "leaf": Color(0.16, 0.25, 0.25), "leaf_two": Color(0.62, 0.72, 0.76), "bark": Color(0.6, 0.6, 0.64)},
	"ice": {"trees": [["Pine", 5, 9.0], ["Pine", 5, 6.0], ["DeadTree", 5, 5.0]], "low": [], "leaf": Color(0.13, 0.24, 0.24), "leaf_two": Color(0.6, 0.72, 0.76), "bark": Color(0.6, 0.6, 0.64)},
	"toxic": {"trees": [["TwistedTree", 5, 6.5], ["DeadTree", 5, 5.5]], "low": [["Plant_7", 0, 0.8], ["Fern", 2, 0.9]], "bark": Color(0.55, 0.55, 0.42)},
	"dunes": {"trees": [["DeadTree", 5, 4.0], ["TwistedTree", 5, 4.2]], "low": [["Bush_Common", 0, 0.6]], "bark": Color(0.85, 0.72, 0.58)},
	"desert": {"trees": [["DeadTree", 5, 4.2], ["TwistedTree", 5, 4.0]], "low": [["Bush_Common", 0, 0.6]], "leaf": Color(0.24, 0.25, 0.12), "leaf_two": Color(0.42, 0.38, 0.2), "bark": Color(0.85, 0.68, 0.55)},
	"shard": {"trees": [["CherryBlossom", 3, 6.5], ["DeadTree", 5, 5.0]], "low": [["Fern", 2, 0.7]], "glow": 0.25, "bark": Color(0.5, 0.5, 0.66)},
	"fungal": {"trees": [["TwistedTree", 5, 6.0], ["CherryBlossom", 3, 5.0]], "low": [["Mushroom_Common", 0, 0.8], ["Fern", 2, 0.7]], "bark": Color(0.6, 0.5, 0.58)},
	"alien": {"trees": [["TwistedTree", 5, 8.0], ["CherryBlossom", 3, 7.0], ["TwistedTree", 5, 5.0]], "low": [["Fern", 2, 0.9], ["Bush_Common", 0, 0.9]], "leaf": Color(0.06, 0.26, 0.26), "leaf_two": Color(0.3, 0.16, 0.46), "bark": Color(0.5, 0.45, 0.6), "glow": 0.06},
	"cloud": {"trees": [["CommonTree", 5, 6.5], ["TwistedTree", 5, 6.0]], "low": [["Bush_Common", 0, 0.9]], "leaf": Color(0.16, 0.28, 0.06), "leaf_two": Color(0.36, 0.4, 0.1)},
	"steppe": {"trees": [["CommonTree", 5, 6.0], ["TwistedTree", 5, 5.0]], "low": [["Bush_Common", 0, 0.8]]},
}


static func has(kind: String) -> bool:
	return KINDS.has(kind) and Trees.here()


## What grows at a point: [mesh, transform] for a tree and for what stands at its foot. species keeps a grove to one
## kind. Reads only the point, so that it never touches the random numbers a world is built from.
static func grow(kind: String, species: int, foot: Vector3, size: float, turn: float, leaf: Color, leaf_two: Color, tree := true) -> Array:
	var spec: Dictionary = KINDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(foot.snapped(Vector3.ONE * 0.01))
	var colors := _colors(spec, species, leaf, leaf_two)
	var out := []
	if tree:
		out.append(_one(spec.trees[species % (spec.trees as Array).size()], colors, foot, size, turn, rng))
	var low: Array = spec.low
	if not low.is_empty():
		for i in rng.randi_range(1, 4) if tree else 1:
			var way := Vector2.from_angle(rng.randf() * TAU) * (rng.randf_range(0.7, 3.0) if tree else 0.0)
			out.append(_one(low[rng.randi() % low.size()], colors, foot + Vector3(way.x, 0, way.y), rng.randf_range(0.7, 1.3), rng.randf() * TAU, rng, way))
	return out.filter(func(one: Array) -> bool: return one[0] != null)


## The trees of a world for its far hills, see vista.gd.
static func far(kind: String, leaf: Color, leaf_two: Color) -> Array:
	var spec: Dictionary = KINDS[kind]
	var out := []
	for i in (spec.trees as Array).size():
		var one: Array = spec.trees[i]
		var colors := _colors(spec, i, leaf, leaf_two)
		colors.leaf = (colors.leaf as Color).darkened(0.3) # a wood is darker than one tree in the sun
		colors.leaf_two = (colors.leaf_two as Color).darkened(0.35)
		out.append([one[0] + "_%d" % (i + 1), colors, float(one[2]) * 1.25])
	return out


static func _colors(spec: Dictionary, species: int, leaf: Color, leaf_two: Color) -> Dictionary:
	var colors := {"leaf": spec.get("leaf", leaf.darkened(0.35)), "leaf_two": spec.get("leaf_two", leaf_two), "bark": spec.get("bark", Color(0.85, 0.8, 0.76))}
	if species % 3 == 1: # the second kind is a shade apart
		colors.leaf = (colors.leaf as Color).lerp(colors.leaf_two, 0.45)
	if spec.has("glow"):
		colors["set"] = {"lit": spec.glow}
	return colors


static func _one(what: Array, colors: Dictionary, foot: Vector3, size: float, turn: float, rng: RandomNumberGenerator, away := Vector2.ZERO) -> Array:
	var label: String = what[0] + ("" if int(what[1]) == 0 else "_%d" % rng.randi_range(1, what[1]))
	var mesh := Trees.mesh(label, colors)
	if mesh == null:
		return [null]
	var box := mesh.get_aabb()
	var scale := float(what[2]) * size / maxf(0.2, box.end.y)
	return [mesh, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(scale, scale * rng.randf_range(0.92, 1.1), scale)), foot - Vector3(0, 0.05, 0)), away, label]
