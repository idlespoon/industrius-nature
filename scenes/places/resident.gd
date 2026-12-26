extends "res://scenes/npc/town_npc.gd"

## Someone who lives in one of the places. Talks a few lines, one after another, and has a job title.

const Art = preload("res://game/art.gd")

var look := ""
var role := ""
var talk := {}
var pose_name := "Idle"


func _ready() -> void:
	add_to_group("interactable")
	add_to_group("town_npc")
	dialogue_style = "pages"
	prompt_text = "Talk to %s" % display_name
	_ensure_body()
	if DisplayServer.get_name() == "headless":
		return
	_ensure_nameplate()
	var plate: Label3D = $Nameplate
	plate.text = "%s\n%s" % [display_name, role] if not role.is_empty() else display_name
	plate.modulate = Color(1.0, 0.9, 0.72)
	plate.visibility_range_end = 22.0
	plate.position.y = 2.2


var _wanted := {}
var _asked := false


## Models load when somebody first comes near, like the rest of the place.
func _process(_delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var camera: Camera3D = load("res://game/art.gd").eye(self)
	if camera == null:
		return
	if camera.global_position.distance_to(global_position) < 90.0:
		if _wanted.is_empty() and not _asked:
			_asked = true
			_wanted[look] = false
		load("res://scenes/places/place.gd")._fetch(_wanted)
		if _wanted.is_empty():
			set_process(false)
			var began := Time.get_ticks_msec()
			show_model()
			if Time.get_ticks_msec() - began > 250:
				print("slow ms ", Time.get_ticks_msec() - began, " for person ", name)


func show_model() -> void:
	if $Visual.get_child_count() > 0:
		return
	if not ResourceLoader.exists(look):
		CharacterVisual.rebuild(self, model_id, skin_id, hair_id, "player")
		return
	# These models look along +Z; people in the game look along -Z.
	var body := Art.place($Visual, look, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		mesh.visibility_range_end = 95.0
	load("res://scenes/places/place.gd").animate(body, [pose_name, "Idle_Neutral", "Idle"])


func _lines() -> PackedStringArray:
	return PackedStringArray(talk.get("lines", ["Mind the dust."]))


func _choices() -> Array:
	return [{"id": "next", "label": "Continue"}, {"id": "bye", "label": "Goodbye"}]


## Quest givers have their own talk. These people always say what the place gave them.
func _open_for(peer_id: int) -> void:
	var player := _player_for(peer_id)
	if player != null and can_reach(player.global_position) and Journal.active and Journal.counters.serves(npc_id):
		Journal.counters.open(player, self)
	elif player != null and can_reach(player.global_position) and player.has_method("client_open_dialogue"):
		player.client_open_dialogue.rpc_id(peer_id, dialogue_payload())
