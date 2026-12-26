extends "res://scenes/space/planet_site.gd"

## A world kilometres across. Its ground is never there as a whole. Pieces of it are made from the seed on worker
## threads: squares to look at, from 128 m wide around the player to 2 km wide at the horizon, and tiles to stand
## on, 128 m wide, around every player and vehicle and at every place that needs ground when nobody is there.
## Rocks and plants belong to their tile and come and go with it.
##
## If something finds no tile under it, the tile is made at once: see ready_ground().

const Spots = preload("res://game/wide_worlds.gd")
const TILE := 128.0
const FINE := 4.0 ## Between two points of a tile. The same as on every other world.
const POINTS := 32 ## Steps along the side of every square, whatever its width.
const LEVELS := 5 ## Squares of 128, 256, 512, 1024 and 2048 m.
const KEEP := 150.0 ## Ground to stand on reaches this far around everybody.
const DROP := 230.0
const LOOK_AHEAD := 2.0 ## Seconds of travel that must be ready.
const LOOSE_REACH := 300.0 ## Rocks and plants are drawn this far.
const SEEN_FROM := 5000.0
const STAY_MSEC := 180000 ## So long the drawn ground stays after the last look at it.
const AT_ONCE := 4 ## Pieces on worker threads at the same time.

var _plan := {} ## What this world has and where, from game/wide_worlds.gd.
var _broad: FastNoiseLite
var _tracks := {} # Vector2i square of 128 m -> [from, to, from, to...] of the tracks in reach
var _tiles := {} # Vector2i -> {"body", "loose": {id: node}, "drawn": bool}
var _wanted := {} # Vector2i -> true: on a worker thread
var _fixed := {} # Vector2i -> true: stays for good
var _pieces := {} # Vector3i(level, x, z) -> MeshInstance3D
var _baking := {} # Vector3i -> true
var _need := {} # Vector3i -> true: the squares that belong in the picture now
var _coat: ShaderMaterial
var _walls: StaticBody3D
var _cleared := {} # id of a rock or tree -> true
var _loose := {} # Vector2i -> its rocks and plants
var _done: Array = [] # results from worker threads
var _lock := Mutex.new()
var _tasks: Array[int] = []
var _tick := 0
var _drawn := DisplayServer.get_name() != "headless"
var _meadow: RefCounted
var _flora_script: Script
var _rough: Array[Vector3i] = []
var _seen_msec := 0
var _undressed: Array = [] # rocks and plants whose models are still to be made
## How long a missing tile held up the game, in milliseconds. For tests.
var waits: Array[float] = []
## The most time one step took here, in milliseconds. For tests.
var busiest := 0.0
## Where the picture is made for, instead of the camera. For tests.
var look_from := Vector3.INF


func setup(id: String) -> void:
	_plan = Spots.WORLDS[id]
	_broad = Spots.hills(id)
	super(id)
	_chart_tracks()


## There is no grid of the whole world.
func _measure() -> void:
	pass


func rim() -> float:
	return size * 0.465


# --- the lie of the land -----------------------------------------------------------------------

func _chart_tracks() -> void:
	for road: Array in _plan.tracks:
		for i in road.size() - 1:
			var a: Vector2 = road[i]
			var b: Vector2 = road[i + 1]
			var box := Rect2(a, Vector2.ZERO).expand(b).grow(30.0)
			for x in range(floori(box.position.x / TILE), floori(box.end.x / TILE) + 1):
				for z in range(floori(box.position.y / TILE), floori(box.end.y / TILE) + 1):
					if not _tracks.has(Vector2i(x, z)):
						_tracks[Vector2i(x, z)] = PackedVector2Array()
					_tracks[Vector2i(x, z)].append(a)
					_tracks[Vector2i(x, z)].append(b)


## Metres to the middle of the nearest track, or 1000 if none is near.
func track_distance(x: float, z: float) -> float:
	var near: PackedVector2Array = _tracks.get(Vector2i(floori(x / TILE), floori(z / TILE)), PackedVector2Array())
	var best := 1000.0
	var at := Vector2(x, z)
	for i in range(0, near.size(), 2):
		best = minf(best, Geometry2D.get_closest_point_to_segment(at, near[i], near[i + 1]).distance_to(at))
	return best


## Only the long hills, which tracks and places follow.
func _swell(x: float, z: float) -> float:
	return Spots.swell(site_id, _broad, x, z)


func ground_at(x: float, z: float) -> float:
	var out := sqrt(x * x + z * z)
	var h := _swell(x, z)
	var rough := smoothstep(FLAT_RADIUS, FLAT_RADIUS + 38.0, out)
	rough *= smoothstep(5.0, 28.0, track_distance(x, z))
	if rough > 0.0:
		var relief := float(biome.relief)
		var detail := _noise.get_noise_2d(x, z) * relief
		detail += maxf(0.0, _ridge.get_noise_2d(x * 0.3, z * 0.3) - 0.25) * relief * 2.2
		# Salt pans lie flat in the hollows.
		var pan := smoothstep(0.14, 0.24, _broad.get_noise_2d(x * 2.3 + 5000.0, z * 2.3))
		h += detail * rough * (1.0 - 0.94 * pan)
	for place: Dictionary in _plan.places:
		var d := Vector2(x - place.at.x, z - place.at.y).length()
		if d < float(place.flat) + 45.0:
			h = lerpf(_swell(place.at.x, place.at.y), h, smoothstep(float(place.flat), float(place.flat) + 45.0, d))
	return h + smoothstep(rim() - 190.0, rim() + 30.0, out) * (120.0 + _ridge.get_noise_2d(x * 0.5, z * 0.5) * 50.0)


## Height of the ground at a point relative to the site, as the tile there has it. It needs no tile.
func height(x: float, z: float) -> float:
	var ix := floorf(x / FINE)
	var iz := floorf(z / FINE)
	var fx := x / FINE - ix
	var fz := z / FINE - iz
	var b := ground_at((ix + 1.0) * FINE, iz * FINE)
	var c := ground_at(ix * FINE, (iz + 1.0) * FINE)
	if fx + fz <= 1.0:
		var a := ground_at(ix * FINE, iz * FINE)
		return a + (b - a) * fx + (c - a) * fz
	var d := ground_at((ix + 1.0) * FINE, (iz + 1.0) * FINE)
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


# --- a piece of ground, made on any thread -----------------------------------------------------

## Heights of a square and one step around it.
func _grid(corner: Vector2, apart: float) -> PackedFloat32Array:
	var row := POINTS + 3
	var out := PackedFloat32Array()
	out.resize(row * row)
	for z in row:
		for x in row:
			out[z * row + x] = ground_at(corner.x + (x - 1) * apart, corner.y + (z - 1) * apart)
	return out


func _faces(grid: PackedFloat32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(POINTS * POINTS * 6)
	var row := POINTS + 3
	var n := 0
	for z in POINTS:
		for x in POINTS:
			var i := (z + 1) * row + x + 1
			var a := Vector3(x * FINE, grid[i], z * FINE)
			var b := Vector3((x + 1) * FINE, grid[i + 1], z * FINE)
			var c := Vector3(x * FINE, grid[i + row], (z + 1) * FINE)
			var d := Vector3((x + 1) * FINE, grid[i + row + 1], (z + 1) * FINE)
			out[n] = a
			out[n + 1] = b
			out[n + 2] = c
			out[n + 3] = b
			out[n + 4] = d
			out[n + 5] = c
			n += 6
	return out


## A square with a skirt that hangs down around it, so that no gap shows beside a coarser one.
func _picture(corner: Vector2, grid: PackedFloat32Array, apart: float) -> ArrayMesh:
	var row := POINTS + 3
	var side := POINTS + 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray() # red: how much of a track this is
	for z in side:
		for x in side:
			var i := (z + 1) * row + x + 1
			var dx := (grid[i + 1] - grid[i - 1]) / (2.0 * apart)
			var dz := (grid[i + row] - grid[i - row]) / (2.0 * apart)
			var along := Vector3(1.0, dx, 0.0).normalized()
			points.append(Vector3(x * apart, grid[i], z * apart))
			normals.append(Vector3(-dx, 1.0, -dz).normalized())
			colors.append(Color(1.0 - smoothstep(2.6, 6.2, track_distance(corner.x + x * apart, corner.y + z * apart) - (apart - FINE) * 0.3), 0, 0))
			tangents.append_array([along.x, along.y, 0.0, 1.0])
			uvs.append(Vector2(x, z) * apart / 32.0)
	var index := PackedInt32Array()
	for z in POINTS:
		for x in POINTS:
			var a := z * side + x
			index.append_array([a, a + 1, a + side, a + 1, a + side + 1, a + side])
	var hem: Array[int] = []
	for x in POINTS:
		hem.append(x)
	for z in POINTS:
		hem.append(z * side + POINTS)
	for x in POINTS:
		hem.append(POINTS * side + POINTS - x)
	for z in POINTS:
		hem.append((POINTS - z) * side)
	var first := points.size()
	for i in hem:
		points.append(points[i] - Vector3(0, apart * 1.5 + 1.0, 0))
		normals.append(normals[i])
		tangents.append_array([tangents[i * 4], tangents[i * 4 + 1], 0.0, 1.0])
		uvs.append(uvs[i])
		colors.append(colors[i])
	for k in hem.size():
		var next := (k + 1) % hem.size()
		index.append_array([hem[k], first + k, hem[next], hem[next], first + k, first + next])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = tangents
	data[Mesh.ARRAY_TEX_UV] = uvs
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return mesh


# --- ground to stand on --------------------------------------------------------------------------

func _ready() -> void:
	process_physics_priority = -50 # before anything can fall
	_walls = StaticBody3D.new()
	_walls.name = "Ground_edge"
	_walls.collision_layer = 1
	_walls.collision_mask = 0
	add_child(_walls)
	var sides := 48
	for side in sides:
		var wall := CollisionShape3D.new()
		wall.shape = BoxShape3D.new()
		wall.shape.size = Vector3(TAU * rim() / sides * 1.03, 900, 2)
		wall.transform = Transform3D(Basis(Vector3.UP, TAU * side / sides), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 200, rim()))
		_walls.add_child(wall)
	if _drawn:
		_coat = _ground_material()
		_coat.set_shader_parameter("tracks", 1.0)
		_coat.set_shader_parameter("track_color", _plan.track_color)
	keep_ground(Vector3.ZERO, 95.0)
	for place: Dictionary in _plan.places:
		keep_ground(Vector3(place.at.x, 0, place.at.y), float(place.flat) + 20.0)
	var places := add_places(self, site_id)
	if places != null:
		for mark in places.find_children("*", "Marker3D", true, false):
			if mark.is_in_group("keep_clear"):
				var at: Vector3 = to_local(mark.global_position)
				_clear.append(Vector3(at.x, at.z, float(mark.get_meta("radius", 10.0))))
	_lay_fixed()
	if Fleet and Fleet.get("structures"):
		Fleet.structures.changed.connect(_make_way)
	built = true
	finished.emit()


func _exit_tree() -> void:
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


## Ground that stays for good, because something stands there that nobody has to be near to.
func keep_ground(at: Vector3, radius: float) -> void:
	for key in _around(at, radius):
		_fixed[key] = true


## What stands for good is there from the start, so that vehicles, camps and terminals find their ground.
func _lay_fixed() -> void:
	var keys := _fixed.keys()
	var shapes := []
	shapes.resize(keys.size())
	var task := WorkerThreadPool.add_group_task(func(i: int) -> void:
		shapes[i] = _shape(_faces(_grid(Vector2(keys[i]) * TILE, FINE))), keys.size())
	WorkerThreadPool.wait_for_group_task_completion(task)
	for i in keys.size():
		_lay(keys[i], shapes[i])


static func _key(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.z / TILE))


## The tiles that a circle touches.
func _around(at: Vector3, radius: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var most := ceili(size * 0.5 / TILE)
	for x in range(floori((at.x - radius) / TILE), floori((at.x + radius) / TILE) + 1):
		for z in range(floori((at.z - radius) / TILE), floori((at.z + radius) / TILE) + 1):
			if x < -most or z < -most or x >= most or z >= most:
				continue
			var near := Vector2(clampf(at.x, x * TILE, (x + 1) * TILE), clampf(at.z, z * TILE, (z + 1) * TILE))
			if near.distance_to(Vector2(at.x, at.z)) <= radius:
				out.append(Vector2i(x, z))
	return out


func has_ground(at: Vector3) -> bool:
	return _tiles.has(_key(at))


## Makes the ground around a point of this site at once. Call it before anybody is moved there.
func ready_ground(at: Vector3, radius: float = 10.0) -> void:
	var began := Time.get_ticks_usec()
	var made := false
	for key in _around(at, radius):
		if not _tiles.has(key):
			_lay(key, _shape(_faces(_grid(Vector2(key) * TILE, FINE))))
			made = true
	if made:
		waits.append((Time.get_ticks_usec() - began) / 1000.0)


static func _shape(faces: PackedVector3Array) -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	return shape


func _lay(key: Vector2i, shape: Shape3D) -> void:
	if _tiles.has(key):
		return
	var body := StaticBody3D.new()
	body.name = "Ground_%d_%d" % [key.x, key.y]
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(key.x * TILE, 0, key.y * TILE)
	var holder := CollisionShape3D.new()
	holder.shape = shape
	body.add_child(holder)
	add_child(body)
	_tiles[key] = {"body": body, "loose": {}}
	for item: Dictionary in _loose_of(key):
		_put_body(key, item)


func _lift(key: Vector2i) -> void:
	for node: Node in _tiles[key].loose.values():
		node.queue_free()
	_tiles[key].body.queue_free()
	_tiles.erase(key)


## Everybody who needs ground, with where they will be soon: [place, speed]. Relative to this site.
func _walkers() -> Array:
	var out := []
	var reach := size * 0.5 + 200.0
	var everyone := Session.mode == "server" or multiplayer.is_server()
	for group: String in ["player", "vehicle"]:
		for node: Node3D in get_tree().get_nodes_in_group(group):
			var at := node.global_position - global_position
			if absf(at.x) > reach or absf(at.z) > reach or at.y > 1500.0:
				continue
			if group == "vehicle" and not node.occupied() and node.velocity.length() < 0.5 and not has_ground(at):
				continue # it rests without ground, as nothing moves it
			if not everyone and group == "player" and not node.is_multiplayer_authority() and int(str(node.name)) != multiplayer.get_unique_id() and not has_ground(at):
				continue # somebody else's business
			out.append([at, node.velocity if "velocity" in node else Vector3.ZERO])
	return out


func _physics_process(_delta: float) -> void:
	var began := Time.get_ticks_usec()
	_tend()
	busiest = maxf(busiest, (Time.get_ticks_usec() - began) / 1000.0)


func _tend() -> void:
	_collect()
	var walkers := _walkers()
	for walker: Array in walkers:
		if not _tiles.has(_key(walker[0])):
			ready_ground(walker[0], 0.5)
	_tick += 1
	if _tick % 6 != 0:
		return
	var near := {} # tile -> how soon it is needed
	for walker: Array in walkers:
		var flat := Vector3(walker[1].x, 0, walker[1].z)
		for step_ahead: float in [0.0, 0.5, 1.0]:
			var there: Vector3 = walker[0] + flat * LOOK_AHEAD * step_ahead
			for key in _around(there, KEEP):
				var middle := (Vector2(key) + Vector2(0.5, 0.5)) * TILE
				near[key] = minf(near.get(key, INF), middle.distance_to(Vector2(walker[0].x, walker[0].z)))
	for key: Vector2i in _fixed:
		if not near.has(key):
			near[key] = 4000.0
	for key: Vector2i in _tiles.keys():
		if near.has(key):
			continue
		var middle := (Vector2(key) + Vector2(0.5, 0.5)) * TILE
		if walkers.all(func(w: Array) -> bool: return middle.distance_to(Vector2(w[0].x, w[0].z)) > DROP + TILE * 0.7):
			_lift(key)
	var missing := near.keys().filter(func(key: Vector2i) -> bool: return not _tiles.has(key) and not _wanted.has(key))
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return near[a] < near[b])
	for key: Vector2i in missing:
		if _tasks.size() >= AT_ONCE:
			break
		_wanted[key] = true
		_send(func() -> void:
			var shape := _shape(_faces(_grid(Vector2(key) * TILE, FINE)))
			_hand_in([key, shape, _strew(key)]))
	if _drawn:
		_look_around()


func _send(work: Callable) -> void:
	_tasks.append(WorkerThreadPool.add_task(work))


func _hand_in(result: Array) -> void:
	_lock.lock()
	_done.append(result)
	_lock.unlock()


func _collect() -> void:
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	_lock.lock()
	# One at a time, so that no frame has to take many of them in.
	var results := _done.slice(0, 1)
	_done = _done.slice(1)
	_lock.unlock()
	for result: Array in results:
		if result[0] is String:
			_meadow.take(result[1], result[2])
		elif result[0] is Vector2i:
			_wanted.erase(result[0])
			if not _loose.has(result[0]):
				_loose[result[0]] = result[2]
			_lay(result[0], result[1])
		else:
			_baking.erase(result[0])
			_hang(result[0], result[1])


# --- rocks and plants ------------------------------------------------------------------------------

## What stands on a tile: {id, piece, at, turn, scale, radius, tall}. The same on every computer.
func _loose_of(key: Vector2i) -> Array:
	if not _loose.has(key):
		_loose[key] = _strew(key)
	return _loose[key]


## May run on any thread.
func _strew(key: Vector2i) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(spec.seed), key.x, key.y])
	for i in int(_plan.rocks) + int(_plan.plants):
		var rock := i < int(_plan.rocks)
		var at := (Vector2(key) + Vector2(rng.randf(), rng.randf())) * TILE
		var list: Array = biome.rocks if rock else biome.plants
		var piece: String = list[rng.randi() % list.size()]
		var big := piece.contains("Large")
		var tree := piece.begins_with("Tree")
		var scale := rng.randf_range(0.6, 2.4) if big or tree else rng.randf_range(0.35, 1.3)
		var turn := rng.randf() * 360.0
		if at.length() < FLAT_RADIUS + 14.0 or at.length() > rim() - 30.0 or track_distance(at.x, at.y) < 9.0:
			continue
		if _clear.any(func(c: Vector3) -> bool: return at.distance_to(Vector2(c.x, c.y)) < c.z) or _plan.places.any(func(p: Dictionary) -> bool: return at.distance_to(p.at) < float(p.flat)):
			continue
		var foot := Vector3(at.x, height(at.x, at.y), at.y)
		if absf(ground_at(at.x + 2.0, at.y) - foot.y) > 1.7 or absf(ground_at(at.x, at.y + 2.0) - foot.y) > 1.7:
			continue
		var solid := (rock and scale > 0.55) or tree
		out.append({"id": "%d_%d_%d" % [key.x, key.y, i], "piece": piece, "at": foot, "turn": turn, "scale": scale, "rock": rock,
			"radius": 0.0 if not solid else (0.35 * scale if tree else (3.2 if big else 1.2) * scale), "tall": 3.0 if tree else (6.0 if big else 3.0) * scale})
	return out


## Rocks and trees that would be in the way around a place: [{id, at, radius}]. It needs no tile.
func obstacles(at: Vector3, radius: float) -> Array:
	var out := []
	for key in _around(at, radius + 8.0):
		for item: Dictionary in _loose_of(key):
			if float(item.radius) > 0.0 and not _cleared.has(item.id) and Vector2(item.at.x - at.x, item.at.z - at.z).length() < radius + float(item.radius):
				out.append({"id": item.id, "at": item.at, "radius": item.radius})
	return out


## Takes rocks and trees away, also when their tile comes back later.
func clear_obstacles(ids: Array) -> void:
	for id: String in ids:
		_cleared[id] = true
		var key := _tile_of(id)
		if _tiles.has(key) and _tiles[key].loose.has(id):
			_tiles[key].loose[id].queue_free()
			_tiles[key].loose.erase(id)


func restore_obstacles(ids: Array) -> void:
	for id: String in ids:
		if not _cleared.erase(id) or not _tiles.has(_tile_of(id)):
			continue
		for item: Dictionary in _loose_of(_tile_of(id)):
			if item.id == id:
				_put_body(_tile_of(id), item)


static func _tile_of(id: String) -> Vector2i:
	var parts := id.split("_")
	return Vector2i(int(parts[0]), int(parts[1]))


## Rocks and plants make way for players' houses, and come back when a house goes.
func _under_house(item: Dictionary) -> bool:
	var homes: Object = Fleet.get("structures") if Fleet else null
	return homes != null and homes.world_root() == get_parent() and homes.covers(global_position + item.at, float(item.radius) + 0.4)


func _make_way() -> void:
	if _meadow != null:
		_meadow.stale = true
	for key: Vector2i in _tiles:
		var standing: Dictionary = _tiles[key].loose
		for item: Dictionary in _loose_of(key):
			if not standing.has(item.id):
				_put_body(key, item)
			elif _under_house(item):
				standing[item.id].queue_free()
				standing.erase(item.id)


func _put_body(key: Vector2i, item: Dictionary) -> void:
	if _cleared.has(item.id) or _under_house(item) or (float(item.radius) <= 0.0 and not _drawn):
		return
	var node: Node3D
	if float(item.radius) > 0.0:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group("loose_ground")
		var holder := CollisionShape3D.new()
		holder.shape = CylinderShape3D.new()
		holder.shape.radius = item.radius
		holder.shape.height = item.tall
		holder.position.y = float(item.tall) * 0.5 - 0.3
		body.add_child(holder)
		node = body
	else:
		node = Node3D.new()
	node.name = "Loose_" + str(item.id)
	node.position = item.at
	add_child(node)
	_tiles[key].loose[item.id] = node
	if _drawn:
		_undressed.append([node, item])


## Models take longer than bodies, so they come a few in each step, and only while somebody looks.
func _dress() -> void:
	var until := Time.get_ticks_usec() + 1500
	while not _undressed.is_empty() and Time.get_ticks_usec() < until:
		var next: Array = _undressed.pop_front()
		if not is_instance_valid(next[0]) or (next[0] as Node).is_queued_for_deletion():
			continue
		var node: Node3D = next[0]
		var item: Dictionary = next[1]
		if not item.rock and _flora(node, item):
			continue
		var model := Art.place(node, Art.NATURE + str(item.piece) + ".gltf", Art.at(Vector3(0, -0.3 if item.rock else -0.05, 0), item.turn, item.scale))
		if item.rock:
			_tinted(model, biome.rock_tint)
		for mesh: GeometryInstance3D in model.find_children("*", "GeometryInstance3D", true, false):
			mesh.visibility_range_end = LOOSE_REACH
			mesh.visibility_range_end_margin = 20.0


## The trees and bushes the other planets have, where this copy of the game has them. Returns false when not.
func _flora(node: Node3D, item: Dictionary) -> bool:
	if _flora_script == null and ResourceLoader.exists("res://scenes/look/flora.gd"):
		_flora_script = load("res://scenes/look/flora.gd")
	var kind := str(spec.biome)
	if _flora_script == null or not _flora_script.has(kind) or str(item.piece).begins_with("Grass"):
		return false
	var tree := str(item.piece).begins_with("Tree")
	for one: Array in _flora_script.grow(kind, absi(hash(item.piece)), item.at, float(item.scale) * (0.7 if tree else 1.2), deg_to_rad(float(item.turn)), Color(0.2, 0.3, 0.1), Color(0.3, 0.4, 0.12), tree):
		var plant := MeshInstance3D.new()
		plant.mesh = one[0]
		plant.transform = one[1]
		plant.position.y = height(plant.position.x, plant.position.z) - 0.05
		plant.position -= node.position
		plant.visibility_range_end = LOOSE_REACH
		plant.visibility_range_end_margin = 20.0
		node.add_child(plant)
	return true


# --- the picture -----------------------------------------------------------------------------------

func _eye() -> Vector3:
	if look_from.is_finite():
		return look_from
	var camera: Camera3D = Art.eye(self)
	return camera.global_position if camera else Vector3.INF


static func _sees(eye: Vector3) -> bool:
	return eye.is_finite() and Vector2(eye.x, eye.z).length() < SEEN_FROM and eye.y < SEEN_FROM


func _widest() -> Array[Vector3i]:
	if _rough.is_empty():
		var half := ceili(size * 0.5 / (TILE * (1 << (LEVELS - 1))))
		for x in range(-half, half):
			for z in range(-half, half):
				_rough.append(Vector3i(LEVELS - 1, x, z))
	return _rough


func _look_around() -> void:
	var eye := _eye() - global_position
	# Inside a house, a ship or a map the ground stays as it was, so that it is there when they come out again.
	if not _sees(eye) and Time.get_ticks_msec() - _seen_msec < STAY_MSEC and _seen_msec > 0:
		return
	_need.clear()
	if _sees(eye):
		_seen_msec = Time.get_ticks_msec()
	if eye.is_finite() and Vector2(eye.x, eye.z).length() < SEEN_FROM and eye.y < SEEN_FROM:
		var widest := TILE * (1 << (LEVELS - 1))
		var half := ceili(size * 0.5 / widest)
		for x in range(-half, half):
			for z in range(-half, half):
				_choose(Vector3i(LEVELS - 1, x, z), eye)
	var missing := _need.keys().filter(func(key: Vector3i) -> bool: return not _pieces.has(key) and not _baking.has(key))
	for key in _widest():
		if not _pieces.has(key) and not _baking.has(key) and not missing.has(key):
			missing.append(key)
	missing.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return _gap(a, eye) < _gap(b, eye))
	for key: Vector3i in missing:
		if _tasks.size() >= AT_ONCE + 2:
			break
		_baking[key] = true
		_send(func() -> void:
			var apart := FINE * (1 << key.x)
			var corner := Vector2(key.y, key.z) * TILE * (1 << key.x)
			_hand_in([key, _picture(corner, _grid(corner, apart), apart)]))
	if not _need.is_empty():
		_dress()
		if _shown:
			_grow(eye)
	_settle()


## A square is cut in four when it is close for its width.
func _choose(key: Vector3i, eye: Vector3) -> void:
	if key.x > 0 and _gap(key, eye) < TILE * (1 << key.x) * 1.1:
		for i in 4:
			_choose(Vector3i(key.x - 1, key.y * 2 + i % 2, key.z * 2 + i / 2), eye)
	else:
		_need[key] = true


static func _gap(key: Vector3i, eye: Vector3) -> float:
	var wide := TILE * (1 << key.x)
	var near := Vector2(clampf(eye.x, key.y * wide, (key.y + 1) * wide), clampf(eye.z, key.z * wide, (key.z + 1) * wide))
	return Vector3(eye.x - near.x, maxf(0.0, eye.y - 40.0), eye.z - near.y).length()


## Grass and pebbles close by come from the look every world shares, and move along with whoever looks.
func _grow(eye: Vector3) -> void:
	if _meadow == null and ResourceLoader.exists("res://scenes/look/ground.gd"):
		_meadow = load("res://scenes/space/wide_meadow.gd").new()
		_meadow.site = self
	if _meadow != null:
		_meadow.follow(eye)


static func _overlap(a: Vector3i, b: Vector3i) -> bool:
	var big := a if a.x >= b.x else b
	var small := b if a.x >= b.x else a
	var by := big.x - small.x
	return small.y >> by == big.y and small.z >> by == big.z


func _hang(key: Vector3i, mesh: ArrayMesh) -> void:
	if _pieces.has(key):
		return
	var node := MeshInstance3D.new()
	node.name = "Look_%d_%d_%d" % [key.x, key.y, key.z]
	node.mesh = mesh
	node.material_override = _coat
	node.position = Vector3(key.y, 0, key.z) * TILE * (1 << key.x)
	node.visible = false
	if key.x > 1:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_pieces[key] = node


## Old squares go when everything that takes their place is there. New ones wait until then, so there is never a hole.
func _settle() -> void:
	var rough := _widest()
	var old: Array = _pieces.keys().filter(func(key: Vector3i) -> bool: return not _need.has(key) and not rough.has(key))
	var staying := []
	for key: Vector3i in old:
		var ready := true
		for other: Vector3i in _need:
			if not _pieces.has(other) and _overlap(key, other):
				ready = false
				break
		if ready:
			_pieces[key].queue_free()
			_pieces.erase(key)
		elif _pieces[key].visible:
			staying.append(key)
	for key: Vector3i in _need:
		if _pieces.has(key) and not _pieces[key].visible:
			_pieces[key].visible = not staying.any(func(other: Vector3i) -> bool: return _overlap(key, other))
	# The widest squares never go. They fill in where nothing better is there yet, as for somebody who just arrived.
	for key in rough:
		if _pieces.has(key) and not _need.has(key):
			var gap := _need.keys().any(func(other: Vector3i) -> bool: return not _pieces.has(other) and _overlap(key, other))
			_pieces[key].visible = gap and not staying.any(func(other: Vector3i) -> bool: return _overlap(key, other))
			_pieces[key].position.y = -5.0 # under the better ones beside the gap
		elif _pieces.has(key):
			_pieces[key].position.y = 0.0


## A player comes here. The ground is already on its way.
func show_art() -> void:
	_shown = true
	if _drawn:
		for piece: String in biome.rocks + biome.plants:
			if ResourceLoader.exists(Art.NATURE + piece + ".gltf"):
				ResourceLoader.load_threaded_request(Art.NATURE + piece + ".gltf")
