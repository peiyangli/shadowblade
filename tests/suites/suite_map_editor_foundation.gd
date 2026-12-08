class_name SuiteMapEditorFoundation
extends RefCounted

var ctx: TestContext

func _init(p_ctx: TestContext) -> void:
	ctx = p_ctx

## M01: TerrainHeightfield sizing, all sculpting/painting brushes, dirty rects & ArenaBuilder chunked mesh updates
func _test_m01() -> String:
	var m: MapDefinition = MapDefinition.create_blank_custom(&"test_m01_sculpt", "雕刻测试", Vector2(12.0, 10.0), true, 0.5)
	if m.terrain == null or not m.terrain.is_valid():
		return "create_blank_custom did not initialize valid TerrainHeightfield"
	var tf: TerrainHeightfield = m.terrain
	if tf.grid_w != 49 or tf.grid_h != 41:
		return "Unexpected grid dimensions: %dx%d (expected 49x41)" % [tf.grid_w, tf.grid_h]

	# 1. Raise brush at origin
	var dirty_raise: Rect2i = tf.apply_brush_raise(Vector2(0.0, 0.0), 3.0, 2.5, TerrainHeightfield.FALLOFF_SMOOTH)
	if dirty_raise.size.x <= 0 or dirty_raise.size.y <= 0:
		return "Raise brush returned empty dirty rect"
	var h_center: float = tf.sample_height(Vector2.ZERO)
	if h_center < 2.2 or h_center > 2.6:
		return "Expected center height ~2.5 after raise brush, got %.3f" % h_center

	# 2. Lower brush at (-6, 0) -> submerged basin below water_level (-0.6)
	tf.apply_brush_lower(Vector2(-6.0, 0.0), 2.5, 1.8, TerrainHeightfield.FALLOFF_SMOOTH)
	if not tf.is_point_underwater(Vector2(-6.0, 0.0)):
		return "Lower brush basin should be underwater (< water_level)"

	# 3. Flatten & Terrace & Smooth brushes
	tf.apply_brush_flatten(Vector2(6.0, 0.0), 2.5, 1.0, 2.0, TerrainHeightfield.FALLOFF_FLAT)
	if absf(tf.sample_height(Vector2(6.0, 0.0)) - 2.0) > 0.05:
		return "Flatten brush did not converge to target height 2.0"
	tf.apply_brush_smooth(Vector2(0.0, 0.0), 3.0, 0.6)
	if tf.sample_height(Vector2.ZERO) >= h_center:
		return "Smooth brush should soften peak height"
	tf.apply_brush_terrace(Vector2(6.0, 0.0), 2.0, 1.0, 2.0)

	# 4. Ramp brush clamped to walkable slope
	tf.apply_brush_ramp(Vector2(0.0, 4.0), Vector2(6.0, 4.0), 2.4, true)

	# 5. Surface painting (ice)
	tf.paint_surface(Vector2(0.0, -5.0), 2.0, TerrainHeightfield.SURFACE_ICE)
	if tf.sample_surface(Vector2(0.0, -5.0)) != TerrainHeightfield.SURFACE_ICE:
		return "Surface paint did not apply SURFACE_ICE"

	# 6. Resize preserves center height
	var h_before_resize: float = tf.sample_height(Vector2.ZERO)
	tf.resize_to_half_size(Vector2(16.0, 14.0), 0.5)
	if absf(tf.sample_height(Vector2.ZERO) - h_before_resize) > 0.08:
		return "resize_to_half_size lost center sculpted height"

	# 7. ArenaBuilder chunked mesh creation + partial dirty chunk rebuild
	var ab := ArenaBuilder.new()
	ab.map_def = m
	ctx.root.add_child(ab)
	if ab.terrain_chunk_nodes.is_empty():
		ab.free()
		return "ArenaBuilder did not build chunked terrain meshes"
	var dirty_p: Rect2i = tf.apply_brush_raise(Vector2(1.0, 1.0), 1.5, 0.5)
	var updated_chunks: int = ab.update_terrain_region(dirty_p)
	if updated_chunks <= 0:
		ab.free()
		return "ArenaBuilder.update_terrain_region updated 0 chunks"
	ab.set_slope_heatmap_alpha(0.65)
	ctx.root.remove_child(ab)
	ab.free()
	return ""

## M02: Max walkable slope movement blocking, tangent sliding, bridge deck override, 3D raycast, 3D cliff sweep & AI nav
func _test_m02() -> String:
	var m: MapDefinition = MapDefinition.create_blank_custom(&"test_m02_slope", "梯度测试", Vector2(14.0, 14.0), true, 0.5)
	var tf: TerrainHeightfield = m.terrain
	tf.max_walkable_slope_deg = 32.0

	# Sculpt a steep north-south wall ridge across x = [-6, 6], z = 0 (slope >> 32 deg)
	for gz in range(tf.grid_h):
		for gx in range(tf.grid_w):
			var wp: Vector2 = tf.grid_to_world(gx, gz)
			if wp.x >= -6.0 and wp.x <= 6.0 and absf(wp.y) <= 1.6:
				var ridge_h: float = maxf(0.0, 2.8 - absf(wp.y) * 1.8)
				tf.set_vertex_height(gx, gz, ridge_h)

	# Sculpt a gentle walkable slope on the east side x in [7, 11], z in [-5, 5] (rise 1.6m over 6m -> ~15 deg < 32 deg)
	for gz in range(tf.grid_h):
		for gx in range(tf.grid_w):
			var wp: Vector2 = tf.grid_to_world(gx, gz)
			if wp.x >= 7.0 and wp.x <= 11.5 and wp.y >= -4.0 and wp.y <= 4.0:
				var t: float = clampf((wp.y + 4.0) / 8.0, 0.0, 1.0)
				tf.set_vertex_height(gx, gz, t * 1.6)

	# Sculpt a deep sunken trench at x in [-11, -7], z in [-2, 2] and place a discrete bridge over part of it
	for gz in range(tf.grid_h):
		for gx in range(tf.grid_w):
			var wp: Vector2 = tf.grid_to_world(gx, gz)
			if wp.x >= -11.0 and wp.x <= -7.0 and absf(wp.y) <= 2.0:
				tf.set_vertex_height(gx, gz, -1.5)
	m.elevated_zones.append({
		"id": &"wood_bridge", "center": Vector2(-9.0, 0.0), "size": Vector2(2.2, 5.0),
		"height": 0.05, "reflective": false, "kind": &"stone_terrace",
	})

	# Paint ice patch at (0, -8)
	tf.paint_surface(Vector2(0.0, -8.0), 2.0, TerrainHeightfield.SURFACE_ICE)

	var arena := ArenaGeometry.new()
	arena.load_from_map(m)

	# 1. Steep ridge must be unwalkable; gentle ramp must be walkable
	if arena.is_slope_walkable(Vector2(0.0, 0.8)):
		return "Steep ridge flank should exceed max_walkable_slope_deg"
	if not arena.is_slope_walkable(Vector2(9.0, 0.0)):
		return "Gentle ~15-deg slope should be walkable"

	# 2. Movement straight into steep ridge must be blocked (cannot cross z=0)
	var pos := Vector2(0.0, 3.0)
	for _i in range(40):
		pos = arena.move_circle_slide(pos, Vector2(0.0, -0.15), 0.42)
	if pos.y < 0.8:
		return "Actor crossed steep unwalkable ridge! Ended at y=%.2f" % pos.y

	# 3. Diagonal push into steep ridge must smoothly slide tangentially along X
	var slide_start := Vector2(0.0, 2.0)
	var slide_pos: Vector2 = slide_start
	for _i in range(20):
		slide_pos = arena.move_circle_slide(slide_pos, Vector2(0.12, -0.12), 0.42)
	if slide_pos.x <= slide_start.x + 0.5:
		return "Expected smooth tangential sliding along steep ridge, x only moved %.2f" % (slide_pos.x - slide_start.x)

	# 4. Gentle slope must allow walking smoothly across z=-3 -> z=+3
	var g_pos := Vector2(9.0, -3.5)
	for _i in range(60):
		g_pos = arena.move_circle_slide(g_pos, Vector2(0.0, 0.12), 0.42)
	if g_pos.y < 2.0:
		return "Actor failed to walk up gentle slope, stopped at z=%.2f" % g_pos.y

	# 5. Deep water trench is blocked off-bridge, but walkable ON the bridge deck
	if not arena.is_point_in_water(Vector2(-10.6, 0.0)):
		return "Off-bridge deep basin should report water"
	if arena.is_point_in_water(Vector2(-9.0, 0.0)):
		return "Bridge deck over sunken basin should override water blocking"

	# 6. Painted ice surface links into ArenaGeometry.is_point_on_ice
	if not arena.is_point_on_ice(Vector2(0.0, -8.0)):
		return "Terrain SURFACE_ICE paint did not trigger ArenaGeometry.is_point_on_ice"

	# 7. 3D raycast hits elevated ridge accurately
	var rc: Dictionary = arena.raycast_ground(Vector3(0.0, 15.0, 0.0), Vector3(0.0, -1.0, 0.0))
	if not bool(rc.get("hit", false)) or absf(float(rc.get("ground_y", 0.0)) - arena.get_ground_height(Vector2.ZERO)) > 0.08:
		return "raycast_ground failed on sculpted terrain peak (got %.2f vs %.2f)" % [float(rc.get("ground_y", 0.0)), arena.get_ground_height(Vector2.ZERO)]

	# 8. 3D projectile sweep hitting steep ridge triggers reflective cliff hit
	var sweep: ArenaGeometry.SweepHit = arena.sweep_circle_terrain_3d(Vector2(0.0, 4.0), 1.0, Vector2(0.0, -4.0), 1.0, 0.14)
	if not sweep.hit or not sweep.is_cliff_hit or not sweep.reflective:
		return "Projectile hitting steep reflective ridge should return is_cliff_hit=true & reflective=true"

	# 9. AI ArenaNavGraph routes around steep ridge (path waypoints never step on steep unwalkable cells)
	var nav := ArenaNavGraph.new()
	nav.build_from_arena(arena, 0.45)
	var path: Array[Vector2] = nav.find_path(Vector2(0.0, 5.0), Vector2(0.0, -5.0), arena)
	if path.size() < 2:
		return "AI nav path around steep ridge should detour with >= 2 waypoints"
	for wp_p: Vector2 in path:
		if not arena.is_point_walkable_terrain(wp_p, false):
			return "AI nav path stepped onto unwalkable terrain at %s" % str(wp_p)
	return ""

## M03: Safe .sbmap JSON+GZIP roundtrip, corrupt payload rejection, catalog load & MapValidator checks
func _test_m03() -> String:
	var map_id := StringName("test_m03_roundtrip_tmp")
	var m: MapDefinition = MapDefinition.create_blank_custom(map_id, "序列化秘境", Vector2(15.0, 12.0), true, 0.5)
	m.terrain.max_walkable_slope_deg = 33.5
	m.terrain.apply_brush_raise(Vector2(3.0, -2.0), 3.0, 2.2)
	m.terrain.paint_surface(Vector2(-3.0, 2.0), 1.8, TerrainHeightfield.SURFACE_GRASS)
	m.obstacles.append({
		"id": &"gate_mid", "center": Vector2(0.0, 0.0), "size": Vector2(2.0, 0.6),
		"reflective": true, "kind": &"pillar", "active": true,
	})
	m.trigger_zones.append({
		"id": &"zone_pad", "center": Vector2(0.0, 4.0), "size": Vector2(3.0, 3.0), "radius": 1.5, "shape": &"box",
	})
	m.map_triggers.append({
		"id": &"t_open_gate", "enabled": true, "once": true, "cooldown_ticks": 0,
		"event": {"type": &"on_actor_enter_zone", "zone_id": &"zone_pad"},
		"conditions": [],
		"actions": [{"type": &"set_obstacle_active", "obstacle_id": &"gate_mid", "active": false}],
	})
	m.custom_vars = {"phase": 1}
	m.map_script = "# future script placeholder"

	# 1. Validator should pass on legal map
	var val_ok: Dictionary = MapValidator.validate(m)
	if not bool(val_ok.get("ok", false)):
		return "Valid custom map failed MapValidator: %s" % str(val_ok.get("errors", []))

	# 2. Save to user://maps/*.sbmap and reload via MapDefinition.load_map()
	var save_path: String = MapDefinition.USER_MAP_DIR.path_join("%s%s" % [String(map_id), MapFileSerializer.FILE_EXTENSION])
	var err: Error = MapFileSerializer.save_sbmap(m, save_path)
	if err != OK:
		return "save_sbmap failed with error %d" % int(err)
	MapDefinition.reload_map_catalog()
	var loaded: MapDefinition = MapDefinition.load_map(map_id)
	# Clean up temp file immediately after load
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	MapDefinition.invalidate_catalog()

	if loaded == null or loaded.map_id != map_id:
		return "Failed to load saved .sbmap via MapDefinition.load_map()"
	if loaded.terrain == null or not loaded.terrain.is_valid():
		return "Loaded .sbmap missing valid terrain heightfield"
	if absf(loaded.terrain.sample_height(Vector2(3.0, -2.0)) - m.terrain.sample_height(Vector2(3.0, -2.0))) > 0.001:
		return "Heightfield height mismatch after .sbmap roundtrip"
	if loaded.terrain.sample_surface(Vector2(-3.0, 2.0)) != TerrainHeightfield.SURFACE_GRASS:
		return "Surface paint mismatch after .sbmap roundtrip"
	if loaded.obstacles.size() != 1 or loaded.trigger_zones.size() != 1 or loaded.map_triggers.size() != 1:
		return "Obstacles or triggers count mismatch after .sbmap roundtrip"
	if loaded.map_script != "# future script placeholder":
		return "map_script text lost after .sbmap roundtrip"

	# 3. Malformed / bomb payload must safely return null
	var bad_map: MapDefinition = MapFileSerializer.dict_to_map({"format": "wrong", "schema_version": 99})
	if bad_map != null:
		return "Invalid .sbmap payload should be rejected"

	# 4. Validator catches disconnected spawns & broken trigger references
	var blocked_m: MapDefinition = MapDefinition.create_blank_custom(&"test_m03_blocked", "隔断测试", Vector2(10.0, 10.0), false)
	blocked_m.obstacles.append({"id": &"full_wall", "center": Vector2(0.0, 0.0), "size": Vector2(20.0, 1.0), "reflective": false, "kind": &"wall"})
	blocked_m.map_triggers.append({
		"id": &"bad_trig",
		"event": {"type": &"on_actor_enter_zone", "zone_id": &"missing_zone"},
		"actions": [{"type": &"set_obstacle_active", "obstacle_id": &"missing_obs", "active": false}],
	})
	var val_bad: Dictionary = MapValidator.validate(blocked_m)
	if bool(val_bad.get("ok", true)) or (val_bad.get("errors", []) as Array).size() < 3:
		return "MapValidator failed to catch disconnected spawns & invalid trigger refs: %s" % str(val_bad)
	return ""

## M04: MapTriggerRuntime 60Hz ECA triggers (enter zone -> open gate + nav rebuild, hazard strike -> unified KILL, round reset)
func _test_m04() -> String:
	var m: MapDefinition = MapDefinition.create_blank_custom(&"test_m04_triggers", "机关测试", Vector2(12.0, 12.0), false)
	m.spawn_a = Vector2(0.0, -8.0)
	m.spawn_b = Vector2(0.0, 8.0)
	m.obstacles.append({
		"id": &"stone_gate", "center": Vector2(0.0, 0.0), "size": Vector2(6.0, 0.8),
		"reflective": true, "kind": &"pillar", "active": true,
	})
	m.trigger_zones.append({
		"id": &"switch_pad", "center": Vector2(0.0, 4.0), "size": Vector2(3.0, 3.0), "radius": 1.5, "shape": &"box",
	})
	m.trigger_zones.append({
		"id": &"kill_trap", "center": Vector2(0.0, -8.0), "size": Vector2(3.0, 3.0), "radius": 1.5, "shape": &"box",
	})
	m.custom_vars = {"opened": 0}
	m.map_triggers = [
		{
			"id": &"t_enter_open", "enabled": true, "once": true, "cooldown_ticks": 0,
			"event": {"type": &"on_actor_enter_zone", "zone_id": &"switch_pad"},
			"conditions": [],
			"actions": [
				{"type": &"set_obstacle_active", "obstacle_id": &"stone_gate", "active": false},
				{"type": &"set_var", "var_name": "opened", "value": 1},
				{"type": &"hazard_strike", "zone_id": &"kill_trap", "telegraph_ticks": 5, "label": "落石机关"},
			],
		},
	]

	var mc := MatchController.new()
	mc.load_resources(null, m)
	mc.start_match(&"straight", &"straight", 404)
	mc.force_active_phase()
	if not mc.arena.is_obstacle_active(&"stone_gate"):
		return "stone_gate should start active"
	var rev_before: int = mc.arena.nav_revision

	# Move player onto switch_pad
	mc.player_actor.pos = Vector2(0.0, 4.0)
	var idle := CombatCommand.new()
	mc.step_tick({1: idle, 2: idle})

	if mc.arena.is_obstacle_active(&"stone_gate"):
		return "Entering switch_pad did not deactivate stone_gate"
	if mc.arena.nav_revision <= rev_before:
		return "Deactivating stone_gate did not bump arena.nav_revision for AI nav rebuild"
	if int(mc.trigger_runtime.get_var("opened", 0)) != 1:
		return "set_var action did not update trigger_runtime var"

	# Advance 6 ticks so the 5-tick telegraphed hazard_strike kills AI standing in kill_trap at spawn_a
	var got_kill_ev: bool = false
	for _t in range(8):
		var evs: Array[CombatEvent] = mc.step_tick({1: idle, 2: idle})
		for ev: CombatEvent in evs:
			if ev.outcome == CombatTypes.HitOutcome.LETHAL and ev.target_id == mc.ai_actor.actor_id:
				got_kill_ev = true
		if mc.phase == CombatTypes.MatchPhase.ROUND_RESULT:
			break
	if not got_kill_ev or mc.ai_actor.is_alive():
		return "Telegraphed hazard_strike did not kill AI through unified KILL event stream"
	if mc.phase != CombatTypes.MatchPhase.ROUND_RESULT:
		return "MatchController did not transition to ROUND_RESULT after hazard_strike kill"

	# Next round reset must restore stone_gate active state & custom vars cleanly
	mc.start_round(2)
	if not mc.arena.is_obstacle_active(&"stone_gate"):
		return "start_round did not restore stone_gate initial active state"
	if int(mc.trigger_runtime.get_var("opened", 99)) != 0:
		return "start_round did not reset trigger_runtime custom_vars"
	return ""

## ME05: Standalone MapEditor.tscn visual scene end-to-end test (resize, 180-deg symmetry sculpt, prefabs, triggers, undo/redo, save/load, heatmap)
func _test_me05() -> String:
	var packed := load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if packed == null:
		return "Failed to load res://scenes/editor/MapEditor.tscn"
	var ed := packed.instantiate() as MapEditorScene
	if ed == null:
		return "Failed to instantiate MapEditorScene"
	ctx.root.add_child(ed)

	if ed.map_def != null or ed.arena_node == null or ed.ui == null or ed.camera == null:
		ctx.root.remove_child(ed); ed.free()
		return "MapEditorScene should start empty with core components (map_def=null, arena_node/ui/camera)"

	# 1. Resize map
	var tmp_id := StringName("test_me05_editor_tmp")
	ed.create_new_map(tmp_id, "工坊验收图", Vector2(12.0, 12.0))
	ed.apply_map_resize(Vector2(16.0, 14.0))
	if ed.map_def.get_effective_half_size() != Vector2(16.0, 14.0):
		ctx.root.remove_child(ed); ed.free()
		return "apply_map_resize failed"

	# 2. 180-deg symmetry sculpting + Undo/Redo
	ed.toggle_symmetry()
	ed.history.push_snapshot(ed.map_def)
	ed.brush_radius = 2.6
	ed.brush_strength = 1.6
	ed.apply_brush_at(Vector2(4.0, 3.0))
	var h_pos: float = ed.map_def.terrain.sample_height(Vector2(4.0, 3.0))
	var h_sym: float = ed.map_def.terrain.sample_height(Vector2(-4.0, -3.0))
	if h_pos < 1.2 or absf(h_pos - h_sym) > 0.05:
		ctx.root.remove_child(ed); ed.free()
		return "180-deg symmetry sculpt mismatch: pos=%.2f sym=%.2f" % [h_pos, h_sym]
	if not ed.undo():
		ctx.root.remove_child(ed); ed.free()
		return "Editor undo() failed"
	if absf(ed.map_def.terrain.sample_height(Vector2(4.0, 3.0))) > 0.05:
		ctx.root.remove_child(ed); ed.free()
		return "Undo did not restore flat height"
	if not ed.redo():
		ctx.root.remove_child(ed); ed.free()
		return "Editor redo() failed"

	# 3. Place prefabs (gate + trigger zone), add L1 trigger, toggle heatmap
	ed.toggle_symmetry() # back to off
	ed.set_prefab_placement(&"gate_mechanism")
	var gate_ref: Dictionary = ed.place_active_prefab_at(Vector2(0.0, 0.0))
	ed.set_prefab_placement(&"trigger_zone_box")
	var zone_ref: Dictionary = ed.place_active_prefab_at(Vector2(0.0, 4.0))
	ed.add_trigger_rule(
		{"type": &"on_actor_enter_zone", "zone_id": zone_ref["id"]},
		{"type": &"set_obstacle_active", "obstacle_id": gate_ref["id"], "active": false}
	)
	ed.toggle_slope_heatmap()
	if not ed.slope_heatmap_on:
		ctx.root.remove_child(ed); ed.free()
		return "Slope heatmap toggle failed"

	# 4. Save .sbmap, reset to blank, reload from file and verify restoration
	var save_path: String = MapDefinition.USER_MAP_DIR.path_join("%s%s" % [String(tmp_id), MapFileSerializer.FILE_EXTENSION])
	var serr: Error = ed.save_current_map(save_path)
	if serr != OK:
		ctx.root.remove_child(ed); ed.free()
		return "Editor save_current_map failed with %d" % int(serr)
	ed.create_new_map(&"blank_reset", "空白", Vector2(10.0, 10.0))
	var loaded_ok: bool = ed.load_map_from_file(save_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	MapDefinition.invalidate_catalog()
	if not loaded_ok or ed.map_def.map_id != tmp_id or ed.map_def.obstacles.size() != 1 or ed.map_def.map_triggers.size() != 1:
		ctx.root.remove_child(ed); ed.free()
		return "Editor load_map_from_file did not restore saved map accurately"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME06: Stage 1 + Stage 2 Map Editor UX upgrade (templates/clone, pick+drag+rotate+duplicate+inspector, two-point ramp, structured validation+focus+reachability, dirty guard & playtest signal)
func _test_me06() -> String:
	var packed := load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if packed == null:
		return "Failed to load MapEditor.tscn"
	var ed := packed.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	ed.create_new_map(&"test_me07_polish", "三四阶段验收", Vector2(14.0, 14.0))

	# 1. Template creation & Official map cloning
	ed.create_from_template(&"twin_terrace", &"test_me06_tpl", "双台验收")
	if ed.map_def.obstacles.size() < 2 or not ed.is_dirty:
		ctx.root.remove_child(ed); ed.free()
		return "create_from_template(twin_terrace) failed to populate obstacles or mark dirty"
	ed.create_from_template(MapDefinition.MAP_CRESCENT_SHRINE, &"test_me06_clone", "残月二创")
	if ed.map_def.obstacles.is_empty() or ed.map_def.map_category != &"custom":
		ctx.root.remove_child(ed); ed.free()
		return "Cloning official map failed"

	# 2. Pick, move, rotate, duplicate & Inspector field update (including spawn_a)
	ed.create_new_map(&"test_me06_edit", "交互验收", Vector2(14.0, 14.0))
	if ed.is_dirty:
		ctx.root.remove_child(ed); ed.free()
		return "Fresh map should not be dirty"
	ed.set_prefab_placement(&"wall_reflective")
	var wref: Dictionary = ed.place_active_prefab_at(Vector2(2.0, 2.0))
	if not ed.is_dirty or wref.is_empty():
		ctx.root.remove_child(ed); ed.free()
		return "Placing prefab should mark dirty and return valid ref"
	var picked: Dictionary = MapPrefabCatalog.pick_object_at(ed.map_def, Vector2(2.0, 2.0), 1.8)
	if picked.get("id", &"") != wref.get("id", &""):
		ctx.root.remove_child(ed); ed.free()
		return "pick_object_at failed to pick placed wall"
	ed.selected_obj_ref = picked
	ed.move_selected_object(Vector2(4.0, 3.0))
	ed.rotate_selected_object()
	ed.update_selected_object({"height": 3.2, "reflective": false})
	var info: Dictionary = MapPrefabCatalog.get_object_info(ed.map_def, ed.selected_obj_ref)
	if info.get("pos", Vector2.ZERO) != Vector2(4.0, 3.0) or absf(float(info.get("height", 0.0)) - 3.2) > 0.01 or bool(info.get("reflective", true)):
		ctx.root.remove_child(ed); ed.free()
		return "Move/rotate/inspector update did not persist on selected wall: %s" % str(info)
	var dup_ref: Dictionary = ed.duplicate_selected_object()
	if dup_ref.is_empty() or ed.map_def.obstacles.size() != 2:
		ctx.root.remove_child(ed); ed.free()
		return "duplicate_selected_object failed"

	# Pick & move spawn_a
	var sa_ref: Dictionary = MapPrefabCatalog.pick_object_at(ed.map_def, ed.map_def.spawn_a, 1.5)
	if sa_ref.get("array", &"") != &"spawn_a":
		ctx.root.remove_child(ed); ed.free()
		return "pick_object_at should allow picking spawn_a"
	ed.selected_obj_ref = sa_ref
	ed.move_selected_object(Vector2(0.0, -8.5))
	if ed.map_def.spawn_a != Vector2(0.0, -8.5):
		ctx.root.remove_child(ed); ed.free()
		return "Moving spawn_a via editor failed"

	# 3. Two-point ramp brush + symmetry
	ed.map_def.terrain.apply_brush_flatten(Vector2(-6.0, 0.0), 3.0, 1.0, 2.0)
	var ramp_dirty: Rect2i = ed.apply_ramp_stroke(Vector2(-6.0, 0.0), Vector2(-6.0, 5.0))
	if ramp_dirty.size.x <= 0 or ramp_dirty.size.y <= 0:
		ctx.root.remove_child(ed); ed.free()
		return "apply_ramp_stroke returned empty dirty rect"

	# 4. Structured validation, reachability overlay & camera focus + Playtest signal
	var val_ok: Dictionary = ed.run_validation_check(true)
	if not bool(val_ok.get("ok", false)) or not val_ok.has("issues"):
		ctx.root.remove_child(ed); ed.free()
		return "Structured validation failed on valid map: %s" % str(val_ok)
	ed.toggle_reachability_overlay()
	ed.focus_camera_on(Vector2(2.0, -2.0))
	var playtest_received: Array[bool] = [false]
	ed.playtest_requested.connect(func(pm: MapDefinition) -> void:
		if pm != null and pm.obstacles.size() == 2:
			playtest_received[0] = true
	)
	ed.request_playtest()
	if not playtest_received[0]:
		ctx.root.remove_child(ed); ed.free()
		return "request_playtest() did not emit playtest_requested with cloned MapDefinition"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME07: Stage 3 + Stage 4 Map Editor polish (in-place trigger editing, 3D trigger link arcs, Sumi-e theme, prefab category search, L2 fold & help modal)
func _test_me07() -> String:
	var packed := load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if packed == null:
		return "Failed to load MapEditor.tscn"
	var ed := packed.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	ed.create_new_map(&"test_me07_polish", "三四阶段验收", Vector2(14.0, 14.0))

	# 1. Sumi-e theme & prefab search filter
	if ed.ui.ui_root.theme == null or ed.ui.prefab_group_nodes.size() < 5:
		ctx.root.remove_child(ed); ed.free()
		return "Sumi-e theme or prefab categories missing"
	ed.ui._filter_prefabs("石闸")
	var vis_cnt: int = 0
	for pb: Button in ed.ui.prefab_buttons.values():
		if pb.visible:
			vis_cnt += 1
	if vis_cnt != 1:
		ctx.root.remove_child(ed); ed.free()
		return "Prefab search filter expected 1 match for '石闸', got %d" % vis_cnt
	ed.ui._filter_prefabs("")

	# 2. L1 trigger add + in-place update + 3D trigger link arcs
	ed.set_prefab_placement(&"gate_mechanism")
	var g_ref: Dictionary = ed.place_active_prefab_at(Vector2(-4.0, 0.0))
	ed.set_prefab_placement(&"trigger_zone_box")
	var z_ref: Dictionary = ed.place_active_prefab_at(Vector2(4.0, 0.0))
	ed.add_trigger_rule(
		{"type": &"on_actor_enter_zone", "zone_id": z_ref["id"]},
		{"type": &"set_obstacle_active", "obstacle_id": g_ref["id"], "active": false},
		{"once": true, "cooldown_ticks": 60}
	)
	if ed._trigger_link_root.get_child_count() < 2:
		ctx.root.remove_child(ed); ed.free()
		return "3D trigger link arc & arrow not generated between zone and gate"
	ed.ui._on_trigger_list_selected(0)
	if not ed.ui.trig_once_chk.button_pressed or ed.ui.btn_trig_update.disabled:
		ctx.root.remove_child(ed); ed.free()
		return "Selecting trigger did not populate edit form"
	var upd_ok: bool = ed.update_trigger_rule(
		0,
		{"type": &"on_actor_exit_zone", "zone_id": z_ref["id"]},
		{"type": &"set_obstacle_active", "obstacle_id": g_ref["id"], "active": true},
		{"once": false, "cooldown_ticks": 90}
	)
	if not upd_ok or ed.map_def.map_triggers.size() != 1 or int(ed.map_def.map_triggers[0]["cooldown_ticks"]) != 90:
		ctx.root.remove_child(ed); ed.free()
		return "In-place update_trigger_rule failed"
	ed.toggle_trigger_links()
	if ed.show_trigger_links or ed._trigger_link_root.get_child_count() != 0:
		ctx.root.remove_child(ed); ed.free()
		return "toggle_trigger_links() did not clear 3D trigger link visuals"

	# 3. L2 script folded by default & help modal blocks 3D mouse hit
	if ed.ui.script_container.visible:
		ctx.root.remove_child(ed); ed.free()
		return "L2 script container should be folded by default"
	ed.ui.help_modal.visible = true
	if not ed.ui.is_mouse_over_ui(Vector2(640.0, 360.0)):
		ctx.root.remove_child(ed); ed.free()
		return "Help modal should block 3D viewport mouse hit"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME08: MainScene <-> MapEditor enter / playtest / return / signal-driven exit lifecycle (zero locked-object free & zero ObjectDB/RID leaks)
func _test_me08() -> String:
	var main_packed := load("res://scenes/main/Main.tscn") as PackedScene
	if main_packed == null:
		return "Failed to load Main.tscn"
	var main := main_packed.instantiate() as MainScene
	ctx.root.add_child(main)
	await ctx.tree.process_frame

	# 1. Enter MapEditor from MainScene
	main._enter_map_editor()
	await ctx.tree.process_frame
	if not main._in_map_editor or main._map_editor_node == null or not is_instance_valid(main._map_editor_node):
		main.queue_free()
		await ctx.tree.process_frame
		return "MainScene._enter_map_editor() did not mount MapEditorScene"
	var ed_ref: MapEditorScene = main._map_editor_node
	ed_ref.create_new_map(&"test_me08_life", "生命周期验收", Vector2(14.0, 14.0))

	# 2. Trigger Playtest via signal & return to editor
	ed_ref.request_playtest()
	await ctx.tree.process_frame
	await ctx.tree.process_frame
	if not main._in_editor_playtest:
		main.queue_free()
		await ctx.tree.process_frame
		return "Playtest signal from MapEditorScene did not enter playtest mode"
	main._return_to_editor_from_playtest()
	await ctx.tree.process_frame
	if main._in_editor_playtest or not is_instance_valid(ed_ref) or not ed_ref.visible:
		main.queue_free()
		await ctx.tree.process_frame
		return "Returning from playtest did not restore MapEditorScene"

	# 3. Exit MapEditor via its own signal chain (previously triggered 'Attempted to free locked object' and leaked the entire 2190-node editor)
	ed_ref.is_dirty = false
	ed_ref.request_exit_checked()
	await ctx.tree.process_frame
	await ctx.tree.process_frame
	if main._in_map_editor or main._map_editor_node != null:
		main.queue_free()
		await ctx.tree.process_frame
		return "MainScene did not exit MapEditor cleanly via exit_editor_requested signal"
	if is_instance_valid(ed_ref):
		main.queue_free()
		await ctx.tree.process_frame
		return "MapEditorScene instance leaked (still valid after deferred exit & queue_free)"

	main.queue_free()
	await ctx.tree.process_frame
	await ctx.tree.process_frame
	return ""

## ME09: Standalone CLI `editor` launch mode (BootLoadingScreen editor splash + staged MapEditor load + no main-menu button + standalone playtest roundtrip)
func _test_me09() -> String:
	# 1. CLI flag parsing for `editor`, `--editor`, `--map-editor`
	var prev_flag: bool = AppSettings.cli_launch_map_editor
	AppSettings.cli_launch_map_editor = false
	AppSettings.apply_cmdline_flags(PackedStringArray(["editor"]))
	var ok_bare: bool = AppSettings.cli_launch_map_editor
	AppSettings.cli_launch_map_editor = false
	AppSettings.apply_cmdline_flags(PackedStringArray(["--editor"]))
	var ok_dash: bool = AppSettings.cli_launch_map_editor
	AppSettings.cli_launch_map_editor = false
	AppSettings.apply_cmdline_flags(PackedStringArray(["--map-editor"]))
	var ok_alias: bool = AppSettings.cli_launch_map_editor
	AppSettings.cli_launch_map_editor = prev_flag
	if not (ok_bare and ok_dash and ok_alias):
		return "CLI editor flag parsing failed: bare=%s dash=%s alias=%s" % [str(ok_bare), str(ok_dash), str(ok_alias)]

	# 2. Verify main menu no longer exposes map editor entry
	var ui_check := GameUI.new()
	ctx.root.add_child(ui_check)
	await ctx.tree.process_frame
	if ui_check.has_signal("open_map_editor_requested"):
		ui_check.queue_free()
		await ctx.tree.process_frame
		return "GameUI should not expose open_map_editor_requested signal in main menu"
	var found_editor_btn: bool = false
	var stack: Array[Node] = [ui_check.main_menu_panel]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Label and (cur as Label).text.find("地图工坊") >= 0:
			found_editor_btn = true
			break
		for ch in cur.get_children():
			stack.append(ch)
	ui_check.queue_free()
	await ctx.tree.process_frame
	if found_editor_btn:
		return "Main menu panel still contains 地图工坊 entry button"

	# 3. BootLoadingScreen editor mode splash + staged background loading of MapEditorScene
	var boot := BootLoadingScreen.new()
	boot.force_editor_mode = true
	ctx.root.add_child(boot)
	if not boot.is_editor_mode():
		boot.queue_free()
		await ctx.tree.process_frame
		return "BootLoadingScreen did not activate editor mode"
	# Step boot pipeline phases 0..5 synchronously through frames until MapEditorScene is staged
	var loaded_ed: MapEditorScene = null
	for _f in range(25):
		await ctx.tree.process_frame
		if boot._main_inst is MapEditorScene:
			loaded_ed = boot._main_inst as MapEditorScene
			if boot._boot_phase >= 6:
				break
	if loaded_ed == null or not is_instance_valid(loaded_ed):
		boot.queue_free()
		await ctx.tree.process_frame
		return "BootLoadingScreen editor pipeline did not instantiate MapEditorScene"
	if not loaded_ed.standalone_mode or loaded_ed.map_def != null or loaded_ed.ui == null or not loaded_ed.ui.welcome_panel.visible:
		boot.queue_free()
		loaded_ed.queue_free()
		await ctx.tree.process_frame
		return "Staged MapEditorScene should start in empty welcome state (standalone_mode=true, map_def=null, welcome_panel=visible)"
	boot.queue_free()
	await ctx.tree.process_frame

	# 4. Create a map and run Standalone MapEditor F5 Playtest roundtrip & zero-leak cleanup
	loaded_ed.create_new_map(&"test_me09_play", "独立试玩验收", Vector2(14.0, 14.0))
	loaded_ed.request_playtest()
	await ctx.tree.process_frame
	await ctx.tree.process_frame
	if loaded_ed._standalone_playtest_host == null or not is_instance_valid(loaded_ed._standalone_playtest_host):
		loaded_ed.queue_free()
		await ctx.tree.process_frame
		return "Standalone MapEditor request_playtest() did not mount playtest host"
	var host_ref: Node = loaded_ed._standalone_playtest_host
	host_ref.call("_return_to_editor_from_playtest")
	await ctx.tree.process_frame
	await ctx.tree.process_frame
	if is_instance_valid(host_ref) or loaded_ed._standalone_playtest_host != null or not loaded_ed.visible:
		loaded_ed.queue_free()
		await ctx.tree.process_frame
		return "Standalone playtest return did not cleanly free host and restore MapEditorScene"

	loaded_ed.queue_free()
	await ctx.tree.process_frame
	await ctx.tree.process_frame
	return ""

## ME10: Empty-start editor + 1024m x 1024m large-world creation, sparse paging, streaming LOD, delta undo/redo, decoupled prefab edit & .sbmap v2 roundtrip
func _test_me10() -> String:
	var packed := load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if packed == null:
		return "Failed to load MapEditor.tscn"
	var ed := packed.instantiate() as MapEditorScene
	ctx.root.add_child(ed)

	# 1. Verify empty-start welcome state
	if ed.map_def != null or not ed.ui.welcome_panel.visible or ed.ui.left_panel.visible or not ed.ui.btn_save.disabled:
		ctx.root.remove_child(ed); ed.free()
		return "MapEditorScene did not start in empty welcome state"

	# 2. Create 1024m x 1024m world (half_size = 512m, cell_size = 1.0m)
	var t0: int = Time.get_ticks_usec()
	ed.create_new_map(&"test_me10_1024", "千里江山", Vector2(512.0, 512.0), 1.0, &"shrine")
	var create_ms: float = float(Time.get_ticks_usec() - t0) * 0.001
	if ed.map_def == null or ed.map_def.terrain == null:
		ctx.root.remove_child(ed); ed.free()
		return "1024m x 1024m map creation failed"
	var tf: TerrainHeightfield = ed.map_def.terrain
	if tf.grid_w != 1025 or tf.grid_h != 1025:
		ctx.root.remove_child(ed); ed.free()
		return "Expected 1025x1025 grid for 1024m @ 1.0m, got %dx%d" % [tf.grid_w, tf.grid_h]
	if tf.get_allocated_page_count() != 0:
		ctx.root.remove_child(ed); ed.free()
		return "Blank 1024m terrain should allocate 0 sparse pages, got %d" % tf.get_allocated_page_count()
	if not ed.arena_node._terrain_streaming_enabled or ed.arena_node.terrain_base_plane == null or ed.arena_node.terrain_chunk_nodes.size() != 0:
		ctx.root.remove_child(ed); ed.free()
		return "1024m terrain should use streaming mode with base horizon plane and 0 flat chunk meshes"
	if ed.ui.welcome_panel.visible or not ed.ui.left_panel.visible or ed.ui.btn_save.disabled:
		ctx.root.remove_child(ed); ed.free()
		return "UI did not exit welcome state after creating 1024m map"
	if create_ms > 1500.0:
		ctx.root.remove_child(ed); ed.free()
		return "1024m map creation too slow: %.1f ms" % create_ms

	# 3. Sculpt at (200, -180) and verify sparse allocation + delta undo/redo
	ed._stroke_pre_pages = {"height_pages": {}, "surface_pages": {}}
	ed._is_sculpting = true
	ed.brush_radius = 8.0
	ed.brush_strength = 2.0
	ed.apply_brush_at(Vector2(200.0, -180.0), false, 1.0)
	ed._end_left_mouse_actions()
	var h_sculpt: float = tf.sample_height(Vector2(200.0, -180.0))
	if h_sculpt < 1.2 or tf.get_allocated_height_page_count() < 1 or tf.get_allocated_height_page_count() > 4:
		ctx.root.remove_child(ed); ed.free()
		return "1024m sparse sculpt failed: h=%.2f pages=%d" % [h_sculpt, tf.get_allocated_height_page_count()]
	if ed.arena_node.terrain_chunk_nodes.size() < 1:
		ctx.root.remove_child(ed); ed.free()
		return "Sculpting untouched 1024m chunk did not materialize chunk mesh"

	if not ed.undo() or absf(tf.sample_height(Vector2(200.0, -180.0))) > 0.05 or tf.get_allocated_height_page_count() != 0:
		ctx.root.remove_child(ed); ed.free()
		return "Delta undo did not restore flat page state on 1024m map"
	if not ed.redo() or tf.sample_height(Vector2(200.0, -180.0)) < 1.2:
		ctx.root.remove_child(ed); ed.free()
		return "Delta redo did not restore sculpted height on 1024m map"

	# 4. Decoupled prefab placement at far coordinate (300, 250) + fast validation
	ed.set_prefab_placement(&"pillar_stone")
	var pref_ref: Dictionary = ed.place_active_prefab_at(Vector2(300.0, 250.0))
	if pref_ref.is_empty() or ed.map_def.obstacles.size() != 1:
		ctx.root.remove_child(ed); ed.free()
		return "Failed to place prefab at (300, 250) on 1024m map"
	var val: Dictionary = ed.run_validation_check(false)
	if not bool(val.get("ok", false)) or not bool(val.get("is_large_world", false)):
		ctx.root.remove_child(ed); ed.free()
		return "Large-world fast MapValidator failed: %s" % str(val.get("errors", []))

	# 5. .sbmap v2 sparse save & reload roundtrip (file size must stay tiny!)
	var tmp_path: String = "user://maps/_test_me10_1024.sbmap"
	var err_s: Error = ed.save_current_map(tmp_path)
	if err_s != OK or not FileAccess.file_exists(tmp_path):
		ctx.root.remove_child(ed); ed.free()
		return "Failed to save 1024m .sbmap v2: err=%d" % int(err_s)
	var f_chk := FileAccess.open(tmp_path, FileAccess.READ)
	var f_len: int = f_chk.get_length() if f_chk != null else 0
	if f_chk != null:
		f_chk.close()
	if f_len <= 0 or f_len > 65536:
		DirAccess.remove_absolute(tmp_path)
		ctx.root.remove_child(ed); ed.free()
		return "Unexpected 1024m sparse .sbmap file size: %d bytes" % f_len

	ed.close_current_map(false)
	if ed.map_def != null or not ed.ui.welcome_panel.visible:
		DirAccess.remove_absolute(tmp_path)
		ctx.root.remove_child(ed); ed.free()
		return "close_current_map() did not return editor to empty welcome state"

	if not ed.load_map_from_file(tmp_path):
		DirAccess.remove_absolute(tmp_path)
		ctx.root.remove_child(ed); ed.free()
		return "Failed to reload 1024m .sbmap v2"
	var reloaded_hs: Vector2 = ed.map_def.get_effective_half_size()
	var reloaded_h: float = ed.map_def.terrain.sample_height(Vector2(200.0, -180.0))
	DirAccess.remove_absolute(tmp_path)
	if absf(reloaded_hs.x - 512.0) > 0.1 or absf(reloaded_h - h_sculpt) > 0.05:
		ctx.root.remove_child(ed); ed.free()
		return "Reloaded 1024m map mismatch: hs=%s h=%.2f (expected %.2f)" % [str(reloaded_hs), reloaded_h, h_sculpt]

	# 6. Verify 1024m x 1024m Standalone Playtest launches rapidly without ArenaNavGraph 1M-cell freeze!
	var t_pt0: int = Time.get_ticks_usec()
	ed.request_playtest()
	await ctx.tree.process_frame
	await ctx.tree.process_frame
	var pt_ms: float = float(Time.get_ticks_usec() - t_pt0) * 0.001
	if ed._standalone_playtest_host == null or not is_instance_valid(ed._standalone_playtest_host):
		ctx.root.remove_child(ed); ed.free()
		return "1024m x 1024m request_playtest() failed to mount MainScene host"
	if pt_ms > 5000.0:
		ed._standalone_playtest_host.call("_return_to_editor_from_playtest")
		await ctx.tree.process_frame
		ctx.root.remove_child(ed); ed.free()
		return "1024m x 1024m playtest startup too slow: %.1f ms" % pt_ms
	ed._standalone_playtest_host.call("_return_to_editor_from_playtest")
	await ctx.tree.process_frame
	await ctx.tree.process_frame

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME11: Terrain Brush & Editing Batch-1 Upgrades (multi-weight surface blending, BasePlane cutout mask,
## continuous stroke spacing, shader brush projection, dynamic large-map radius, falloff/ramp controls & object re-snap)
func _test_me11() -> String:
	var ed := MapEditorScene.new()
	ctx.root.add_child(ed)
	await ctx.tree.process_frame

	# 1. Small map dynamic radius + multi-weight surface mesh encoding (stone vs wood -> zero rainbow channel leak)
	ed.create_new_map(&"me11_small", "画刷验证图", Vector2(14.0, 14.0), 0.5, &"shrine")
	await ctx.tree.process_frame
	if absf(ed.get_max_brush_radius() - 16.0) > 0.01 or absf(ed.ui.radius_slider.max_value - 16.0) > 0.01:
		ctx.root.remove_child(ed); ed.free()
		return "Small map max brush radius mismatch: %.2f" % ed.get_max_brush_radius()

	ed.set_tool_mode(&"sculpt", &"paint")
	ed.paint_surface_id = TerrainHeightfield.SURFACE_WOOD
	ed.brush_radius = 2.5
	ed.apply_brush_at(Vector2(0.0, 0.0))
	var found_wood_weight: bool = false
	for mi_v: Variant in ed.arena_node.terrain_chunk_nodes.values():
		var mi := mi_v as MeshInstance3D
		if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var arrs: Array = mi.mesh.surface_get_arrays(0)
		var cols: PackedColorArray = arrs[Mesh.ARRAY_COLOR]
		var uv2s: PackedVector2Array = arrs[Mesh.ARRAY_TEX_UV2]
		for i in range(uv2s.size()):
			if uv2s[i].x > 0.9:
				if cols[i].r > 0.01 or cols[i].g > 0.01 or cols[i].b > 0.01 or cols[i].a > 0.01:
					ctx.root.remove_child(ed); ed.free()
					return "Wood vertex leaked non-zero COLOR weights: %s" % str(cols[i])
				found_wood_weight = true
				break
		if found_wood_weight:
			break
	if not found_wood_weight:
		ctx.root.remove_child(ed); ed.free()
		return "Multi-weight wood surface encoding not found in rebuilt terrain chunk"

	# 2. Continuous stroke spacing interpolation (16m fast drag with 2.0m radius must raise midpoint smoothly)
	ed.set_tool_mode(&"sculpt", &"raise")
	ed.brush_radius = 2.0
	ed.brush_strength = 0.8
	ed.apply_brush_stroke_segment(Vector2(-8.0, 0.0), Vector2(8.0, 0.0), false, 0.45)
	var mid_h: float = ed.map_def.terrain.sample_height(Vector2(0.0, 0.0))
	if mid_h < 0.08:
		ctx.root.remove_child(ed); ed.free()
		return "Continuous stroke segment failed to fill midpoint (beaded stroke): mid_h=%.3f" % mid_h

	# 3. Ground-projected shader brush preview uniforms
	ed.arena_node.set_editor_brush_preview(true, Vector2(3.0, 4.0), 5.0, TerrainHeightfield.FALLOFF_GAUSSIAN, Color(0.95, 0.80, 0.34), true, Vector2(-3.0, -4.0))
	var mat: ShaderMaterial = ed.arena_node.terrain_shader_mat
	if mat == null or float(mat.get_shader_parameter("u_brush_active")) < 0.5 or int(mat.get_shader_parameter("u_brush_falloff_type")) != 1:
		ctx.root.remove_child(ed); ed.free()
		return "Ground-projected brush shader uniforms did not update properly"
	ed.arena_node.set_editor_brush_preview(false)

	# 4. Smooth & Terrace accept custom falloff + Ramp clamp toggle
	ed.map_def.terrain.apply_brush_smooth(Vector2(0.0, 0.0), 2.5, 0.5, TerrainHeightfield.FALLOFF_FLAT)
	ed.map_def.terrain.apply_brush_terrace(Vector2(0.0, 0.0), 2.5, 0.8, 1.0, TerrainHeightfield.FALLOFF_FLAT)
	ed.ramp_clamp_slope = false
	ed.apply_ramp_stroke(Vector2(-6.0, 6.0), Vector2(-2.0, 6.0))

	# 5. Object re-snap after sculpting (pillar placed at (4, 4) moves up with sculpted hill)
	ed.set_prefab_placement(&"pillar_stone")
	ed.place_active_prefab_at(Vector2(4.0, 4.0), true)
	var before_y: float = ed.arena_geom.get_ground_height(Vector2(4.0, 4.0))
	ed.set_tool_mode(&"sculpt", &"raise")
	ed.brush_radius = 3.0
	ed.brush_strength = 1.2
	ed._is_sculpting = true
	ed.apply_brush_at(Vector2(4.0, 4.0), false, 1.0)
	ed._end_left_mouse_actions()
	var after_y: float = ed.arena_geom.get_ground_height(Vector2(4.0, 4.0))
	if after_y <= before_y + 0.5:
		ctx.root.remove_child(ed); ed.free()
		return "Sculpt under placed pillar did not raise ground enough: %.2f -> %.2f" % [before_y, after_y]

	# 6. 1024m large map: dynamic max brush radius >= 80m, proportional scale, and BasePlane cutout mask on sunken pit
	ed.create_new_map(&"me11_1024", "千里洼地验证", Vector2(512.0, 512.0), 0.5, &"shrine")
	await ctx.tree.process_frame
	if ed.get_max_brush_radius() < 80.0 or ed.ui.radius_slider.max_value < 80.0:
		ctx.root.remove_child(ed); ed.free()
		return "1024m map max brush radius too small: %.1f" % ed.get_max_brush_radius()
	ed.brush_radius = 10.0
	ed.scale_brush_radius(1.18)
	if ed.brush_radius < 11.5:
		ctx.root.remove_child(ed); ed.free()
		return "Proportional scale_brush_radius failed: %.2f" % ed.brush_radius

	ed.set_tool_mode(&"sculpt", &"lower")
	ed.brush_radius = 6.0
	ed.brush_strength = 1.2
	ed.apply_brush_at(Vector2(40.0, 40.0), false, 1.0)
	var pit_h: float = ed.map_def.terrain.sample_height(Vector2(40.0, 40.0))
	if pit_h >= -0.2:
		ctx.root.remove_child(ed); ed.free()
		return "Lower brush failed to carve sunken pit on 1024m map: %.2f" % pit_h
	var tf_big: TerrainHeightfield = ed.map_def.terrain
	var fg: Vector2 = tf_big.world_to_grid_f(Vector2(40.0, 40.0))
	var pcx: int = clampi(int(floor(fg.x / float(ArenaBuilder.TERRAIN_CHUNK_CELLS))), 0, ed.arena_node._terrain_chunks_x - 1)
	var pcz: int = clampi(int(floor(fg.y / float(ArenaBuilder.TERRAIN_CHUNK_CELLS))), 0, ed.arena_node._terrain_chunks_z - 1)
	if ed.arena_node._terrain_chunk_mask_img == null or ed.arena_node._terrain_chunk_mask_img.get_pixel(pcx, pcz).r < 0.5:
		ctx.root.remove_child(ed); ed.free()
		return "BasePlane chunk cutout mask not set for carved sunken pit chunk (%d,%d)" % [pcx, pcz]

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME12: Terrain Brush & Editing Batch-2 Upgrades (noise brush, multi-axis quad/X/Z symmetry + 3-mirror shader,
## auto-paint by slope/water, reset flat, empty sparse page pruning, height bounds, materialized-only slope/water undo & LOD skirts)
func _test_me12() -> String:
	var ed := MapEditorScene.new()
	ctx.root.add_child(ed)
	await ctx.tree.process_frame

	ed.create_new_map(&"me12_arena", "二期地形验证", Vector2(16.0, 16.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# 0. Verify all brush buttons, falloff options & surface options have valid procedural icons
	for bid: StringName in ed.ui.brush_buttons.keys():
		var bb: Button = ed.ui.brush_buttons[bid]
		if bb.icon == null or bb.icon.get_width() < 16:
			ctx.root.remove_child(ed); ed.free()
			return "Missing brush icon for %s" % String(bid)
	if ed.ui.falloff_opt.get_item_icon(0) == null or ed.ui.surface_option.get_item_icon(0) == null:
		ctx.root.remove_child(ed); ed.free()
		return "Missing falloff or surface swatch icon in MapEditorUI"

	# 1. Noise brush creates organic non-uniform relief
	ed.set_tool_mode(&"sculpt", &"noise")
	ed.brush_radius = 4.0
	ed.brush_strength = 1.2
	ed.apply_brush_at(Vector2(0.0, 0.0), false, 1.0)
	var min_n: float = 1e9
	var max_n: float = -1e9
	for ox: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
		for oz: float in [-2.0, -1.0, 0.0, 1.0, 2.0]:
			var h: float = ed.map_def.terrain.sample_height(Vector2(ox, oz))
			min_n = minf(min_n, h)
			max_n = maxf(max_n, h)
	if max_n - min_n < 0.08:
		ctx.root.remove_child(ed); ed.free()
		return "Noise brush did not produce varied relief: min=%.3f max=%.3f" % [min_n, max_n]

	# 2. Quad symmetry sculpts all 4 quadrants + shader receives 3 mirrors
	ed.set_symmetry_mode(&"quad")
	ed.set_tool_mode(&"sculpt", &"raise")
	ed.brush_radius = 2.0
	ed.brush_strength = 1.0
	ed.apply_brush_at(Vector2(6.0, 6.0), false, 1.0)
	for qp: Vector2 in [Vector2(6.0, 6.0), Vector2(-6.0, 6.0), Vector2(6.0, -6.0), Vector2(-6.0, -6.0)]:
		if ed.map_def.terrain.sample_height(qp) < 0.4:
			ctx.root.remove_child(ed); ed.free()
			return "Quad symmetry missed quadrant %s: h=%.2f" % [str(qp), ed.map_def.terrain.sample_height(qp)]
	var m_pts: Array[Vector2] = ed.get_symmetry_mirrors_only(Vector2(6.0, 6.0))
	ed.arena_node.set_editor_brush_preview(true, Vector2(6.0, 6.0), 2.0, TerrainHeightfield.FALLOFF_SMOOTH, Color.GOLD, true, m_pts[0], m_pts)
	if int(ed.arena_node.terrain_shader_mat.get_shader_parameter("u_brush_mirror_count")) != 3:
		ctx.root.remove_child(ed); ed.free()
		return "Quad symmetry did not upload 3 shader mirrors"
	ed.arena_node.set_editor_brush_preview(false)
	ed.set_symmetry_mode(&"none")

	# 3. Auto-paint by slope/water + undo
	ed.set_tool_mode(&"sculpt", &"lower")
	ed.brush_radius = 2.5
	ed.brush_strength = 1.5
	ed.apply_brush_at(Vector2(-10.0, 0.0), false, 1.5) # carve below water_level (-0.6)
	var ap_updated: int = ed.run_auto_paint_terrain()
	if ap_updated <= 0:
		ctx.root.remove_child(ed); ed.free()
		return "run_auto_paint_terrain() updated 0 chunks"
	if ed.map_def.terrain.sample_surface(Vector2(-10.0, 0.0)) != TerrainHeightfield.SURFACE_SHALLOW_WATER:
		ctx.root.remove_child(ed); ed.free()
		return "Auto-paint did not mark underwater pit as SURFACE_SHALLOW_WATER"
	if not ed.undo():
		ctx.root.remove_child(ed); ed.free()
		return "Undo after auto-paint failed"

	# 4. Height bounds expansion allows sculpting taller than default 8.0m
	ed.set_height_bounds(-12.0, 24.0)
	ed.set_tool_mode(&"sculpt", &"flatten")
	ed.flatten_target_height = 14.0
	ed.brush_radius = 2.5
	ed.brush_strength = 1.0
	ed.apply_brush_at(Vector2(0.0, 10.0), false, 1.0)
	if ed.map_def.terrain.sample_height(Vector2(0.0, 10.0)) < 12.0:
		ctx.root.remove_child(ed); ed.free()
		return "Expanded max_height=24.0 failed to sculpt 14m peak: %.2f" % ed.map_def.terrain.sample_height(Vector2(0.0, 10.0))

	# 5. Reset to flat + undo + empty page pruning
	ed.reset_terrain_flat()
	if ed.map_def.terrain.get_allocated_page_count() != 0:
		ctx.root.remove_child(ed); ed.free()
		return "reset_terrain_flat() left %d pages" % ed.map_def.terrain.get_allocated_page_count()
	if not ed.undo() or ed.map_def.terrain.get_allocated_page_count() == 0:
		ctx.root.remove_child(ed); ed.free()
		return "Undo after reset_terrain_flat() did not restore pages"

	# Direct prune check: flatten back to base_height then prune
	ed.reset_terrain_flat()
	ed.map_def.terrain.set_vertex_height(5, 5, 1.0)
	ed.map_def.terrain.set_vertex_height(5, 5, ed.map_def.terrain.base_height)
	var pruned: int = ed.map_def.terrain.prune_flat_pages()
	if pruned < 1 or ed.map_def.terrain.get_allocated_height_page_count() != 0:
		ctx.root.remove_child(ed); ed.free()
		return "prune_flat_pages() failed to reclaim flattened page: pruned=%d" % pruned

	# 6. 1024m large map: slope/water change only updates materialized chunks + LOD2 skirt geometry
	ed.create_new_map(&"me12_1024", "千里裙边验证", Vector2(512.0, 512.0), 0.5, &"shrine")
	await ctx.tree.process_frame
	ed.set_tool_mode(&"sculpt", &"raise")
	ed.brush_radius = 4.0
	ed.brush_strength = 1.2
	ed.apply_brush_at(Vector2(20.0, 20.0), false, 1.0)
	var chunks_before: int = ed.arena_node.terrain_chunk_nodes.size()
	ed.set_max_walkable_slope_deg(42.0, true)
	ed.set_water_level(-1.2, true)
	var chunks_after: int = ed.arena_node.terrain_chunk_nodes.size()
	if chunks_after > chunks_before + 4:
		ctx.root.remove_child(ed); ed.free()
		return "Slope/water update materialized untouched 1024m chunks: %d -> %d" % [chunks_before, chunks_after]
	if not ed.undo() or absf(ed.map_def.terrain.water_level - (-0.6)) > 0.05:
		ctx.root.remove_child(ed); ed.free()
		return "Undo after set_water_level failed: %.2f" % ed.map_def.terrain.water_level

	# Verify coarse LOD2 mesh appends perimeter skirt vertices (base 17x17=289 verts, with skirts > 289)
	var tf_big: TerrainHeightfield = ed.map_def.terrain
	var fg: Vector2 = tf_big.world_to_grid_f(Vector2(20.0, 20.0))
	var scx: int = clampi(int(floor(fg.x / float(ArenaBuilder.TERRAIN_CHUNK_CELLS))), 0, ed.arena_node._terrain_chunks_x - 1)
	var scz: int = clampi(int(floor(fg.y / float(ArenaBuilder.TERRAIN_CHUNK_CELLS))), 0, ed.arena_node._terrain_chunks_z - 1)
	var lod2_mesh: ArrayMesh = ed.arena_node._build_terrain_chunk_mesh(tf_big, scx, scz, 2)
	var lod2_verts: PackedVector3Array = lod2_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if lod2_verts.size() <= 17 * 17:
		ctx.root.remove_child(ed); ed.free()
		return "LOD2 chunk mesh missing perimeter skirts: verts=%d" % lod2_verts.size()

	ctx.root.remove_child(ed)
	ed.free()
	return ""

func _test_me13() -> String:
	# 1. Expanded catalog count & key new assets across all 6 categories
	var prefabs: Array[Dictionary] = MapPrefabCatalog.get_prefabs()
	if prefabs.size() < 36:
		return "Expected >= 36 prefabs in expanded catalog, got %d" % prefabs.size()
	var required_ids: Array[StringName] = [
		&"ice_pillar", &"snow_rock", &"canyon_rock", &"lacquer_post", &"copper_mirror", &"bridge_gate",
		&"wood_bridge", &"grip_island", &"bamboo_grove", &"weeping_willow", &"shide_rope",
		&"flower_patch", &"reed_patch", &"sakura_bush",
		&"wind_chime", &"shallow_puddle", &"dry_leaves", &"firefly_swarm",
		&"ffa_spawn", &"patrol_anchor",
	]
	for rid: StringName in required_ids:
		var pd: Dictionary = MapPrefabCatalog.get_prefab_by_id(rid)
		if pd.is_empty():
			return "Missing expanded prefab id: %s" % String(rid)
		if String(pd.get("desc", "")).is_empty():
			return "Prefab %s missing tactical desc tooltip" % String(rid)

	# 2. Boot MapEditorScene & verify obstacle height + ground elevation sync in ArenaBuilder
	var ed_scn: PackedScene = load("res://scenes/editor/MapEditor.tscn") as PackedScene
	var ed: MapEditorScene = ed_scn.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	await ctx.tree.process_frame
	ed.create_new_map(&"me13_prefabs", "ME13预置测试", Vector2(20.0, 20.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# Raise terrain at (4, 4) so base_y > 0.3m
	ed.brush_radius = 4.0
	ed.brush_strength = 1.6
	ed.set_tool_mode(&"sculpt", &"raise")
	ed.apply_brush_at(Vector2(4.0, 4.0), false, 1.0)
	var gy_hill: float = ed.map_def.terrain.sample_height(Vector2(4.0, 4.0))
	if gy_hill < 0.3:
		ctx.root.remove_child(ed); ed.free()
		return "Failed to raise hill for ME13 base_y test: %.2f" % gy_hill

	ed.set_prefab_placement(&"ice_pillar")
	var ice_ref: Dictionary = ed.place_active_prefab_at(Vector2(4.0, 4.0), true)
	ed.update_selected_object({"height": 4.6})
	var solids: Node = ed.arena_node.get_node_or_null("SolidWalls")
	var ice_body: StaticBody3D = solids.get_node_or_null(String(ice_ref["id"])) as StaticBody3D if solids != null else null
	if ice_body == null:
		ctx.root.remove_child(ed); ed.free()
		return "ice_pillar StaticBody3D not created in ArenaBuilder"
	var expected_cy: float = gy_hill + 4.6 * 0.5
	var actual_cy: float = ice_body.position.y
	if absf(actual_cy - expected_cy) > 0.25:
		ctx.root.remove_child(ed); ed.free()
		return "ice_pillar did not honor custom height/base_y: y=%.2f expected=%.2f" % [actual_cy, expected_cy]
	var col_n: CollisionShape3D = ice_body.get_child(0) as CollisionShape3D
	if col_n == null or not (col_n.shape is BoxShape3D) or absf((col_n.shape as BoxShape3D).size.y - 4.6) > 0.05:
		ctx.root.remove_child(ed); ed.free()
		return "ice_pillar collision height did not update to 4.6m"

	# 3. Wood bridge distinct kind & incremental water_pool / grip_island 3D rebuild
	ed.set_prefab_placement(&"wood_bridge")
	var br_ref: Dictionary = ed.place_active_prefab_at(Vector2(-6.0, 0.0), true)
	var br_dict: Dictionary = ed.map_def.elevated_zones[int(br_ref["index"])]
	if br_dict.get("kind", &"") != &"wood_bridge":
		ctx.root.remove_child(ed); ed.free()
		return "wood_bridge kind mismatch: %s" % String(br_dict.get("kind", &""))
	ed.set_prefab_placement(&"water_pool")
	ed.place_active_prefab_at(Vector2(-6.0, 6.0), true)
	ed.set_prefab_placement(&"grip_island")
	ed.place_active_prefab_at(Vector2(8.0, -6.0), true)
	var wg_node: Node = ed.arena_node.get_node_or_null("WaterAndGripZones")
	if wg_node == null or wg_node.get_child_count() < 4:
		ctx.root.remove_child(ed); ed.free()
		return "WaterAndGripZones not incrementally rebuilt after placing water_pool & grip_island"

	# 4. Exact-footprint-first picking: small pillar inside large terrace wins; thin wall edge hits
	ed.set_prefab_placement(&"terrace_high")
	ed.place_active_prefab_at(Vector2(-10.0, -10.0), true)
	ed.set_prefab_placement(&"pillar_stone")
	var pil_ref: Dictionary = ed.place_active_prefab_at(Vector2(-10.0, -10.0), true)
	var picked_inner: Dictionary = MapPrefabCatalog.pick_object_at(ed.map_def, Vector2(-10.0, -10.0))
	if picked_inner.get("id", &"") != pil_ref.get("id", &""):
		ctx.root.remove_child(ed); ed.free()
		return "Small pillar inside terrace should win pick: got %s expected %s" % [String(picked_inner.get("id", &"")), String(pil_ref.get("id", &""))]

	ed.set_prefab_placement(&"wall_reflective")
	ed.placement_rot_quarter = 0 # 4.0 x 0.8 along X
	var wall_ref: Dictionary = ed.place_active_prefab_at(Vector2(0.0, -10.0), true)
	var picked_edge: Dictionary = MapPrefabCatalog.pick_object_at(ed.map_def, Vector2(1.85, -10.0))
	if picked_edge.get("id", &"") != wall_ref.get("id", &""):
		ctx.root.remove_child(ed); ed.free()
		return "Thin wall edge pick failed: got %s expected %s" % [String(picked_edge.get("id", &"")), String(wall_ref.get("id", &""))]

	# 5. 5-mode symmetry ramp orientation & 3-mirror ghost + cylinder ghost for circle prefabs
	ed.set_symmetry_mode(&"mirror_x")
	ed.set_prefab_placement(&"stone_ramp")
	ed.placement_rot_quarter = 1 # dir = (+1, 0) East
	var ramps_before: int = ed.map_def.ramps.size()
	ed.place_active_prefab_at(Vector2(6.0, 2.0), true)
	if ed.map_def.ramps.size() != ramps_before + 2:
		ctx.root.remove_child(ed); ed.free()
		return "mirror_x stone_ramp should place 2 ramps, got %d" % (ed.map_def.ramps.size() - ramps_before)
	var d_primary: Vector2 = ed.map_def.ramps[ramps_before]["dir"]
	var d_mirror: Vector2 = ed.map_def.ramps[ramps_before + 1]["dir"]
	if d_primary.x < 0.5 or d_mirror.x > -0.5:
		ctx.root.remove_child(ed); ed.free()
		return "mirror_x ramp dir not mirrored: primary=%s mirror=%s" % [str(d_primary), str(d_mirror)]

	ed.set_symmetry_mode(&"quad")
	ed.set_prefab_placement(&"tall_grass")
	ed._update_placement_ghost(Vector2(5.0, 5.0), true)
	if not ed._ghost_cyl.visible or ed._ghost_body.visible:
		ctx.root.remove_child(ed); ed.free()
		return "Circle prefab tall_grass should display cylinder ghost, not box"
	var vis_mirrors: int = 0
	for gm: Dictionary in ed._mirror_ghosts:
		if (gm["root"] as Node3D).visible:
			vis_mirrors += 1
	if vis_mirrors != 3:
		ctx.root.remove_child(ed); ed.free()
		return "Quad symmetry should show 3 mirror ghosts, got %d" % vis_mirrors

	# 6. New ambient_triggers, ffa_spawn_points & patrol_points round-trip via MapFileSerializer
	ed.set_symmetry_mode(&"none")
	ed.set_prefab_placement(&"wind_chime")
	ed.place_active_prefab_at(Vector2(2.0, 6.0), true)
	ed.set_prefab_placement(&"ffa_spawn")
	ed.place_active_prefab_at(Vector2(-4.0, -4.0), true)
	ed.set_prefab_placement(&"patrol_anchor")
	ed.place_active_prefab_at(Vector2(4.0, -4.0), true)
	var round_dict: Dictionary = MapFileSerializer.map_to_dict(ed.map_def)
	var restored: MapDefinition = MapFileSerializer.dict_to_map(round_dict)
	if restored == null or restored.ambient_triggers.is_empty() or restored.grip_zones.is_empty() or restored.ffa_spawn_points.is_empty() or restored.patrol_points.is_empty():
		ctx.root.remove_child(ed); ed.free()
		return "Serializer round-trip dropped new prefab arrays"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

func _test_me14() -> String:
	# 1. Procedural 20x20 Sumi-e prefab icons for all 36 prefabs
	var icons_cls = load("res://scripts/editor/map_editor_icons.gd")
	for pd: Dictionary in MapPrefabCatalog.get_prefabs():
		var tex: ImageTexture = icons_cls.get_prefab_icon(pd["id"], pd.get("color", Color.WHITE))
		if tex == null or tex.get_width() != 20 or tex.get_height() != 20:
			return "Invalid Sumi-e prefab icon for %s" % String(pd["id"])

	var ed_scn: PackedScene = load("res://scenes/editor/MapEditor.tscn") as PackedScene
	var ed: MapEditorScene = ed_scn.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	await ctx.tree.process_frame
	ed.create_new_map(&"me14_prefabs_b2", "ME14第二批测试", Vector2(24.0, 24.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# 2. Snap steps & recent prefabs strip
	ed.set_placement_snap_step(2.0)
	var sp2: Vector2 = ed.snap_world_pos(Vector2(3.4, -2.6), true)
	if absf(sp2.x - 4.0) > 0.01 or absf(sp2.y - (-2.0)) > 0.01:
		ctx.root.remove_child(ed); ed.free()
		return "2.0m snap failed: got %s" % str(sp2)
	ed.set_placement_snap_step(0.0)
	var sp0: Vector2 = ed.snap_world_pos(Vector2(3.37, -2.61), true)
	if absf(sp0.x - 3.37) > 0.001:
		ctx.root.remove_child(ed); ed.free()
		return "0.0m free snap altered position: %s" % str(sp0)
	ed.set_placement_snap_step(0.5)

	for pid: StringName in [&"pillar_stone", &"ice_pillar", &"wood_bridge", &"bamboo_grove", &"wind_chime", &"stone_ramp", &"tall_grass"]:
		ed.set_prefab_placement(pid)
	if ed.recent_prefab_ids.size() != 6 or ed.recent_prefab_ids[0] != &"tall_grass":
		ctx.root.remove_child(ed); ed.free()
		return "Recent prefabs cap/order mismatch: %s" % str(ed.recent_prefab_ids)

	# 3. Eyedropper pick inherits prefab_id & rotation quarter
	ed.set_prefab_placement(&"stone_ramp")
	ed.placement_rot_quarter = 2
	ed.place_active_prefab_at(Vector2(10.0, 4.0), true)
	ed.set_prefab_placement(&"pillar_stone")
	ed.placement_rot_quarter = 0
	ed.set_tool_mode(&"select")
	var eye_ok: bool = ed.eyedropper_pick_at(Vector2(10.0, 4.0))
	if not eye_ok or ed.tool_mode != &"place" or ed.active_prefab_id != &"stone_ramp" or ed.placement_rot_quarter != 2:
		var msg_eye: String = "Eyedropper failed: ok=%s mode=%s id=%s rot=%d" % [str(eye_ok), String(ed.tool_mode), String(ed.active_prefab_id), ed.placement_rot_quarter]
		ctx.root.remove_child(ed); ed.free()
		return msg_eye

	# 4. In-place kind & shape switching + ID rename trigger synchronization + undo coalescing
	ed.set_prefab_placement(&"gate_mechanism")
	var gate_ref: Dictionary = ed.place_active_prefab_at(Vector2(-6.0, 0.0), true)
	var old_gate_id: StringName = gate_ref["id"]
	ed.set_prefab_placement(&"trigger_zone_box")
	var tz_ref: Dictionary = ed.place_active_prefab_at(Vector2(0.0, 6.0), true)
	var old_tz_id: StringName = tz_ref["id"]

	ed.add_trigger_rule(
		{"type": &"on_actor_enter_zone", "zone_id": old_tz_id},
		{"type": &"set_obstacle_active", "obstacle_id": old_gate_id, "active": false}
	)
	# Switch zone shape to circle & rename zone
	ed.select_object_ref(tz_ref, false)
	ed.update_selected_object({"shape": &"circle"})
	ed.update_selected_object({"id": "secret_pad"})
	if ed.map_def.trigger_zones[int(tz_ref["index"])]["shape"] != &"circle":
		ctx.root.remove_child(ed); ed.free()
		return "In-place shape switch to circle failed"
	if ed.map_def.map_triggers[0]["event"]["zone_id"] != &"secret_pad":
		ctx.root.remove_child(ed); ed.free()
		return "Trigger zone_id was not synced on rename"

	# Switch gate kind to ice_pillar & rename gate
	ed.select_object_ref(gate_ref, false)
	ed.update_selected_object({"kind": &"ice_pillar"})
	ed.update_selected_object({"id": "frost_gate"})
	if ed.map_def.obstacles[int(gate_ref["index"])]["kind"] != &"ice_pillar":
		ctx.root.remove_child(ed); ed.free()
		return "In-place kind switch to ice_pillar failed"
	if ed.map_def.map_triggers[0]["actions"][0]["obstacle_id"] != &"frost_gate":
		ctx.root.remove_child(ed); ed.free()
		return "Trigger obstacle_id was not synced on rename"

	# Rapid SpinBox tweaks coalesce into a single undo snapshot
	var undo_before: int = ed.history._undo_stack.size()
	ed.update_selected_object({"height": 3.0})
	ed.update_selected_object({"height": 3.2})
	ed.update_selected_object({"height": 3.4})
	if ed.history._undo_stack.size() != undo_before + 1:
		ctx.root.remove_child(ed); ed.free()
		return "Rapid height tweaks did not coalesce undo stack: %d -> %d" % [undo_before, ed.history._undo_stack.size()]

	# 5. Scene Object Outliner listing & focus selection
	var listing: Dictionary = MapPrefabCatalog.list_scene_objects(ed.map_def)
	var items_arr: Array = listing.get("items", [])
	if items_arr.size() < 6 or ed.ui.outliner_list.item_count != items_arr.size():
		ctx.root.remove_child(ed); ed.free()
		return "Outliner list count mismatch: data=%d ui=%d" % [items_arr.size(), ed.ui.outliner_list.item_count]
	if not ed.snap_selected_to_ground():
		ctx.root.remove_child(ed); ed.free()
		return "snap_selected_to_ground failed on selected obstacle"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

func _count_meshes_and_colliders(node: Node, out_counts: Dictionary) -> void:
	if node is MeshInstance3D:
		out_counts["meshes"] = int(out_counts["meshes"]) + 1
	if node is CollisionShape3D:
		out_counts["colliders"] = int(out_counts["colliders"]) + 1
	for ch: Node in node.get_children():
		_count_meshes_and_colliders(ch, out_counts)

func _test_me15() -> String:
	var ed_scn: PackedScene = load("res://scenes/editor/MapEditor.tscn") as PackedScene
	var ed: MapEditorScene = ed_scn.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	await ctx.tree.process_frame
	ed.create_new_map(&"me15_preview_mode", "ME15预览与单次模式", Vector2(20.0, 20.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# 1. Real 3D translucent prefab preview meshes across obstacle / structure / stealth / ambient / logic
	for pid: StringName in [&"bridge_gate", &"wood_bridge", &"maple_tree", &"wind_chime", &"trigger_zone_box"]:
		ed.set_prefab_placement(pid)
		ed._update_placement_ghost(Vector2(4.0, 4.0), true)
		if ed._ghost_model_holder.get_child_count() == 0:
			ctx.root.remove_child(ed); ed.free()
			return "Real 3D preview model missing for %s" % String(pid)
		var cnt: Dictionary = {"meshes": 0, "colliders": 0}
		_count_meshes_and_colliders(ed._ghost_model_holder, cnt)
		if int(cnt["meshes"]) < 1 or int(cnt["colliders"]) != 0:
			ctx.root.remove_child(ed); ed.free()
			return "Preview %s invalid counts: meshes=%d colliders=%d" % [String(pid), int(cnt["meshes"]), int(cnt["colliders"])]

	# 2. Out-of-bounds red tint toggle & recovery + quad 3-mirror real 3D previews
	ed.set_symmetry_mode(&"quad")
	ed.set_prefab_placement(&"wood_bridge")
	ed._update_placement_ghost(Vector2(40.0, 40.0), true) # Out of bounds
	if not ed._ghost_last_invalid:
		ctx.root.remove_child(ed); ed.free()
		return "Out-of-bounds preview should set invalid red tint"
	ed._update_placement_ghost(Vector2(5.0, 5.0), true) # Back in bounds
	if ed._ghost_last_invalid:
		ctx.root.remove_child(ed); ed.free()
		return "In-bounds preview should clear invalid tint"
	for gm: Dictionary in ed._mirror_ghosts:
		var mh: Node3D = gm.get("model_holder", null) as Node3D
		if mh == null or mh.get_child_count() == 0:
			ctx.root.remove_child(ed); ed.free()
			return "Quad symmetry mirror ghost missing real 3D preview model"

	# 3. Single-shot vs continuous placement toggle
	ed.set_symmetry_mode(&"none")
	if ed.keep_placing_after_place or not ed.ui.prefab_cont_chk.disabled:
		ctx.root.remove_child(ed); ed.free()
		return "Default placement mode should be single-shot with drag-paint checkbox disabled"

	ed.set_prefab_placement(&"pillar_stone")
	var r1: Dictionary = ed.handle_place_click(Vector2(-4.0, 0.0), true, false)
	if r1.is_empty() or ed.tool_mode != &"select" or ed.selected_obj_ref.get("id", &"") != r1.get("id", &""):
		ctx.root.remove_child(ed); ed.free()
		return "Single-shot placement should return to select mode and keep newly placed object selected"

	# Shift+Click in single-shot mode temporarily stays in place mode
	ed.set_prefab_placement(&"pillar_stone")
	ed.handle_place_click(Vector2(-2.0, 0.0), true, true)
	if ed.tool_mode != &"place":
		ctx.root.remove_child(ed); ed.free()
		return "Shift+click in single-shot mode should keep tool_mode == place"

	# Continuous placement mode stays in place mode & enables drag-paint checkbox
	ed.set_keep_placing_after_place(true)
	if ed.ui.prefab_cont_chk.disabled or not ed.ui.prefab_keep_placing_chk.button_pressed:
		ctx.root.remove_child(ed); ed.free()
		return "Enabling continuous placement should enable drag-paint checkbox"
	ed.set_prefab_placement(&"pillar_stone")
	ed.handle_place_click(Vector2(2.0, 0.0), true, false)
	if ed.tool_mode != &"place":
		ctx.root.remove_child(ed); ed.free()
		return "Continuous placement mode should stay in place mode after placing"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME16: Phase 1 — High-precision arbitrary rotation (45/15/5/1 deg), 2D OBB collision & ricochet,
## invisible collider volumes, decor_props layer, and vegetation random scale/rotation/seed placement.
func _test_me16() -> String:
	var ed_scene: PackedScene = load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if ed_scene == null:
		return "Failed to load MapEditor.tscn"
	var ed := ed_scene.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	await ctx.tree.process_frame
	ed.create_new_map(&"test_me16_p1", "一期测试", Vector2(20.0, 20.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# 1. High-precision rotation step (15 deg) & exact angle symmetry mirroring
	ed.set_rotation_step_deg(15.0)
	ed.placement_yaw_deg = 0.0
	ed.set_prefab_placement(&"wall_reflective")
	ed.rotate_placement(1.0)
	ed.rotate_placement(1.0)
	if absf(ed.placement_yaw_deg - 30.0) > 0.01:
		ctx.root.remove_child(ed); ed.free()
		return "Expected placement_yaw_deg=30 after two 15-deg steps, got %.2f" % ed.placement_yaw_deg
	ed.rotate_placement(-1.0)
	if absf(ed.placement_yaw_deg - 15.0) > 0.01:
		ctx.root.remove_child(ed); ed.free()
		return "Expected placement_yaw_deg=15 after CCW step, got %.2f" % ed.placement_yaw_deg

	ed.set_symmetry_mode(&"mirror_x")
	var mirs: Array[Dictionary] = ed.get_symmetry_mirror_transforms_deg(Vector2(4.0, 2.0), 30.0)
	if mirs.size() != 1 or absf(float(mirs[0]["yaw_deg"]) - 330.0) > 0.05:
		ctx.root.remove_child(ed); ed.free()
		return "mirror_x of 30 deg should yield 330 deg, got %s" % str(mirs)

	# 2. 45-degree rotated reflective wall: exact 2D OBB sweep & 45-deg reflection normal
	ed.set_symmetry_mode(&"none")
	var m_obb: MapDefinition = MapDefinition.create_blank_custom(&"obb_test", "OBB", Vector2(14.0, 14.0), false, 0.5)
	MapPrefabCatalog.place_prefab_ex(m_obb, &"wall_reflective", Vector2.ZERO, 45.0)
	var geom := ArenaGeometry.new()
	geom.load_from_map(m_obb)
	var sweep: ArenaGeometry.SweepHit = geom.sweep_circle_terrain_3d(Vector2(-4.0, 0.0), 1.0, Vector2(4.0, 0.0), 1.0, 0.12)
	if not sweep.hit or not sweep.reflective:
		ctx.root.remove_child(ed); ed.free()
		return "45-deg reflective wall should be hit and reflective"
	# Incoming (+1, 0) against 45-deg wall must produce diagonal normal with |nx| ~= |ny| ~= 0.707
	if absf(absf(sweep.normal.x) - 0.7071) > 0.08 or absf(absf(sweep.normal.y) - 0.7071) > 0.08:
		ctx.root.remove_child(ed); ed.free()
		return "45-deg OBB normal should be diagonal (~0.707, 0.707), got %s" % str(sweep.normal)
	# Point at (1.9, 0.0) would be inside unrotated 4x0.8 wall, but is outside 45-deg rotated wall
	if geom.is_point_inside_wall_only(Vector2(1.9, 0.0), 0.0):
		ctx.root.remove_child(ed); ed.free()
		return "Point (1.9, 0) should be outside 45-deg rotated wall (OBB vs AABB check)"

	# 3. Invisible collider: visible wireframe in editor_visual_mode=true, zero meshes in combat mode, still blocks!
	var m_inv: MapDefinition = MapDefinition.create_blank_custom(&"inv_test", "Inv", Vector2(14.0, 14.0), false, 0.5)
	MapPrefabCatalog.place_prefab_ex(m_inv, &"invisible_collider_box", Vector2(0.0, 0.0), 45.0)
	var ab_ed := ArenaBuilder.new()
	ab_ed.map_def = m_inv
	ab_ed.editor_visual_mode = true
	ab_ed._build_walls_and_obstacles(false)
	var cnt_ed: Dictionary = {"meshes": 0, "colliders": 0}
	_count_meshes_and_colliders(ab_ed, cnt_ed)
	ab_ed.free()
	var ab_play := ArenaBuilder.new()
	ab_play.map_def = m_inv
	ab_play.editor_visual_mode = false
	ab_play._build_walls_and_obstacles(false)
	var cnt_play: Dictionary = {"meshes": 0, "colliders": 0}
	_count_meshes_and_colliders(ab_play, cnt_play)
	ab_play.free()
	if int(cnt_ed["meshes"]) < 2 or int(cnt_play["meshes"]) != 0:
		ctx.root.remove_child(ed); ed.free()
		return "Invisible collider visual mismatch: editor_meshes=%d combat_meshes=%d" % [int(cnt_ed["meshes"]), int(cnt_play["meshes"])]
	var g_inv := ArenaGeometry.new()
	g_inv.load_from_map(m_inv)
	if not g_inv.is_point_inside_wall_only(Vector2(0.0, 0.0), 0.0):
		ctx.root.remove_child(ed); ed.free()
		return "Invisible collider must still authoritatively block in ArenaGeometry"

	# 4. Random scale/rotation/seed placement on vegetation & decor_props + .sbmap v3 round-trip
	ed.set_keep_placing_after_place(true)
	ed.set_random_scale_params(true, 0.70, 1.40, 0.10)
	ed.set_random_rot_params(true, &"full_360")
	ed.set_prefab_placement(&"prop_snow_pine")
	for pi in range(4):
		ed.place_active_prefab_at(Vector2(-6.0 + float(pi) * 3.5, 4.0), false, pi == 0)
	if ed.map_def.decor_props.size() != 4:
		ctx.root.remove_child(ed); ed.free()
		return "Expected 4 decor_props placed, got %d" % ed.map_def.decor_props.size()
	for dp: Dictionary in ed.map_def.decor_props:
		var sc: float = float(dp.get("scale", 0.0))
		var sd: int = int(dp.get("seed", 0))
		if sc < 0.69 or sc > 1.41 or sd == 0:
			ctx.root.remove_child(ed); ed.free()
			return "Random decor_prop scale/seed out of bounds: %s" % str(dp)

	# Also place a rotated sight_occluder and verify .sbmap v3 serialization round-trip
	ed.set_prefab_placement(&"tall_grass")
	ed.place_active_prefab_at(Vector2(5.0, -5.0), false, true)
	var ser_d: Dictionary = MapFileSerializer.map_to_dict(ed.map_def)
	var reloaded: MapDefinition = MapFileSerializer.dict_to_map(ser_d)
	if reloaded == null or reloaded.decor_props.size() != 4 or reloaded.sight_occluders.size() != 1:
		ctx.root.remove_child(ed); ed.free()
		return "Schema v3 round-trip failed for decor_props / sight_occluders"
	if absf(float(reloaded.decor_props[0].get("scale", 1.0)) - float(ed.map_def.decor_props[0].get("scale", 1.0))) > 0.001:
		ctx.root.remove_child(ed); ed.free()
		return "decor_props scale lost during .sbmap round-trip"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME17: Phase 2 — 20 new vegetation/rock prefabs (NatureMeshKit), MultiMeshInstance3D batching,
## and ecological scatter brush (mixed pool, min spacing, water/obstacle filtering, erase, 1-step undo).
func _test_me17() -> String:
	var ed_scene: PackedScene = load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if ed_scene == null:
		return "Failed to load MapEditor.tscn"
	var ed := ed_scene.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	await ctx.tree.process_frame
	ed.create_new_map(&"test_me17_p2", "二期生态散布测试", Vector2(24.0, 24.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# 1. Verify all 20 new Phase 2 vegetation & rock prefabs build real 3D previews with 0 colliders
	var phase2_ids: Array[StringName] = [
		&"prop_ancient_pine", &"prop_golden_ginkgo", &"prop_sakura_tree", &"prop_dead_tree",
		&"prop_bamboo_tall", &"prop_tea_bush", &"prop_fern_cluster", &"prop_moss_tuft",
		&"prop_lotus_cluster", &"prop_withered_reeds",
		&"prop_moss_boulder", &"prop_obsidian_spire", &"prop_layered_crag", &"prop_twin_peaks",
		&"prop_standing_stone", &"prop_flat_boulder", &"prop_rock_cluster", &"prop_gravel_pile",
		&"prop_stepping_stones", &"prop_stone_stele",
	]
	for pid: StringName in phase2_ids:
		var prev: Node3D = ArenaBuilder.build_prefab_preview_node(pid, 30.0, &"shrine", false, Vector2.ZERO, 1.15, 1.05, 12345)
		var cnt: Dictionary = {"meshes": 0, "colliders": 0}
		_count_meshes_and_colliders(prev, cnt)
		prev.free()
		if int(cnt["meshes"]) < 1 or int(cnt["colliders"]) != 0:
			ctx.root.remove_child(ed); ed.free()
			return "Phase 2 prefab %s invalid preview: meshes=%d colliders=%d" % [String(pid), int(cnt["meshes"]), int(cnt["colliders"])]

	# 2. Place a central obstacle & water zone to test scatter brush environment filtering
	MapPrefabCatalog.place_prefab_ex(ed.map_def, &"pillar_stone", Vector2(0.0, 0.0), 0.0)
	MapPrefabCatalog.place_prefab_ex(ed.map_def, &"water_pool", Vector2(4.0, 0.0), 0.0)
	ed._rebuild_objects_and_markers()

	ed.set_scatter_enabled(true)
	ed.set_scatter_params(6.5, 8, 1.5, true, true, true)
	ed.toggle_scatter_pool_prefab(&"prop_ancient_pine")
	ed.toggle_scatter_pool_prefab(&"prop_fern_cluster")
	ed.toggle_scatter_pool_prefab(&"prop_moss_boulder")
	var spawned: int = ed.apply_scatter_at(Vector2.ZERO, true)
	if spawned < 3 or ed.map_def.decor_props.size() != spawned:
		ctx.root.remove_child(ed); ed.free()
		return "Scatter brush expected >=3 spawned props, got %d (array=%d)" % [spawned, ed.map_def.decor_props.size()]

	# Verify min spacing & water/obstacle avoidance
	for i in range(ed.map_def.decor_props.size()):
		var ci: Vector2 = ed.map_def.decor_props[i].get("center", Vector2.ZERO)
		if ed.arena_geom.is_point_in_water(ci, 0.25) or ed.arena_geom.is_point_inside_wall_only(ci, 0.30):
			ctx.root.remove_child(ed); ed.free()
			return "Scatter brush placed prop inside water or obstacle at %s" % str(ci)
		for j in range(i + 1, ed.map_def.decor_props.size()):
			var cj: Vector2 = ed.map_def.decor_props[j].get("center", Vector2.ZERO)
			if ci.distance_to(cj) < 1.45:
				ctx.root.remove_child(ed); ed.free()
				return "Scatter min_spacing violated: dist=%.2f" % ci.distance_to(cj)

	# Single Ctrl+Z undo must clear the entire scatter stroke
	ed.undo()
	if not ed.map_def.decor_props.is_empty():
		ctx.root.remove_child(ed); ed.free()
		return "Undo after scatter stroke should restore 0 decor_props, got %d" % ed.map_def.decor_props.size()

	# Re-scatter and test Shift-erase clears foliage/props while preserving obstacles
	var obs_before: int = ed.map_def.obstacles.size()
	ed.apply_scatter_at(Vector2.ZERO, true)
	var erased: int = ed.erase_scatter_at(Vector2.ZERO, true)
	if erased < 3 or not ed.map_def.decor_props.is_empty() or ed.map_def.obstacles.size() != obs_before:
		ctx.root.remove_child(ed); ed.free()
		return "Scatter erase mismatch: erased=%d rem_props=%d obs=%d/%d" % [erased, ed.map_def.decor_props.size(), ed.map_def.obstacles.size(), obs_before]

	# 3. Verify MultiMeshInstance3D batching when >= 6 moss_tuft props exist
	ed.set_scatter_enabled(false)
	for mi in range(8):
		MapPrefabCatalog.place_prefab_ex(ed.map_def, &"prop_moss_tuft", Vector2(-7.0 + float(mi) * 1.8, -6.0), float(mi) * 45.0, Vector2.ZERO, 1.0, 1.0, 500 + mi)
	ed.arena_node.multimesh_batch_count = 0
	ed.arena_node.multimesh_instance_count = 0
	ed.arena_node.rebuild_objects_only()
	if ed.arena_node.multimesh_batch_count < 1 or ed.arena_node.multimesh_instance_count < 8:
		ctx.root.remove_child(ed); ed.free()
		return "Expected MultiMesh batching for 8 moss_tuft props, got batches=%d instances=%d" % [ed.arena_node.multimesh_batch_count, ed.arena_node.multimesh_instance_count]

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME18: Phase 3 — 16 Japanese architecture & folk-prop prefabs (BuildingMeshKit),
## non-colliding architecture + explicit invisible_collider pairing, and .sbmap v3 round-trip.
func _test_me18() -> String:
	var ed_scene: PackedScene = load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if ed_scene == null:
		return "Failed to load MapEditor.tscn"
	var ed := ed_scene.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	await ctx.tree.process_frame
	ed.create_new_map(&"test_me18_p3", "三期和风建筑测试", Vector2(24.0, 24.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# 1. Verify all 16 new Phase 3 architecture & folk props build real 3D previews with 0 colliders
	var phase3_ids: Array[StringName] = [
		&"arch_torii_grand", &"arch_torii_small", &"arch_pavilion", &"arch_machiya",
		&"arch_tea_house", &"arch_watchtower", &"arch_shrine_hall", &"arch_dobei_wall",
		&"arch_dobei_corner", &"arch_bamboo_fence",
		&"prop_chozuya", &"prop_ema_rack", &"prop_jizo_shrine", &"prop_war_banner",
		&"prop_crates_barrels", &"prop_wooden_boat",
	]
	for pid: StringName in phase3_ids:
		var prev: Node3D = ArenaBuilder.build_prefab_preview_node(pid, 45.0, &"shrine", false, Vector2.ZERO, 1.0, 1.0, 777)
		var cnt: Dictionary = {"meshes": 0, "colliders": 0}
		_count_meshes_and_colliders(prev, cnt)
		prev.free()
		if int(cnt["meshes"]) < 1 or int(cnt["colliders"]) != 0:
			ctx.root.remove_child(ed); ed.free()
			return "Phase 3 prefab %s invalid preview: meshes=%d colliders=%d" % [String(pid), int(cnt["meshes"]), int(cnt["colliders"])]

	# 2. Non-colliding Torii + explicit invisible_collider pillar pairing
	MapPrefabCatalog.place_prefab_ex(ed.map_def, &"arch_torii_grand", Vector2.ZERO, 45.0)
	MapPrefabCatalog.place_prefab_ex(ed.map_def, &"arch_machiya", Vector2(8.0, -6.0), 15.0)
	ed._rebuild_objects_and_markers()
	if ed.arena_geom.is_point_inside_wall_only(Vector2.ZERO, 0.0):
		ctx.root.remove_child(ed); ed.free()
		return "Non-colliding Torii doorway center must remain walkable/passable"

	# Add explicit invisible collider at one pillar position
	MapPrefabCatalog.place_prefab_ex(ed.map_def, &"invisible_collider_box", Vector2(-3.0, 0.0), 45.0)
	ed._rebuild_objects_and_markers()
	if not ed.arena_geom.is_point_inside_wall_only(Vector2(-3.0, 0.0), 0.0) or ed.arena_geom.is_point_inside_wall_only(Vector2.ZERO, 0.0):
		ctx.root.remove_child(ed); ed.free()
		return "Explicit invisible_collider should block its volume while keeping Torii doorway clear"

	# 3. Verify total catalog size (>= 75 prefabs) & .sbmap v3 round-trip
	if MapPrefabCatalog.get_prefabs().size() < 75:
		ctx.root.remove_child(ed); ed.free()
		return "Expected >= 75 prefabs after Phase 3, got %d" % MapPrefabCatalog.get_prefabs().size()
	var ser: Dictionary = MapFileSerializer.map_to_dict(ed.map_def)
	var reloaded: MapDefinition = MapFileSerializer.dict_to_map(ser)
	if reloaded == null or reloaded.decor_props.size() != 2 or absf(float(reloaded.decor_props[0].get("yaw_deg", 0.0)) - 45.0) > 0.01:
		ctx.root.remove_child(ed); ed.free()
		return "Phase 3 architecture .sbmap v3 round-trip failed"

	ctx.root.remove_child(ed)
	ed.free()
	return ""

## ME19: Map Editor UI 2.0 Redesign — Top Context Tool Strip + Popovers,
## 6-column collapsible icon-only asset palette, and right-dock Inspector + Tree Outliner.
func _test_me19() -> String:
	var ed_scene: PackedScene = load("res://scenes/editor/MapEditor.tscn") as PackedScene
	if ed_scene == null:
		return "Failed to load MapEditor.tscn"
	var ed := ed_scene.instantiate() as MapEditorScene
	ctx.root.add_child(ed)
	await ctx.tree.process_frame
	# Empty state: context_bar should be hidden
	if ed.ui.context_bar == null or ed.ui.context_bar.visible:
		ctx.root.remove_child(ed); ed.free()
		return "context_bar should be hidden in welcome empty state"

	ed.create_new_map(&"test_me19_ui2", "UI2排版测试", Vector2(20.0, 20.0), 0.5, &"shrine")
	await ctx.tree.process_frame

	# 1. Context toolbar visible & popovers mutually exclusive
	if not ed.ui.context_bar.visible or not ed.ui.context_bar.is_ancestor_of(ed.ui.prefab_snap_opt):
		ctx.root.remove_child(ed); ed.free()
		return "Context toolbar should be visible and host snap/placement controls"
	ed.ui.btn_rand_popover.button_pressed = true
	if not ed.ui.rand_popover.visible or ed.ui.scatter_popover.visible:
		ctx.root.remove_child(ed); ed.free()
		return "Random transform popover toggle failed"
	ed.ui.btn_scatter_popover.button_pressed = true
	if not ed.ui.scatter_popover.visible or ed.ui.rand_popover.visible:
		ctx.root.remove_child(ed); ed.free()
		return "Scatter popover should open and close random popover"

	# 2. Left 6-column icon-only collapsible asset palette (11 categories including RPG entities)
	var cat_cnt: int = ed.ui.prefab_group_nodes.size()
	if cat_cnt < 11:
		ctx.root.remove_child(ed); ed.free()
		return "Expected >= 11 collapsible prefab categories, got %d" % cat_cnt
	var first_grid: GridContainer = ed.ui.prefab_group_nodes[0]["grid"] as GridContainer
	if first_grid == null or first_grid.columns != 6:
		ctx.root.remove_child(ed); ed.free()
		return "Asset palette grid should use 6 columns for compact icon tiles"
	var torii_btn: Button = ed.ui.prefab_buttons.get(&"arch_torii_grand", null) as Button
	if torii_btn == null or not torii_btn.text.is_empty() or torii_btn.icon == null:
		ctx.root.remove_child(ed); ed.free()
		return "Asset palette tile should be icon-only (empty text + non-null icon)"

	# Collapse all -> search auto-expands matches -> clear restores collapsed state
	ed.ui.set_all_prefab_groups_collapsed(true)
	if (ed.ui.prefab_group_nodes[0]["grid"] as Control).visible:
		ctx.root.remove_child(ed); ed.free()
		return "Collapse-all should hide category grids"
	ed.ui._filter_prefabs("鸟居")
	var arch_grp: Dictionary = ed.ui.prefab_group_nodes[3]
	if not (arch_grp["grid"] as Control).visible:
		ctx.root.remove_child(ed); ed.free()
		return "Searching '鸟居' should auto-expand matching architecture group"
	ed.ui._filter_prefabs("")
	if (arch_grp["grid"] as Control).visible:
		ctx.root.remove_child(ed); ed.free()
		return "Clearing search should restore collapsed state"

	# 3. Right dock structured Tree Outliner with group filter chips
	MapPrefabCatalog.place_prefab_ex(ed.map_def, &"arch_torii_grand", Vector2(0.0, 0.0), 45.0)
	MapPrefabCatalog.place_prefab_ex(ed.map_def, &"prop_ancient_pine", Vector2(4.0, 4.0), 0.0)
	ed._rebuild_objects_and_markers()
	if ed.ui.outliner_tree == null or not ed.ui.right_panel.is_ancestor_of(ed.ui.outliner_tree):
		ctx.root.remove_child(ed); ed.free()
		return "Structured Tree Outliner must be docked inside right_panel below Inspector"
	var root_ti: TreeItem = ed.ui.outliner_tree.get_root()
	if root_ti == null or root_ti.get_child_count() < 2:
		ctx.root.remove_child(ed); ed.free()
		return "Outliner tree should group scene objects into category branches"
	ed.ui.outliner_filter_group = "architecture"
	ed.ui._refresh_outliner()
	var filt_root: TreeItem = ed.ui.outliner_tree.get_root()
	if filt_root == null or filt_root.get_child_count() != 1:
		ctx.root.remove_child(ed); ed.free()
		return "Architecture filter chip should narrow outliner tree to 1 group"

	ctx.root.remove_child(ed)
	ed.free()
	return ""
