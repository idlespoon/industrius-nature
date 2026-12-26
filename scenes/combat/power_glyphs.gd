extends RefCounted

## Simple line symbols for the class powers, drawn in code so they match the HUD.


static func paint(on: CanvasItem, id: String, c: Vector2, r: float, color: Color) -> void:
	match id:
		"second_wind", "nano_cloud":
			_bar(on, c, r * 0.9, 0.0, color, 6.0)
			_bar(on, c, r * 0.9, PI * 0.5, color, 6.0)
			if id == "nano_cloud":
				on.draw_arc(c, r * 1.15, 0, TAU, 32, color, 2.0, true)
		"frag_toss", "cluster_barrage":
			for i in (1 if id == "frag_toss" else 3):
				var at := c + (Vector2.ZERO if id == "frag_toss" else Vector2.from_angle(i * TAU / 3.0 - PI * 0.5) * r * 0.6)
				var size := r * (0.62 if id == "frag_toss" else 0.4)
				on.draw_circle(at, size, color)
				on.draw_line(at + Vector2(0, -size), at + Vector2(size * 0.7, -size * 1.6), color, 3.0, true)
		"adrenaline", "overcharge", "storm", "shock_field":
			_bolt(on, c, r, color)
			if id == "shock_field":
				on.draw_arc(c, r * 1.2, 0, TAU, 32, color, 2.0, true)
			if id == "adrenaline":
				_chevrons(on, c + Vector2(-r * 0.9, 0), r * 0.4, 0.0, 1, color)
		"stim_field", "overdrive", "charge", "phase_dash":
			_chevrons(on, c, r * 0.8, 0.0, 3 if id != "charge" else 2, color)
			if id == "stim_field":
				on.draw_arc(c, r * 1.2, 0, TAU, 32, color, 2.0, true)
		"jet_leap", "rocket_jump", "resonant_leap":
			_chevrons(on, c, r * 0.8, -PI * 0.5, 2, color)
			on.draw_line(c + Vector2(-r * 0.8, r), c + Vector2(r * 0.8, r), color, 3.0, true)
		"bulwark", "shield_dome":
			if id == "bulwark":
				var pts := PackedVector2Array([Vector2(-0.85, -0.8), Vector2(0, -1.05), Vector2(0.85, -0.8), Vector2(0.7, 0.35), Vector2(0, 1.05), Vector2(-0.7, 0.35)])
				for i in pts.size():
					pts[i] = c + pts[i] * r
				on.draw_colored_polygon(pts, color)
			else:
				on.draw_arc(c + Vector2(0, r * 0.6), r * 1.15, PI, TAU, 32, color, 4.0, true)
				on.draw_line(c + Vector2(-r * 1.2, r * 0.6), c + Vector2(r * 1.2, r * 0.6), color, 3.0, true)
				on.draw_circle(c + Vector2(0, r * 0.25), r * 0.28, color)
		"ground_slam":
			on.draw_line(c + Vector2(0, -r), c + Vector2(0, r * 0.2), color, 6.0, true)
			for w: float in [0.6, 1.1]:
				on.draw_arc(c + Vector2(0, r * 0.4), r * w, 0.35, PI - 0.35, 20, color, 3.0, true)
		"missile_swarm":
			for x: float in [-0.7, 0.0, 0.7]:
				on.draw_line(c + Vector2(x * r, r * 0.8), c + Vector2(x * r, -r * 0.5 - absf(x) * -r * 0.3), color, 4.0, true)
				_chevrons(on, c + Vector2(x * r, -r * 0.5 + absf(x) * r * 0.3), r * 0.35, -PI * 0.5, 1, color)
		"cloak":
			on.draw_arc(c, r * 0.75, 0, TAU, 32, Color(color, 0.5), 3.0, true)
			_bar(on, c, r * 1.1, PI * 0.75, color, 4.0)
		"deadeye", "pulse_scan":
			on.draw_arc(c, r * 0.8, 0, TAU, 32, color, 3.0, true)
			if id == "deadeye":
				for i in 4:
					var way := Vector2.from_angle(i * PI * 0.5)
					on.draw_line(c + way * r * 0.45, c + way * r * 1.2, color, 3.0, true)
			else:
				on.draw_arc(c, r * 0.42, 0, TAU, 24, color, 2.0, true)
				on.draw_line(c, c + Vector2.from_angle(-0.8) * r * 0.8, color, 3.0, true)
			on.draw_circle(c, r * 0.14, color)
		"toxin_burst":
			on.draw_circle(c + Vector2(0, r * 0.25), r * 0.6, color)
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.5, 0), c + Vector2(0, -r * 1.1), c + Vector2(r * 0.5, 0)]), color)
		"sentry":
			on.draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.6), Vector2(r * 1.0, r * 0.7)), color)
			on.draw_line(c + Vector2(r * 0.3, -r * 0.25), c + Vector2(r * 1.2, -r * 0.25), color, 4.0, true)
			for x: float in [-0.8, 0.0, 0.8]:
				on.draw_line(c + Vector2(0, 0), c + Vector2(x * r, r), color, 3.0, true)
		"blade_throw":
			_bar(on, c, r * 0.95, -PI * 0.25, color, 5.0)
			on.draw_arc(c, r * 1.15, -0.2, PI * 0.6, 20, color, 2.0, true)
			on.draw_arc(c, r * 1.15, PI - 0.2, PI * 1.6, 20, color, 2.0, true)
		"resonant_push", "resonant_pull":
			var flip := 1.0 if id == "resonant_push" else -1.0
			for i in 3:
				on.draw_arc(c + Vector2(-r * 0.9 * flip, 0), r * (0.5 + i * 0.55), -0.7 + (0.0 if flip > 0 else PI), 0.7 + (0.0 if flip > 0 else PI), 16, color, 3.0, true)
			if flip < 0.0:
				_chevrons(on, c + Vector2(-r * 0.2, 0), r * 0.4, PI, 1, color)
		"crushing_grip":
			for i in 4:
				var way := Vector2.from_angle(PI * 0.25 + i * PI * 0.5)
				_chevrons(on, c + way * r * 0.75, r * 0.4, way.angle() + PI, 1, color)
			on.draw_circle(c, r * 0.25, color)
		"salvage_storm":
			for i in 5:
				var way := Vector2.from_angle(-PI * 0.5 + (i - 2) * 0.5)
				on.draw_line(c + Vector2(0, r * 0.9) + way * r * 0.5, c + Vector2(0, r * 0.9) + way * r * 1.5, color, 3.0, true)
				_chevrons(on, c + Vector2(0, r * 0.9) + way * r * 1.6, r * 0.3, way.angle(), 1, color)
		"juggernaut":
			_chevrons(on, c + Vector2(0, -r * 0.15), r * 0.95, -PI * 0.5, 3, color)
			on.draw_arc(c, r * 1.25, 0.4, PI - 0.4, 24, color, 4.0, true)
		"orbital_strike":
			on.draw_arc(c + Vector2(0, r * 0.75), r * 0.8, 0, TAU, 28, color, 2.5, true)
			for x: float in [-0.4, 0.0, 0.4]:
				on.draw_line(c + Vector2(x * r, -r * 1.2), c + Vector2(x * r, r * (0.75 - absf(x) * 0.4)), color, 3.5, true)
		"phantom_volley":
			for i in 8:
				var way := Vector2.from_angle(i * TAU / 8.0)
				on.draw_line(c + way * r * 0.4, c + way * r * (1.2 if i % 2 == 0 else 0.85), color, 3.0, true)
		"strafing_run":
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r, r * 0.1), c + Vector2(0, -r * 0.25), c + Vector2(-r, r * 0.1)]), color)
			for x: float in [-0.5, 0.0, 0.5]:
				on.draw_line(c + Vector2(x * r, r * 0.35), c + Vector2(x * r, r * 1.05), color, 3.0, true)
		"genesis_field":
			_bar(on, c, r * 0.55, 0.0, color, 5.0)
			_bar(on, c, r * 0.55, PI * 0.5, color, 5.0)
			for i in 4:
				on.draw_arc(c, r * 1.1, i * PI * 0.5 + 0.25, (i + 1) * PI * 0.5 - 0.25, 10, color, 3.5, true)
		"fortress":
			on.draw_arc(c + Vector2(0, r * 0.4), r * 1.15, PI, TAU, 32, color, 3.5, true)
			for x: float in [-0.75, 0.0, 0.75]:
				on.draw_rect(Rect2(c + Vector2(x * r - r * 0.2, r * 0.1), Vector2(r * 0.4, r * 0.8)), color)
		"star_core":
			var star := PackedVector2Array()
			for i in 16:
				star.append(c + Vector2.from_angle(i * TAU / 16.0) * r * (1.2 if i % 2 == 0 else 0.55))
			on.draw_colored_polygon(star, color)
		"radiant_cyclone", "singularity":
			for i in 3:
				for k in 8:
					var a := i * TAU / 3.0 + k * 0.26
					var far := r * (0.3 + k * 0.12)
					on.draw_line(c + Vector2.from_angle(a) * far, c + Vector2.from_angle(a + 0.26) * (far + r * 0.12), color, 3.5, true)
			if id == "singularity":
				on.draw_arc(c, r * 1.3, 0, TAU, 32, color, 2.0, true)
				on.draw_circle(c, r * 0.25, color)
		_:
			on.draw_circle(c, r * 0.6, color)


static func _bar(on: CanvasItem, c: Vector2, r: float, angle: float, color: Color, width: float) -> void:
	var way := Vector2.from_angle(angle)
	on.draw_line(c - way * r, c + way * r, color, width, true)


static func _bolt(on: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([Vector2(0.25, -1.1), Vector2(-0.6, 0.15), Vector2(-0.05, 0.15), Vector2(-0.25, 1.1), Vector2(0.6, -0.2), Vector2(0.05, -0.2)])
	for i in pts.size():
		pts[i] = c + pts[i] * r
	on.draw_colored_polygon(pts, color)


static func _chevrons(on: CanvasItem, c: Vector2, r: float, angle: float, count: int, color: Color) -> void:
	var way := Vector2.from_angle(angle)
	var side := Vector2(-way.y, way.x)
	for i in count:
		var tip := c + way * r * (0.55 + (i - (count - 1) * 0.5) * 0.75)
		on.draw_polyline(PackedVector2Array([tip - way * r * 0.6 + side * r * 0.75, tip, tip - way * r * 0.6 - side * r * 0.75]), color, 3.5, true)
