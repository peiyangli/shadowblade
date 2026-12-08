class_name LargeTestMaps
extends RefCounted

## Reusable large-scale test maps that run 100% through production MapDefinition,
## ArenaGeometry, ArenaBuilder, ArenaNavGraph, MatchModeConfig, MatchController, GameUI & MainScene.
## Used strictly for scalability & acceptance verification (official maps remain in ALL_MAP_IDS).

const MAP_TWIN_BANKS_16: StringName = &"test_twin_banks_16"
const MAP_SIX_GATES_12: StringName = &"test_six_gates_12"
const MAP_TEN_CLANS_20: StringName = &"test_ten_clans_20"
const MAP_TRAPPED_NEG: StringName = &"test_trapped_neg"
const MAP_OPEN_LOS_NEG: StringName = &"test_open_los_neg"

static func register_all() -> void:
	MapDefinition.register_runtime_map(create_twin_banks_16())
	MapDefinition.register_runtime_map(create_six_gates_12())
	MapDefinition.register_runtime_map(create_ten_clans_20())

static func unregister_all() -> void:
	MapDefinition.unregister_runtime_map(MAP_TWIN_BANKS_16)
	MapDefinition.unregister_runtime_map(MAP_SIX_GATES_12)
	MapDefinition.unregister_runtime_map(MAP_TEN_CLANS_20)
	MapDefinition.unregister_runtime_map(MAP_TRAPPED_NEG)
	MapDefinition.unregister_runtime_map(MAP_OPEN_LOS_NEG)

## 1. Twin-Bank Siege Test Map: 44x32m, 16 actors / 2 factions (8v8), central river + 3 bridges,
## full-bank cover walls blocking 100% of direct West<->East opening LOS!
static func create_twin_banks_16() -> MapDefinition:
	var m := MapDefinition.new()
	m.map_id = MAP_TWIN_BANKS_16
	m.display_name = "双岸演武(测)"
	m.subtitle = "大地图验证 · 双岸十六人"
	m.tactical_tag = "44×32双岸三桥 · 8v8上限 · 严格开局遮挡"
	m.theme_id = &"shrine"
	m.arena_shape = &"box"
	m.half_extent = 22.0
	m.half_size = Vector2(22.0, 16.0)
	m.circle_radius = 22.0
	m.wall_thickness = 0.6
	m.obstacle_height = 2.4
	m.camera_size = 34.0
	m.max_actors = 16
	m.max_factions = 2
	m.allow_team_mode = true
	m.allow_ffa_mode = true
	m.min_spawn_spacing = 1.25
	m.spawn_los_safe_distance = 0.0 # Strict full-map opening LOS blocking!
	m.outer_walls_reflective = true
	m.outer_walls_solid_to_projectiles = true
	m.spawn_a = Vector2(-18.5, 0.0)
	m.spawn_b = Vector2(18.5, 0.0)
	m.altar_center = Vector2.ZERO
	m.altar_radius = 3.2
	m.wall_segments = []
	m.breakable_walls = []
	m.ice_surface = false
	m.grip_zones = []
	m.wind_enabled = false

	# Central river bays carving out North, Center, and South bridges
	m.water_zones = [
		{"id": &"bank_river_n", "center": Vector2(0.0, -7.2), "size": Vector2(4.4, 7.6), "kind": &"river_bay"},
		{"id": &"bank_river_s", "center": Vector2(0.0, 7.2), "size": Vector2(4.4, 7.6), "kind": &"river_bay"},
	]

	# Full-height bank rampart screens shielding West (x<-14) and East (x>14) spawn strips
	# with wide 3.5m North & South flank exits (z in [-15.5..-12] and [12..15.5])
	m.obstacles = [
		{"id": &"west_rampart", "center": Vector2(-13.8, 0.0), "size": Vector2(1.2, 24.4), "reflective": false, "kind": &"screen"},
		{"id": &"east_rampart", "center": Vector2(13.8, 0.0), "size": Vector2(1.2, 24.4), "reflective": false, "kind": &"screen"},
		{"id": &"mid_pillar_nw", "center": Vector2(-7.2, -5.0), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
		{"id": &"mid_pillar_se", "center": Vector2(7.2, 5.0), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
		{"id": &"mid_pillar_ne", "center": Vector2(7.2, -5.0), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
		{"id": &"mid_pillar_sw", "center": Vector2(-7.2, 5.0), "size": Vector2(1.8, 1.8), "reflective": true, "kind": &"pillar"},
	]

	var west_pts: Array[Vector2] = [
		Vector2(-18.8, -8.4), Vector2(-18.8, -5.6), Vector2(-18.8, -2.8), Vector2(-18.8, 0.0),
		Vector2(-18.8, 2.8), Vector2(-18.8, 5.6), Vector2(-18.8, 8.4), Vector2(-16.4, 0.0),
	]
	var east_pts: Array[Vector2] = [
		Vector2(18.8, 8.4), Vector2(18.8, 5.6), Vector2(18.8, 2.8), Vector2(18.8, 0.0),
		Vector2(18.8, -2.8), Vector2(18.8, -5.6), Vector2(18.8, -8.4), Vector2(16.4, 0.0),
	]
	m.spawn_zones = [
		{"id": &"west_bank", "label": "西岸阵地", "center": Vector2(-18.4, 0.0), "capacity": 8, "points": west_pts},
		{"id": &"east_bank", "label": "东岸阵地", "center": Vector2(18.4, 0.0), "capacity": 8, "points": east_pts},
	]
	m.ffa_spawn_points = [
		Vector2(-18.8, -8.0), Vector2(18.8, 8.0),
		Vector2(-18.8, 8.0), Vector2(18.8, -8.0),
		Vector2(-10.2, -9.2), Vector2(10.2, 9.2),
		Vector2(-10.2, 9.2), Vector2(10.2, -9.2),
	]
	m.recommended_formations = [
		{"id": &"banks_8v8", "label": "8v8 双岸", "desc": "满编16人双岸决战", "is_ffa": false, "faction_count": 2, "team_sizes": [8, 8], "total_actors": 16},
		{"id": &"banks_4v4", "label": "4v4 精锐", "desc": "8人双岸小队战", "is_ffa": false, "faction_count": 2, "team_sizes": [4, 4], "total_actors": 8},
		{"id": &"banks_asym", "label": "3v7 守岸", "desc": "非对称攻防体验", "is_ffa": false, "faction_count": 2, "team_sizes": [3, 7], "total_actors": 10},
		{"id": MatchModeConfig.MODE_DUEL_1V1, "label": "1v1", "desc": "双岸单挑", "is_ffa": false, "faction_count": 2, "team_sizes": [1, 1], "total_actors": 2},
	]
	m.item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "中央石桥"},
		{"pos": Vector2(0.0, -13.4), "label": "北岸浮桥"},
		{"pos": Vector2(0.0, 13.4), "label": "南岸浮桥"},
		{"pos": Vector2(-9.8, 0.0), "label": "西中庭"},
		{"pos": Vector2(9.8, 0.0), "label": "东中庭"},
	]
	m.patrol_points = [
		Vector2(0.0, 0.0), Vector2(0.0, -13.4), Vector2(0.0, 13.4),
		Vector2(-9.5, 0.0), Vector2(9.5, 0.0),
		Vector2(-10.5, -10.5), Vector2(10.5, 10.5),
		Vector2(-10.5, 10.5), Vector2(10.5, -10.5),
	]
	return m

## 2. Six-Gate Multi-Entry Test Map: 44x44m, 12 actors / 6 factions (6x2) & 12-player FFA!
## 6 perimeter gatehouse courtyards (3 North-ish/South-ish or 6 boxed alcoves) with dedicated
## baffle screens & 12 sheltered FFA pockets guaranteeing 100% blocked opening LOS + clean exits!
static func create_six_gates_12() -> MapDefinition:
	var m := MapDefinition.new()
	m.map_id = MAP_SIX_GATES_12
	m.display_name = "六门环阵(测)"
	m.subtitle = "大地图验证 · 六门十二人"
	m.tactical_tag = "44×44六门阵 · 12人6阵营/12人混战 · 严格遮挡"
	m.theme_id = &"shrine"
	m.arena_shape = &"box"
	m.half_extent = 22.0
	m.half_size = Vector2(22.0, 22.0)
	m.circle_radius = 22.0
	m.wall_thickness = 0.6
	m.obstacle_height = 2.4
	m.camera_size = 40.0
	m.max_actors = 12
	m.max_factions = 6
	m.allow_team_mode = true
	m.allow_ffa_mode = true
	m.min_spawn_spacing = 1.25
	m.spawn_los_safe_distance = 0.0 # Strict full-map opening LOS blocking!
	m.outer_walls_reflective = true
	m.outer_walls_solid_to_projectiles = true
	m.spawn_a = Vector2(-15.0, -19.5)
	m.spawn_b = Vector2(15.0, 19.5)
	m.altar_center = Vector2.ZERO
	m.altar_radius = 3.2
	m.wall_segments = []
	m.breakable_walls = []
	m.water_zones = []
	m.ice_surface = false
	m.grip_zones = []
	m.wind_enabled = false

	# 6 walled perimeter gatehouses (3 on North wall, 3 on South wall) with both front cover
	# screens AND side partitions separating adjacent gates, leaving wide 3.4m exits into the courtyard!
	# Plus central baffles and 6 additional E/W sheltered pockets for 12-player strict-LOS FFA!
	m.obstacles = [
		# Front cover walls for the 3 North gates (z = -15.5) and 3 South gates (z = +15.5)
		{"id": &"gn_w_front", "center": Vector2(-15.0, -15.6), "size": Vector2(8.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gn_c_front", "center": Vector2(0.0, -15.6), "size": Vector2(8.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gn_e_front", "center": Vector2(15.0, -15.6), "size": Vector2(8.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gs_w_front", "center": Vector2(-15.0, 15.6), "size": Vector2(8.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gs_c_front", "center": Vector2(0.0, 15.6), "size": Vector2(8.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gs_e_front", "center": Vector2(15.0, 15.6), "size": Vector2(8.0, 0.9), "reflective": false, "kind": &"screen"},
		# Side divider walls separating adjacent North & South gates (reach from outer wall z=±22 to z=±16.2)
		{"id": &"gn_div_l", "center": Vector2(-7.5, -19.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		{"id": &"gn_div_r", "center": Vector2(7.5, -19.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		{"id": &"gs_div_l", "center": Vector2(-7.5, 19.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		{"id": &"gs_div_r", "center": Vector2(7.5, 19.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		# 6 West/East L-baffled side pockets (x = ±15.6) + top/mid/bottom dividers for 12-player strict-LOS FFA!
		# Each pocket has a >=2.45m walkable doorway while sealing 100% of cross-arena diagonal sightlines!
		{"id": &"gw_n_front", "center": Vector2(-15.6, -9.9), "size": Vector2(0.9, 5.2), "reflective": false, "kind": &"screen"},
		{"id": &"gw_c_front", "center": Vector2(-15.6, -1.2), "size": Vector2(0.9, 5.0), "reflective": false, "kind": &"screen"},
		{"id": &"gw_s_front", "center": Vector2(-15.6, 9.9), "size": Vector2(0.9, 5.2), "reflective": false, "kind": &"screen"},
		{"id": &"ge_n_front", "center": Vector2(15.6, 9.9), "size": Vector2(0.9, 5.2), "reflective": false, "kind": &"screen"},
		{"id": &"ge_c_front", "center": Vector2(15.6, 1.2), "size": Vector2(0.9, 5.0), "reflective": false, "kind": &"screen"},
		{"id": &"ge_s_front", "center": Vector2(15.6, -9.9), "size": Vector2(0.9, 5.2), "reflective": false, "kind": &"screen"},
		# Side dividers separating West & East pockets from adjacent pockets and corner gates
		{"id": &"gw_div_top", "center": Vector2(-19.0, -12.6), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gw_div_1", "center": Vector2(-19.0, -4.2), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gw_div_2", "center": Vector2(-19.0, 4.2), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"gw_div_bot", "center": Vector2(-19.0, 12.6), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"ge_div_top", "center": Vector2(19.0, -12.6), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"ge_div_1", "center": Vector2(19.0, -4.2), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"ge_div_2", "center": Vector2(19.0, 4.2), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"ge_div_bot", "center": Vector2(19.0, 12.6), "size": Vector2(5.8, 0.9), "reflective": false, "kind": &"screen"},
		# 4 reflective central courtyard pillars + 2 mid-flank baffles
		{"id": &"hub_nw", "center": Vector2(-6.0, -6.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
		{"id": &"hub_se", "center": Vector2(6.0, 6.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
		{"id": &"hub_ne", "center": Vector2(6.0, -6.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
		{"id": &"hub_sw", "center": Vector2(-6.0, 6.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
	]

	# 6 Team Spawn Zones (each holds up to 3 comfortably -> supports 6x2=12 AND asymmetric 3v2v2v2v1v2=12!)
	m.spawn_zones = [
		{"id": &"gate_sw", "label": "西南门", "center": Vector2(-15.0, 19.2), "capacity": 3, "points": [Vector2(-15.0, 19.4), Vector2(-17.4, 19.4), Vector2(-12.6, 19.4)]},
		{"id": &"gate_ne", "label": "东北门", "center": Vector2(15.0, -19.2), "capacity": 3, "points": [Vector2(15.0, -19.4), Vector2(17.4, -19.4), Vector2(12.6, -19.4)]},
		{"id": &"gate_nw", "label": "西北门", "center": Vector2(-15.0, -19.2), "capacity": 3, "points": [Vector2(-15.0, -19.4), Vector2(-17.4, -19.4), Vector2(-12.6, -19.4)]},
		{"id": &"gate_se", "label": "东南门", "center": Vector2(15.0, 19.2), "capacity": 3, "points": [Vector2(15.0, 19.4), Vector2(17.4, 19.4), Vector2(12.6, 19.4)]},
		{"id": &"gate_n", "label": "正北门", "center": Vector2(0.0, -19.2), "capacity": 3, "points": [Vector2(0.0, -19.4), Vector2(-2.2, -19.4), Vector2(2.2, -19.4)]},
		{"id": &"gate_s", "label": "正南门", "center": Vector2(0.0, 19.2), "capacity": 3, "points": [Vector2(0.0, 19.4), Vector2(2.2, 19.4), Vector2(-2.2, 19.4)]},
	]
	# 12 Completely Independent Sheltered FFA Spawn Pockets (0 shared LOS across ALL 66 pairs!)
	m.ffa_spawn_points = [
		Vector2(-15.0, 19.5), Vector2(15.0, -19.5),
		Vector2(-15.0, -19.5), Vector2(15.0, 19.5),
		Vector2(0.0, -19.5), Vector2(0.0, 19.5),
		Vector2(-19.5, -10.2), Vector2(19.5, 10.2),
		Vector2(-19.5, -1.8), Vector2(19.5, 1.8),
		Vector2(-19.5, 10.2), Vector2(19.5, -10.2),
	]
	m.recommended_formations = [
		{"id": &"gates_6x2", "label": "6×2 六门", "desc": "12人六大阵营混战", "is_ffa": false, "faction_count": 6, "team_sizes": [2, 2, 2, 2, 2, 2], "total_actors": 12},
		{"id": &"gates_3x4", "label": "4×3 三方", "desc": "12人三方阵营战", "is_ffa": false, "faction_count": 3, "team_sizes": [4, 4, 4], "total_actors": 12},
		{"id": &"gates_ffa10", "label": "10人混战", "desc": "10人独立出生自由混战", "is_ffa": true, "faction_count": 2, "team_sizes": [], "total_actors": 10},
		{"id": &"gates_ffa12", "label": "12人混战", "desc": "满编12人自由混战", "is_ffa": true, "faction_count": 2, "team_sizes": [], "total_actors": 12},
	]
	m.item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "六门中坛"},
		{"pos": Vector2(-9.0, 0.0), "label": "西内庭"},
		{"pos": Vector2(9.0, 0.0), "label": "东内庭"},
		{"pos": Vector2(0.0, -9.0), "label": "北内庭"},
		{"pos": Vector2(0.0, 9.0), "label": "南内庭"},
	]
	m.patrol_points = [
		Vector2(0.0, 0.0), Vector2(-10.0, 0.0), Vector2(10.0, 0.0),
		Vector2(0.0, -10.0), Vector2(0.0, 10.0),
		Vector2(-10.0, -10.0), Vector2(10.0, 10.0),
		Vector2(-10.0, 10.0), Vector2(10.0, -10.0),
	]
	return m

## 3. Ten-Clans Grand Arena Test Map: 48x48m, 20 actors / 10 factions (>8 active factions!)
## 10 independent sheltered clan alcoves (3 North, 3 South, 2 West, 2 East) — strict 100% blocked opening LOS!
static func create_ten_clans_20() -> MapDefinition:
	var m := MapDefinition.new()
	m.map_id = MAP_TEN_CLANS_20
	m.display_name = "十宗大阵(测)"
	m.subtitle = "大地图验证 · 十阵二十人"
	m.tactical_tag = "48×48十宗院 · 超8阵营实测 · 20人上限"
	m.theme_id = &"shrine"
	m.arena_shape = &"box"
	m.half_extent = 24.0
	m.half_size = Vector2(24.0, 24.0)
	m.circle_radius = 24.0
	m.wall_thickness = 0.6
	m.obstacle_height = 2.4
	m.camera_size = 44.0
	m.max_actors = 20
	m.max_factions = 10
	m.allow_team_mode = true
	m.allow_ffa_mode = true
	m.min_spawn_spacing = 1.25
	m.spawn_los_safe_distance = 0.0 # Strict full-map opening LOS blocking!
	m.outer_walls_reflective = true
	m.outer_walls_solid_to_projectiles = true
	m.spawn_a = Vector2(0.0, -21.2)
	m.spawn_b = Vector2(0.0, 21.2)
	m.altar_center = Vector2.ZERO
	m.altar_radius = 3.5
	m.wall_segments = []
	m.breakable_walls = []
	m.water_zones = []
	m.ice_surface = false
	m.grip_zones = []
	m.wind_enabled = false

	m.obstacles = [
		# 3 North clan fronts (z = -17.5) & 3 South clan fronts (z = +17.5)
		{"id": &"cn_w", "center": Vector2(-16.0, -17.5), "size": Vector2(8.2, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cn_c", "center": Vector2(0.0, -17.5), "size": Vector2(8.2, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cn_e", "center": Vector2(16.0, -17.5), "size": Vector2(8.2, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cs_w", "center": Vector2(-16.0, 17.5), "size": Vector2(8.2, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cs_c", "center": Vector2(0.0, 17.5), "size": Vector2(8.2, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"cs_e", "center": Vector2(16.0, 17.5), "size": Vector2(8.2, 0.9), "reflective": false, "kind": &"screen"},
		# North & South alcove dividers
		{"id": &"cn_d1", "center": Vector2(-8.0, -21.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		{"id": &"cn_d2", "center": Vector2(8.0, -21.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		{"id": &"cs_d1", "center": Vector2(-8.0, 21.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		{"id": &"cs_d2", "center": Vector2(8.0, 21.0), "size": Vector2(0.9, 6.0), "reflective": false, "kind": &"screen"},
		# 2 West clan fronts (x = -17.5) & 2 East clan fronts (x = +17.5) + center divider
		{"id": &"cw_n", "center": Vector2(-17.5, -7.2), "size": Vector2(0.9, 7.2), "reflective": false, "kind": &"screen"},
		{"id": &"cw_s", "center": Vector2(-17.5, 7.2), "size": Vector2(0.9, 7.2), "reflective": false, "kind": &"screen"},
		{"id": &"ce_n", "center": Vector2(17.5, -7.2), "size": Vector2(0.9, 7.2), "reflective": false, "kind": &"screen"},
		{"id": &"ce_s", "center": Vector2(17.5, 7.2), "size": Vector2(0.9, 7.2), "reflective": false, "kind": &"screen"},
		{"id": &"cw_d", "center": Vector2(-21.0, 0.0), "size": Vector2(6.0, 0.9), "reflective": false, "kind": &"screen"},
		{"id": &"ce_d", "center": Vector2(21.0, 0.0), "size": Vector2(6.0, 0.9), "reflective": false, "kind": &"screen"},
		# 4 reflective central pillars
		{"id": &"ten_p1", "center": Vector2(-7.0, -7.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
		{"id": &"ten_p2", "center": Vector2(7.0, 7.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
		{"id": &"ten_p3", "center": Vector2(7.0, -7.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
		{"id": &"ten_p4", "center": Vector2(-7.0, 7.0), "size": Vector2(2.0, 2.0), "reflective": true, "kind": &"pillar"},
	]

	m.spawn_zones = [
		{"id": &"clan_1", "label": "南中宗院", "center": Vector2(0.0, 21.0), "capacity": 2, "points": [Vector2(-1.4, 21.2), Vector2(1.4, 21.2)]},
		{"id": &"clan_2", "label": "北中宗院", "center": Vector2(0.0, -21.0), "capacity": 2, "points": [Vector2(1.4, -21.2), Vector2(-1.4, -21.2)]},
		{"id": &"clan_3", "label": "西南宗院", "center": Vector2(-16.0, 21.0), "capacity": 2, "points": [Vector2(-17.4, 21.2), Vector2(-14.6, 21.2)]},
		{"id": &"clan_4", "label": "东北宗院", "center": Vector2(16.0, -21.0), "capacity": 2, "points": [Vector2(17.4, -21.2), Vector2(14.6, -21.2)]},
		{"id": &"clan_5", "label": "西北宗院", "center": Vector2(-16.0, -21.0), "capacity": 2, "points": [Vector2(-17.4, -21.2), Vector2(-14.6, -21.2)]},
		{"id": &"clan_6", "label": "东南宗院", "center": Vector2(16.0, 21.0), "capacity": 2, "points": [Vector2(17.4, 21.2), Vector2(14.6, 21.2)]},
		{"id": &"clan_7", "label": "西上宗院", "center": Vector2(-21.0, -7.2), "capacity": 2, "points": [Vector2(-21.2, -8.6), Vector2(-21.2, -5.8)]},
		{"id": &"clan_8", "label": "东下宗院", "center": Vector2(21.0, 7.2), "capacity": 2, "points": [Vector2(21.2, 8.6), Vector2(21.2, 5.8)]},
		{"id": &"clan_9", "label": "西下宗院", "center": Vector2(-21.0, 7.2), "capacity": 2, "points": [Vector2(-21.2, 8.6), Vector2(-21.2, 5.8)]},
		{"id": &"clan_10", "label": "东上宗院", "center": Vector2(21.0, -7.2), "capacity": 2, "points": [Vector2(21.2, -8.6), Vector2(21.2, -5.8)]},
	]
	m.ffa_spawn_points = [
		Vector2(0.0, 21.2), Vector2(0.0, -21.2),
		Vector2(-16.0, 21.2), Vector2(16.0, -21.2),
		Vector2(-16.0, -21.2), Vector2(16.0, 21.2),
		Vector2(-21.2, -7.2), Vector2(21.2, 7.2),
		Vector2(-21.2, 7.2), Vector2(21.2, -7.2),
	]
	m.recommended_formations = [
		{"id": &"clans_10x1", "label": "10×1 十宗", "desc": "10大阵营代表逐鹿", "is_ffa": false, "faction_count": 10, "team_sizes": [1, 1, 1, 1, 1, 1, 1, 1, 1, 1], "total_actors": 10},
		{"id": &"clans_10x2", "label": "10×2 满编", "desc": "20人10阵营大决战", "is_ffa": false, "faction_count": 10, "team_sizes": [2, 2, 2, 2, 2, 2, 2, 2, 2, 2], "total_actors": 20},
		{"id": &"clans_ffa10", "label": "10人混战", "desc": "10人各自为战", "is_ffa": true, "faction_count": 2, "team_sizes": [], "total_actors": 10},
	]
	m.item_spawn_points = [
		{"pos": Vector2(0.0, 0.0), "label": "十宗中坛"},
		{"pos": Vector2(-10.5, 0.0), "label": "西中廊"},
		{"pos": Vector2(10.5, 0.0), "label": "东中廊"},
		{"pos": Vector2(0.0, -10.5), "label": "北中廊"},
		{"pos": Vector2(0.0, 10.5), "label": "南中廊"},
	]
	m.patrol_points = [
		Vector2(0.0, 0.0), Vector2(-11.0, 0.0), Vector2(11.0, 0.0),
		Vector2(0.0, -11.0), Vector2(0.0, 11.0),
		Vector2(-11.0, -11.0), Vector2(11.0, 11.0),
		Vector2(-11.0, 11.0), Vector2(11.0, -11.0),
	]
	return m

## Negative test map 1: one spawn zone is completely sealed off (no walkable exit path!).
static func create_trapped_neg_map() -> MapDefinition:
	var m := create_twin_banks_16()
	m.map_id = MAP_TRAPPED_NEG
	m.display_name = "封死出生测试图"
	m.obstacles = [
		# Completely encloses West Bank from z=-16 to z=+16!
		{"id": &"seal_wall", "center": Vector2(-13.8, 0.0), "size": Vector2(1.4, 32.0), "reflective": false, "kind": &"screen"},
		{"id": &"east_rampart", "center": Vector2(13.8, 0.0), "size": Vector2(1.2, 24.4), "reflective": false, "kind": &"screen"},
	]
	return m

## Negative test map 2: zero obstacles between opposing spawn zones (unobstructed opening direct LOS!).
static func create_open_los_neg_map() -> MapDefinition:
	var m := MapDefinition.new()
	m.map_id = MAP_OPEN_LOS_NEG
	m.display_name = "无遮挡直射线测试图"
	m.half_size = Vector2(14.0, 14.0)
	m.half_extent = 14.0
	m.max_actors = 8
	m.max_factions = 2
	m.spawn_los_safe_distance = 0.0
	m.obstacles = []
	m.water_zones = []
	m.breakable_walls = []
	m.spawn_zones = [
		{"id": &"z1", "label": "南区", "center": Vector2(0.0, 9.0), "capacity": 4, "points": [Vector2(0.0, 9.0), Vector2(-2.0, 9.0), Vector2(2.0, 9.0), Vector2(0.0, 11.0)]},
		{"id": &"z2", "label": "北区", "center": Vector2(0.0, -9.0), "capacity": 4, "points": [Vector2(0.0, -9.0), Vector2(2.0, -9.0), Vector2(-2.0, -9.0), Vector2(0.0, -11.0)]},
	]
	return m
