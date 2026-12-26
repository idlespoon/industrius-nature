extends Node

## Puts the story into the world: characters, screens, puzzles, hidden things and rare deposits. The same
## on the server and on every computer. A plain Node, so that hiding the valley does not hide it.
## Hand-made places can move anything here with a Marker3D in group "quest_anchor" and a metadata text
## "anchor": a spot's id, a character's id, or one of giver, vendor, board, secret_1 to secret_3.

const Story = preload("res://game/quests/story.gd")
const Galaxy = preload("res://game/galaxy.gd")
const Spot = preload("res://scenes/quests/quest_spot.gd")
const QuestNpc = preload("res://scenes/quests/quest_npc.gd")
const AnomalyView = preload("res://scenes/quests/anomaly_view.gd")
const Place = preload("res://scenes/places/place.gd")
const Art = preload("res://game/art.gd")
const PEOPLE := "res://assets/scifi_runtime/worlds/people/%s.gltf"
const Hud = preload("res://scenes/quests/journal_hud.gd")
const Resource_ = preload("res://scenes/world/resource_node.tscn")
const ENCOUNTER := "res://scenes/enemies/encounter.gd"
const SHOW_RANGE := 420.0

var world: Node3D
var _hosts := {} # site id -> Node3D
var _anchors := {} # site id -> {name: Transform3D}
var _settle: Array[Node3D] = [] # valley things that still need to find the floor
var _wait := 4
var _check := 0.0


func _ready() -> void:
	world = get_parent()
	for site: String in Galaxy.SITES:
		if Galaxy.is_wild(site):
			continue
		var host := Node3D.new()
		host.name = "At_" + site
		host.position = Galaxy.SITES[site].at
		add_child(host)
		_hosts[site] = host
		_anchors[site] = {}
	for mark in get_tree().get_nodes_in_group("quest_anchor"):
		if mark is Node3D and world.is_ancestor_of(mark):
			var site := Galaxy.site_at(mark.global_position)
			if _anchors.has(site):
				_anchors[site][str(mark.get_meta("anchor", ""))] = mark.global_transform.orthonormalized()
	for id: String in Story.SPOTS:
		_add_spot(id)
	for id: String in Story.NPCS:
		_add_npc(id)
	for site: String in Story.DEPOSITS:
		_add_deposits(site)
	if ResourceLoader.exists(ENCOUNTER):
		for id: String in Story.CAMPS:
			_add_camp(id)
	Journal.anomalies.add_camps(_hosts)
	Journal.rifts.add_places(_hosts, self)
	Journal.homestead.add_places(_hosts)
	Journal.guardians.add_places(self)
	Journal.origins.add_places(self)
	if DisplayServer.get_name() != "headless" and Session.mode != "server":
		for site: String in Journal.anomalies.SITES:
			var view := AnomalyView.new()
			view.name = "Anomaly"
			view.site = site
			_hosts[site].add_child(view)
		_dress_valley()
		var hud := Hud.new()
		hud.name = "JournalHud"
		add_child(hud)
		var scanner: CanvasLayer = load("res://scenes/quests/scanner_hud.gd").new()
		scanner.name = "ScannerHud"
		add_child(scanner)
		var people: CanvasLayer = load("res://scenes/quests/company_hud.gd").new()
		people.name = "CompanyHud"
		add_child(people)
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		_ask_for_state()


## The valley's own characters were made before there were clothes.
func _dress_valley() -> void:
	for npc in get_tree().get_nodes_in_group("town_npc"):
		var path: String = PEOPLE % str(Story.VALLEY_LOOKS.get(str(npc.get("npc_id")), ""))
		if not world.is_ancestor_of(npc) or not Story.VALLEY_LOOKS.has(str(npc.get("npc_id"))) or not ResourceLoader.exists(path):
			continue
		var visual: Node3D = npc.get_node("Visual")
		for child in visual.get_children():
			child.queue_free()
		var body := Art.place(visual, path, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
		Place.animate(body, ["Idle", "Idle_Neutral"])


func _ask_for_state() -> void:
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		await multiplayer.connected_to_server
	for _try in 12:
		if not is_inside_tree():
			return
		# The journal can come by itself. Anomalies only come to those who ask.
		if not Journal.mine.is_empty() and not Journal.anomalies.here.is_empty():
			return
		var peer := multiplayer.multiplayer_peer
		if peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			Journal.request_state.rpc_id(1)
		await get_tree().create_timer(1.0).timeout


func _hand_made(site: String) -> bool:
	return ResourceLoader.exists("res://scenes/places/%s.tscn" % site)


## Moves a node to its anchor, or to its place from the story with its feet on the ground.
func _put(node: Node3D, site: String, names: Array, at: Vector2, y := 0.0) -> void:
	for wanted: String in names:
		if _anchors[site].has(wanted):
			node.transform = (_hosts[site] as Node3D).transform.affine_inverse() * (_anchors[site][wanted] as Transform3D)
			return
	var base: Vector3 = Galaxy.SITES[site].at
	node.position = Vector3(at.x, 0, at.y)
	if site == "industria":
		node.position.y = y
		_settle.append(node)
	elif world.has_method("ground_height"):
		node.position.y = world.ground_height(site, base.x + at.x, base.z + at.y) - base.y


func _add_spot(id: String) -> void:
	var spec: Dictionary = Story.SPOTS[id]
	var node: Node3D = Spot.new()
	node.setup(id)
	var site := str(spec.site)
	var names := [id]
	if spec.has("anchor"):
		names.append(str(spec.anchor))
	elif str(spec.kind) == "board":
		names.append("board")
	elif str(spec.kind) == "echo":
		names.append("secret_" + id.right(1))
	_put(node, site, names, spec.at, float(spec.get("y", 2.0)))
	if spec.has("point"):
		node.position = spec.point
	node.position.y += float(spec.get("lift", 0.0))
	_hosts[site].add_child(node)
	Journal.spots[id] = node


func _add_npc(id: String) -> void:
	var spec: Dictionary = Story.NPCS[id]
	var site := str(spec.site)
	var npc: Node3D = QuestNpc.new()
	npc.name = "Npc_" + id
	npc.npc_id = id
	npc.display_name = str(spec.name)
	npc.role = str(spec.role)
	npc.look = PEOPLE % str(spec.look)
	npc.rotation_degrees.y = float(spec.get("yaw", 0.0))
	_put(npc, site, [id, str(spec.anchor)], spec.at)
	if spec.has("instead"):
		_take_over(npc, site, str(spec.instead))
	_hosts[site].add_child(npc)


## Stands where a resident of a place stood, and sends the resident home.
func _take_over(npc: Node3D, site: String, who: String) -> void:
	for other in get_tree().get_nodes_in_group("town_npc"):
		if other is Node3D and world.is_ancestor_of(other) and str(other.get("display_name")) == who and Galaxy.site_at(other.global_position) == site:
			npc.transform = (_hosts[site] as Node3D).transform.affine_inverse() * (other as Node3D).global_transform.orthonormalized()
			npc.look = other.look
			npc.pose_name = other.pose_name
			other.queue_free()
			return


func _add_deposits(site: String) -> void:
	var ground: Node3D = world.get("sites").get(site) if world.get("sites") is Dictionary else null
	if ground == null or not ground.has_method("_free_spot"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("deposits " + site)
	var taken: Array[Vector2] = []
	for id: String in Story.SPOTS:
		if str(Story.SPOTS[id].site) == site:
			var at: Vector3 = Journal.spots[id].position
			taken.append(Vector2(at.x, at.z))
	for kind: String in Story.DEPOSITS[site]:
		for i in int(Story.DEPOSITS[site][kind]):
			for _try in 12:
				var at: Vector3 = ground._free_spot(rng, 66.0, 130.0)
				if at == Vector3.INF or taken.any(func(t: Vector2) -> bool: return t.distance_to(Vector2(at.x, at.z)) < 7.0):
					continue
				taken.append(Vector2(at.x, at.z))
				var node := Resource_.instantiate()
				node.name = "%s_%d" % [kind, i]
				node.entity_id = "%s_%s_%d" % [site, kind, i]
				node.resource_id = kind
				node.position = at
				_hosts[site].add_child(node)
				break


func _add_camp(id: String) -> void:
	var spec: Dictionary = Story.CAMPS[id]
	var site := str(spec.site)
	if _hand_made(site):
		return
	var camp: Node3D = load(ENCOUNTER).new()
	camp.name = "Camp_" + id
	var members: Array[String] = []
	members.assign(spec.members)
	camp.members = members
	camp.level = int(spec.level)
	camp.radius = float(spec.radius)
	camp.respawn_sec = float(spec.get("respawn", 150.0))
	_put(camp, site, [id], spec.at, float(spec.get("y", 2.0)))
	_hosts[site].add_child(camp)


func _physics_process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	# The valley was made by hand, so the floor is found by looking down once physics is running.
	var space := world.get_world_3d().direct_space_state
	for node in _settle:
		var from := node.global_position
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 40.0, 1)
		var skip: Array[RID] = []
		for body in node.find_children("*", "CollisionObject3D", true, false):
			skip.append(body.get_rid())
		query.exclude = skip
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			node.global_position = hit.position
		else:
			push_warning("%s found no floor below %s" % [node.name, from])
	_settle.clear()
	set_physics_process(false)


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or DisplayServer.get_name() == "headless":
		return
	_check = 0.5
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for site: String in _hosts:
		var host: Node3D = _hosts[site]
		var gap := camera.global_position - host.global_position
		host.visible = absf(gap.y) < 900.0 and Vector2(gap.x, gap.z).length() < SHOW_RANGE
		if host.visible and not host.has_meta("shown"):
			host.set_meta("shown", true)
			for child in host.get_children():
				if child.has_method("show_art"):
					child.show_art()
