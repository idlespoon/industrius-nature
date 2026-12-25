extends RefCounted

## A cave made of domes joined by tunnels: a floor and a roof that meet at the walls. The same numbers
## give the same cave on the server and on every client. All positions are relative to origin.

var origin := Vector3.ZERO
var domes: Array = [] # [Vector2 middle, radius, height]
var tunnels: Array = [] # [Vector2 from, Vector2 to, radius, height]
var pools: Array = [] # [Vector2 middle, radius, depth]: hollows in the floor
var rough := 0.9
var low := Vector2.ZERO
var high := Vector2.ZERO
var _noise := FastNoiseLite.new()


func _init(at: Vector3, seed_value: int) -> void:
	origin = at
	_noise.seed = seed_value
	_noise.frequency = 0.09
	_noise.fractal_octaves = 3


## [metres inside the walls, height of the roof above the floor]
func _open(p: Vector2) -> Vector2:
	var wobble := _noise.get_noise_2d(p.x * 1.6, p.y * 1.6) * 1.6
	var inside := -INF
	var tall := 0.0
	for dome in domes:
		var s: float = dome[1] - p.distance_to(dome[0]) + wobble
		inside = maxf(inside, s)
		tall = maxf(tall, float(dome[2]) * sqrt(clampf(s / (float(dome[1]) * 0.75), 0.0, 1.0)))
	for way in tunnels:
		var near := Geometry2D.get_closest_point_to_segment(p, way[0], way[1])
		var s: float = way[2] - p.distance_to(near) + wobble * 0.5
		inside = maxf(inside, s)
		tall = maxf(tall, float(way[3]) * sqrt(clampf(s / (float(way[2]) * 0.6), 0.0, 1.0)))
	return Vector2(inside, tall)


func _floor(p: Vector2, inside: float) -> float:
	var h := _noise.get_noise_2d(p.x * 0.8 + 40.0, p.y * 0.8) * rough
	h += (1.0 - smoothstep(0.0, 1.8, inside)) * 1.3
	for pool in pools:
		h -= smoothstep(float(pool[1]), float(pool[1]) * 0.45, p.distance_to(pool[0])) * float(pool[2])
	return h


## A point on the floor, as the mesh has it, relative to the parent of the cave.
func on(x: float, z: float, up := 0.0) -> Vector3:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	var h := []
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p := Vector2(ix, iz) + corner
		h.append(_floor(p, _open(p).x))
	var y: float = h[0] + (h[1] - h[0]) * fx + (h[2] - h[0]) * fz if fx + fz <= 1.0 else h[3] + (h[2] - h[3]) * (1.0 - fx) + (h[1] - h[3]) * (1.0 - fz)
	return origin + Vector3(x, y + up, z)


func roof(x: float, z: float) -> float:
	var open := _open(Vector2(x, z))
	return origin.y + _floor(Vector2(x, z), open.x) + open.y


func build() -> ArrayMesh:
	low = Vector2(INF, INF)
	high = -low
	for dome in domes:
		low = low.min(dome[0] - Vector2.ONE * (dome[1] + 3.0))
		high = high.max(dome[0] + Vector2.ONE * (dome[1] + 3.0))
	for way in tunnels:
		for end in [way[0], way[1]]:
			low = low.min(end - Vector2.ONE * (way[2] + 3.0))
			high = high.max(end + Vector2.ONE * (way[2] + 3.0))
	low = low.floor()
	high = high.ceil()
	var nx := int(high.x - low.x) + 1
	var nz := int(high.y - low.y) + 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := PackedFloat32Array()
	tall.resize(nx * nz)
	for z in nz:
		for x in nx:
			var p := low + Vector2(x, z)
			var open := _open(p)
			var base := _floor(p, open.x)
			tall[z * nx + x] = open.y
			var bumps := _noise.get_noise_2d(p.x * 2.3 - 70.0, p.y * 2.3) * minf(open.y * 0.35, 1.5)
			tool.set_smooth_group(0)
			tool.add_vertex(origin + Vector3(p.x, base, p.y))
			tool.set_smooth_group(0)
			tool.add_vertex(origin + Vector3(p.x, base + open.y + bumps, p.y))
	for z in nz - 1:
		for x in nx - 1:
			var a := z * nx + x
			if maxf(maxf(tall[a], tall[a + 1]), maxf(tall[a + nx], tall[a + nx + 1])) <= 0.0:
				continue
			for i in [a, a + 1, a + nx, a + 1, a + nx + 1, a + nx]:
				tool.add_index(i * 2)
			for i in [a, a + nx, a + 1, a + 1, a + nx, a + nx + 1]:
				tool.add_index(i * 2 + 1)
	tool.generate_normals()
	return tool.commit()
