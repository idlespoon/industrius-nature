extends Node3D

const CharacterVisual = preload("res://scenes/player/character_visual.gd")
const GearVisual = preload("res://scenes/player/gear_visual.gd")
const Attention = preload("res://scenes/npc/attention.gd")
## Work clothes by slot: head, chest, arms, legs. Townspeople leave their helmets off.
const SUITS := [",nomad,nomad,nomad", ",lifeline,,lifeline", ",voidwalker,voidwalker,", ",luminar,,nomad"]

@export var prompt_text := "Talk"
@export var max_range := 3.2
@export var npc_id := "quartermaster"
@export var display_name := "Mara"
@export var dialogue_style := "choices"
@export var model_id := "regular_female"
@export var skin_id := "fair"
@export var hair_id := "female_bob"
@export var opens_bank := false

var _anim: AnimationPlayer


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("town_npc")
	_ensure_body()
	_anim = CharacterVisual.rebuild(self, model_id, skin_id, hair_id, "player")
	if _anim:
		CharacterVisual.play_locomotion(_anim, 0, "", false)
	GearVisual.apply(self, SUITS[absi(npc_id.hash()) % SUITS.size()])
	CharacterVisual.align_soles(self)
	_ensure_nameplate()
	prompt_text = "Talk to %s" % display_name


func can_reach(from_position: Vector3) -> bool:
	return global_position.distance_to(from_position) <= max_range


func focus_point() -> Vector3:
	return global_position + Vector3(0.0, 1.4, 0.0)


func dialogue_payload() -> Dictionary:
	return {
		"npc_id": npc_id,
		"name": display_name,
		"style": dialogue_style,
		"opens_bank": opens_bank,
		"lines": _lines(),
		"choices": _choices(),
	}


@rpc("any_peer", "reliable", "call_remote")
func request_interact() -> void:
	if not multiplayer.is_server():
		return
	_open_for(multiplayer.get_remote_sender_id())


func apply_interact_for_test(peer_id: int, from_position: Vector3) -> bool:
	if peer_id <= 1 or not can_reach(from_position):
		return false
	_open_for(peer_id)
	return true


func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player == null or not can_reach(player.global_position):
		return
	if Journal.active:
		Journal.talk(player, npc_id, "", _journal_extras())
		return
	if player.has_method("client_open_dialogue"):
		player.client_open_dialogue.rpc_id(peer_id, dialogue_payload())


## Choices this character has besides quests and talk.
func _journal_extras() -> Array:
	match npc_id:
		"banker":
			return [{"id": "bank", "label": "Open the bank"}]
		"quartermaster":
			return [{"id": "craft", "label": "Show me what I can make by hand"}]
	return []


func _player_for(peer_id: int) -> Node:
	for node in get_tree().get_nodes_in_group("player"):
		if int(node.get("owner_peer_id")) == peer_id:
			return node
	return null


func _ensure_body() -> void:
	if get_node_or_null("Visual") == null:
		var visual := Node3D.new()
		visual.name = "Visual"
		visual.position.y = 0.0
		add_child(visual)
	Attention.attach(self, get_node("Visual"))
	if get_node_or_null("Body") == null:
		var body := StaticBody3D.new()
		body.name = "Body"
		body.collision_layer = 5
		body.collision_mask = 0
		add_child(body)
		var shape := CollisionShape3D.new()
		shape.name = "Shape"
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.35
		capsule.height = 1.7
		shape.shape = capsule
		shape.position = Vector3(0.0, 0.85, 0.0)
		body.add_child(shape)


func _ensure_nameplate() -> void:
	if get_node_or_null("Nameplate") != null:
		return
	var plate := Label3D.new()
	plate.name = "Nameplate"
	plate.text = display_name
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.font_size = 28
	plate.outline_size = 6
	plate.pixel_size = 0.006
	plate.position = Vector3(0.0, 2.05, 0.0)
	add_child(plate)


func _lines() -> PackedStringArray:
	match dialogue_style:
		"pages":
			return PackedStringArray([
				"The outpost pad is marked south of the sign.",
				"Craft a crate or workbench kit in your inventory, then place it on a foundation.",
				"Press {quests} to read the quest objectives. The chest needs planks, fasteners, bricks, plates, and a machine frame.",
			])
		"topics":
			return PackedStringArray([
				"Ask about kits, the chest, or the bank.",
			])
		_:
			return PackedStringArray([
				"Need a workbench kit or a storage crate? I can point you at the recipes.",
			])


func _choices() -> Array:
	match dialogue_style:
		"topics":
			return [
				{"id": "kits", "label": "How do I make placeable objects?"},
				{"id": "quest", "label": "What does the outpost quest need?"},
				{"id": "bank", "label": "Open the bank"},
				{"id": "bye", "label": "Goodbye"},
			]
		"pages":
			return [
				{"id": "next", "label": "Continue"},
				{"id": "bye", "label": "Close"},
			]
		_:
			return [
				{"id": "craft", "label": "Show inventory crafting"},
				{"id": "place", "label": "How do I place and pick up objects?"},
				{"id": "bye", "label": "Goodbye"},
			]
