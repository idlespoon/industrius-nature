extends SceneTree

## Draws the leaf pictures in scenes/look/tex: a spray of small broad leaves, a spray of needles and a weathered frond.
## Brightness only; the shader gives the colour. godot --headless --path . -s tools/make_leaves.gd

const SIDE := 1024
var bright := PackedFloat32Array()
var solid := PackedFloat32Array()
var rng := RandomNumberGenerator.new()


func _init() -> void:
	for kind in ["broad", "needles", "round"]:
		bright.resize(SIDE * SIDE)
		solid.resize(SIDE * SIDE)
		bright.fill(0.6)
		solid.fill(0.0)
		rng.seed = hash(kind)
		call("_" + kind)
		var image := Image.create(SIDE, SIDE, false, Image.FORMAT_LA8)
		for y in SIDE:
			for x in SIDE:
				var i := y * SIDE + x
				image.set_pixel(x, y, Color(bright[i], bright[i], bright[i], solid[i]))
		image.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		_bleed(image)
		image.save_png("res://scenes/look/tex/%s.png" % kind)
	quit()


## Colour runs on under the clear parts, so that small copies of the picture have no dark rims.
func _bleed(image: Image) -> void:
	var tiny := image.duplicate() as Image
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a < 0.5:
				image.set_pixel(x, y, Color(0.62, 0.62, 0.62, c.a))


func _line(a: Vector2, b: Vector2, wide: float, tone: float) -> void:
	var low := (a.min(b) - Vector2.ONE * (wide + 2)).max(Vector2.ZERO)
	var high := (a.max(b) + Vector2.ONE * (wide + 2)).min(Vector2.ONE * (SIDE - 1))
	var way := b - a
	var long := way.length_squared()
	for y in range(int(low.y), int(high.y) + 1):
		for x in range(int(low.x), int(high.x) + 1):
			var p := Vector2(x, y)
			var t := clampf((p - a).dot(way) / long, 0.0, 1.0)
			var d := p.distance_to(a + way * t) - wide * (1.0 - t * 0.7)
			if d < 0.5:
				bright[y * SIDE + x] = tone * (0.85 + 0.15 * t)
				solid[y * SIDE + x] = 1.0


func _leaf(at: Vector2, turn: float, long: float, wide: float, tone: float) -> void:
	var axis := Vector2.from_angle(turn)
	var side := axis.orthogonal()
	var reach := long + 2
	for y in range(maxi(0, int(at.y - reach)), mini(SIDE, int(at.y + reach))):
		for x in range(maxi(0, int(at.x - reach)), mini(SIDE, int(at.x + reach))):
			var p := Vector2(x, y) - at
			var t := p.dot(axis) / long
			if t < 0.0 or t > 1.0:
				continue
			var half := wide * pow(sin(PI * pow(t, 0.72)), 0.85) * (1.0 - 0.12 * t)
			var s := p.dot(side)
			if absf(s) > half:
				continue
			var rib := exp(-absf(s) * 0.55) * 0.14
			var veins := 0.05 * sin((t * 9.0 - absf(s) / wide * 1.6) * TAU)
			bright[y * SIDE + x] = clampf(tone * ((1.06 if s > 0.0 else 0.9) - 0.12 * absf(s) / maxf(half, 1.0) + veins * 0.6) + rib, 0.0, 1.0)
			solid[y * SIDE + x] = 1.0


func _broad() -> void:
	var middle := Vector2.ONE * SIDE * 0.5
	for i in 9:
		var way := TAU * i / 9.0 + rng.randf_range(-0.3, 0.3)
		_line(middle, middle + Vector2.from_angle(way) * rng.randf_range(260, 380), 5.0, 0.35)
	for i in 260:
		var depth := i / 260.0
		var way := rng.randf() * TAU
		var out := sqrt(rng.randf()) * 400.0
		var at := middle + Vector2.from_angle(way) * out
		_leaf(at, way + rng.randf_range(-1.1, 1.1), rng.randf_range(70, 118) * (1.0 - 0.25 * out / 400.0), rng.randf_range(17, 27), lerpf(0.42, 0.92, depth) * rng.randf_range(0.88, 1.08))


func _round() -> void:
	var middle := Vector2.ONE * SIDE * 0.5
	for i in 150:
		var depth := i / 150.0
		var way := rng.randf() * TAU
		var at := middle + Vector2.from_angle(way) * sqrt(rng.randf()) * 380.0
		_leaf(at, way + rng.randf_range(-1.4, 1.4), rng.randf_range(80, 120), rng.randf_range(36, 52), lerpf(0.45, 0.92, depth) * rng.randf_range(0.88, 1.08))


## A bough of fir seen from above: stem from the bottom to the top, twigs to both sides, needles on every twig.
func _needles() -> void:
	var foot := Vector2(SIDE * 0.5, SIDE - 8.0)
	var tip := Vector2(SIDE * 0.5, 30.0)
	var twigs := []
	for i in 17:
		var t := 0.05 + i / 17.0 * 0.92
		for side: float in [-1.0, 1.0]:
			var long := (pow(1.0 - t, 0.75) * smoothstep(-0.12, 0.22, t) * 0.46 + 0.05) * SIDE * rng.randf_range(0.8, 1.0)
			var from := foot.lerp(tip, t)
			var to := from + Vector2(side, -rng.randf_range(0.5, 0.85)).normalized() * long
			twigs.append([from, to.clamp(Vector2.ONE * 14, Vector2.ONE * (SIDE - 14))])
	twigs.append([foot, tip])
	twigs.shuffle()
	for twig: Array in twigs:
		_line(twig[0], twig[1], 4.5, 0.32)
		var way: Vector2 = twig[1] - twig[0]
		var count := int(way.length() / 5.5)
		for k in count:
			var at: Vector2 = twig[0] + way * (k + rng.randf()) / count
			var side := 1.0 if k % 2 else -1.0
			var lean := way.angle() + side * rng.randf_range(0.5, 1.0)
			_line(at, at + Vector2.from_angle(lean) * rng.randf_range(30, 50) * (1.0 - 0.4 * k / count), 3.4, rng.randf_range(0.5, 0.95))
