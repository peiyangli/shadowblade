extends SceneTree

## Utility script to export all builtin MapDefinition & AiCharacterPreset resources
## into persistent res://data/maps/*.tres and res://data/ai_presets/*.tres files.

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/maps"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/ai_presets"))

	var map_ids: Array[StringName] = [
		MapDefinition.MAP_CRESCENT_SHRINE,
		MapDefinition.MAP_SHOJI_MANOR,
		MapDefinition.MAP_ABYSS_BRIDGES,
		MapDefinition.MAP_FROZEN_LAKE,
		MapDefinition.MAP_GALE_CANYON,
		MapDefinition.MAP_TENSHU_TERRACE,
		MapDefinition.MAP_MIST_BAMBOO,
		MapDefinition.MAP_CRIMSON_PALACE,
		MapDefinition.MAP_MIST_HARBOR,
		MapDefinition.MAP_DOJO_COURTYARD,
	]
	for mid: StringName in map_ids:
		var mdef: MapDefinition = MapDefinition.create_builtin(mid)
		var out_path: String = "res://data/maps/%s.tres" % String(mid)
		var err: Error = ResourceSaver.save(mdef, out_path)
		print("Saved map %s -> %s (err=%d)" % [String(mid), out_path, int(err)])

	for pid: StringName in AiCharacterPreset.get_all_preset_ids():
		var preset: AiCharacterPreset = AiCharacterPreset.create_builtin(pid)
		var p_path: String = "res://data/ai_presets/%s.tres" % String(pid)
		var perr: Error = ResourceSaver.save(preset, p_path)
		print("Saved AI preset %s -> %s (err=%d)" % [String(pid), p_path, int(perr)])

	quit(0)
