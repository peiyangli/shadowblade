class_name MapEditorHistory
extends RefCounted

## Hybrid Undo/Redo stack for the Map Editor:
## - Terrain sculpting uses sparse page delta patches (O(brush_pages), < 1ms on 1024m+ worlds)
## - Structural edits (objects, triggers, resize, theme) use MapFileSerializer sparse v2 snapshots

const MAX_HISTORY: int = 40

var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []

func clear() -> void:
	_undo_stack.clear()
	_redo_stack.clear()

func can_undo() -> bool:
	return not _undo_stack.is_empty()

func can_redo() -> bool:
	return not _redo_stack.is_empty()

func undo_count() -> int:
	return _undo_stack.size()

func redo_count() -> int:
	return _redo_stack.size()

## Captures the full map state before a structural mutating action (objects, triggers, resize, theme).
func push_snapshot(map_def: MapDefinition) -> void:
	if map_def == null:
		return
	_undo_stack.append({
		"kind": &"full",
		"snap": MapFileSerializer.map_to_dict(map_def),
	})
	if _undo_stack.size() > MAX_HISTORY:
		_undo_stack.pop_front()
	_redo_stack.clear()

## Captures only the pre-stroke sparse terrain pages touched by a sculpt/paint stroke.
func push_terrain_patch(pre_pages: Dictionary) -> void:
	if pre_pages.is_empty():
		return
	_undo_stack.append({
		"kind": &"terrain_patch",
		"pages": pre_pages,
	})
	if _undo_stack.size() > MAX_HISTORY:
		_undo_stack.pop_front()
	_redo_stack.clear()

## Undoes the last change. Returns a result dictionary:
##   { "ok": true, "kind": &"full", "map": MapDefinition }
##   { "ok": true, "kind": &"terrain_patch", "dirty_rect": Rect2i }
##   { "ok": false }
func undo_action(current_map: MapDefinition) -> Dictionary:
	if _undo_stack.is_empty():
		return {"ok": false}
	var entry: Dictionary = _undo_stack.pop_back()
	var kind: StringName = entry.get("kind", &"full")
	if kind == &"terrain_patch" and current_map != null and current_map.terrain != null and current_map.terrain.is_valid():
		var pre_pages: Dictionary = entry.get("pages", {})
		var keys: Array[Vector2i] = _extract_patch_keys(pre_pages)
		var cur_pages: Dictionary = current_map.terrain.capture_page_snapshot(keys)
		_redo_stack.append({"kind": &"terrain_patch", "pages": cur_pages})
		var dirty: Rect2i = current_map.terrain.apply_page_snapshot(pre_pages)
		return {"ok": true, "kind": &"terrain_patch", "dirty_rect": dirty}
	if current_map != null:
		_redo_stack.append({"kind": &"full", "snap": MapFileSerializer.map_to_dict(current_map)})
	var restored: MapDefinition = MapFileSerializer.dict_to_map(entry.get("snap", {}))
	if restored == null:
		return {"ok": false}
	return {"ok": true, "kind": &"full", "map": restored}

## Redoes the previously undone change. Returns the same structured dictionary as undo_action().
func redo_action(current_map: MapDefinition) -> Dictionary:
	if _redo_stack.is_empty():
		return {"ok": false}
	var entry: Dictionary = _redo_stack.pop_back()
	var kind: StringName = entry.get("kind", &"full")
	if kind == &"terrain_patch" and current_map != null and current_map.terrain != null and current_map.terrain.is_valid():
		var next_pages: Dictionary = entry.get("pages", {})
		var keys: Array[Vector2i] = _extract_patch_keys(next_pages)
		var cur_pages: Dictionary = current_map.terrain.capture_page_snapshot(keys)
		_undo_stack.append({"kind": &"terrain_patch", "pages": cur_pages})
		var dirty: Rect2i = current_map.terrain.apply_page_snapshot(next_pages)
		return {"ok": true, "kind": &"terrain_patch", "dirty_rect": dirty}
	if current_map != null:
		_undo_stack.append({"kind": &"full", "snap": MapFileSerializer.map_to_dict(current_map)})
	var restored: MapDefinition = MapFileSerializer.dict_to_map(entry.get("snap", {}))
	if restored == null:
		return {"ok": false}
	return {"ok": true, "kind": &"full", "map": restored}

## Backward-compatible wrappers returning MapDefinition.
func undo(current_map: MapDefinition) -> MapDefinition:
	var res: Dictionary = undo_action(current_map)
	if not bool(res.get("ok", false)):
		return null
	if res.get("kind", &"") == &"terrain_patch":
		return current_map
	return res.get("map", null) as MapDefinition

func redo(current_map: MapDefinition) -> MapDefinition:
	var res: Dictionary = redo_action(current_map)
	if not bool(res.get("ok", false)):
		return null
	if res.get("kind", &"") == &"terrain_patch":
		return current_map
	return res.get("map", null) as MapDefinition

func _extract_patch_keys(patch: Dictionary) -> Array[Vector2i]:
	var seen: Dictionary = {}
	var out: Array[Vector2i] = []
	for dict_key: String in ["height_pages", "surface_pages"]:
		var d: Dictionary = patch.get(dict_key, {})
		for pk_v: Variant in d.keys():
			var pk: Vector2i = pk_v as Vector2i
			if not seen.has(pk):
				seen[pk] = true
				out.append(pk)
	return out
