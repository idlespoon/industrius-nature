extends Node3D

## A practice enemy made of light. Weapons and powers strike it like a real one; it falls apart, and a moment later it
## stands again. It is no real enemy: it neither moves nor drops anything, and nobody is paid for a kill.
## The drone at the back of a yard uses the same body, but shoots, and nothing can strike it.

const Bestiary = preload("res://game/combat/bestiary.gd")
const Art = preload("res://game/art.gd")
const Place = preload("res://scenes/places/place.gd")
const SHADER := preload("res://scenes/origins/hologram.gdshader")
const Abilities = preload("res://game/combat/abilities.gd")
const BACK_SEC := 1.6
const SHOW_RANGE := 70.0
const HP := 60.0

var class_id := ""
var foe := "gnasher"
## The drone: always there, never a target.
var solid := false
var health: Health
var reacts_at := 0
var _status := {}
## Companions ask these of every enemy, and leave holograms alone.
var _target: Node3D
var _last_source := 0
var _def := {}
var _marked := 0.0
var _back := 0.0
var _model: Node3D
var _skin: ShaderMaterial
var _wanted := {}
var _flash := 0.0
var _gone := 0.0
var _tilt := Vector3.ZERO


func _ready() -> void:
	_def = Bestiary.kind(foe)
	health = Health.new()
	health.name = "Health"
	add_child(health)
	health.setup(HP)
	if not solid:
		add_to_group("enemy")
	set_process(DisplayServer.get_name() != "headless")


func title() -> String:
	return "Hologram"


func muzzle() -> Vector3:
	return global_position + Vector3(0, float(_def.get("hover", 0.0)) + 0.9, 0)


func combat_body() -> Dictionary:
	var tall := float(_def.height)
	var wide := float(_def.radius)
	var base := global_position + Vector3.UP * (float(_def.get("hover", 0.0)) + 0.15)
	return {"low": base + Vector3.UP * minf(wide, tall * 0.5), "high": base + Vector3.UP * maxf(tall - wide, tall * 0.5), "radius": wide}


# --- the server ----------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if solid or not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	_marked = maxf(0.0, _marked - delta)
	if health.alive:
		return
	_back -= delta
	if _back <= 0.0:
		health.heal_full()
		_tell(show_state.bind(HP, Vector3.ZERO))


func server_receive_damage(amount: float, source_peer: int) -> void:
	if solid or not multiplayer.is_server() or not health.alive or amount <= 0.0:
		return
	health.apply_damage(amount, source_peer)
	if not health.alive:
		_back = BACK_SEC
	var from := Vector3.ZERO
	var player: Node3D = Fleet.player_of(source_peer)
	if player != null:
		from = (global_position - player.global_position).normalized()
	_tell(show_state.bind(health.current, from))
	Journal.origins.struck(self, source_peer, not health.alive)


func server_apply_status(effects: Dictionary, _source_peer: int) -> void:
	_marked = maxf(_marked, float(effects.get("mark", 0.0)))


## A hologram never loses its footing, so blows that would stagger an enemy do nothing more to it.
func server_wear(_amount: float) -> void:
	pass


func is_marked() -> bool:
	return _marked > 0.0


## Only those who can see it need to hear about it.
func _tell(message: Callable) -> void:
	for player: Node3D in get_tree().get_nodes_in_group("player"):
		var peer := int(player.owner_peer_id)
		if peer > 1 and multiplayer.get_peers().has(peer) and player.global_position.distance_to(global_position) < SHOW_RANGE:
			message.rpc_id(peer)


# --- everybody's screen --------------------------------------------------------------------------

@rpc("authority", "reliable", "call_remote")
func show_state(left: float, from: Vector3) -> void:
	var was := health.alive
	health.current = left
	health.alive = left > 0.0
	if from != Vector3.ZERO:
		_flash = 1.0
		_tilt = global_basis.inverse() * from
	if was and not health.alive:
		load("res://scenes/combat/combat_fx.gd").sound("forceField_001", global_position)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_to(global_position) > SHOW_RANGE:
		if _model != null:
			_model.visible = false
		return
	if _model == null:
		_load_model()
		return
	_model.visible = true
	_flash = move_toward(_flash, 0.0, delta * 4.0)
	_gone = move_toward(_gone, 0.0 if health.alive else 1.0, delta * (1.8 if health.alive else 3.2))
	_skin.set_shader_parameter("flash", _flash)
	_skin.set_shader_parameter("gone", _gone)
	_model.position = _tilt * _flash * 0.16
	_model.rotation = Vector3(_tilt.z, 0, -_tilt.x) * _flash * 0.22


func _load_model() -> void:
	var path := str(_def.model)
	if not ResourceLoader.exists(path):
		return
	if _wanted.is_empty():
		_wanted[path] = false
	Place._fetch(_wanted)
	if not _wanted.is_empty():
		return
	_model = Node3D.new()
	add_child(_model)
	_skin = ShaderMaterial.new()
	_skin.shader = SHADER
	_skin.set_shader_parameter("tint", Color(1.0, 0.45, 0.25) if solid else preload("res://game/quests/origins.gd").YARDS[class_id].get("glow", Abilities.class_def(class_id).color))
	_skin.set_shader_parameter("tall", float(_def.height) + float(_def.get("hover", 0.0)))
	var body := (load(path) as PackedScene).instantiate() as Node3D
	body.rotation.y = PI
	_model.add_child(body)
	var box := AABB()
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_parent() is BoneAttachment3D and str(mesh.name).to_lower().contains("pistol"):
			mesh.visible = false
			continue
		mesh.material_override = _skin
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var here := body.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		box = here if box.size == Vector3.ZERO else box.merge(here)
	var scale_to := float(_def.height) / maxf(box.size.y, 0.01)
	body.scale = Vector3.ONE * scale_to
	body.position.y = float(_def.get("hover", 0.0)) + 0.15 - box.position.y * scale_to
	Place.animate(body, ["Idle", "Flying_Idle", "Fast_Flying"])
