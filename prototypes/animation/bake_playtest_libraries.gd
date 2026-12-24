extends SceneTree

## Bakes local UAL clips onto each playable Kenney body.
## The raw UAL file stays in the ignored local_assets folder.

const Retarget := preload("res://prototypes/animation/ual_retarget.gd")
const UalBoneMap := preload("res://prototypes/animation/ual_bone_map.gd")
const CharacterCatalog := preload("res://game/character_catalog.gd")

const UAL_PATH := "res://prototypes/animation/local_assets/AnimationLibrary_Godot_Standard.glb"
const OUT_DIR := "res://art/characters/retarget"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	await process_frame
	var failures := 0
	if not ResourceLoader.exists(UAL_PATH):
		print("BAKE_FAIL missing local UAL library")
		quit(1)
		return
	var ual := (load(UAL_PATH) as PackedScene).instantiate()
	root.add_child(ual)
	await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var clip_names := PackedStringArray(UalBoneMap.PROTOTYPE_CLIPS.values())
	for model_id in CharacterCatalog.model_ids():
		var packed := load(CharacterCatalog.model_path(model_id)) as PackedScene
		if packed == null:
			print("BAKE_FAIL load ", model_id)
			failures += 1
			continue
		var model := packed.instantiate() as Node3D
		root.add_child(model)
		await process_frame
		var source := Retarget.find_skeleton(ual)
		var target := Retarget.find_skeleton(model)
		if source == null or target == null:
			print("BAKE_FAIL skeleton ", model_id)
			failures += 1
			model.queue_free()
			continue
		var mapping := Retarget.mapping_report(source, target)
		print("BAKE_MAP ", model_id, " mapped=", mapping.mapped, " missing_target=", ",".join(mapping.missing_target))
		if int(mapping.mapped) != UalBoneMap.UAL_TO_KENNEY.size() or not mapping.missing_target.is_empty():
			print("BAKE_FAIL map ", model_id)
			failures += 1
			model.queue_free()
			continue
		var library := Retarget.bake_library(ual, model, clip_names)
		var tracks := Retarget.track_compatibility(library, model)
		var out_path := "%s/%s.res" % [OUT_DIR, model_id]
		var err := ResourceSaver.save(library, out_path)
		print("BAKE_SAVE ", model_id, " clips=", library.get_animation_list().size(), " missing_tracks=", tracks.missing.size(), " err=", err, " path=", out_path)
		if err != OK or library.get_animation_list().size() != clip_names.size() or not tracks.missing.is_empty():
			failures += 1
			print("BAKE_FAIL save ", model_id)
		model.queue_free()
		await process_frame
	print("BAKE_FAILURES ", failures)
	quit(0 if failures == 0 else 1)
