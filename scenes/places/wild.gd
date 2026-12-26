extends "res://scenes/places/place.gd"

## What stands on an uncharted world. Nothing here was placed by hand: the number of the world decides which plants
## grew, what lives among them, who came here before and what they left. See game/frontier.gd for the kinds of world.
##
## Everything that decides something draws from rng in a fixed order, so all computers build the same place.

const Frontier = preload("res://game/frontier.gd")
const LandingSites = preload("res://game/landing_sites.gd")
const PodPath = preload("res://game/pod_path.gd")
const LandingPad = preload("res://scenes/space/landing_pad.gd")
const Console = preload("res://scenes/space/ship_console.gd")
const Day = preload("res://scenes/places/day.gd")
const Flora = preload("res://scenes/look/flora.gd")

const LEFT := ["WE DUG WHERE IT HUMMED", "DO NOT COUNT THEM", "IT ONLY MOVES WHEN YOU BLINK", "SURVEY TEAM NINE WAS HERE", "THE WELL ANSWERED", "LEAVE THE LIGHT ON", "THIRTEEN WENT DOWN", "TELL THEM WE TRIED", "THE SKY IS A LID", "ASK THE STONES IN THE MORNING", "3:12, AGAIN", "NOBODY BUILT THIS"]
const LOOT := [["steel_component", 4], ["circuit_board", 3], ["copper_coil", 3], ["repair_kit", 1], ["ammo_rifle", 40], ["lunite_ore", 5], ["cobalt_ore", 6], ["cryo_crystal", 3], ["lumen_resin", 4], ["machine_frame", 1], ["ration_pack", 3], ["flux_syringe", 2]]
const NAMES := {"_stones": "STANDING STONES", "_wreck": "WRECK", "_camp_site": "SURVEY CAMP", "_bones": "BONES", "_mast": "RELAY MAST", "_hollow": "CRYSTAL HOLLOW", "_arches": "ARCHES"}
const TILE := 100.0 ## Plants and rocks are drawn in squares this wide.

var spec := {} ## The entry in Galaxy.SITES.
var kind := {} ## The entry in Frontier.KINDS.
var look := {} ## Colours, from planet_site.gd.
var rng := RandomNumberGenerator.new()
var stone: Material
var metal: Material
var glow: Material
var _spots: Array[Vector3] = []
var _plots: Array[Vector3] = [] ## Level ground that stays free for whoever wants to build: Vector3(x, z, radius).
var _log := [] ## What the signpost points to: [name, where].

signal finished


## The parts are made one after another over many frames; planet_site.gd waits for the end.
func _ready() -> void:
	site = get_parent() as Node3D
	headless = DisplayServer.get_name() == "headless"
	_solids = StaticBody3D.new()
	_solids.name = "Solids"
	_solids.collision_layer = 1
	_solids.collision_mask = 0
	add_child(_solids)
	zone("Ground", Vector3.ZERO, 1500.0)
	set_process(not headless)
	await _build()
	if not headless:
		var life: Node3D = load("res://scenes/places/life.gd").new()
		life.name = "Life"
		life.place = self
		add_child(life)
	finished.emit()


func _build() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		await site._never
	spec = site.spec
	kind = Frontier.KINDS[spec.wild]
	look = site.biome
	rng.seed = int(spec.seed) * 101
	stone = weathered((look.steep as Color).lerp(Color(0.42, 0.4, 0.4), 0.6), (look.steep as Color).darkened(0.3), 0.0, 0.9, 0.14)
	metal = weathered(Color(0.36, 0.37, 0.4), Color(0.34, 0.2, 0.13), 0.5, 0.55, 0.12)
	glow = paint(look.glow, 2.6)
	_plots = Frontier.plots(site.site_id)
	for yard in Frontier.yards(site.site_id):
		_plots.append(Vector3(yard.x, yard.y, yard.z + 2.0))
	for plot in _plots:
		clear(plot.x, plot.y, plot.z)
	Day.more[site.site_id] = Frontier.looks(spec, look)
	_sea()
	_beacon()
	await site.breathe()
	var finds: Array[Callable] = [_stones, _wreck, _camp_site, _bones, _mast, _hollow, _arches]
	var hard := not str(spec.hazard).is_empty()
	var calm := bool(spec.calm)
	for i in 6: # what there is to find: one within a walk, the rest further out than anyone wants to walk
		if calm and i in [1, 4, 5]:
			continue
		var from: float = [85.0, 190.0, 210.0, 330.0, 360.0, 400.0][i]
		var at := _spot(13.0, from, [130.0, 290.0, 330.0, 450.0, 500.0, 530.0][i])
		if i == 2:
			_vault(at, not calm)
			_found("SOMETHING BELOW", at)
		else:
			var pick := rng.randi() % finds.size()
			var find: Callable = finds[pick]
			finds.remove_at(pick)
			find.call(at, not calm and (i % 2 == 0 or i == 5))
			_found(NAMES[find.get_method()], at)
		await site.breathe()
		if hard and i > 0 and find_needs_shelter(at):
			var way := Vector2(-at.x, -at.z).normalized() * 21.0
			shelter(on(at.x + way.x, at.z + way.y))
			clear(at.x + way.x, at.z + way.y, 6.0)
			await site.breathe()
	_signpost()
	await _yards()
	if bool(spec.trader):
		_trader()
	if not calm:
		_nests()
	_riches()
	await site.breathe()
	if hard:
		for i in 5:
			shelter(_spot(6.0, 70.0 + i * 70.0, 150.0 + i * 95.0))
			await site.breathe()
	await _flora()
	await _strew()
	_fauna()
	_sky()


## A fairly level place that is far from the others and not under water.
func _spot(radius: float, from := 78.0, to := 120.0) -> Vector3:
	var best := Vector3(0, 0, -90)
	var best_score := INF
	for _try in 46:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(from, to)
		if way.length() > site.rim() - 65.0:
			continue
		var low := INF
		var high := -INF
		for k in 7:
			var at := way + (Vector2.ZERO if k == 0 else Vector2.from_angle(TAU * k / 6.0) * radius)
			var y: float = site.height(at.x, at.y)
			low = minf(low, y)
			high = maxf(high, y)
		var score := high - low
		if look.has("sea") and low < float(look.sea) + 0.5:
			score += 30.0
		for plot in _plots:
			score += maxf(0.0, plot.z + radius + 3.0 - way.distance_to(Vector2(plot.x, plot.y))) * 2.0
		for other in _spots:
			score += maxf(0.0, (40.0 if from < 80.0 or to < 135.0 else 120.0) - Vector2(other.x, other.z).distance_to(way)) * 0.6
		if score < best_score:
			best_score = score
			best = Vector3(way.x, site.height(way.x, way.y), way.y)
	_spots.append(best)
	clear(best.x, best.z, radius + 1.0)
	return best


## A point of the open land, no nearer to the middle than from, and as likely in one place as in another.
func _anywhere(from: float) -> Vector2:
	var far: float = site.rim() - 50.0
	return Vector2.from_angle(rng.randf() * TAU) * sqrt(lerpf(from * from, far * far, rng.randf()))


func _tile(way: Vector2, reach := 460.0) -> void:
	var at := (way / TILE).round() * TILE
	zone("%s %d %d" % ["Rocks" if reach == 420.0 else "Flora", int(at.x), int(at.y)], Vector3(at.x, site.height(at.x, at.y), at.y), reach)


func _found(label: String, at: Vector3) -> void:
	_log.append([label, at])


func find_needs_shelter(at: Vector3) -> bool:
	return not get_tree().get_nodes_in_group("shelter").any(func(node: Node3D) -> bool: return is_ancestor_of(node) and node.position.distance_to(at) < 40.0)


## Boards on a post beside the pads, each turned towards what it names, with the distance.
func _signpost() -> void:
	zone("Signpost", on(13.5, 3.0), 160.0)
	var foot := on(13.5, 3.0)
	tube(foot - Vector3(0, 0.4, 0), 0.12, 1.5 + _log.size() * 0.44, metal, 1.0, true, 8)
	clear(13.5, 3.0, 3.0)
	for i in _log.size():
		var to: Vector3 = _log[i][1] - foot
		var yaw := rad_to_deg(atan2(-to.z, to.x))
		var at := foot + Vector3(0, 1.3 + i * 0.44, 0)
		var turn := Basis(Vector3.UP, deg_to_rad(yaw))
		var text := "%s  %d m" % [_log[i][0], roundi(Vector2(to.x, to.z).length() / 10.0) * 10]
		block(at + turn * Vector3(1.55, 0, 0), Vector3(3.1, 0.36, 0.07), metal, yaw, false)
		block(at + turn * Vector3(3.14, 0, 0), Vector3(0.25, 0.25, 0.06), glow, yaw, false, Vector3(0, 0, 45))
		sign_text(text, at + turn * Vector3(1.55, 0, 0.05), yaw, 0.2, Color(1.0, 0.9, 0.7))
		sign_text(text, at + turn * Vector3(1.55, 0, -0.05), yaw + 180.0, 0.2, Color(1.0, 0.9, 0.7))


## Two pads, a mast with a light and the name of the place at every landing site away from the beacon.
func _yards() -> void:
	var all: Array = LandingSites.of(site.site_id)
	for i in range(1, all.size()):
		var at: Vector3 = all[i].at
		for pad: int in LandingSites.pads_of(i) if not PodPath.on else []: # with pods, ships stand on the ground
			var high: float = site.PAD_HEIGHT
			site.add_child(LandingPad.make("Pad_%d" % pad, LandingSites.pad_spot(site.site_id, pad) + Vector3(0, high, 0), high))
			await site.breathe()
		zone("Yard%d" % i, at, 170.0)
		var foot := on(at.x, at.z - 14.0)
		tube(foot - Vector3(0, 0.4, 0), 0.12, 7.4, metal, 0.7, true, 8)
		tube(foot + Vector3(0, 7.0, 0), 0.26, 0.4, glow, 0.8, false, 10)
		light(foot + Vector3(0, 7.0, 0), look.glow, 2.0, 14.0, false, true)
		block(foot + Vector3(0, 2.3, 0.14), Vector3(4.6, 0.9, 0.1), metal, 0, false)
		sign_text("%d  %s" % [i, str(all[i].name).to_upper()], foot + Vector3(0, 2.3, 0.21), 0, 0.34, Color(1.0, 0.9, 0.7))
		sign_text("%d  %s" % [i, str(all[i].name).to_upper()], foot + Vector3(0, 2.3, 0.07), 180, 0.34, Color(1.0, 0.9, 0.7))


## Rocks everywhere, and the smaller plants, drawn in batches square by square.
func _strew() -> void:
	# Weathered stones in the colour of the cliffs: a big one now and then, with smaller ones that broke off it.
	var tone: Color = (look.rock_tint as Color).lerp(look.steep, 0.35).lightened(0.12)
	var home := Vector2.ZERO
	for i in 330:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(42.0, 150.0) if i % 5 == 0 else _anywhere(120.0)
		var big := i % 6 == 0
		var piece: String = "Rock_Big_%d" % rng.randi_range(1, 2) if big else "Rock_Medium_%d" % rng.randi_range(1, 4)
		var size := rng.randf_range(0.7, 2.4) if big else rng.randf_range(0.35, 1.5)
		if not big and i % 6 < 4 and home != Vector2.ZERO:
			way = home + (way - home).normalized() * rng.randf_range(4.0, 13.0)
		var turn := rng.randf() * 360.0
		var wide := Solids.reach(piece) * size
		if not _free(way) or (big and way.length() < 90.0) or _plots.any(func(one: Vector3) -> bool: return Vector2(one.x, one.y).distance_to(way) < one.z + wide):
			continue
		if big:
			home = way
		var foot := _rest(way, wide * 0.7)
		if foot == Vector3.INF:
			continue
		_tile(way, 420.0)
		art(piece, pose(foot, turn, size), tone)
		clear(way.x, way.y, wide * 0.8) # what there is to gather keeps out of it
		await site.breathe()
	if (look.plants as Array).is_empty():
		return
	for i in 420:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(38.0, 150.0) if i % 3 == 0 else _anywhere(120.0)
		var piece: String = look.plants[rng.randi() % (look.plants as Array).size()]
		var tree := piece.begins_with("Tree")
		var size := rng.randf_range(0.8, 2.2) if tree else rng.randf_range(0.4, 1.1)
		var turn := rng.randf() * 360.0
		if not _free(way):
			continue
		_tile(way)
		var foot := on(way.x, way.y, -0.05)
		if Flora.has(str(spec.wild)):
			_plant((look.plants as Array).find(piece), foot, size * (0.75 if tree else 1.2), deg_to_rad(turn), tree)
		else:
			art(Art.NATURE + piece + ".gltf", pose(foot, turn, size))
		if tree:
			solid_round(foot, 0.35 * size, 3.0)
		await site.breathe()


## Where a stone this wide lies without a gap under it, or INF where the ground is too steep to hold one.
func _rest(way: Vector2, wide: float) -> Vector3:
	var middle: float = site.height(way.x, way.y)
	var low := middle
	for k in 6:
		var at := way + Vector2.from_angle(TAU * k / 6.0) * wide
		low = minf(low, site.height(at.x, at.y))
	if middle - low > wide * 0.8:
		return Vector3.INF
	return Vector3(way.x, low - 0.06 * wide, way.y)


func _yaw_to_pads(at: Vector3) -> float:
	return rad_to_deg(atan2(-at.x, 10.0 - at.z))


## What somebody left here. The further from home, the more there is.
func _goods(count: int) -> Array:
	var out := []
	var from := rng.randi() % LOOT.size()
	for i in count:
		var pick: Array = LOOT[(from + i * 5) % LOOT.size()]
		out.append([pick[0], maxi(1, roundi(int(pick[1]) * (0.8 + int(spec.level) * 0.06)))])
	return out


func _foes(count: int, boss := false) -> Array[String]:
	var out: Array[String] = []
	for i in count:
		out.append(str(kind.foes[rng.randi() % (kind.foes as Array).size()]))
	if boss:
		out[0] += ":elite"
	return out


# --- land and water ----------------------------------------------------------------------------------

func _sea() -> void:
	if not look.has("sea"):
		return
	zone("Sea", Vector3.ZERO, 1500.0)
	job(func(data: Dictionary) -> void:
		var node := MeshInstance3D.new()
		node.mesh = PlaneMesh.new()
		node.mesh.size = Vector2(1230, 1230)
		node.position = Vector3(0, float(look.sea), 0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var made := ShaderMaterial.new()
		made.shader = load("res://scenes/places/shaders/wild_sea.gdshader")
		made.set_shader_parameter("noise_tex", site._grain(false))
		made.set_shader_parameter("color", look.sea_color)
		made.set_shader_parameter("glow", look.sea_glow)
		node.material_override = made
		data.node.add_child(node))


## A post beside the pads that says where you are, and who was here first.
func _beacon() -> void:
	zone("Beacon", Vector3(0, 2, 5), 150.0)
	board(str(spec.name).to_upper(), 8.0, 3.0, 0, look.glow, 6.0)
	var foot := on(8.0, 3.0)
	sign_text("%s, LEVEL %d" % [str(kind.word).to_upper(), int(spec.level)], foot + Vector3(0, 1.55, 0.1), 0, 0.26, Color(0.8, 0.9, 1.0))
	job(func(data: Dictionary) -> void:
		var label := Label3D.new()
		label.pixel_size = 0.0028
		label.font_size = 80
		label.position = foot + Vector3(0, 1.2, 0.1)
		label.modulate = Color(1.0, 0.85, 0.5)
		data.node.add_child(label)
		var timer := Timer.new()
		timer.wait_time = 1.0
		timer.autostart = true
		label.add_child(timer)
		var tell := func() -> void:
			var first: Dictionary = Fleet.wilds.found.get(site.site_id, {})
			label.text = "FIRST LANDING: " + str(first.by).to_upper() if first.has("by") else ""
		tell.call()
		timer.timeout.connect(tell))
	tube(on(3.0, 0.0, -0.4), 0.16, 9.0, metal, 0.6, true, 8)
	tube(on(3.0, 0.0, 8.5), 0.32, 0.5, glow, 0.8, false, 10)
	light(on(3.0, 0.0, 8.6), look.glow, 2.4, 16.0, false, true)
	if not str(spec.hazard).is_empty():
		shelter(on(-9.0, 2.0))
		clear(-9, 2, 6)
	clear(8, 3, 5)
	clear(3, 0, 3)


# --- what others left --------------------------------------------------------------------------------

## A dome where a suit recovers.
func shelter(at: Vector3) -> void:
	zone("Shelter%d %d" % [int(at.x), int(at.z)], at, 330.0)
	var warm := Color(1.0, 0.72, 0.4)
	var cloth := paint(Color(0.86, 0.45, 0.16), 0.0, 0.0, 0.7)
	var yaw := _yaw_to_pads(at)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	tube(at - Vector3(0, 0.6, 0), 3.1, 0.72, metal, 1.0, true, 20)
	for i in 9: # ribs with cloth between them, open towards the pads
		var way := deg_to_rad(yaw) + TAU * (i + 0.5) / 9.0
		var out := Vector3(sin(way), 0, cos(way))
		if i == 0 or i == 8:
			continue
		block(at + out * 2.65 + Vector3(0, 1.3, 0), Vector3(1.95, 2.5, 0.1), cloth, rad_to_deg(way), true, Vector3(-9, 0, 0))
	tube(at + Vector3(0, 2.48, 0), 2.75, 0.9, cloth, 0.12, false, 18)
	ring(at + Vector3(0, 2.5, 0), 2.7, 0.1, metal)
	tube(at + Vector3(0, 0.12, 0), 0.3, 0.75, metal, 0.8, true, 10)
	tube(at + Vector3(0, 0.87, 0), 0.24, 0.16, paint(warm, 4.0), 1.0, false, 10)
	light(at + Vector3(0, 1.6, 0), warm, 2.6, 12.0)
	tube(at + turn * Vector3(2.4, 2.4, 0), 0.05, 3.6, metal, 1.0, false, 6)
	ball(at + turn * Vector3(2.4, 6.0, 0), 0.16, paint(warm, 5.0))
	var mark := Marker3D.new()
	mark.position = at + Vector3(0, 1, 0)
	mark.set_meta("radius", 3.4)
	mark.add_to_group("shelter")
	add_child(mark)


## A ring of stones round something that is not a stone.
func _stones(at: Vector3, guarded: bool) -> void:
	zone("Stones", at, 420.0)
	var count := 13 if rng.randf() < 0.4 else rng.randi_range(6, 11)
	var tall := rng.randf_range(4.0, 8.5)
	var lean := rng.randf_range(0.0, 14.0)
	var odd := rng.randi() % count
	for i in count:
		var way := TAU * i / count
		var foot := on(at.x + cos(way) * 9.5, at.z + sin(way) * 9.5)
		var high := tall * (0.55 if i == odd else rng.randf_range(0.85, 1.1))
		var yaw := 90.0 - rad_to_deg(way)
		block(foot + Vector3(0, high * 0.5 - 0.6, 0), Vector3(1.7, high + 1.0, 0.9), stone, yaw, true, Vector3(lean, 0, rng.randf_range(-3, 3)))
		if i != odd:
			block(foot + Vector3(0, high * 0.55, 0) - Vector3(cos(way), 0, sin(way)) * 0.47, Vector3(0.14, high * 0.5, 0.08), glow, yaw, false, Vector3(lean, 0, 0))
	tube(at - Vector3(0, 0.5, 0), 2.4, 1.0, stone, 0.9, true, 13)
	ball(at + Vector3(0, 3.4, 0), 0.75, glow)
	for i in 2:
		ring(at + Vector3(0, 3.4, 0), 1.3 + i * 0.5, 0.07, metal, Vector3(24 + i * 50, 0, i * 31))
	light(at + Vector3(0, 3.4, 0), look.glow, 3.6, 17.0)
	motes(at + Vector3(0, 3, 0), Vector3(14, 6, 14), 60, Color(look.glow, 0.9), 0.06, 0.5, 0.4, 2.2, 6.0)
	cache("StoneGift", at + Vector3(0, 0.5, 1.3), 0, "Take what lies on the stone", _goods(3))
	if count == 13:
		sign_text("| | | | | | | | | | | | .", at + Vector3(0, 0.15, 2.37), 0, 0.34, look.glow)
	if guarded:
		camp("Watchers", at + Vector3(0, 0.6, 5.0), _foes(3, true), int(spec.level) + 1, 5.0)


func _wreck(at: Vector3, guarded: bool) -> void:
	zone("Wreck", at, 460.0)
	var yaw := rng.randf() * TAU
	var long := rng.randf_range(13.0, 21.0)
	var fat := rng.randf_range(2.6, 4.4)
	var frame := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2)), at + Vector3(0, fat * 0.35, 0))
	skin(frame, [[-long, 0.4, 0.5, 1.4], [-long * 0.7, fat * 0.7, fat * 0.8, 0.8], [-long * 0.2, fat, fat * 1.1, 0.2], [long * 0.3, fat, fat * 1.15, 0.0], [long * 0.75, fat * 0.75, fat * 0.9, -0.3], [long, fat * 0.35, fat * 0.5, -0.6]], -5, 185, 16, metal, 0.24, int(spec.seed))
	for i in 6:
		var way := rng.randf() * TAU
		var spot := on(at.x + cos(way) * rng.randf_range(8, 13), at.z + sin(way) * rng.randf_range(8, 13))
		block(spot + Vector3(0, 0.3, 0), Vector3(rng.randf_range(0.8, 2.6), 0.14, rng.randf_range(0.6, 1.8)), metal, rng.randf() * 360.0, false, Vector3(rng.randf_range(-35, 35), 0, rng.randf_range(-20, 20)))
	light(at + Vector3(0, fat * 0.7, 0), Color(1.0, 0.5, 0.25), 3.0, 14.0)
	motes(at + Vector3(0, fat, 0), Vector3(10, 4, 10), 30, Color(1.0, 0.7, 0.4, 0.7), 0.05, 0.4, 0.4, 1.4, 6.0)
	cache("ShipsSafe", on(at.x, at.z, 0.05), rad_to_deg(yaw), "Force the ship's safe", _goods(4))
	var side := Basis(Vector3.UP, yaw) * Vector3(0, 0, fat * 1.1 + 2.0)
	var foot := on(at.x + side.x, at.z + side.z)
	prop("Prop_Barrel1", foot, 20)
	prop("Prop_Crate", foot + Vector3(1.5, 0, 0.4), 65)
	if guarded:
		camp("Salvagers", foot + Vector3(0, 0.4, 0), _foes(3, true), int(spec.level) + 1, 6.0)


## Where a survey team lived until they did not.
func _camp_site(at: Vector3, guarded: bool) -> void:
	zone("Outpost", at, 330.0)
	var yaw := _yaw_to_pads(at)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var left := on(at.x - 6.0, at.z - 3.0)
	var right := on(at.x + 6.0, at.z - 3.0)
	prop("House_Single", left, yaw)
	solid(left + Vector3(0, 1.8, 0), Vector3(4.2, 3.6, 4.2), yaw)
	prop("House_Cylinder", right, yaw)
	solid(right + Vector3(0, 1.8, 0), Vector3(4.2, 3.6, 4.2), yaw)
	shelter(on(at.x, at.z + 5.0))
	zone("Outpost", at, 330.0)
	prop("SolarPanel_Ground", on(at.x, at.z - 8.0), yaw)
	prop("Prop_Crate", on(at.x + 2.6, at.z - 1.0), 15)
	prop("Prop_Barrel1", on(at.x - 2.4, at.z - 1.6), 0)
	lamp(at.x + 3.4, at.z + 2.0, Color(1.0, 0.8, 0.55))
	var words: String = LEFT[rng.randi() % LEFT.size()]
	var wall := on(at.x, at.z - 4.4)
	block(wall + Vector3(0, 1.3, 0), Vector3(4.4, 1.5, 0.12), metal, yaw)
	sign_text(words, wall + turn * Vector3(0, 1.35, 0.08), yaw, 0.26, Color(1.0, 0.85, 0.6))
	cache("SurveyStores", on(at.x - 0.4, at.z - 2.6, 0.02), yaw, "Open the survey team's stores", _goods(3))
	if guarded:
		camp("Squatters", on(at.x, at.z, 0.4), _foes(3), int(spec.level) + 1, 6.0)


## Something died here that was longer than a street.
func _bones(at: Vector3, guarded: bool) -> void:
	zone("Bones", at, 480.0)
	var bone := weathered(Color(0.82, 0.78, 0.68), Color(0.56, 0.5, 0.42), 0.0, 0.85, 0.2)
	var yaw := rng.randf() * TAU
	var turn := Basis(Vector3.UP, yaw)
	var big := rng.randf_range(0.8, 1.35)
	var last := Vector3.INF
	for i in 11:
		var part := i / 10.0
		var along := (part - 0.5) * 36.0 * big
		var side := sin(part * 4.0) * 4.0
		var spine := at + turn * Vector3(along, 0, side)
		spine = on(spine.x, spine.z, (1.0 + 5.4 * sin(minf(part * 1.15, 1.0) * PI)) * big)
		if last != Vector3.INF:
			bar(last, spine, 0.7 * big, bone)
		ball(spine, 0.55 * big, bone)
		if i > 1 and i < 9:
			for flip in [-1.0, 1.0]:
				var frame := Transform3D(turn * Basis(Vector3.UP, 0.12 * flip), spine)
				var wide := 3.6 * big * sin(part * PI)
				var knee := frame * Vector3(0.4, -0.6 * big, flip * wide)
				var foot := frame * Vector3(1.0, 0, flip * wide * 0.8)
				foot.y = site.height(foot.x, foot.z) - 0.4
				bar(spine, knee, 0.34 * big, bone)
				bar(knee, foot, 0.26 * big, bone)
				solid_round(foot, 0.25 * big, 3.0)
		last = spine
	var skull := at + turn * Vector3(21.5 * big, 0, sin(4.0) * 4.0)
	skull = on(skull.x, skull.z, 1.0 * big)
	ball(skull, 2.1 * big, bone)
	solid_round(skull - Vector3(0, 1.5, 0), 1.9 * big, 4.0 * big)
	bar(skull, skull + turn * Vector3(4.4 * big, -0.7, 0), 1.6 * big, bone)
	for flip in [-1.0, 1.0]:
		ball(skull + turn * Vector3(1.2, 0.7, flip * 1.35) * big, 0.55 * big, paint(Color(0.03, 0.03, 0.035)))
		bar(skull + turn * Vector3(-0.6, 1.4, flip * 1.2) * big, skull + turn * Vector3(-3.2, 3.6, flip * 2.8) * big, 0.42 * big, bone)
	light(at + Vector3(0, 2.0, 0), look.glow, 2.0, 13.0)
	cache("Swallowed", on(at.x, at.z, 0.02), rad_to_deg(yaw), "Look at what it swallowed", _goods(3))
	if guarded:
		camp("Scavengers", on(at.x, at.z, 0.4), _foes(4), int(spec.level) + 1, 7.0)


## A mast that still sends, to nobody.
func _mast(at: Vector3, guarded: bool) -> void:
	zone("Mast", at, 1000.0)
	var tall := rng.randf_range(22.0, 34.0)
	for i in 3:
		var way := TAU * i / 3.0
		var foot := on(at.x + cos(way) * 3.0, at.z + sin(way) * 3.0, -0.3)
		bar(foot, at + Vector3(cos(way) * 0.3, tall, sin(way) * 0.3), 0.3, metal)
		solid_round(foot, 0.3, 4.0)
		for k in 5:
			var t := (k + 1) / 6.0
			var next := TAU * (i + 1) / 3.0
			var a := foot.lerp(at + Vector3(cos(way) * 0.3, tall, sin(way) * 0.3), t)
			var b := on(at.x + cos(next) * 3.0, at.z + sin(next) * 3.0, -0.3).lerp(at + Vector3(cos(next) * 0.3, tall, sin(next) * 0.3), t)
			bar(a, b, 0.12, metal)
	ball(at + Vector3(0, tall + 0.4, 0), 0.5, paint(Color(1.0, 0.25, 0.2), 6.0))
	light(at + Vector3(0, tall + 0.4, 0), Color(1.0, 0.3, 0.25), 4.0, 30.0)
	job(func(data: Dictionary) -> void:
		var dish := Node3D.new()
		dish.position = at + Vector3(0, tall * 0.72, 0)
		data.node.add_child(dish)
		var plate := MeshInstance3D.new()
		plate.mesh = CylinderMesh.new()
		plate.mesh.top_radius = 2.6
		plate.mesh.bottom_radius = 0.4
		plate.mesh.height = 0.9
		plate.rotation_degrees.x = 62
		plate.position = Vector3(0, 0, 1.4)
		plate.material_override = metal
		dish.add_child(plate)
		sway(dish, 16.0))
	hum("spaceEngineSmall_002", at + Vector3(0, 2, 0), -10.0, 26.0, 1.9)
	block(at + Vector3(0, 0.55, 0), Vector3(1.5, 1.1, 1.5), metal)
	cache("MastBox", on(at.x + 1.9, at.z + 1.9, 0.02), 45, "Open the relay's spares", _goods(3))
	if guarded:
		camp("Listeners", on(at.x, at.z + 5.0, 0.4), _foes(3, true), int(spec.level) + 1, 5.0)


## Crystals, and the best ore of the world between them.
func _hollow(at: Vector3, guarded: bool) -> void:
	zone("Hollow", at, 360.0)
	for i in 9:
		var way := TAU * i / 9.0 + rng.randf_range(-0.15, 0.15)
		var foot := on(at.x + cos(way) * rng.randf_range(8.5, 11.5), at.z + sin(way) * rng.randf_range(8.5, 11.5))
		crystals(foot, rng.randi_range(4, 7), rng.randf_range(2.6, 7.0), look.glow, 0.7, rng.randi() % 9999, i % 3 == 0)
	var ore: String = {"heat": "cobalt_deposit", "cold": "cryo_deposit", "toxic": "lumen_growth"}.get(str(spec.hazard), "lunite_deposit")
	for i in 5:
		var way := TAU * i / 5.0
		var foot := on(at.x + cos(way) * 4.6, at.z + sin(way) * 4.6)
		var turn := rng.randf() * 360.0
		if absf(foot.y - at.y) < 2.2:
			resource(ore, foot, turn)
	light(at + Vector3(0, 2.5, 0), look.glow, 2.4, 16.0)
	if guarded:
		camp("Hollow", on(at.x, at.z, 0.4), _foes(4), int(spec.level) + 1, 5.0)


## Arches of rock that the wind has cut, high enough to fly through.
func _arches(at: Vector3, guarded: bool) -> void:
	zone("Arches", at, 700.0)
	var yaw := rng.randf() * TAU
	for i in 3:
		var foot := at + Basis(Vector3.UP, yaw) * Vector3((i - 1) * 9.0, 0, (i - 1) * 3.0)
		foot.y = site.height(foot.x, foot.z) - 1.0
		var wide := rng.randf_range(7.5, 10.5)
		var tall := rng.randf_range(9.0, 17.0)
		var frame := Transform3D(Basis(Vector3.UP, yaw + rng.randf_range(-0.12, 0.12)), foot)
		arc(frame, tall, wide, -8, 188, rng.randf_range(2.2, 3.4), stone, rng.randf_range(0.6, 1.2), 13)
		for side in [-1.0, 1.0]:
			var leg := frame * Vector3(0, 0, side * wide * 0.98)
			solid_round(leg - Vector3(0, 1, 0), 1.6, 6.0)
	cache("UnderArch", on(at.x, at.z, 0.02), rad_to_deg(yaw), "Open the climber's pack", _goods(2))
	if guarded:
		camp("Arches", on(at.x, at.z, 0.4), _foes(3, true), int(spec.level) + 1, 5.0)


## A door in the ground, and a room below it that is older than the plants.
func _vault(at: Vector3, guarded: bool) -> void:
	zone("Vault", at, 360.0)
	var yaw := _yaw_to_pads(at)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var dark := paint(Color(0.02, 0.022, 0.03))
	block(at + turn * Vector3(0, 1.7, -2.0), Vector3(8.4, 5.2, 3.4), stone, yaw)
	block(at + turn * Vector3(0, 4.6, -2.0), Vector3(9.4, 0.8, 4.2), stone, yaw)
	block(at + turn * Vector3(0, 1.5, -0.24), Vector3(2.8, 3.2, 0.14), dark, yaw, false)
	for side in [-1.0, 1.0]:
		tube(at + turn * Vector3(side * 2.3, -0.6, 0.3), 0.55, 5.2, stone, 0.88, true, 9)
		block(at + turn * Vector3(side * 1.55, 1.5, -0.12), Vector3(0.1, 3.0, 0.1), glow, yaw, false)
	light(at + turn * Vector3(0, 2.6, 2.4), look.glow, 2.6, 12.0)
	var middle := Vector3(at.x, -46.0, at.z)
	passage("VaultDoor", at + turn * Vector3(0, 1.4, 0.1), "Go down into the dark", middle + Vector3(0, 0.15, 10.0), 0.0, Vector3(2.8, 3.0, 0.9), yaw)
	zone("VaultRoom", middle, 50.0)
	var sides := rng.randi_range(6, 13)
	var reach := 12.6
	var wall := weathered(Color(0.22, 0.22, 0.25).lerp(look.steep, 0.35), Color(0.12, 0.12, 0.13), 0.1, 0.7, 0.1)
	tube(middle - Vector3(0, 0.5, 0), reach + 1.5, 0.5, wall, 1.0, true, 40)
	tube(middle + Vector3(0, 8.0, 0), reach + 1.5, 0.5, wall, 1.0, true, 40)
	var span := 2.0 * reach * tan(PI / sides) + 0.7
	for i in sides:
		var way := TAU * i / sides + PI * 0.5
		var out := Vector3(cos(way), 0, sin(way))
		block(middle + out * (reach + 0.3) + Vector3(0, 4, 0), Vector3(span, 8.4, 0.6), wall, 90.0 - rad_to_deg(way))
		var edge := way + PI / sides
		tube(middle + Vector3(cos(edge), 0, sin(edge)) * (reach - 0.4), 0.55, 8.0, stone, 0.85, true, 10)
		if i > 0:
			block(middle + out * (reach - 0.05) + Vector3(0, 3.4, 0), Vector3(0.16, 3.6, 0.1), glow, 90.0 - rad_to_deg(way), false)
	block(middle + Vector3(0, 1.6, reach - 0.06), Vector3(2.8, 3.2, 0.14), dark, 0, false)
	passage("VaultOut", middle + Vector3(0, 1.4, reach - 0.3), "Back up into the light", on((at + turn * Vector3(0, 0, 3.4)).x, (at + turn * Vector3(0, 0, 3.4)).z, 0.15), yaw + 180.0, Vector3(2.8, 2.8, 0.9))
	# What they kept: rings that still turn, over a table.
	tube(middle, 2.2, 0.9, stone, 0.88, true, sides)
	ball(middle + Vector3(0, 3.6, 0), 0.8, glow)
	job(func(data: Dictionary) -> void:
		for i in 3:
			var hoop := MeshInstance3D.new()
			hoop.mesh = TorusMesh.new()
			hoop.mesh.outer_radius = 1.5 + i * 0.5
			hoop.mesh.inner_radius = 1.4 + i * 0.5
			hoop.position = middle + Vector3(0, 3.6, 0)
			hoop.rotation_degrees = Vector3(20 + i * 40, 0, i * 30)
			hoop.material_override = metal
			data.node.add_child(hoop)
			sway(hoop, [8.0, -13.0, 19.0][i])
		var probe := ReflectionProbe.new()
		probe.position = middle + Vector3(0, 4, 0)
		probe.size = Vector3(30, 9, 30)
		probe.interior = true
		probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		probe.ambient_color = (look.glow as Color).lerp(Color(0.6, 0.65, 0.75), 0.6)
		probe.ambient_color_energy = 0.55
		data.node.add_child(probe))
	light(middle + Vector3(0, 3.6, 0), look.glow, 4.5, 16.0, true)
	motes(middle + Vector3(0, 3, 0), Vector3(16, 6, 16), 50, Color(look.glow, 0.8), 0.05, 0.3, 0.2, 2.0, 7.0)
	hum("spaceEngineSmall_002", middle + Vector3(0, 3, 0), -9.0, 24.0, 0.45)
	sign_text(LEFT[rng.randi() % LEFT.size()], middle + Vector3(0, 0.5, 2.16), 0, 0.2, look.glow)
	cache("VaultHeart", middle + Vector3(0, 0.0, -5.6), 180, "Take what they locked away", _goods(5))
	if guarded:
		camp("Vault", middle + Vector3(0, 0.3, -4.0), _foes(3, true), int(spec.level) + 2, 4.0)


## Somebody who likes it here, and buys and sells whatever a freight bay holds.
func _trader() -> void:
	var at := on(18.0, -15.0)
	zone("Trader", at, 330.0)
	clear(18, -17, 9)
	prop("House_Cylinder", on(20.5, -21.0), 0)
	solid(on(20.5, -21.0, 1.8), Vector3(4.2, 3.6, 4.2))
	prop("SolarPanel_Ground", on(14.0, -22.0), 0)
	stall(18.0, -15.0, 0, Color(0.7, 0.42, 0.16), Color(0.86, 0.8, 0.66), [["Prop_Mug", 1.4, 0.0], ["Pickup_Jar", 0.45, 0.27], ["Prop_Ammo_Small", 0.9, 0.0]])
	var who: Array = [["Orla Venn", "F_Adventurer"], ["Tamsin Roe", "F_Worker"], ["Joss Aldane", "M_Adventurer"], ["Brother Eck", "M_Casual_Hoodie"], ["Mirela Stroud", "F_Casual"], ["Old Piet", "M_Worker"]][int(spec.seed) % 6]
	person(who[0], who[1], on(18.0, -16.1), 0, "Lone trader", {"lines": [
		"A ship. A whole ship. Sit down, do not touch the jars.",
		"I buy, I sell, I do not ask. The terminal beside me does the sums.",
		["The nights are long here. I have learned to like the quiet.", "People ask when I go home. This has a roof. It is home.", "If you build here, build where the ground is level. Then we are neighbours."][int(spec.seed) / 7 % 3]]})
	add_child(Console.make("TraderTerminal", -1, "market", "Trade with " + str(who[0]), Vector3(1.0, 1.8, 0.9), on(21.0, -14.2, 0.9)))
	prop("Prop_Computer", on(21.0, -14.2), 0)
	lamp(14.8, -13.0, Color(1.0, 0.78, 0.5))


## Signs above ground of what lies below: a spring, a vent, or ore that shows. Nothing here blocks the way.
func _riches() -> void:
	for spot: Dictionary in preload("res://game/riches.gd").spots(site.site_id):
		var foot := on(spot.at.x, spot.at.y)
		if Vector2(foot.x, foot.z).length() > site.rim() - 50.0 or (look.has("sea") and foot.y < float(look.sea) + 0.3):
			continue
		zone("Rich%d %d" % [int(foot.x), int(foot.z)], foot, 200.0)
		match str(spot.kind):
			"water":
				tube(foot - Vector3(0, 0.12, 0), 1.7, 0.18, stone, 0.9, false, 14)
				water(foot + Vector3(0, 0.08, 0), 1.35, Color(0.25, 0.6, 0.8), 0.25)
			"gas":
				tube(foot - Vector3(0, 0.3, 0), 0.9, 0.6, stone, 0.55, false, 9)
				motes(foot + Vector3(0, 1.6, 0), Vector3(0.7, 0.6, 0.7), 16, Color(0.85, 0.95, 0.75, 0.16), 0.7, 0.9, 0.3, 0.6, 4.0)
			_:
				for i in 3:
					var way := TAU * i / 3.0 + foot.x
					ball(foot + Vector3(cos(way) * 0.7, 0.05, sin(way) * 0.7), 0.42, stone)
					ball(foot + Vector3(cos(way) * 0.62, 0.3, sin(way) * 0.62), 0.16, glow)


## Groups that belong to nothing but the land.
func _nests() -> void:
	for i in 6:
		camp("Wild%d" % i, _spot(5.0, 80.0 + i * 55.0, 150.0 + i * 75.0) + Vector3(0, 0.4, 0), _foes(3 + i % 3), int(spec.level), 7.0)


# --- plants --------------------------------------------------------------------------------------------

func _flora() -> void:
	var species := []
	for i in int(kind.species):
		var tone: Color = (look.plant as Color).lerp(look.plant_two, rng.randf())
		species.append({
			"style": ["cap", "ball", "spikes", "fronds", "bulbs"][0 if bool(kind.get("caps", false)) and i < 3 else rng.randi() % 5], "tall": rng.randf_range(1.6, 5.5) * (1.9 if bool(kind.get("caps", false)) and i == 0 else 1.0),
			"stem": paint(tone.darkened(0.35), 0.0, 0.0, 0.9), "leaf": paint(Color.from_hsv(fposmod(tone.h + rng.randf_range(-0.12, 0.12), 1.0), tone.s, tone.v), 0.0, 0.0, 0.7),
			"lit": paint((look.glow as Color).lerp(tone, rng.randf_range(0.0, 0.5)), rng.randf_range(0.6, 2.2)), "lean": rng.randf_range(0.0, 0.35), "count": rng.randi_range(4, 8), "species": i,
		})
	if not species.is_empty():
		var near := int(kind.plants) * 2 / 3
		var each := 5 + int(kind.plants) / 11
		var grove := Vector2.ZERO
		var main: Dictionary = species[0]
		for i in near + each * 28: # some round the pads, the rest in groves with open land between them to drive through
			var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(38.0, 150.0)
			var one: Dictionary = species[rng.randi() % species.size()]
			if i >= near:
				if (i - near) % each == 0:
					grove = _anywhere(150.0)
					main = one
				way = grove + way.normalized() * sqrt(rng.randf()) * (9.0 + each * 1.1)
				one = main if rng.randf() < 0.65 else one
			var size := rng.randf_range(0.6, 1.25)
			var turn := rng.randf() * TAU
			if way.length() > site.rim() - 45.0 or not _free(way):
				continue
			_tile(way)
			_grow(one, on(way.x, way.y, -0.1), size, turn)
			await site.breathe()
	for i in int(kind.get("crystals", 5)) * 4:
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(48.0, 135.0) if i % 4 == 0 else _anywhere(130.0)
		var tall := rng.randf_range(1.6, 8.0 if kind.has("crystals") else 3.0)
		var seed_value := rng.randi() % 9999
		if way.length() < site.rim() - 45.0 and _free(way):
			_tile(way)
			crystals(on(way.x, way.y), 5, tall, look.glow, 0.55, seed_value, i % 4 == 0)


func _free(way: Vector2) -> bool:
	if absf(way.x + 63.0) < 16.0 and absf(way.y - 25.0) < 24.0 or way.distance_to(Vector2(13.5, 3.0)) < 5.0:
		return false
	if absf(way.x) < 66.0 and absf(way.y - 26.0) < 22.0:
		return false
	if look.has("sea") and site.height(way.x, way.y) < float(look.sea) + 0.2:
		return false
	if _plots.any(func(one: Vector3) -> bool: return Vector2(one.x, one.y).distance_to(way) < one.z + 1.0):
		return false
	return not _spots.any(func(one: Vector3) -> bool: return Vector2(one.x, one.z).distance_to(way) < 15.0)


## A tree of the nature pack with low growth round its foot, or only the low growth.
func _plant(species: int, foot: Vector3, size: float, turn: float, tree: bool) -> void:
	job(func(data: Dictionary) -> void:
		for one: Array in Flora.grow(str(spec.wild), species, foot, size, turn, look.plant, look.plant_two, tree):
			var at: Transform3D = one[1]
			if one[2] != Vector2.ZERO:
				at.origin.y = site.height(at.origin.x, at.origin.z) - 0.05
			_batch(data, "%s %d" % [one[3], one[0].get_instance_id()], one[0], at))


func _grow(one: Dictionary, foot: Vector3, size: float, turn: float) -> void:
	var tall: float = one.tall * size
	var lean := Vector3(cos(turn), 0, sin(turn)) * float(one.lean) * tall
	var top := foot + Vector3(0, tall, 0) + lean
	var real := Flora.has(str(spec.wild)) and not (str(one.style) == "cap" and bool(kind.get("caps", false)))
	if real:
		_plant(int(one.species), foot, tall / 3.4, turn, tall > 2.2)
	match "" if real else str(one.style):
		"cap": # a mushroom
			bar(foot, foot + Vector3(0, tall * 0.55, 0) + lean * 0.35, tall * 0.15, one.stem)
			bar(foot + Vector3(0, tall * 0.5, 0) + lean * 0.32, top, tall * 0.11, one.stem)
			tube(top - Vector3(0, tall * 0.07, 0), tall * 0.52, tall * 0.26, one.leaf, 0.3, false, 18)
			tube(top - Vector3(0, tall * 0.1, 0), tall * 0.44, tall * 0.04, one.lit, 1.1, false, 18)
		"ball":
			bar(foot, top, tall * 0.07, one.stem)
			puff(top, tall * 0.3, one.leaf)
			for i in int(one.count):
				var way := TAU * i / int(one.count) + turn
				ball(top + Vector3(cos(way) * 0.27, sin(i * 2.0) * 0.12, sin(way) * 0.27) * tall, tall * 0.05, one.lit)
		"spikes":
			for i in int(one.count):
				var way := TAU * i / int(one.count) + turn
				var out := Vector3(cos(way) * 0.42, 0.55 + 0.4 * absf(sin(i * 1.9)), sin(way) * 0.42) * tall
				bar(foot, foot + out, tall * 0.07, one.leaf)
				ball(foot + out, tall * 0.045, one.lit)
		"fronds":
			for i in int(one.count):
				var way := TAU * i / int(one.count) + turn
				var knee := foot + Vector3(cos(way) * 0.22, 0.75, sin(way) * 0.22) * tall
				bar(foot, knee, tall * 0.055, one.stem)
				bar(knee, foot + Vector3(cos(way) * 0.7, 0.5, sin(way) * 0.7) * tall, tall * 0.075, one.leaf)
		"bulbs":
			for i in int(one.count):
				var t := float(i + 1) / int(one.count)
				ball(foot + Vector3(0, tall * t * 0.9, 0) + lean * t, tall * 0.17 * (1.15 - t * 0.7), one.leaf if i % 2 == 0 else one.lit)
	if tall > 2.2:
		solid_round(foot, maxf(0.16, tall * 0.08), minf(tall, 4.0))


# --- animals and air ---------------------------------------------------------------------------------

func _fauna() -> void:
	for i in int(kind.beasts) * 4:
		var shape: String = ["puff", "snail", "shell"][rng.randi() % 3]
		var tone := Color.from_hsv(rng.randf(), rng.randf_range(0.25, 0.7), rng.randf_range(0.5, 0.95))
		var way := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(24.0, 105.0) if i % 4 == 0 else _anywhere(110.0)
		if _free(way):
			critters(shape, way.x, way.y, rng.randi_range(2, 6), rng.randf_range(9.0, 18.0), tone, Color.from_hsv(fposmod(tone.h + 0.45, 1.0), 0.6, 0.9), rng.randf_range(0.6, 2.4), rng.randf_range(0.5, 1.4), rng.randf_range(3.0, 7.0), 0.5 if rng.randf() < 0.3 else 0.0)
	if int(kind.beasts) > 1:
		for i in rng.randi_range(3, 5):
			var over := _anywhere(20.0)
			flock(Vector3(over.x, site.height(over.x, over.y) + rng.randf_range(18, 40), over.y), rng.randi_range(6, 18), rng.randf_range(35.0, 80.0), rng.randf_range(0.9, 2.2), Color.from_hsv(rng.randf(), 0.4, 0.95), "gull", rng.randf_range(6.0, 11.0), rng.randf_range(3.0, 9.0), 1.0)
	if str(spec.wild) == "dunes":
		var from := Vector2.from_angle(rng.randf() * TAU) * 100.0
		var to := from.rotated(rng.randf_range(0.4, 0.6))
		great_worm(on(from.x, from.y, -5.0), on(to.x, to.y, -5.0), 22.0, rng.randf_range(2.0, 3.6), 170.0, 13.0, float(int(spec.seed) % 160))


func _sky() -> void:
	zone("Sky", Vector3.ZERO, 1500.0)
	if rng.randf() < 0.55: # a neighbour that fills part of the sky
		var way := rng.randf_range(-2.4, -0.7)
		var tone := Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.7), rng.randf_range(0.4, 0.8))
		sky_globe(Vector3(cos(way) * 1900.0, rng.randf_range(480.0, 1100.0), sin(way) * 1900.0), rng.randf_range(120.0, 440.0), [tone.darkened(0.4), tone, tone.lightened(0.4), tone.lightened(0.2), Color(1.0, 0.95, 0.9)], Vector3(0.5, 0.5, 0.6).normalized(), 0.2, 1.0 if rng.randf() < 0.5 else 0.0, Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-30, 30)))
	var dust := (look.horizon as Color).lightened(0.3).lerp(look.glow, 0.25)
	if str(spec.hazard) == "cold" and str(spec.wild) != "husk":
		dust = Color(1, 1, 1)
	sky = {"sound": kind.sound, "every": 460.0, "lasts": 130.0, "offset": float(int(spec.seed) % 300), "wind": Vector3(rng.randf_range(-6, 6), -0.6 if str(spec.hazard) == "cold" else 0.6, rng.randf_range(-5, 5)) * (0.4 + float(kind.storm)), "color": Color(dust, 0.85),
		"grains": int(kind.grains), "grain": Vector2(0.026, 0.026), "glow": 1.8 if str(spec.wild) in ["scorched", "fungal", "shard"] else 0.9, "thick": 1.0 + float(kind.storm) * 1.6, "always": 0.25 if int(kind.grains) > 0 else 0.0}
