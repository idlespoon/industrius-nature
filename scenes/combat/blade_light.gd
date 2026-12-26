extends Node

## Lights and puts out the energy blade a player holds, on every computer. The server says whether it is lit through
## combat_flags, so everybody sees the same, also those who join later. An unlit blade is only its hilt.

const Fx = preload("res://scenes/combat/combat_fx.gd")

const LIT := 512
const OUT_SEC := 0.16
const IN_SEC := 0.22

var player: Node3D
var _hold: Node3D
var _share := 0.0
var _was := false


## True for weapons whose blade is made of light.
static func is_light(def_id: String) -> bool:
	return def_id.begins_with("arc_blade_") or def_id == "arc_staff"


## 0 is only the hilt, 1 the whole blade. Beams grow out of the hilt.
static func extend(model: Node, share: float) -> void:
	for node in model.find_children("*", "", true, false):
		if node is OmniLight3D:
			if not node.has_meta("full"):
				node.set_meta("full", node.light_energy)
			node.visible = share > 0.01
			node.light_energy = float(node.get_meta("full")) * share
		elif node is MeshInstance3D and node.mesh is CapsuleMesh:
			if not node.has_meta("full"):
				node.set_meta("full", node.transform)
			var full: Transform3D = node.get_meta("full")
			var axis := full.basis.y.normalized()
			var half := axis * signf(full.origin.dot(axis)) * (node.mesh as CapsuleMesh).height * 0.5
			node.visible = share > 0.01
			node.transform = Transform3D(full.basis * Basis.from_scale(Vector3(1, maxf(share, 0.01), 1)), full.origin - half * (1.0 - share))


func _process(delta: float) -> void:
	if not is_instance_valid(_hold) or _hold.is_queued_for_deletion():
		_hold = null
		if not is_light(str(player.held_def)):
			_was = false
			return
		_hold = player.find_child("HeldItem", true, false) as Node3D
		if _hold == null or not is_light(str(_hold.get_meta("held_id", ""))):
			_hold = null
			return
		# In the hand of somebody who is already fighting it is lit at once and without a sound.
		_was = _lit()
		_share = 1.0 if _was else 0.0
		extend(_hold, _share)
	var lit := _lit()
	if lit != _was:
		_was = lit
		Fx.cue("blade_on" if lit else "blade_off", _hold.global_position, -4.0 if lit else -7.0, 35.0)
		if lit:
			Fx.flash(player.get_parent(), _hold.global_position, Color.WHITE, 0.1)
	var want := 1.0 if lit else 0.0
	if _share != want:
		_share = move_toward(_share, want, delta / (OUT_SEC if lit else IN_SEC))
		extend(_hold, _share)
	_soften()
	_run_hum()


## A lowered blade is close to the ground and would flood it with light.
func _soften() -> void:
	if _share <= 0.0 or DisplayServer.get_name() == "headless":
		return
	var skeleton := _hold.get_parent().get_parent()
	var carry := skeleton.get_node_or_null("CarryPose") if skeleton != null else null
	if carry == null:
		return
	for lamp: OmniLight3D in _hold.find_children("*", "OmniLight3D", true, false):
		if lamp.has_meta("full"):
			lamp.light_energy = float(lamp.get_meta("full")) * _share * lerpf(1.0, 0.35, carry.weight)


## A quiet hum while it is lit. It is part of the held model, so it moves and disappears with it.
func _run_hum() -> void:
	var hum := _hold.get_node_or_null("Hum") as AudioStreamPlayer3D
	if hum == null:
		if _share <= 0.0 or not Fx.shown() or Fx.takes("blade_hum") == 0:
			return
		hum = AudioStreamPlayer3D.new()
		hum.name = "Hum"
		var stream := load(Fx.SOUNDS + "arms/blade_hum_1.ogg") as AudioStreamOggVorbis
		stream.loop = true
		hum.stream = stream
		hum.unit_size = 4.0
		hum.max_distance = 16.0
		# Every kind of blade has its own pitch.
		hum.pitch_scale = 0.9 + float(str(_hold.get_meta("held_id", "")).hash() % 5) * 0.05
		_hold.add_child(hum)
		hum.play()
	var audio := get_node_or_null("/root/AudioManager")
	hum.volume_db = (audio.spatial_volume_db if audio else -6.0) - 15.0 + linear_to_db(maxf(_share, 0.001))
	if _share <= 0.0:
		hum.queue_free()
		hum.name = "HumOut"


func _lit() -> bool:
	return (int(player.combat_flags) & LIT) != 0
