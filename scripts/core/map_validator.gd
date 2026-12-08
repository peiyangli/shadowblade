class_name MapValidator
extends RefCounted

## Static & runtime playability validator for custom maps before saving or launching a match.
## Checks bounds, spawn legality (wall/water/slope), spawn-to-spawn reachability via ArenaNavGraph,
## walkable area ratio, and trigger zone/obstacle reference integrity.

static func validate(map_def: MapDefinition) -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var issues: Array[Dictionary] = [] # { "severity": &"error"|&"warning", "message": String, "pos": Vector2, "has_pos": bool }

	if map_def == null:
		return {"ok": false, "errors": ["地图定义为空"], "warnings": [], "issues": [{"severity": &"error", "message": "地图定义为空", "pos": Vector2.ZERO, "has_pos": false}], "unreachable_points": []}

	if map_def.map_id == &"":
		_push_issue(errors, warnings, issues, &"error", "map_id 不能为空", Vector2.ZERO, false)

	var hs: Vector2 = map_def.get_effective_half_size()
	if hs.x < MapFileSerializer.MIN_HALF_EXTENT or hs.y < MapFileSerializer.MIN_HALF_EXTENT:
		_push_issue(errors, warnings, issues, &"error", "地图尺寸过小（最小 10m x 10m）", Vector2.ZERO, false)
	if hs.x > MapFileSerializer.MAX_HALF_EXTENT or hs.y > MapFileSerializer.MAX_HALF_EXTENT:
		var max_span: float = MapFileSerializer.MAX_HALF_EXTENT * 2.0
		_push_issue(errors, warnings, issues, &"error", "地图尺寸超出上限（最大 %.0fm x %.0fm）" % [max_span, max_span], Vector2.ZERO, false)

	var arena := ArenaGeometry.new()
	arena.load_from_map(map_def)

	# 1. Validate spawn points (Adventure mode only requires primary player spawn_a)
	const SPAWN_RADIUS: float = 0.45
	var is_adventure: bool = map_def.is_adventure_mode()
	_validate_spawn_point(arena, map_def.spawn_a, "主角出生点" if is_adventure else "出生点 A", SPAWN_RADIUS, errors, warnings, issues)
	if not is_adventure:
		_validate_spawn_point(arena, map_def.spawn_b, "出生点 B", SPAWN_RADIUS, errors, warnings, issues)
		if map_def.spawn_a.distance_to(map_def.spawn_b) < 2.5:
			_push_issue(errors, warnings, issues, &"error", "出生点 A 与出生点 B 距离过近（须 >= 2.5m）", (map_def.spawn_a + map_def.spawn_b) * 0.5, true)

	# 2. Validate reachability between spawn_a and spawn_b
	# Standard arenas (<= 128m x 128m) use authoritative 1m ArenaNavGraph;
	# Large worlds (> 128m) use an adaptive coarse macro-grid (<= 64x64) to stay < 5ms.
	var walkable_ratio: float = 1.0
	var unreachable_points: Array[Vector2] = []
	var nav_cell_size_used: float = ArenaNavGraph.CELL_SIZE
	var is_large_world: bool = (hs.x > 64.0 or hs.y > 64.0)
	if not is_large_world:
		var nav := ArenaNavGraph.new()
		nav.build_from_arena(arena, 0.45)
		var walkable_count: int = 0
		for b: int in nav.walkable:
			if b == 1:
				walkable_count += 1
		var total_cells: int = maxi(1, nav.walkable.size())
		walkable_ratio = float(walkable_count) / float(total_cells)
		if walkable_ratio < 0.25:
			_push_issue(errors, warnings, issues, &"warning", "可行走区域占比较低（%.0f%%），建议放缓陡坡或减少障碍" % (walkable_ratio * 100.0), Vector2.ZERO, false)

		var reach_mask: PackedByteArray = nav.compute_reachable_mask(map_def.spawn_a, arena)
		for gz in range(nav.grid_dim_z):
			for gx in range(nav.grid_dim_x):
				var idx: int = gz * nav.grid_dim_x + gx
				if idx < nav.walkable.size() and nav.walkable[idx] == 1:
					if idx >= reach_mask.size() or reach_mask[idx] == 0:
						unreachable_points.append(Vector2(nav.grid_min_x + float(gx) * ArenaNavGraph.CELL_SIZE, nav.grid_min_z + float(gz) * ArenaNavGraph.CELL_SIZE))

		if not is_adventure and errors.is_empty():
			if not nav.is_point_connected_to_mask(map_def.spawn_b, reach_mask, arena):
				_push_issue(errors, warnings, issues, &"error", "出生点 A 与出生点 B 之间无可行走连通路径（可能被陡坡/水域/墙体完全隔断）", map_def.spawn_b, true)
		if not unreachable_points.is_empty():
			_push_issue(errors, warnings, issues, &"warning", "存在 %d 处与出生点 A 不连通的孤立可行走网格（可开启连通性覆盖层查看）" % unreachable_points.size(), unreachable_points[0], true)
	else:
		var macro_res: Dictionary = _validate_large_world_macro(arena, map_def.spawn_a, map_def.spawn_b, hs)
		walkable_ratio = float(macro_res.get("walkable_ratio", 1.0))
		nav_cell_size_used = float(macro_res.get("cell_size", 16.0))
		if walkable_ratio < 0.20:
			_push_issue(errors, warnings, issues, &"warning", "大地图宏观可行走区域占比较低（%.0f%%）" % (walkable_ratio * 100.0), Vector2.ZERO, false)
		if not is_adventure and errors.is_empty() and not bool(macro_res.get("connected", true)):
			_push_issue(errors, warnings, issues, &"warning", "大地图宏观粗网格（%.0fm）未找到出生点 A→B 连通路径，请检查是否有连续断崖/深水隔断" % nav_cell_size_used, map_def.spawn_b, true)

	# 3. Validate trigger references
	var zone_ids: Dictionary = {}
	var zone_pos: Dictionary = {}
	for tz: Dictionary in map_def.trigger_zones:
		var zid: StringName = StringName(String(tz.get("id", "")))
		if zid != &"":
			zone_ids[zid] = true
			zone_pos[zid] = tz.get("center", Vector2.ZERO)

	var obs_ids: Dictionary = {}
	for obs: Dictionary in map_def.obstacles:
		var oid: StringName = StringName(String(obs.get("id", "")))
		if oid != &"":
			obs_ids[oid] = true
	for bw: Dictionary in map_def.breakable_walls:
		var bid: StringName = StringName(String(bw.get("id", "")))
		if bid != &"":
			obs_ids[bid] = true

	for trig: Dictionary in map_def.map_triggers:
		var tid: String = String(trig.get("id", "unnamed"))
		var ev: Dictionary = trig.get("event", {})
		var ev_zone: StringName = StringName(String(ev.get("zone_id", "")))
		if ev_zone != &"" and not zone_ids.has(ev_zone):
			_push_issue(errors, warnings, issues, &"error", "触发器 [%s] 引用了不存在的触发区: %s" % [tid, String(ev_zone)], Vector2.ZERO, false)
		var actions: Array = trig.get("actions", [])
		for act_v: Variant in actions:
			if not (act_v is Dictionary):
				continue
			var act: Dictionary = act_v as Dictionary
			var act_type: StringName = StringName(String(act.get("type", "")))
			if act_type == &"set_obstacle_active":
				var target_oid: StringName = StringName(String(act.get("obstacle_id", "")))
				if target_oid == &"" or not obs_ids.has(target_oid):
					var focus_p: Vector2 = zone_pos.get(ev_zone, Vector2.ZERO)
					_push_issue(errors, warnings, issues, &"error", "触发器 [%s] 动作引用了不存在的障碍物: %s" % [tid, String(target_oid)], focus_p, zone_pos.has(ev_zone))
			elif act_type == &"hazard_strike":
				var hz_id: StringName = StringName(String(act.get("zone_id", "")))
				if hz_id != &"" and not zone_ids.has(hz_id):
					_push_issue(errors, warnings, issues, &"error", "触发器 [%s] 危险区动作引用了不存在的触发区: %s" % [tid, String(hz_id)], Vector2.ZERO, false)

	if not is_adventure and map_def.item_spawn_points.is_empty():
		_push_issue(errors, warnings, issues, &"warning", "未配置残月降符刷新点，运行时将使用默认锚点", map_def.altar_center, true)

	# 4. Adventure mode RPG entity, quest, dialogue, item & region integrity checks
	if is_adventure:
		var dlg_ids: Dictionary = {}
		for d: Dictionary in map_def.rpg_dialogues:
			var did: StringName = StringName(String(d.get("id", "")))
			if did == &"":
				_push_issue(errors, warnings, issues, &"warning", "存在缺少 ID 的 RPG 对话条目", Vector2.ZERO, false)
			elif dlg_ids.has(did):
				_push_issue(errors, warnings, issues, &"error", "RPG 对话 ID 重复: %s" % String(did), Vector2.ZERO, false)
			else:
				dlg_ids[did] = true

		var quest_ids: Dictionary = {}
		for q: Dictionary in map_def.rpg_quests:
			var qid: StringName = StringName(String(q.get("id", "")))
			if qid == &"":
				_push_issue(errors, warnings, issues, &"warning", "存在缺少 ID 的 RPG 任务条目", Vector2.ZERO, false)
			elif quest_ids.has(qid):
				_push_issue(errors, warnings, issues, &"error", "RPG 任务 ID 重复: %s" % String(qid), Vector2.ZERO, false)
			else:
				quest_ids[qid] = true

		var item_reg: Dictionary = RpgItemCatalog.build_registry(map_def.rpg_items)
		var custom_item_seen: Dictionary = {}
		for it: Dictionary in map_def.rpg_items:
			var iid: StringName = StringName(String(it.get("id", "")))
			if iid != &"":
				if custom_item_seen.has(iid):
					_push_issue(errors, warnings, issues, &"error", "RPG 自定义物品 ID 重复: %s" % String(iid), Vector2.ZERO, false)
				custom_item_seen[iid] = true

		var region_ids: Dictionary = {}
		for reg: Dictionary in map_def.rpg_regions:
			var rid: StringName = StringName(String(reg.get("id", "")))
			var rc: Vector2 = reg.get("center", Vector2.ZERO) as Vector2
			if rid != &"":
				if region_ids.has(rid):
					_push_issue(errors, warnings, issues, &"error", "RPG 命名区域 ID 重复: %s" % String(rid), rc, true)
				region_ids[rid] = true

		var ent_ids: Dictionary = {}
		var npc_ids: Dictionary = {}
		var enemy_tags: Dictionary = {}
		var qobj_ids: Dictionary = {}
		var ptarget_ids: Dictionary = {}
		for ent: Dictionary in map_def.rpg_entities:
			var eid_sn: StringName = StringName(String(ent.get("id", "")))
			var eid: String = String(eid_sn) if eid_sn != &"" else "unnamed"
			var etype: StringName = StringName(String(ent.get("entity_type", "")))
			var epos: Vector2 = ent.get("pos", Vector2.ZERO) as Vector2
			if eid_sn != &"":
				if ent_ids.has(eid_sn):
					_push_issue(errors, warnings, issues, &"error", "RPG 实体 ID 重复: %s" % eid, epos, true)
				ent_ids[eid_sn] = true
			if etype == &"npc" and eid_sn != &"":
				npc_ids[eid_sn] = true
			elif etype == &"enemy_spawner":
				var etag: StringName = StringName(String(ent.get("enemy_tag", "")))
				if etag != &"":
					enemy_tags[etag] = true
				if eid_sn != &"":
					enemy_tags[eid_sn] = true
			elif etype == &"quest_object" and eid_sn != &"":
				qobj_ids[eid_sn] = true
			elif etype == &"puzzle_target" and eid_sn != &"":
				ptarget_ids[eid_sn] = true

			if arena.is_point_outside_bounds(epos, -0.35):
				_push_issue(errors, warnings, issues, &"error", "RPG 实体 [%s] 超出地图边界" % eid, epos, true)
			elif arena.is_point_inside_solid(epos, 0.35, true):
				_push_issue(errors, warnings, issues, &"warning", "RPG 实体 [%s] 位于障碍或水域内" % eid, epos, true)

			# Entity-level cross-reference checks
			if etype == &"npc":
				var ref_dlg: StringName = StringName(String(ent.get("dialogue_id", "")))
				if ref_dlg != &"" and not dlg_ids.has(ref_dlg):
					_push_issue(errors, warnings, issues, &"warning", "NPC [%s] 引用了未定义的对话 ID: %s" % [eid, String(ref_dlg)], epos, true)
				var ref_q: StringName = StringName(String(ent.get("quest_id", "")))
				if ref_q != &"" and not quest_ids.has(ref_q):
					_push_issue(errors, warnings, issues, &"warning", "NPC [%s] 引用了未定义的任务 ID: %s" % [eid, String(ref_q)], epos, true)
			elif etype == &"enemy_spawner":
				var drop_id: StringName = StringName(String(ent.get("drop_item_id", "")))
				if drop_id != &"" and not item_reg.has(drop_id):
					_push_issue(errors, warnings, issues, &"warning", "敌人 [%s] 掉落物品未定义: %s" % [eid, String(drop_id)], epos, true)
				var ew: StringName = StringName(String(ent.get("weapon_id", "")))
				if ew != &"" and not (ew in WeaponDefinition.ALL_RANGED_IDS):
					_push_issue(errors, warnings, issues, &"warning", "敌人 [%s] 引用了未知飞镖流派: %s" % [eid, String(ew)], epos, true)
			elif etype == &"collectible":
				var cid: StringName = StringName(String(ent.get("item_id", "")))
				if cid != &"" and not item_reg.has(cid):
					_push_issue(errors, warnings, issues, &"warning", "采集物 [%s] 引用了未定义的物品 ID: %s" % [eid, String(cid)], epos, true)
			elif etype == &"quest_object":
				var rq_i: StringName = StringName(String(ent.get("required_item_id", "")))
				if rq_i != &"" and not item_reg.has(rq_i):
					_push_issue(errors, warnings, issues, &"warning", "任务物件 [%s] 所需物品未定义: %s" % [eid, String(rq_i)], epos, true)
				var rw_i: StringName = StringName(String(ent.get("reward_item_id", "")))
				if rw_i != &"" and not item_reg.has(rw_i):
					_push_issue(errors, warnings, issues, &"warning", "任务物件 [%s] 奖励物品未定义: %s" % [eid, String(rw_i)], epos, true)

			var req_qid: StringName = StringName(String(ent.get("require_quest_id", "")))
			if req_qid != &"" and not quest_ids.has(req_qid):
				_push_issue(errors, warnings, issues, &"warning", "RPG 实体 [%s] 引用了未定义的前置任务: %s" % [eid, String(req_qid)], epos, true)
			var l_obs: StringName = StringName(String(ent.get("linked_obstacle_id", "")))
			if l_obs != &"" and not obs_ids.has(l_obs):
				_push_issue(errors, warnings, issues, &"error", "RPG 实体 [%s] 联动了不存在的障碍/闸门: %s" % [eid, String(l_obs)], epos, true)
			var req_wep: StringName = StringName(String(ent.get("required_weapon", "")))
			if req_wep != &"" and not (req_wep in WeaponDefinition.ALL_RANGED_IDS):
				_push_issue(errors, warnings, issues, &"warning", "机关靶 [%s] 限定了未知飞镖流派: %s" % [eid, String(req_wep)], epos, true)
			var u_wep: StringName = StringName(String(ent.get("unlock_weapon_id", "")))
			if u_wep != &"" and not (u_wep in WeaponDefinition.ALL_RANGED_IDS):
				_push_issue(errors, warnings, issues, &"warning", "RPG 实体 [%s] 解锁了未知飞镖流派: %s" % [eid, String(u_wep)], epos, true)
			var u_gear: StringName = StringName(String(ent.get("unlock_gear_id", "")))
			if u_gear != &"" and not (u_gear in LoadoutGear.ALL_GEAR_IDS):
				_push_issue(errors, warnings, issues, &"warning", "RPG 实体 [%s] 解锁了未知忍装: %s" % [eid, String(u_gear)], epos, true)

			# Patrol waypoint bounds / obstacle check
			var wps: Variant = ent.get("patrol_waypoints", [])
			if wps is Array:
				for wi in range((wps as Array).size()):
					if not ((wps as Array)[wi] is Vector2):
						continue
					var wp: Vector2 = (wps as Array)[wi] as Vector2
					if arena.is_point_outside_bounds(wp, -0.35):
						_push_issue(errors, warnings, issues, &"error", "RPG 实体 [%s] 巡逻路点 #%d 超出地图边界" % [eid, wi + 1], wp, true)
					elif arena.is_point_inside_solid(wp, 0.35, true):
						_push_issue(errors, warnings, issues, &"warning", "RPG 实体 [%s] 巡逻路点 #%d 位于障碍或水域内" % [eid, wi + 1], wp, true)

		# Quest cross-reference checks
		for q: Dictionary in map_def.rpg_quests:
			var qid_s: String = String(q.get("id", "unnamed"))
			var tn: StringName = StringName(String(q.get("turn_in_npc", "")))
			if tn != &"" and not npc_ids.has(tn):
				_push_issue(errors, warnings, issues, &"warning", "任务 [%s] 交付 NPC 不存在: %s" % [qid_s, String(tn)], Vector2.ZERO, false)
			for ov: Variant in q.get("objectives", []):
				if not (ov is Dictionary):
					continue
				var o: Dictionary = ov as Dictionary
				var ot: StringName = StringName(String(o.get("type", "")))
				var tg: StringName = StringName(String(o.get("target", "")))
				if tg == &"":
					continue
				if ot == &"kill" and not enemy_tags.has(tg):
					_push_issue(errors, warnings, issues, &"warning", "任务 [%s] 击杀目标无匹配敌人标签: %s" % [qid_s, String(tg)], Vector2.ZERO, false)
				elif ot == &"collect" and not item_reg.has(tg):
					_push_issue(errors, warnings, issues, &"warning", "任务 [%s] 采集目标物品未定义: %s" % [qid_s, String(tg)], Vector2.ZERO, false)
				elif ot == &"interact" and not qobj_ids.has(tg):
					_push_issue(errors, warnings, issues, &"warning", "任务 [%s] 调查目标任务物件不存在: %s" % [qid_s, String(tg)], Vector2.ZERO, false)
				elif ot == &"talk" and not npc_ids.has(tg):
					_push_issue(errors, warnings, issues, &"warning", "任务 [%s] 对话目标 NPC 不存在: %s" % [qid_s, String(tg)], Vector2.ZERO, false)
				elif ot == &"reach_zone" and not region_ids.has(tg):
					_push_issue(errors, warnings, issues, &"warning", "任务 [%s] 抵达目标命名区域不存在: %s" % [qid_s, String(tg)], Vector2.ZERO, false)
				elif ot == &"trigger_target" and not ptarget_ids.has(tg):
					_push_issue(errors, warnings, issues, &"warning", "任务 [%s] 机关目标铜锣靶不存在: %s" % [qid_s, String(tg)], Vector2.ZERO, false)

		# Dialogue choice cross-reference checks
		for d: Dictionary in map_def.rpg_dialogues:
			var did_s: String = String(d.get("id", "unnamed"))
			for lv: Variant in d.get("lines", []):
				if not (lv is Dictionary):
					continue
				for cv: Variant in (lv as Dictionary).get("choices", []):
					if not (cv is Dictionary):
						continue
					var ch: Dictionary = cv as Dictionary
					var act: StringName = StringName(String(ch.get("action", "")))
					var arg: StringName = StringName(String(ch.get("action_arg", "")))
					if arg == &"":
						continue
					if (act == &"accept_quest" or act == &"turn_in_quest") and not quest_ids.has(arg):
						_push_issue(errors, warnings, issues, &"warning", "对话 [%s] 选项引用了未定义任务: %s" % [did_s, String(arg)], Vector2.ZERO, false)
					elif (act == &"grant_item" or act == &"consume_item") and not item_reg.has(arg):
						_push_issue(errors, warnings, issues, &"warning", "对话 [%s] 选项引用了未定义物品: %s" % [did_s, String(arg)], Vector2.ZERO, false)
					elif act == &"grant_weapon" and not (arg in WeaponDefinition.ALL_RANGED_IDS):
						_push_issue(errors, warnings, issues, &"warning", "对话 [%s] 选项引用了未知飞镖: %s" % [did_s, String(arg)], Vector2.ZERO, false)

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"warnings": warnings,
		"issues": issues,
		"walkable_ratio": walkable_ratio,
		"unreachable_points": unreachable_points,
		"nav_cell_size": nav_cell_size_used,
		"is_large_world": is_large_world,
	}

## Fast macro-grid BFS validator for large worlds (> 128m x 128m) capped at <= 64x64 cells (< 5ms).
static func _validate_large_world_macro(arena: ArenaGeometry, spawn_a: Vector2, spawn_b: Vector2, hs: Vector2) -> Dictionary:
	var span_x: float = hs.x * 2.0
	var span_z: float = hs.y * 2.0
	var cs: float = maxf(4.0, ceilf(maxf(span_x, span_z) / 64.0))
	var gx_cnt: int = clampi(int(ceilf(span_x / cs)), 4, 64)
	var gz_cnt: int = clampi(int(ceilf(span_z / cs)), 4, 64)
	var total: int = gx_cnt * gz_cnt
	var walk := PackedByteArray()
	walk.resize(total)
	var walkable_n: int = 0
	for gz in range(gz_cnt):
		var wz: float = -hs.y + (float(gz) + 0.5) * cs
		for gx in range(gx_cnt):
			var wx: float = -hs.x + (float(gx) + 0.5) * cs
			var wp := Vector2(wx, wz)
			var ok: bool = not arena.is_point_inside_solid(wp, 0.45, true) and arena.is_point_walkable_terrain(wp, false)
			if ok:
				walk[gz * gx_cnt + gx] = 1
				walkable_n += 1
	var sx: int = clampi(int(floor((spawn_a.x + hs.x) / cs)), 0, gx_cnt - 1)
	var sz: int = clampi(int(floor((spawn_a.y + hs.y) / cs)), 0, gz_cnt - 1)
	var tx: int = clampi(int(floor((spawn_b.x + hs.x) / cs)), 0, gx_cnt - 1)
	var tz: int = clampi(int(floor((spawn_b.y + hs.y) / cs)), 0, gz_cnt - 1)
	var start_idx: int = sz * gx_cnt + sx
	var target_idx: int = tz * gx_cnt + tx
	walk[start_idx] = 1
	walk[target_idx] = 1

	var vis := PackedByteArray()
	vis.resize(total)
	vis[start_idx] = 1
	var q: PackedInt32Array = PackedInt32Array([start_idx])
	var head: int = 0
	var connected: bool = (start_idx == target_idx)
	while head < q.size() and not connected:
		var cur: int = q[head]
		head += 1
		var cx: int = cur % gx_cnt
		var cz: int = cur / gx_cnt
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nx: int = cx + d.x
			var nz: int = cz + d.y
			if nx < 0 or nx >= gx_cnt or nz < 0 or nz >= gz_cnt:
				continue
			var nidx: int = nz * gx_cnt + nx
			if walk[nidx] == 1 and vis[nidx] == 0:
				if nidx == target_idx:
					connected = true
					break
				vis[nidx] = 1
				q.append(nidx)

	return {
		"walkable_ratio": float(walkable_n) / float(maxi(1, total)),
		"connected": connected,
		"cell_size": cs,
	}

static func _push_issue(errors: Array[String], warnings: Array[String], issues: Array[Dictionary], severity: StringName, message: String, pos: Vector2, has_pos: bool) -> void:
	if severity == &"error":
		errors.append(message)
	else:
		warnings.append(message)
	issues.append({
		"severity": severity,
		"message": message,
		"pos": pos,
		"has_pos": has_pos,
	})

static func _validate_spawn_point(arena: ArenaGeometry, pt: Vector2, label: String, radius: float, errors: Array[String], warnings: Array[String], issues: Array[Dictionary]) -> void:
	if arena.is_point_outside_bounds(pt, -radius):
		_push_issue(errors, warnings, issues, &"error", "%s 超出地图边界" % label, pt, true)
		return
	if arena.is_point_inside_solid(pt, radius, true):
		_push_issue(errors, warnings, issues, &"error", "%s 位于墙体或水域内" % label, pt, true)
		return
	if not arena.is_point_walkable_terrain(pt):
		_push_issue(errors, warnings, issues, &"error", "%s 位于超过最大可行走梯度的陡坡或深水区" % label, pt, true)
