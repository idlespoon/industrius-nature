extends RefCounted

## Glowmire, where Umbrals begin: a hollow of black roots with red light in it, and three lanterns that have gone out.

const Ground = preload("res://scenes/origins/ground.gd")
const RED := Color(1.0, 0.15, 0.2)
const LAMPS := [Vector2(-54, 72), Vector2(-42, 86), Vector2(-26, 80)]
const POST := Vector2(-40, 74)


static func deck(place: Node3D) -> Material:
	return place.weathered(Color(0.12, 0.09, 0.13), Color(0.2, 0.07, 0.1), 0.0, 0.85, 0.3)


static func build(g: RefCounted) -> void:
	_roots(g)
	_lanterns(g)


## Roots as thick as a person rise round the yard and lean in over it, with something red running through them.
static func _roots(g: RefCounted) -> void:
	var place: Node3D = g.place
	var bark: Material = place.weathered(Color(0.13, 0.085, 0.12), Color(0.07, 0.055, 0.08), 0.0, 0.95, 0.35)
	var vein: Material = place.paint(RED, 3.2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	for i in 13:
		var angle := deg_to_rad(-135.0 + i * 22.5)
		var way := Vector2(sin(angle), cos(angle))
		var side := Vector2(way.y, -way.x)
		var tall := rng.randf_range(4.2, 6.4) * (0.75 + 0.35 * maxf(0.0, way.y))
		var twist := rng.randf_range(-1.6, 1.6)
		var last: Vector3 = g.spot(way.x * 11.6, way.y * 11.6, -1.2)
		var steps := 7
		for k in range(1, steps + 1):
			var t := float(k) / steps
			var from_middle := 11.6 + sin(t * PI) * 0.9 - t * t * 5.4
			var out := way * from_middle + side * twist * t * t
			var next: Vector3 = g.spot(out.x, out.y, -1.2 + (tall + 1.2) * sin(t * PI * 0.56))
			place.bar(last, next, lerpf(0.85, 0.12, t), bark, k < 4)
			if i % 2 == 0 and k < 6:
				var inward := Vector3(-(last.x - g.spot(0, 0).x), 0, -(last.z - g.spot(0, 0).z)).normalized() * lerpf(0.42, 0.12, t)
				place.bar(last + inward, next + inward, 0.05, vein)
			last = next
		if i % 3 == 0:
			place.ball(last, 0.12, vein)
	# A heart-shaped knot at the back, which beats.
	var heart: Vector3 = g.spot(0, 10.0, 2.1)
	for k in 7:
		var bend := TAU * k / 7.0
		place.bar(g.spot(cos(bend) * 2.4, 11.2, 2.1 + sin(bend) * 2.2), g.spot(cos(bend + 0.9) * 0.9, 10.2, 2.1 + sin(bend + 0.9) * 0.9), 0.34, bark, true)
	place.job(func(data: Dictionary) -> void:
		var knot := MeshInstance3D.new()
		knot.mesh = SphereMesh.new()
		knot.material_override = vein
		knot.position = heart
		data.node.add_child(knot)
		var beat := knot.create_tween().set_loops()
		for step in [[1.75, 0.12], [1.4, 0.2], [1.65, 0.12], [1.35, 0.9]]:
			beat.tween_property(knot, "scale", Vector3.ONE * step[0], step[1]).set_trans(Tween.TRANS_SINE))
	place.light(heart + Vector3(0, 0.4, 0) + (g.spot(0, 7.8) - g.spot(0, 10.0)), RED, 3.2, 12.0)
	place.light(g.spot(0, -5.0, 3.0), Color(1.0, 0.5, 0.35), 1.2, 8.0)
	place.sign_text("STAY HUNGRY", g.spot(-6.6, 6.6, 1.5), g.facing(46), 0.5, Color(1.0, 0.35, 0.35))
	place.motes(g.spot(0, 0, 1.6), Vector3(18, 3, 18), 60, Color(1.0, 0.25, 0.25, 0.8), 0.05, 0.12, 0.25, 3.0, 6.0)
	g.prop("Prop_Crate_Tarp", 8.0, -3.4, 100.0)
	g.prop("Prop_Mug", 8.0, -3.4, 10.0, 1.2, Color.WHITE, 1.62)


static func _lanterns(g: RefCounted) -> void:
	var place: Node3D = g.place
	place.zone("Lanterns", Vector3(POST.x, 0, POST.y + 4), 190.0)
	place.clear(POST.x, POST.y, 12.0)
	place.clear_way([Vector2(-38, 60), Vector2(POST.x, POST.y)], 6.0)
	place.track([Vector2(-41, 56), Vector2(-46, 64), Vector2(POST.x, POST.y - 2)], 3.4, Color(0.2, 0.14, 0.24, 0.8))
	var iron: Material = place.paint(Color(0.1, 0.09, 0.12), 0.0, 0.5, 0.5)
	var wood: Material = place.weathered(Color(0.42, 0.27, 0.18), Color(0.3, 0.2, 0.16), 0.0, 0.9, 0.4)
	for i in LAMPS.size():
		var spot: Vector2 = LAMPS[i]
		place.clear(spot.x, spot.y, 7.0)
		var foot: Vector3 = place.on(spot.x, spot.y)
		place.tube(foot - Vector3(0, 0.4, 0), 0.6, 0.8, wood, 0.8, true, 10)
		place.tube(foot, 0.14, 3.6, wood, 0.8, true, 8)
		var head := foot + Vector3(0, 4.05, 0)
		for k in 6:
			var way := Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0)) * 0.46
			place.bar(head + way - Vector3(0, 0.6, 0), head + way * 0.9 + Vector3(0, 0.6, 0), 0.05, iron)
		place.tube(head - Vector3(0, 0.68, 0), 0.52, 0.1, iron, 1.0, false, 12)
		place.tube(head + Vector3(0, 0.58, 0), 0.6, 0.34, iron, 0.2, false, 12)
		g.lantern(head, "umb_first", 4, i, LAMPS.size())
	var foot: Vector3 = place.on(POST.x, POST.y)
	place.block(foot + Vector3(0, 1.2, 0), Vector3(1.7, 1.1, 0.12), wood, 170.0)
	for side in [-0.7, 0.7]:
		place.block(foot + Basis(Vector3.UP, deg_to_rad(170.0)) * Vector3(side, 0.6, 0), Vector3(0.12, 1.8, 0.12), wood, 170.0)
	place.anchor("umb_post", place.on(POST.x + 0.2, POST.y - 1.1), 0.0)
