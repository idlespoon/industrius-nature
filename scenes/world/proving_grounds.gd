extends "res://scenes/world/test_range.gd"

## A combat arena with every kind of enemy, cover and a quiet middle. Start it with --world proving.

const Encounter = preload("res://scenes/enemies/encounter.gd")
const Climbing = preload("res://scenes/player/climbing.gd")
const CAMPS: Array[Dictionary] = [
	{"name": "CampDrones", "at": Vector3(0, 0, -26), "level": 1, "members": ["watcher", "watcher", "stinger"]},
	{"name": "CampAliens", "at": Vector3(-32, 0, -20), "level": 1, "members": ["skitter", "skitter", "skitter", "gnasher", "drifter_moth"]},
	{"name": "CampRaiders", "at": Vector3(32, 0, -22), "level": 2, "members": ["raider", "raider", "raider_gunner"]},
	{"name": "CampWalkers", "at": Vector3(-46, 0, 14), "level": 3, "members": ["strider", "shellback", "watcher:elite"]},
	{"name": "CampRaptors", "at": Vector3(48, 0, 12), "level": 4, "members": ["raptor", "raptor", "raptor:elite"]},
	{"name": "CampSyndicate", "at": Vector3(30, 0, -60), "level": 5, "members": ["enforcer", "enforcer", "syndicate_trooper", "void_adept"]},
	{"name": "CampBrood", "at": Vector3(-34, 0, -60), "level": 5, "members": ["brood_giant", "gnasher", "gnasher"]},
	{"name": "CampSiege", "at": Vector3(0, 0, -70), "level": 6, "members": ["mech_siege:boss", "mech_scout"]},
	{"name": "CampTrilobite", "at": Vector3(0, 0, 60), "level": 6, "members": ["trilobite:boss"]},
]
const COVER: Array[Vector3] = [
	Vector3(-6, 0, -16), Vector3(7, 0, -18), Vector3(-26, 0, -12), Vector3(25, 0, -14), Vector3(-38, 0, 8), Vector3(40, 0, 6),
	Vector3(22, 0, -50), Vector3(-24, 0, -50), Vector3(-9, 0, -56), Vector3(10, 0, -58), Vector3(-10, 0, 46), Vector3(11, 0, 48),
]


## The open range is dressed for the wilds. This arena stays bare.
func _dress_range() -> void:
	pass


## No lane wall here: it would stand between the start and the camps.
func _build_solids() -> void:
	pass


func _build_enemies() -> void:
	for data in CAMPS:
		var camp := Encounter.new()
		camp.name = data.name
		camp.position = data.at
		camp.level = data.level
		camp.members.assign(data.members)
		camp.respawn_sec = 45.0
		camp.wake_range = 55.0
		add_child(camp)
	for i in COVER.size():
		_block("Cover%d" % i, COVER[i], Vector3(3.6, 1.5, 0.8), i * 0.7)
	# To try climbing: something to vault, something to pull up to, something too high, and a tower with a ladder.
	_block("ClimbLow", Vector3(10, 0, 22), Vector3(3.0, 0.9, 0.6))
	_block("ClimbRock", Vector3(16, 0, 22), Vector3(3.4, 1.6, 3.4))
	_block("ClimbShelf", Vector3(28, 0, 22), Vector3(3.6, 2.6, 3.6))
	_block("ClimbHigh", Vector3(4, 0, 22), Vector3(4.0, 3.2, 0.4))
	_block("ClimbTower", Vector3(22, 0, 22), Vector3(3.6, 3.6, 3.6))
	Climbing.add_ladder(self, "TowerLadder", Vector3(22, 0, 23.86), 0.0, 3.6)


func _block(title: String, at: Vector3, size: Vector3, turn: float = 0.0) -> void:
	var wall := StaticBody3D.new()
	wall.name = title
	wall.position = at + Vector3.UP * size.y * 0.5
	wall.rotation.y = turn
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	wall.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.22, 0.25, 0.29)
	material.metallic = 0.5
	material.roughness = 0.5
	mesh.material_override = material
	wall.add_child(mesh)
	add_child(wall)


## The settlement's pale floor glares here, and nobody builds in an arena.
func _build_construction() -> void:
	super()
	get_node("Settlement/SettlementPad").queue_free()
