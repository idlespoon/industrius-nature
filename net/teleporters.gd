extends Node

## Teleporter pads. A player places them aboard a ship, in a home or in a house, and steps from one to
## another. A pad belongs to who placed it, and only that person comes out of it until they open it to their
## group and company. The server decides everything here; clients only get the list when they use a pad.

const Galaxy = preload("res://game/galaxy.gd")
const DEF_ID := "teleporter"
const SHIP := "ship" # stands for the airlock of your own ship, which needs no pad
const WAIT_MS := 3000
const INDOORS := 300.0
const COLOR := Color(0.35, 0.9, 1.0)

var fleet: Node
var _next := {} # character id -> when they may go again


func setup(owner_fleet: Node) -> void:
	fleet = owner_fleet


func reset() -> void:
	_next.clear()


# --- pads --------------------------------------------------------------------------------------

func pads() -> Array:
	return get_tree().get_nodes_in_group("building").filter(func(p: Node) -> bool: return str(p.def_id) == DEF_ID and not p.is_queued_for_deletion())


func pad(entity_id: String) -> Node3D:
	for piece: Node3D in pads():
		if str(piece.entity_id) == entity_id:
			return piece
	return null


static func is_open(piece: Node) -> bool:
	return str(piece.permission_mode) != "PRIVATE"


func may_arrive(cid: String, piece: Node) -> bool:
	var owner_id := str(piece.owner_character_id)
	# In a house, whoever may not come in by the door does not come in by a pad either.
	var building: int = fleet.structures.index_at(piece.global_position)
	if building >= 0 and fleet.structures.level(building, cid) < fleet.Structures.GUEST:
		return false
	if cid == owner_id:
		return true
	if not is_open(piece):
		return false
	# By its path, because the journal also uses the fleet and they would wait for each other to load.
	var company := get_node("/root/Journal").company as Node
	var crew: String = company.crew_of(cid)
	var group: int = company.group_of(cid)
	return (not crew.is_empty() and bool(company.is_in_crew(owner_id, crew))) or (group != 0 and group == int(company.group_of(owner_id)))


## Name of the room around a point, and where that room is now.
func place_name(at: Vector3) -> PackedStringArray:
	var data: Dictionary = fleet.ship_at(at)
	if not data.is_empty():
		return PackedStringArray([str(data.name), _where(data)])
	var home: int = fleet.homes.index_at(at)
	if home >= 0:
		var record: Dictionary = fleet.homes.homes[home]
		return PackedStringArray(["%s's %s" % [record.owner_name, fleet.homes.spec(record).name], str(Galaxy.SITES[str(record.site)].name)])
	var site := Galaxy.site_at(at)
	var building: int = fleet.structures.index_at(at)
	if building >= 0:
		var found: Dictionary = fleet.structures.structures[building]
		return PackedStringArray([str(found.get("name", fleet.structures.spec(found).name)), str(Galaxy.SITES[str(found.site)].name)])
	return PackedStringArray(["A building", str(Galaxy.SITES[site].name) if Galaxy.SITES.has(site) else "Unknown place"])


func _where(data: Dictionary) -> String:
	if str(data.mode) == fleet.ORBIT:
		return "In orbit above %s" % Galaxy.SITES[str(data.site)].name
	return "In flight" if fleet.in_space(data) else "Docked at %s" % Galaxy.SITES[str(data.site)].name


## Why nobody can leave from or arrive at this point right now, or nothing.
func place_problem(at: Vector3) -> String:
	if at.y < INDOORS:
		return "A teleporter only works indoors."
	var data: Dictionary = fleet.ship_at(at)
	if not data.is_empty() and fleet.in_space(data):
		return "Teleporters are off while a ship is flying."
	return ""


func traveller_problem(player: Node3D) -> String:
	if not player.is_alive() or player.get("riding") != null:
		return "You can't use it right now."
	if player.server_in_fight():
		return "Teleporters don't lock on in a fight. Wait until it is over."
	if Time.get_ticks_msec() < int(_next.get(str(player.character_id), 0)):
		return "The pad is charging."
	return ""


## Everywhere this character could go from a pad.
func destinations(cid: String, from_id: String) -> Array:
	var out := []
	var mine: Dictionary = fleet.ship_of(cid)
	if not mine.is_empty():
		out.append({"id": SHIP, "name": "%s, airlock" % mine.name, "note": _where(mine), "problem": place_problem(fleet.origin(mine))})
	for piece: Node3D in pads():
		if str(piece.entity_id) == from_id or not may_arrive(cid, piece):
			continue
		var words := place_name(piece.global_position)
		var friend := "" if str(piece.owner_character_id) == cid else "  |  a friend's pad"
		out.append({"id": str(piece.entity_id), "name": words[0], "note": words[1] + friend, "problem": place_problem(piece.global_position)})
	return out


# --- orders, on the server ---------------------------------------------------------------------

func show_panel(player: Node3D, piece: Node3D, said := "") -> void:
	var peer_id := int(player.owner_peer_id)
	if not fleet._remote(peer_id):
		return
	var cid := str(player.character_id)
	var problem := place_problem(piece.global_position)
	fleet._open_service.rpc_id(peer_id, "teleport", {
		"slot": -1, "site": "", "credits": Economy.credits_of(peer_id), "said": said if not said.is_empty() else problem,
		"pad": str(piece.entity_id), "mine": str(piece.owner_character_id) == cid, "open": is_open(piece),
		"places": destinations(cid, str(piece.entity_id)),
	})


@rpc("any_peer", "reliable", "call_remote")
func request_travel(from_id: String, to_id: String) -> void:
	if multiplayer.is_server():
		travel(fleet.player_of(multiplayer.get_remote_sender_id()), from_id, to_id)


@rpc("any_peer", "reliable", "call_remote")
func request_open(pad_id: String, open: bool) -> void:
	if multiplayer.is_server():
		set_open(fleet.player_of(multiplayer.get_remote_sender_id()), pad_id, open)


## Returns nothing when the player went, or why not.
func travel(player: Node3D, from_id: String, to_id: String) -> String:
	if player == null or not fleet.active:
		return "nobody"
	var from := pad(from_id)
	if from == null or not from.can_reach(player.global_position) or absf(from.global_position.y - player.global_position.y) > 3.0:
		return "Stand by the pad."
	var cid := str(player.character_id)
	var problem := traveller_problem(player)
	if problem.is_empty():
		problem = place_problem(from.global_position)
	var data: Dictionary = fleet.ship_of(cid)
	var to: Node3D = null
	if problem.is_empty() and to_id != SHIP:
		to = pad(to_id)
		if to == null or to == from or not may_arrive(cid, to):
			problem = "That pad does not answer."
	if problem.is_empty() and to_id == SHIP and data.is_empty():
		problem = "You have no ship."
	if problem.is_empty():
		problem = place_problem(to.global_position if to != null else fleet.origin(data))
	var spot := Vector3.INF
	if problem.is_empty() and to != null:
		spot = free_spot(to, player)
		if not spot.is_finite():
			problem = "Something stands on that pad."
	if not problem.is_empty():
		show_panel(player, from, problem)
		return problem
	_next[cid] = Time.get_ticks_msec() + WAIT_MS
	_flash(from.global_position)
	if to == null:
		fleet.board_at_airlock(player, data)
	else:
		fleet.move_player(player, spot, deg_to_rad(float(to.yaw_deg)))
	_flash(player.global_position)
	return ""


## Room to stand on a pad, or close to it when somebody is in the way.
func free_spot(piece: Node3D, player: Node3D) -> Vector3:
	var foot := piece.global_position + Vector3(0, 0.05 - float(BuildingRegistry.get_def(DEF_ID).size.y) * 0.5, 0)
	var body := CapsuleShape3D.new()
	body.radius = 0.32
	body.height = 1.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.exclude = [player.get_rid()] if player is CollisionObject3D else []
	var space := piece.get_world_3d().direct_space_state
	for step in 9:
		var aside := Vector3.ZERO if step == 0 else Vector3(1.0, 0, 0).rotated(Vector3.UP, TAU * step / 8.0)
		var at := foot + aside
		# The room is measured from the pad, so nobody comes out behind a wall.
		if step > 0 and not space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3(0, 1.0, 0), at + Vector3(0, 1.0, 0))).is_empty():
			continue
		query.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.0, 0))
		if space.intersect_shape(query, 1).is_empty():
			return at
	return Vector3.INF


func set_open(player: Node3D, pad_id: String, open: bool) -> bool:
	var piece := pad(pad_id)
	if player == null or piece == null or str(piece.owner_character_id) != str(player.character_id) or not piece.can_reach(player.global_position):
		return false
	piece.permission_mode = "PUBLIC" if open else "PRIVATE"
	Construction._sync_piece(piece)
	Persist.mark_world_dirty()
	show_panel(player, piece, "Your group and company can come here now." if open else "Only you can come here now.")
	return true


func _flash(at: Vector3) -> void:
	if fleet._online():
		_show_flash.rpc(at)


@rpc("authority", "unreliable", "call_remote")
func _show_flash(at: Vector3) -> void:
	var me: Node3D = fleet.player_of(multiplayer.get_unique_id())
	if fleet.world == null or me == null:
		return
	var Fx := preload("res://scenes/combat/combat_fx.gd")
	Fx.sound("forceField_001", at, -6.0)
	var column := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.7
	mesh.bottom_radius = 0.7
	mesh.height = 2.4
	mesh.cap_top = false
	mesh.cap_bottom = false
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(COLOR, 0.6)
	mesh.material = glow
	column.mesh = mesh
	column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fleet.world.add_child(column)
	column.global_position = at + Vector3(0, 1.2, 0)
	var tween := column.create_tween().set_parallel()
	tween.tween_property(glow, "albedo_color:a", 0.0, 0.7)
	tween.tween_property(column, "scale", Vector3(0.15, 1.5, 0.15), 0.7)
	tween.chain().tween_callback(column.queue_free)
