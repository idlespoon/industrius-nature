extends SceneTree

## Turns the Human Basic Motions and Human Melee clips into clips for our own skeleton.
##   godot --headless --path . -s tools/moves/bake.gd -- <folder with the packs> [part of a file name]
## The result goes to assets/scifi_runtime/moves, one file for each clip. Neither side may go to GitHub.
## Both skeletons stand with their arms out, so every bone gets the turn that its partner made since that pose.

const Catalog = preload("res://game/character_catalog.gd")
const OUT := "res://assets/scifi_runtime/moves"
const PACKS := ["Human Basic Motions", "Human Melee Animations"]
const FPS := 30.0
const PAIRS := {
	"pelvis": "B-hips", "spine_01": "B-spine", "spine_02": "", "spine_03": "B-chest", "neck_01": "B-neck", "Head": "B-head",
	"clavicle_": "B-shoulder", "upperarm_": "B-upperArm", "lowerarm_": "B-forearm", "hand_": "B-hand",
	"index_01_": "B-indexFinger01", "index_02_": "B-indexFinger02", "index_03_": "B-indexFinger03",
	"middle_01_": "B-middleFinger01", "middle_02_": "B-middleFinger02", "middle_03_": "B-middleFinger03",
	"ring_01_": "B-ringFinger01", "ring_02_": "B-ringFinger02", "ring_03_": "B-ringFinger03",
	"pinky_01_": "B-pinky01", "pinky_02_": "B-pinky02", "pinky_03_": "B-pinky03",
	"thumb_01_": "B-thumb01", "thumb_02_": "B-thumb02", "thumb_03_": "B-thumb03",
	"thigh_": "B-thigh", "calf_": "B-shin", "foot_": "B-foot", "ball_": "B-toe",
}
## These point the same way as their partner. The others only turn as much.
const AIMED := ["upperarm_", "lowerarm_", "thigh_", "calf_", "index_", "middle_", "ring_", "pinky_"]

var _ours: Skeleton3D
var _made := 0
var _speeds := {}


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var want := args[1] if args.size() > 1 else ""
	var body: Node = load(Catalog.model_path("regular_male")).instantiate()
	root.add_child(body)
	_ours = body.find_child("Skeleton3D", true, false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var done := {}
	for pack: String in PACKS:
		for file in _files(args[0].path_join(pack).path_join("Animations")):
			var title := file.get_file().get_basename()
			if not title.begins_with("HumanM@") and not title.begins_with("HumanF@") or done.has(title):
				continue
			if not want.is_empty() and not want in title:
				continue
			done[title] = true
			_bake(file, title)
	var table := FileAccess.open(OUT.path_join("speeds%s.json" % ("_" + want.validate_filename() if want else "")), FileAccess.WRITE)
	table.store_string(JSON.stringify(_speeds, "\t"))
	print("made ", _made)
	quit()


func _files(folder: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.get_extension().to_lower() == "fbx":
			out.append(folder.path_join(file))
	for sub in DirAccess.get_directories_at(folder):
		out.append_array(_files(folder.path_join(sub)))
	return out


## HumanM@Parry1H01_R - Hit becomes Parry1H01_R_Hit, and the clips made for women end in _f.
static func short(title: String) -> String:
	return title.substr(7).replace(" - ", "_").replace("-", "_").replace(" [RM]", "") + ("_f" if title.begins_with("HumanF") else "")


func _bake(file: String, title: String) -> void:
	var doc := FBXDocument.new()
	var state := FBXState.new()
	if doc.append_from_file(file, state) != OK:
		print("cannot read ", file)
		return
	var scene := doc.generate_scene(state, FPS)
	root.add_child(scene)
	var theirs := scene.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var clip := player.get_animation_list()[0]
	var length := player.get_animation(clip).length
	player.play(clip)
	if "[RM]" in title:
		# Only how far it goes is wanted from the ones that travel.
		player.seek(0.0, true)
		var from := theirs.get_bone_global_pose(theirs.find_bone("B-root")).origin
		player.seek(length, true)
		var way := theirs.get_bone_global_pose(theirs.find_bone("B-root")).origin - from
		_speeds[short(title)] = {"length": snappedf(length, 0.001), "speed": snappedf(Vector2(way.x, way.z).length() / length, 0.01), "x": snappedf(way.x, 0.001), "y": snappedf(way.y, 0.001), "z": snappedf(way.z, 0.001)}
		scene.free()
		return
	var links := []
	for i in _ours.get_bone_count():
		var bone := _ours.get_bone_name(i)
		var side := bone.right(2)
		var key := bone.left(-1) if side in ["_l", "_r"] else bone
		var partner := str(PAIRS.get(key, "-"))
		if partner in ["-", ""]:
			links.append([-1, Basis.IDENTITY, partner == ""])
			continue
		var j := theirs.find_bone(partner + ("." + side.right(1).to_upper() if key != bone else ""))
		var rest := theirs.get_bone_global_rest(j).basis.orthonormalized()
		var own := _ours.get_bone_global_rest(i).basis.orthonormalized()
		var fit := Basis.IDENTITY
		for start: String in AIMED:
			if key.begins_with(start):
				fit = Basis(Quaternion(own.y.normalized(), rest.y.normalized()))
		links.append([j, rest.inverse() * fit * own, true])
	var hips := theirs.find_bone("B-hips")
	var hips_rest := theirs.get_bone_global_rest(hips).origin
	var pelvis := _ours.find_bone("pelvis")
	var ratio := _leg(_ours, "thigh_l", "foot_l") / _leg(theirs, "B-thigh.L", "B-foot.L")
	var result := Animation.new()
	result.length = length
	var tracks := {}
	for i in links.size():
		if bool(links[i][2]):
			tracks[i] = result.add_track(Animation.TYPE_ROTATION_3D)
			result.track_set_path(tracks[i], NodePath("Skeleton3D:" + _ours.get_bone_name(i)))
	var place := result.add_track(Animation.TYPE_POSITION_3D)
	result.track_set_path(place, NodePath("Skeleton3D:pelvis"))
	var frames := maxi(1, roundi(length * FPS))
	for frame in frames + 1:
		var at := length * frame / frames
		player.seek(at, true)
		var turned: Array[Basis] = []
		for i in links.size():
			var up := _ours.get_bone_parent(i)
			var above := turned[up] if up >= 0 else Basis.IDENTITY
			var own := above * _ours.get_bone_rest(i).basis.orthonormalized()
			if int(links[i][0]) >= 0:
				own = theirs.get_bone_global_pose(links[i][0]).basis.orthonormalized() * (links[i][1] as Basis)
			elif bool(links[i][2]):
				# Halfway between the bones above and below: spine_02 has no partner.
				var low := theirs.get_bone_global_pose(theirs.find_bone("B-spine")).basis.orthonormalized() * theirs.get_bone_global_rest(theirs.find_bone("B-spine")).basis.orthonormalized().inverse()
				var high := theirs.get_bone_global_pose(theirs.find_bone("B-chest")).basis.orthonormalized() * theirs.get_bone_global_rest(theirs.find_bone("B-chest")).basis.orthonormalized().inverse()
				own = low.orthonormalized().slerp(high.orthonormalized(), 0.5) * _ours.get_bone_global_rest(i).basis.orthonormalized()
			own = own.orthonormalized()
			turned.append(own)
			if tracks.has(i):
				result.rotation_track_insert_key(tracks[i], at, (above.inverse() * own).get_rotation_quaternion())
		var move := (theirs.get_bone_global_pose(hips).origin - hips_rest) * ratio
		var frame_of := _ours.get_bone_global_rest(_ours.get_bone_parent(pelvis))
		result.position_track_insert_key(place, at, frame_of.affine_inverse() * (_ours.get_bone_global_rest(pelvis).origin + move))
	result.optimize(0.002, 0.004, 3)
	ResourceSaver.save(result, OUT.path_join(short(title) + ".res"), ResourceSaver.FLAG_COMPRESS)
	_made += 1
	scene.free()


func _leg(skeleton: Skeleton3D, top: String, low: String) -> float:
	return skeleton.get_bone_global_rest(skeleton.find_bone(top)).origin.y - skeleton.get_bone_global_rest(skeleton.find_bone(low)).origin.y
