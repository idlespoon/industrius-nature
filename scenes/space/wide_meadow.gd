extends RefCounted

## Grass and stones for a world too wide to have its whole ground in one picture. The meadow of scenes/look gets the
## ground of a window round the eye, and a new window from a worker thread before the eye comes near its edge.

const STEP := 4.0 ## As the ground mesh, so that every blade stands on it.
const HALF := 48 ## Steps from the middle of the window to its edge: 192 m.
const MOVE := 64.0 ## Metres the eye may leave the middle before the next window is made.

var site: Node3D
var stale := false ## A house came or went.
var _meadow: Node3D
var _middle := Vector2.INF
var _asked := false


func follow(eye: Vector3) -> void:
	var here := Vector2(eye.x, eye.z)
	if _asked or (not stale and here.distance_to(_middle) < MOVE):
		return
	# Nobody sees blades of grass from high up.
	if eye.y - site.ground_at(eye.x, eye.z) > 160.0:
		return
	_asked = true
	stale = false
	_middle = here
	var first := Vector2i((here / STEP).round()) - Vector2i(HALF, HALF)
	var bare := _bare(here)
	var up := site.position.y # threads may not ask for it
	site._send(func() -> void: site._hand_in(["meadow", _window(first, bare, up), Vector2(first) * STEP]))


## Round spots without grass near a point: [middle, radius]. Houses, pads and what the places keep free.
func _bare(here: Vector2) -> Array:
	var out := []
	var reach := HALF * STEP * 1.5
	for spot: Vector3 in site._clear:
		out.append([Vector2(spot.x, spot.y), spot.z])
	for pad in load("res://game/galaxy.gd").pads(site.site_id):
		var at: Vector3 = site.pad_spot(pad)
		out.append([Vector2(at.x, at.z), 15.5])
	for place: Dictionary in site._plan.places:
		out.append([place.at, float(place.flat) * 0.6])
	var homes: Object = Fleet.get("structures")
	if homes != null:
		for data: Dictionary in homes.structures.values():
			if str(data.site) == site.site_id:
				var at: Vector3 = homes.at(data) - site.global_position
				out.append([Vector2(at.x, at.z), homes.Catalog.half(str(data.type)).length() + 1.0])
	return out.filter(func(one: Array) -> bool: return here.distance_to(one[0]) < reach + float(one[1]))


## May run on any thread. Red: height, green: how much grows, blue: whether loose stones may lie.
func _window(first: Vector2i, bare: Array, up: float) -> Image:
	var row := HALF * 2 + 1
	var data := PackedFloat32Array()
	data.resize(row * row * 3)
	for z in row:
		for x in row:
			var at := Vector2(first.x + x, first.y + z) * STEP
			var grows := smoothstep(2.4, 7.0, site.track_distance(at.x, at.y))
			var stones := 1.0 if grows > 0.5 else 0.0
			for spot: Array in bare:
				var out := at.distance_to(spot[0]) - float(spot[1])
				grows = minf(grows, smoothstep(-1.0, 5.0, out))
				if out < 0.0:
					stones = 0.0
			var i := (z * row + x) * 3
			data[i] = site.ground_at(at.x, at.y) + up
			data[i + 1] = grows
			data[i + 2] = stones
	return Image.create_from_data(row, row, false, Image.FORMAT_RGBF, data.to_byte_array())


func take(image: Image, from: Vector2) -> void:
	_asked = false
	from += Vector2(site.global_position.x, site.global_position.z)
	if _meadow == null:
		_meadow = load("res://scenes/look/ground.gd").cover(str(site.spec.biome), site.biome, image, from, STEP)
		site.add_child(_meadow)
		return
	_meadow._image = image
	_meadow._from = from
	_meadow._land = ImageTexture.create_from_image(image)
	for layer: Dictionary in _meadow._layers:
		var material: ShaderMaterial = layer.nodes[0].material_override
		material.set_shader_parameter("land_tex", _meadow._land)
		material.set_shader_parameter("land_from", from)
		layer.at = Vector2i(1 << 20, 0) # look at every square again
