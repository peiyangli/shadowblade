class_name MapPrefabCatalog
extends RefCounted

## Data-driven prefab & terrain structure catalog for the Shadow Blade Map Editor.
## Maps high-level author-friendly items directly into authoritative MapDefinition arrays.

static func get_prefabs() -> Array[Dictionary]:
	return [
		# --- 一 · 碰撞障碍 (10) ---
		{
			"id": &"pillar_stone", "label": "石柱 (吸收)", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"pillar", "size": Vector2(1.4, 1.4),
			"height": 2.4, "reflective": false, "color": Color(0.55, 0.58, 0.64),
			"desc": "常规石柱掩体，吸收飞镖并阻挡移动与视线。",
		},
		{
			"id": &"wall_reflective", "label": "月石反光墙", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"wall", "size": Vector2(4.0, 0.8),
			"height": 2.4, "reflective": true, "color": Color(0.75, 0.86, 0.96),
			"desc": "反光石墙，折影/反光飞镖撞击后可发生折射弹射。",
		},
		{
			"id": &"gate_mechanism", "label": "机关石闸门", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"pillar", "size": Vector2(4.2, 0.7),
			"height": 2.6, "reflective": true, "color": Color(0.92, 0.62, 0.28),
			"desc": "可由 L1 触发器动态开关的机关闸门（带场景 ID 标牌）。",
		},
		{
			"id": &"shoji_door", "label": "障子纸门 (可碎)", "category": &"obstacle",
			"target_array": &"breakable_walls", "kind": &"shoji_door", "size": Vector2(0.36, 3.4),
			"height": 2.2, "reflective": false, "color": Color(0.96, 0.88, 0.68),
			"desc": "和风障子木格门，可被近战或重镖一击击碎打通路径。",
		},
		{
			"id": &"ice_pillar", "label": "寒潭冰晶柱", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"ice_pillar", "size": Vector2(1.6, 1.6),
			"height": 2.45, "reflective": true, "color": Color(0.56, 0.88, 0.98),
			"desc": "晶莹反光冰柱，支持飞镖弹射，契合雪地/寒潭主题。",
		},
		{
			"id": &"snow_rock", "label": "雪岩巨石", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"snow_rock", "size": Vector2(2.4, 2.2),
			"height": 1.85, "reflective": false, "color": Color(0.76, 0.82, 0.88),
			"desc": "覆雪山岩掩体，吸收飞镖，自然过渡山体与雪原。",
		},
		{
			"id": &"canyon_rock", "label": "赤岩峭石", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"canyon_rock", "size": Vector2(2.6, 2.2),
			"height": 2.25, "reflective": false, "color": Color(0.72, 0.42, 0.30),
			"desc": "朔风裂谷赤褐岩块，吸收飞镖并构成天然隘口。",
		},
		{
			"id": &"lacquer_post", "label": "朱漆廊柱", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"lacquer_post", "size": Vector2(1.0, 1.0),
			"height": 2.55, "reflective": false, "color": Color(0.78, 0.24, 0.20),
			"desc": "大殿/宅邸朱漆暗木廊柱，占地小且极具和风建筑感。",
		},
		{
			"id": &"copper_mirror", "label": "青铜镜屏", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"copper_mirror", "size": Vector2(2.8, 0.65),
			"height": 2.20, "reflective": true, "color": Color(0.84, 0.72, 0.40),
			"desc": "镶金青铜镜面屏风，高辨识度反光弹射掩体。",
		},
		{
			"id": &"bridge_gate", "label": "朱红桥门", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"bridge_gate", "size": Vector2(1.4, 2.8),
			"height": 2.10, "reflective": false, "color": Color(0.86, 0.28, 0.22),
			"desc": "带飞檐瓦顶的朱红亭柱门，常用于桥头与庭院入口。",
		},
		{
			"id": &"invisible_collider_box", "label": "隐形碰撞盒 (吸收)", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"invisible_collider", "size": Vector2(2.0, 2.0),
			"height": 2.4, "reflective": false, "color": Color(0.96, 0.62, 0.22),
			"desc": "编辑器内半透明线框可见、实战完全不可见的权威 OBB 碰撞盒，可自由缩放与旋转，配合无碰撞建筑/大树使用。",
		},
		{
			"id": &"invisible_collider_refl", "label": "隐形反光盒 (折射)", "category": &"obstacle",
			"target_array": &"obstacles", "kind": &"invisible_collider", "size": Vector2(3.2, 0.7),
			"height": 2.4, "reflective": true, "color": Color(0.36, 0.88, 0.98),
			"desc": "实战不可见但支持精确任意角度飞镖折射的 OBB 反光碰撞盒，适合贴合斜向建筑外墙或镜面。",
		},
		# --- 二 · 地形结构 (5) ---
		{
			"id": &"terrace_high", "label": "天守高台 (2.0m)", "category": &"structure",
			"target_array": &"elevated_zones", "kind": &"stone_terrace", "size": Vector2(5.0, 5.0),
			"height": 2.0, "reflective": true, "color": Color(0.66, 0.72, 0.80),
			"desc": "可站立高地石台，覆写底层坡度与水体，配合石阶构成 3D 高低地。",
		},
		{
			"id": &"wood_bridge", "label": "跨水木栈桥", "category": &"structure",
			"target_array": &"elevated_zones", "kind": &"wood_bridge", "size": Vector2(2.6, 6.0),
			"height": 0.22, "reflective": false, "color": Color(0.68, 0.48, 0.30),
			"desc": "带桥墩与木护栏的跨水栈桥，架在深水/沟谷上可直接通行。",
		},
		{
			"id": &"stone_ramp", "label": "石阶斜坡 (0→2m)", "category": &"structure",
			"target_array": &"ramps", "kind": &"stone_stairs", "size": Vector2(2.6, 3.4),
			"low_height": 0.0, "high_height": 2.0, "dir": Vector2(0.0, -1.0), "color": Color(0.76, 0.74, 0.62),
			"desc": "连接低地与高台的石阶斜坡，按 R 键切换上坡箭头方向。",
		},
		{
			"id": &"water_pool", "label": "深水区域", "category": &"structure",
			"target_array": &"water_zones", "kind": &"river_bay", "size": Vector2(4.0, 4.0),
			"color": Color(0.18, 0.56, 0.72),
			"desc": "不可步行深水区（飞镖可掠过，钢丝飞钩与木栈桥可跨越）。",
		},
		{
			"id": &"grip_island", "label": "防滑雪岩岛", "category": &"structure",
			"target_array": &"grip_zones", "kind": &"snow_grip", "shape": &"circle",
			"radius": 2.0, "size": Vector2(4.0, 4.0), "color": Color(0.70, 0.84, 0.92),
			"desc": "冰面上的圆形防滑落脚岛，站立其上恢复正常摩擦力。",
		},
		# --- 三 · 潜行与植物 (9) ---
		{
			"id": &"tall_grass", "label": "潜影高草丛", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"tall_grass", "mode": &"brush",
			"shape": &"circle", "radius": 1.65, "size": Vector2(3.3, 3.3), "color": Color(0.28, 0.72, 0.42),
			"desc": "可穿行潜影草丛，进入后隐匿身形（迷雾模式有效）。",
		},
		{
			"id": &"maple_tree", "label": "红枫树冠", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"maple_tree", "mode": &"curtain",
			"shape": &"circle", "radius": 1.8, "size": Vector2(3.6, 3.6), "color": Color(0.86, 0.32, 0.24),
			"desc": "飘逸红枫树冠，遮挡俯视视线且可自由穿行树下。",
		},
		{
			"id": &"noren_curtain", "label": "玄墨暖帘", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"curtain", "mode": &"curtain",
			"shape": &"box", "radius": 1.8, "size": Vector2(3.6, 0.5), "color": Color(0.45, 0.42, 0.68),
			"desc": "随风轻摆的布艺暖帘，阻断双方直视视野而不阻挡通行。",
		},
		{
			"id": &"bamboo_grove", "label": "幽影竹林", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"bamboo_grove", "mode": &"curtain",
			"shape": &"circle", "radius": 1.9, "size": Vector2(3.8, 3.8), "color": Color(0.24, 0.62, 0.38),
			"desc": "修长青竹林簇，遮蔽视线并随角色穿过轻摇。",
		},
		{
			"id": &"weeping_willow", "label": "垂柳树冠", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"weeping_willow", "mode": &"curtain",
			"shape": &"circle", "radius": 2.0, "size": Vector2(4.0, 4.0), "color": Color(0.42, 0.74, 0.46),
			"desc": "水岸垂柳绿幕，适合点缀河湾、断桥与雾港夜街。",
		},
		{
			"id": &"shide_rope", "label": "注连绳纸垂帘", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"shide_rope", "mode": &"curtain",
			"shape": &"box", "radius": 1.8, "size": Vector2(3.6, 0.5), "color": Color(0.92, 0.88, 0.76),
			"desc": "神社注连绳与纸垂，横挂通道遮挡视线并营造结界感。",
		},
		{
			"id": &"flower_patch", "label": "彼岸花丛", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"flower_patch", "mode": &"brush",
			"shape": &"circle", "radius": 1.55, "size": Vector2(3.1, 3.1), "color": Color(0.90, 0.22, 0.34),
			"desc": "绯红彼岸花潜行丛，兼具潜行隐身与高对比度水墨点缀。",
		},
		{
			"id": &"reed_patch", "label": "芦苇荡", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"reed_patch", "mode": &"brush",
			"shape": &"circle", "radius": 1.75, "size": Vector2(3.5, 3.5), "color": Color(0.76, 0.70, 0.52),
			"desc": "水岸枯黄芦苇丛，适合湖畔/河滩潜伏埋伏。",
		},
		{
			"id": &"sakura_bush", "label": "樱花灌木", "category": &"stealth",
			"target_array": &"sight_occluders", "kind": &"sakura_bush", "mode": &"brush",
			"shape": &"circle", "radius": 1.6, "size": Vector2(3.2, 3.2), "color": Color(0.96, 0.64, 0.74),
			"desc": "落樱潜行灌木丛，适配神社庭院与大殿回廊。",
		},
		# --- 四 · 氛围微交互 (4) ---
		{
			"id": &"wind_chime", "label": "风铃 (鸣响)", "category": &"ambient",
			"target_array": &"ambient_triggers", "kind": &"wind_chime", "shape": &"circle",
			"radius": 1.4, "size": Vector2(2.8, 2.8), "color": Color(0.94, 0.72, 0.36),
			"desc": "高悬青铜风铃，忍者经过下方时发出清脆声响暴露行踪。",
		},
		{
			"id": &"shallow_puddle", "label": "浅水洼 (踏水)", "category": &"ambient",
			"target_array": &"ambient_triggers", "kind": &"shallow_puddle", "shape": &"circle",
			"radius": 1.6, "size": Vector2(3.2, 3.2), "color": Color(0.32, 0.68, 0.86),
			"desc": "可步行浅水洼，踩过激起水花与踏水声。",
		},
		{
			"id": &"dry_leaves", "label": "枯叶堆 (沙沙)", "category": &"ambient",
			"target_array": &"ambient_triggers", "kind": &"dry_leaves", "shape": &"circle",
			"radius": 1.5, "size": Vector2(3.0, 3.0), "color": Color(0.78, 0.38, 0.20),
			"desc": "深秋落叶堆，疾行踩踏触发枯叶飞扬与声响提示。",
		},
		{
			"id": &"firefly_swarm", "label": "萤火虫群", "category": &"ambient",
			"target_array": &"ambient_triggers", "kind": &"firefly_swarm", "shape": &"circle",
			"radius": 1.7, "size": Vector2(3.4, 3.4), "color": Color(0.62, 0.96, 0.56),
			"desc": "幽光流萤群，角色穿过时惊散四飞，增强暗夜氛围。",
		},
		# --- 四 · 和风建筑 (无碰撞 · 10) ---
		{
			"id": &"arch_torii_grand", "label": "朱红大鸟居", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"torii_grand", "shape": &"box",
			"radius": 2.4, "size": Vector2(4.8, 1.0), "height": 4.6, "color": Color(0.88, 0.24, 0.20),
			"desc": "神社入口朱红大鸟居（无碰撞，门洞自由通行；需柱体碰撞请叠放隐形碰撞盒）。",
		},
		{
			"id": &"arch_torii_small", "label": "庭院小鸟居", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"torii_small", "shape": &"box",
			"radius": 1.6, "size": Vector2(3.2, 0.7), "height": 3.2, "color": Color(0.84, 0.28, 0.22),
			"desc": "精巧石阶古道小鸟居（无碰撞，可成排阵列构成千本鸟居）。",
		},
		{
			"id": &"arch_pavilion", "label": "和风凉亭/水榭", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"pavilion_hex", "shape": &"box",
			"radius": 2.4, "size": Vector2(4.4, 4.4), "height": 4.6, "color": Color(0.76, 0.28, 0.24),
			"desc": "四角飞檐朱柱凉亭（无碰撞，亭下自由穿行作战，适合湖心与庭院）。",
		},
		{
			"id": &"arch_machiya", "label": "和风町屋", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"machiya_house", "shape": &"box",
			"radius": 3.0, "size": Vector2(5.4, 4.0), "height": 4.5, "color": Color(0.78, 0.66, 0.48),
			"desc": "暗木白墙暖光格栅町屋（无碰撞，按需配隐形碰撞盒即可构筑夜街巷战）。",
		},
		{
			"id": &"arch_tea_house", "label": "幽雅茶室", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"tea_house", "shape": &"box",
			"radius": 2.2, "size": Vector2(4.2, 3.4), "height": 3.6, "color": Color(0.72, 0.60, 0.44),
			"desc": "带挑廊暖纸门的和风茶室（无碰撞），适合竹林与枯山水庭院。",
		},
		{
			"id": &"arch_watchtower", "label": "天守望楼/哨塔", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"watchtower", "shape": &"box",
			"radius": 2.2, "size": Vector2(3.8, 3.8), "height": 6.5, "color": Color(0.62, 0.66, 0.74),
			"desc": "双层飞檐金脊望楼哨塔（无碰撞，城郭制高点地标建筑）。",
		},
		{
			"id": &"arch_shrine_hall", "label": "神社小祠堂", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"shrine_hall", "shape": &"box",
			"radius": 2.2, "size": Vector2(4.0, 3.4), "height": 4.1, "color": Color(0.86, 0.34, 0.24),
			"desc": "带石阶与赛钱箱的神社拜殿祠堂（无碰撞，祭坛与山顶核心地标）。",
		},
		{
			"id": &"arch_dobei_wall", "label": "土塀瓦顶围墙", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"dobei_wall", "shape": &"box",
			"radius": 2.0, "size": Vector2(4.0, 0.7), "height": 2.4, "color": Color(0.74, 0.72, 0.66),
			"desc": "灰白土墙黑瓦顶围墙（无碰撞，支持 45°/15° 任意角拼接，需阻挡可配隐形碰撞盒）。",
		},
		{
			"id": &"arch_dobei_corner", "label": "土塀转角墙", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"dobei_corner", "shape": &"box",
			"radius": 1.6, "size": Vector2(2.6, 2.6), "height": 2.4, "color": Color(0.70, 0.68, 0.62),
			"desc": "L 形转角瓦顶土塀围墙（无碰撞），无缝衔接直段围墙。",
		},
		{
			"id": &"arch_bamboo_fence", "label": "和风竹篱笆", "category": &"architecture",
			"target_array": &"decor_props", "kind": &"bamboo_fence", "shape": &"box",
			"radius": 1.6, "size": Vector2(3.3, 0.35), "height": 1.35, "color": Color(0.42, 0.58, 0.32),
			"desc": "精致绑扎竹篱笆（无碰撞），勾勒庭院、小径与茶室边界。",
		},
		# --- 五 · 树木与自然植被 (无碰撞 · 11) ---
		{
			"id": &"prop_snow_pine", "label": "覆雪寒松", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"snow_pine", "shape": &"circle",
			"radius": 1.6, "size": Vector2(3.2, 3.2), "height": 3.4, "color": Color(0.36, 0.58, 0.52),
			"supports_random": true,
			"desc": "暗黑水墨风格化寒松（无碰撞，需阻挡可配隐形碰撞盒），支持随机大小、朝向与树形种子。",
		},
		{
			"id": &"prop_ancient_pine", "label": "苍劲古松", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"ancient_pine", "shape": &"circle",
			"radius": 1.7, "size": Vector2(3.4, 3.4), "height": 3.5, "color": Color(0.16, 0.42, 0.28),
			"supports_random": true,
			"desc": "曲干云片苍松（无碰撞），适合山崖、神社庭院与古道造景。",
		},
		{
			"id": &"prop_golden_ginkgo", "label": "金秋银杏", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"golden_ginkgo", "shape": &"circle",
			"radius": 1.6, "size": Vector2(3.2, 3.2), "height": 3.8, "color": Color(0.94, 0.76, 0.22),
			"supports_random": true,
			"desc": "鎏金秋叶银杏大树（无碰撞），与暗墨石阶形成强烈水墨对比。",
		},
		{
			"id": &"prop_sakura_tree", "label": "落樱大树", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"sakura_tree", "shape": &"circle",
			"radius": 1.75, "size": Vector2(3.5, 3.5), "height": 3.4, "color": Color(0.96, 0.68, 0.78),
			"supports_random": true,
			"desc": "盛放粉白樱花大树（无碰撞），适合庭院、桥畔与古道点景。",
		},
		{
			"id": &"prop_dead_tree", "label": "枯藤古木", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"dead_gnarled_tree", "shape": &"circle",
			"radius": 1.4, "size": Vector2(2.8, 2.8), "height": 3.2, "color": Color(0.42, 0.36, 0.32),
			"supports_random": true,
			"desc": "萧瑟焦墨枯树（无碰撞），营造裂谷、古战场与荒村氛围。",
		},
		{
			"id": &"prop_bamboo_tall", "label": "翠竹高林", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"bamboo_cluster_tall", "shape": &"circle",
			"radius": 1.35, "size": Vector2(2.7, 2.7), "height": 3.6, "color": Color(0.24, 0.64, 0.40),
			"supports_random": true,
			"desc": "修长分节青竹簇（无碰撞纯造景，适合成片散布构筑竹海）。",
		},
		{
			"id": &"prop_tea_bush", "label": "修剪茶灌木", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"tea_bush", "shape": &"circle",
			"radius": 1.0, "size": Vector2(2.0, 2.0), "height": 0.9, "color": Color(0.18, 0.48, 0.28),
			"supports_random": true,
			"desc": "和风庭院低矮绿灌木（无碰撞），适合建筑墙根与道路镶边。",
		},
		{
			"id": &"prop_fern_cluster", "label": "幽谷蕨丛", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"fern_cluster", "shape": &"circle",
			"radius": 0.95, "size": Vector2(1.9, 1.9), "height": 0.5, "color": Color(0.22, 0.56, 0.34),
			"supports_random": true,
			"desc": "放射状林下蕨类植物（无碰撞），适合树根与山石旁散布。",
		},
		{
			"id": &"prop_moss_tuft", "label": "青苔草甸", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"moss_tuft", "shape": &"circle",
			"radius": 0.95, "size": Vector2(1.9, 1.9), "height": 0.22, "color": Color(0.26, 0.54, 0.32),
			"supports_random": true,
			"desc": "贴地青苔斑块（无碰撞，支持 MultiMesh 自动合批），自然柔化岩石与地面过渡。",
		},
		{
			"id": &"prop_lotus_cluster", "label": "水面荷叶莲花", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"lotus_cluster", "shape": &"circle",
			"radius": 1.2, "size": Vector2(2.4, 2.4), "height": 0.35, "color": Color(0.92, 0.56, 0.68),
			"supports_random": true,
			"desc": "浮水莲叶与淡绯荷花（无碰撞），专为浅水池与河湾点缀。",
		},
		{
			"id": &"prop_withered_reeds", "label": "残秋枯茅", "category": &"vegetation",
			"target_array": &"decor_props", "kind": &"withered_reeds", "shape": &"circle",
			"radius": 0.85, "size": Vector2(1.7, 1.7), "height": 1.1, "color": Color(0.72, 0.62, 0.44),
			"supports_random": true,
			"desc": "萧瑟秋风枯草丛（无碰撞），适合荒野、河滩与断桥边散布。",
		},
		# --- 五 · 山石与枯山水 (无碰撞 · 11) ---
		{
			"id": &"prop_garden_rock", "label": "枯山水庭石", "category": &"rock",
			"target_array": &"decor_props", "kind": &"garden_rock", "shape": &"circle",
			"radius": 0.9, "size": Vector2(1.8, 1.8), "height": 1.0, "color": Color(0.56, 0.60, 0.66),
			"supports_random": true,
			"desc": "程序化水墨枯山水庭石（无碰撞，支持 MultiMesh 合批），随机大小与形态。",
		},
		{
			"id": &"prop_moss_boulder", "label": "青苔巨岩", "category": &"rock",
			"target_array": &"decor_props", "kind": &"moss_boulder", "shape": &"circle",
			"radius": 1.3, "size": Vector2(2.6, 2.6), "height": 1.3, "color": Color(0.36, 0.50, 0.42),
			"supports_random": true,
			"desc": "覆苔山林巨石（无碰撞，如需阻挡请叠放隐形碰撞盒）。",
		},
		{
			"id": &"prop_obsidian_spire", "label": "黑曜棱石", "category": &"rock",
			"target_array": &"decor_props", "kind": &"obsidian_spire", "shape": &"circle",
			"radius": 0.9, "size": Vector2(1.8, 1.8), "height": 2.2, "color": Color(0.28, 0.34, 0.46),
			"supports_random": true,
			"desc": "锋利玄黑棱岩独峰（无碰撞），极具暗黑水墨肃杀质感。",
		},
		{
			"id": &"prop_layered_crag", "label": "层叠岩壁", "category": &"rock",
			"target_array": &"decor_props", "kind": &"layered_crag", "shape": &"circle",
			"radius": 1.45, "size": Vector2(2.9, 2.9), "height": 1.8, "color": Color(0.46, 0.48, 0.54),
			"supports_random": true,
			"desc": "水平节理层叠山岩（无碰撞），适合勾勒山坡峭壁边缘。",
		},
		{
			"id": &"prop_twin_peaks", "label": "双峰假山", "category": &"rock",
			"target_array": &"decor_props", "kind": &"twin_peaks_rock", "shape": &"circle",
			"radius": 1.4, "size": Vector2(2.8, 2.8), "height": 2.0, "color": Color(0.48, 0.52, 0.58),
			"supports_random": true,
			"desc": "传统水墨主次双峰组石（无碰撞），庭院视觉焦点。",
		},
		{
			"id": &"prop_standing_stone", "label": "枯山水立石", "category": &"rock",
			"target_array": &"decor_props", "kind": &"standing_stone", "shape": &"circle",
			"radius": 0.65, "size": Vector2(1.3, 1.3), "height": 1.6, "color": Color(0.58, 0.62, 0.68),
			"supports_random": true,
			"desc": "瘦削挺拔庭院立石（无碰撞，支持 MultiMesh 合批）。",
		},
		{
			"id": &"prop_flat_boulder", "label": "枯山水卧石", "category": &"rock",
			"target_array": &"decor_props", "kind": &"flat_boulder", "shape": &"circle",
			"radius": 1.3, "size": Vector2(2.6, 2.6), "height": 0.5, "color": Color(0.54, 0.56, 0.62),
			"supports_random": true,
			"desc": "宽阔低矮卧石（无碰撞，支持 MultiMesh 合批），适合庭院与溪岸。",
		},
		{
			"id": &"prop_rock_cluster", "label": "乱石堆", "category": &"rock",
			"target_array": &"decor_props", "kind": &"rock_cluster", "shape": &"circle",
			"radius": 1.2, "size": Vector2(2.4, 2.4), "height": 0.85, "color": Color(0.50, 0.52, 0.56),
			"supports_random": true,
			"desc": "主石伴生碎石群落（无碰撞），适合山脚与路旁自然散布。",
		},
		{
			"id": &"prop_gravel_pile", "label": "碎石砾群", "category": &"rock",
			"target_array": &"decor_props", "kind": &"gravel_pile", "shape": &"circle",
			"radius": 0.9, "size": Vector2(1.8, 1.8), "height": 0.2, "color": Color(0.62, 0.64, 0.68),
			"supports_random": true,
			"desc": "贴地散落碎石砾（无碰撞），丰富地面微地形细节。",
		},
		{
			"id": &"prop_stepping_stones", "label": "汀步踏脚石", "category": &"rock",
			"target_array": &"decor_props", "kind": &"stepping_stones", "shape": &"circle",
			"radius": 1.0, "size": Vector2(2.0, 2.0), "height": 0.12, "color": Color(0.64, 0.68, 0.74),
			"supports_random": true,
			"desc": "三联青石汀步踏脚石（无碰撞），旋转拼接即可铺出幽静庭院小径。",
		},
		{
			"id": &"prop_stone_stele", "label": "风化石碑", "category": &"rock",
			"target_array": &"decor_props", "kind": &"stone_stele", "shape": &"circle",
			"radius": 0.65, "size": Vector2(1.3, 1.3), "height": 1.9, "color": Color(0.76, 0.68, 0.46),
			"supports_random": true,
			"desc": "古旧鎏金铭文石碑（无碰撞），点缀路口、神社与古道。",
		},
		# --- 六 · 造景小品 (无碰撞 · 3) ---
		{
			"id": &"prop_stone_lantern", "label": "六角石灯笼", "category": &"decor",
			"target_array": &"decor_props", "kind": &"stone_lantern", "shape": &"circle",
			"radius": 0.55, "size": Vector2(1.1, 1.1), "height": 1.9, "color": Color(0.92, 0.78, 0.44),
			"supports_random": true,
			"desc": "神社六角暖光石灯笼（无碰撞），可自由旋转与缩放点缀石阶庭院。",
		},
		{
			"id": &"prop_iron_brazier", "label": "铁制篝火盆", "category": &"decor",
			"target_array": &"decor_props", "kind": &"iron_brazier", "shape": &"circle",
			"radius": 0.55, "size": Vector2(1.1, 1.1), "height": 1.3, "color": Color(0.96, 0.44, 0.20),
			"supports_random": true,
			"desc": "暗铁炭火盆（无碰撞），点亮夜战庭院与建筑入口。",
		},
		{
			"id": &"prop_andon_lamp", "label": "和风木行灯", "category": &"decor",
			"target_array": &"decor_props", "kind": &"andon_lamp", "shape": &"circle",
			"radius": 0.45, "size": Vector2(0.9, 0.9), "height": 1.7, "color": Color(0.98, 0.82, 0.48),
			"supports_random": true,
			"desc": "町屋夜街纸罩木行灯（无碰撞），适合回廊、断桥与街巷照明。",
		},
		{
			"id": &"prop_chozuya", "label": "手水舍 (水亭)", "category": &"decor",
			"target_array": &"decor_props", "kind": &"chozuya", "shape": &"box",
			"radius": 1.5, "size": Vector2(2.8, 2.1), "height": 3.1, "color": Color(0.36, 0.68, 0.80),
			"desc": "神社净手石槽与小瓦亭（无碰撞），庭院参道经典点景。",
		},
		{
			"id": &"prop_ema_rack", "label": "神社绘马架", "category": &"decor",
			"target_array": &"decor_props", "kind": &"ema_rack", "shape": &"box",
			"radius": 1.3, "size": Vector2(2.5, 0.8), "height": 2.3, "color": Color(0.90, 0.76, 0.46),
			"desc": "挂满祈愿木牌的瓦檐绘马架（无碰撞），丰富神社细节。",
		},
		{
			"id": &"prop_jizo_shrine", "label": "地藏石龛", "category": &"decor",
			"target_array": &"decor_props", "kind": &"jizo_shrine", "shape": &"circle",
			"radius": 0.8, "size": Vector2(1.4, 1.2), "height": 1.8, "color": Color(0.72, 0.42, 0.36),
			"desc": "路旁小木瓦地藏石龛（无碰撞），点缀山道与竹林拐角。",
		},
		{
			"id": &"prop_war_banner", "label": "战国旗幡", "category": &"decor",
			"target_array": &"decor_props", "kind": &"war_banner", "shape": &"circle",
			"radius": 0.6, "size": Vector2(1.2, 1.2), "height": 3.8, "color": Color(0.86, 0.26, 0.24),
			"supports_random": true,
			"desc": "暗红/墨蓝家纹长幡（无碰撞，随机种子自动切换红蓝阵营色）。",
		},
		{
			"id": &"prop_crates_barrels", "label": "酒桶货箱堆", "category": &"decor",
			"target_array": &"decor_props", "kind": &"crate_barrel_stack", "shape": &"circle",
			"radius": 0.95, "size": Vector2(1.9, 1.9), "height": 1.4, "color": Color(0.68, 0.48, 0.28),
			"supports_random": true,
			"desc": "港口市井木箱与绑箍酒桶组合（无碰撞，可配隐形碰撞盒作掩体）。",
		},
		{
			"id": &"prop_wooden_boat", "label": "夜港小渔船", "category": &"decor",
			"target_array": &"decor_props", "kind": &"wooden_boat", "shape": &"box",
			"radius": 1.9, "size": Vector2(1.5, 3.8), "height": 1.6, "color": Color(0.62, 0.46, 0.30),
			"desc": "带船头暖光纸灯的和风木舟（无碰撞），适合河湾、雾港与断桥水域。",
		},
		# --- 五 · 逻辑触发区 (2) ---
		{
			"id": &"trigger_zone_box", "label": "方形触发区", "category": &"logic",
			"target_array": &"trigger_zones", "shape": &"box", "size": Vector2(3.4, 3.4),
			"radius": 1.7, "color": Color(0.95, 0.78, 0.22),
			"desc": "供 L1 机关触发器引用的矩形区域（进出区/飞镖命中触发）。",
		},
		{
			"id": &"trigger_zone_circle", "label": "圆形触发区", "category": &"logic",
			"target_array": &"trigger_zones", "shape": &"circle", "size": Vector2(3.4, 3.4),
			"radius": 1.7, "color": Color(0.95, 0.58, 0.22),
			"desc": "供 L1 机关触发器引用的圆形区域，可在检视器调半径。",
		},
		# --- 六 · 核心与多人锚点 (6) ---
		{
			"id": &"spawn_a", "label": "出生点 A (北)", "category": &"anchor",
			"target_array": &"spawn_a", "shape": &"circle", "radius": 0.6, "size": Vector2(1.2, 1.2),
			"color": Color(0.92, 0.30, 0.28),
			"desc": "1v1 玩家默认出生点（全局唯一，再次放置即移动位置）。",
		},
		{
			"id": &"spawn_b", "label": "出生点 B (南)", "category": &"anchor",
			"target_array": &"spawn_b", "shape": &"circle", "radius": 0.6, "size": Vector2(1.2, 1.2),
			"color": Color(0.28, 0.78, 0.96),
			"desc": "1v1 对手默认出生点（全局唯一，再次放置即移动位置）。",
		},
		{
			"id": &"altar_anchor", "label": "中央祭坛", "category": &"anchor",
			"target_array": &"altar_center", "shape": &"circle", "radius": 1.5, "size": Vector2(3.0, 3.0),
			"color": Color(0.96, 0.84, 0.46),
			"desc": "加时决胜与祭坛焦点坐标（全局唯一）。",
		},
		{
			"id": &"item_anchor", "label": "残月降符点", "category": &"anchor",
			"target_array": &"item_spawn_points", "shape": &"circle", "radius": 0.5, "size": Vector2(1.0, 1.0),
			"color": Color(0.72, 0.48, 0.96),
			"desc": "对局中随机刷新残月灵符的候选锚点。",
		},
		{
			"id": &"ffa_spawn", "label": "混战出生点", "category": &"anchor",
			"target_array": &"ffa_spawn_points", "shape": &"circle", "radius": 0.55, "size": Vector2(1.1, 1.1),
			"color": Color(0.96, 0.52, 0.30),
			"desc": "多人混战 (FFA) 模式使用的额外角色出生坐标。",
		},
		{
			"id": &"patrol_anchor", "label": "AI 巡逻点", "category": &"anchor",
			"target_array": &"patrol_points", "shape": &"circle", "radius": 0.5, "size": Vector2(1.0, 1.0),
			"color": Color(0.42, 0.92, 0.80),
			"desc": "暗夜迷雾/大地图中 AI 搜索与巡逻的战术路径点。",
		},
		# --- 十一 · RPG 冒险实体 (4) ---
		{
			"id": &"rpg_npc", "label": "RPG 村民 / 师父 NPC", "category": &"rpg",
			"target_array": &"rpg_entities", "entity_type": &"npc", "shape": &"circle", "radius": 0.65, "size": Vector2(1.3, 1.3),
			"color": Color(0.36, 0.88, 0.72),
			"desc": "友善 RPG 角色，玩家靠近按 F 对话、接取或交付任务、学习飞镖流派。",
		},
		{
			"id": &"rpg_enemy", "label": "RPG 敌人刷怪点", "category": &"rpg",
			"target_array": &"rpg_entities", "entity_type": &"enemy_spawner", "shape": &"circle", "radius": 0.65, "size": Vector2(1.3, 1.3),
			"color": Color(0.94, 0.32, 0.26),
			"desc": "带警戒半径与脱战归位的 RPG 敌人或演武草人桩（一击毙命公平规则）。",
		},
		{
			"id": &"rpg_collectible", "label": "RPG 采集物 / 替身木偶", "category": &"rpg",
			"target_array": &"rpg_entities", "entity_type": &"collectible", "shape": &"circle", "radius": 0.55, "size": Vector2(1.1, 1.1),
			"color": Color(0.46, 0.94, 0.58),
			"desc": "按 F 拾取或读条采集的草药、矿石、宝箱、秘籍或替身木偶（支持自动再生）。",
		},
		{
			"id": &"rpg_quest_object", "label": "RPG 任务交互物 / 调查石碑", "category": &"rpg",
			"target_array": &"rpg_entities", "entity_type": &"quest_object", "shape": &"circle", "radius": 0.72, "size": Vector2(1.45, 1.45),
			"color": Color(0.98, 0.84, 0.38),
			"desc": "可按 F 调查、检定/消耗背包物品、给予奖励物品、开启联动机关门并推进任务目标。",
		},
		{
			"id": &"rpg_checkpoint", "label": "RPG 地藏检查点", "category": &"rpg",
			"target_array": &"rpg_entities", "entity_type": &"checkpoint", "shape": &"circle", "radius": 0.85, "size": Vector2(1.7, 1.7),
			"color": Color(0.98, 0.84, 0.36),
			"desc": "参拜后设为极速复活点并补满忍具与替身木偶。",
		},
		{
			"id": &"rpg_puzzle_target", "label": "RPG 飞镖机关铜锣靶", "category": &"rpg",
			"target_array": &"rpg_entities", "entity_type": &"puzzle_target", "shape": &"circle", "radius": 0.75, "size": Vector2(1.5, 1.5),
			"color": Color(0.96, 0.58, 0.22),
			"desc": "飞镖或近战击中触发的解密铜锣靶，可限定飞镖流派/必须反弹命中，并直接联动开关障碍闸门。",
		},
		{
			"id": &"rpg_region_zone", "label": "RPG 区域命名框", "category": &"rpg",
			"target_array": &"rpg_regions", "shape": &"box", "size": Vector2(18.0, 14.0),
			"color": Color(0.56, 0.78, 0.96),
			"desc": "划定村庄、竹林或秘境区域范围，玩家踏入时自动弹出水墨地名横幅并标注于全图卷轴。",
		},
		{
			"id": &"stamp_machiya_yard", "label": "组合印章 · 町屋院落", "category": &"rpg",
			"target_array": &"rpg_stamp", "shape": &"box", "size": Vector2(6.0, 6.0),
			"color": Color(0.88, 0.68, 0.42),
			"desc": "一键落盘完整町屋 + 隐形碰撞盒 + 双石灯笼，极大提升 RPG 村镇搭建效率。",
		},
		{
			"id": &"stamp_shrine_checkpoint", "label": "组合印章 · 鸟居地藏龛", "category": &"rpg",
			"target_array": &"rpg_stamp", "shape": &"box", "size": Vector2(5.0, 5.0),
			"color": Color(0.96, 0.78, 0.36),
			"desc": "一键落盘朱红鸟居 + 地藏检查点 + 双石灯笼，快速布置村口或野外存档点。",
		},
	]

static func get_prefab_by_id(prefab_id: StringName) -> Dictionary:
	for p: Dictionary in get_prefabs():
		if p["id"] == prefab_id:
			return p
	return {}

## Places a prefab instance into map_def at world_pos (legacy 90-deg step wrapper).
static func place_prefab(
	map_def: MapDefinition,
	prefab_id: StringName,
	world_pos: Vector2,
	rot_quarter: int = 0,
	override_dir: Vector2 = Vector2.ZERO
) -> Dictionary:
	return place_prefab_ex(map_def, prefab_id, world_pos, float(posmod(rot_quarter, 4)) * 90.0, override_dir, 1.0, 1.0, 0)

## Places a prefab instance into map_def with arbitrary yaw_deg, scale_xz, scale_y, and procedural visual_seed.
## Returns the created object reference dictionary: { "array": StringName, "index": int, "id": StringName }.
static func place_prefab_ex(
	map_def: MapDefinition,
	prefab_id: StringName,
	world_pos: Vector2,
	yaw_deg: float = 0.0,
	override_dir: Vector2 = Vector2.ZERO,
	scale_xz: float = 1.0,
	scale_y: float = 1.0,
	visual_seed: int = 0
) -> Dictionary:
	if map_def == null:
		return {}
	var p: Dictionary = get_prefab_by_id(prefab_id)
	if p.is_empty():
		return {}
	var target: StringName = p["target_array"]
	var norm_yaw: float = fposmod(yaw_deg, 360.0)
	var sc_xz: float = clampf(scale_xz, 0.25, 4.0)
	var sc_y: float = clampf(scale_y, 0.25, 4.0)
	var raw_sz: Vector2 = p.get("size", Vector2(2.0, 2.0))
	var sz: Vector2 = raw_sz * sc_xz
	var base_y: float = map_def.terrain.sample_height(world_pos) if (map_def.terrain != null and map_def.terrain.is_valid()) else 0.0

	match target:
		&"spawn_a":
			map_def.spawn_a = world_pos
			return {"array": &"spawn_a", "index": 0, "id": &"spawn_a"}
		&"spawn_b":
			map_def.spawn_b = world_pos
			return {"array": &"spawn_b", "index": 0, "id": &"spawn_b"}
		&"altar_center":
			map_def.altar_center = world_pos
			return {"array": &"altar_center", "index": 0, "id": &"altar_center"}
		&"item_spawn_points":
			var idx_i: int = map_def.item_spawn_points.size()
			map_def.item_spawn_points.append({"pos": world_pos, "label": "降符点 %d" % (idx_i + 1)})
			return {"array": &"item_spawn_points", "index": idx_i, "id": StringName("item_%d" % (idx_i + 1))}
		&"ffa_spawn_points":
			var idx_f: int = map_def.ffa_spawn_points.size()
			map_def.ffa_spawn_points.append(world_pos)
			return {"array": &"ffa_spawn_points", "index": idx_f, "id": StringName("ffa_%d" % (idx_f + 1))}
		&"patrol_points":
			var idx_p: int = map_def.patrol_points.size()
			map_def.patrol_points.append(world_pos)
			return {"array": &"patrol_points", "index": idx_p, "id": StringName("patrol_%d" % (idx_p + 1))}
		&"obstacles":
			var oid := _unique_id(map_def.obstacles, String(prefab_id))
			var obs_d: Dictionary = {
				"id": oid,
				"center": world_pos,
				"size": sz,
				"yaw_deg": norm_yaw,
				"reflective": bool(p.get("reflective", false)),
				"kind": p.get("kind", &"pillar"),
				"base_y": base_y,
				"height": clampf(float(p.get("height", 2.2)) * sc_y, 0.2, 16.0),
				"active": true,
			}
			if visual_seed != 0:
				obs_d["seed"] = visual_seed
			map_def.obstacles.append(obs_d)
			return {"array": &"obstacles", "index": map_def.obstacles.size() - 1, "id": oid}
		&"breakable_walls":
			var bid := _unique_id(map_def.breakable_walls, "shoji")
			map_def.breakable_walls.append({
				"id": bid,
				"center": world_pos,
				"size": sz,
				"yaw_deg": norm_yaw,
				"kind": p.get("kind", &"shoji_door"),
				"base_y": base_y,
			})
			return {"array": &"breakable_walls", "index": map_def.breakable_walls.size() - 1, "id": bid}
		&"elevated_zones":
			var eid := _unique_id(map_def.elevated_zones, String(prefab_id))
			map_def.elevated_zones.append({
				"id": eid,
				"center": world_pos,
				"size": sz,
				"yaw_deg": norm_yaw,
				"height": clampf(float(p.get("height", 2.0)) * sc_y, 0.1, 12.0),
				"reflective": bool(p.get("reflective", true)),
				"kind": p.get("kind", &"stone_terrace"),
			})
			return {"array": &"elevated_zones", "index": map_def.elevated_zones.size() - 1, "id": eid}
		&"ramps":
			var rid := _unique_id(map_def.ramps, "ramp")
			var rdir: Vector2 = override_dir.normalized() if override_dir.length_squared() > 0.01 else Vector2(0.0, -1.0).rotated(deg_to_rad(norm_yaw))
			var eff_yaw: float = fposmod(rad_to_deg(atan2(rdir.x, -rdir.y)), 360.0) if override_dir.length_squared() > 0.01 else norm_yaw
			map_def.ramps.append({
				"id": rid,
				"center": world_pos,
				"size": sz,
				"yaw_deg": eff_yaw,
				"dir": rdir,
				"low_height": float(p.get("low_height", 0.0)),
				"high_height": float(p.get("high_height", 2.0)),
				"kind": p.get("kind", &"stone_stairs"),
			})
			return {"array": &"ramps", "index": map_def.ramps.size() - 1, "id": rid}
		&"water_zones":
			var wid := _unique_id(map_def.water_zones, "water")
			map_def.water_zones.append({
				"id": wid,
				"center": world_pos,
				"size": sz,
				"yaw_deg": norm_yaw,
				"kind": p.get("kind", &"river_bay"),
			})
			return {"array": &"water_zones", "index": map_def.water_zones.size() - 1, "id": wid}
		&"grip_zones":
			var gid := _unique_id(map_def.grip_zones, "grip")
			var gr: float = clampf(float(p.get("radius", 2.0)) * sc_xz, 0.4, 20.0)
			map_def.grip_zones.append({
				"id": gid,
				"center": world_pos,
				"radius": gr,
				"size": Vector2(gr * 2.0, gr * 2.0),
				"shape": &"circle",
				"kind": p.get("kind", &"snow_grip"),
			})
			return {"array": &"grip_zones", "index": map_def.grip_zones.size() - 1, "id": gid}
		&"sight_occluders":
			var sid := _unique_id(map_def.sight_occluders, String(prefab_id))
			var ang: float = deg_to_rad(norm_yaw)
			var base_r: float = float(p.get("radius", 1.6))
			var occ_d: Dictionary = {
				"id": sid,
				"center": world_pos,
				"size": sz,
				"radius": clampf(base_r * sc_xz, 0.4, 20.0),
				"shape": p.get("shape", &"circle"),
				"kind": p.get("kind", &"tall_grass"),
				"mode": p.get("mode", &"brush"),
				"angle": ang,
				"yaw_deg": norm_yaw,
				"scale": sc_xz,
				"scale_y": sc_y,
			}
			if visual_seed != 0:
				occ_d["seed"] = visual_seed
			map_def.sight_occluders.append(occ_d)
			return {"array": &"sight_occluders", "index": map_def.sight_occluders.size() - 1, "id": sid}
		&"ambient_triggers":
			var aid := _unique_id(map_def.ambient_triggers, String(prefab_id))
			var ar: float = clampf(float(p.get("radius", 1.5)) * sc_xz, 0.4, 20.0)
			map_def.ambient_triggers.append({
				"id": aid,
				"center": world_pos,
				"radius": ar,
				"size": Vector2(ar * 2.0, ar * 2.0),
				"shape": &"circle",
				"kind": p.get("kind", &"dry_leaves"),
			})
			return {"array": &"ambient_triggers", "index": map_def.ambient_triggers.size() - 1, "id": aid}
		&"decor_props":
			var did := _unique_id(map_def.decor_props, String(prefab_id))
			var d_rad: float = clampf(float(p.get("radius", 0.9)) * sc_xz, 0.3, 20.0)
			map_def.decor_props.append({
				"id": did,
				"center": world_pos,
				"radius": d_rad,
				"size": sz,
				"shape": p.get("shape", &"circle"),
				"kind": p.get("kind", &"garden_rock"),
				"yaw_deg": norm_yaw,
				"scale": sc_xz,
				"scale_y": sc_y,
				"seed": visual_seed,
				"base_y": base_y,
			})
			return {"array": &"decor_props", "index": map_def.decor_props.size() - 1, "id": did}
		&"trigger_zones":
			var zid := _unique_id(map_def.trigger_zones, "zone")
			var tr_r: float = clampf(float(p.get("radius", 1.7)) * sc_xz, 0.4, 20.0)
			map_def.trigger_zones.append({
				"id": zid,
				"center": world_pos,
				"size": sz,
				"yaw_deg": norm_yaw,
				"radius": tr_r,
				"shape": p.get("shape", &"box"),
			})
			return {"array": &"trigger_zones", "index": map_def.trigger_zones.size() - 1, "id": zid}
		&"rpg_entities":
			var etype: StringName = StringName(String(p.get("entity_type", "npc")))
			var prefix: String = "npc" if etype == &"npc" else ("enemy" if etype == &"enemy_spawner" else ("col" if etype == &"collectible" else ("qobj" if etype == &"quest_object" else ("target" if etype == &"puzzle_target" else "cp"))))
			var eid := _unique_id(map_def.rpg_entities, prefix)
			var entry: Dictionary = {
				"id": eid,
				"entity_type": etype,
				"pos": world_pos,
				"yaw_deg": norm_yaw,
				"display_name": String(p.get("label", String(eid))),
			}
			match etype:
				&"npc":
					entry["display_name"] = "村人"
					entry["skin_id"] = &"komuso_flute"
					entry["dialogue_id"] = &""
					entry["move_mode"] = &"fixed"
					entry["patrol_waypoints"] = []
					entry["patrol_wait_sec"] = 1.5
					entry["schedule_enabled"] = false
					entry["schedule_start_hour"] = 6.0
					entry["schedule_end_hour"] = 20.0
				&"enemy_spawner":
					entry["display_name"] = "竹林山贼"
					entry["skin_id"] = &"bamboo_bandit"
					entry["weapon_id"] = &"straight"
					entry["ai_tier"] = &"genin"
					entry["aggro_radius"] = 11.0
					entry["is_dummy"] = false
					entry["enemy_tag"] = &"bamboo_bandit"
					entry["move_mode"] = &"fixed"
					entry["patrol_waypoints"] = []
					entry["patrol_wait_sec"] = 0.5
					entry["schedule_enabled"] = false
					entry["schedule_start_hour"] = 0.0
					entry["schedule_end_hour"] = 24.0
					entry["drop_item_id"] = &""
					entry["drop_item_count"] = 1
				&"collectible":
					entry["display_name"] = "山间止血草"
					entry["item_id"] = &"herb_leaf"
					entry["item_count"] = 1
					entry["visual_kind"] = &"herb"
					entry["gather_ticks"] = 0
					entry["respawn_ticks"] = 0
					entry["require_quest_id"] = &""
					entry["unlock_weapon_id"] = &""
				&"quest_object":
					entry["display_name"] = "古碑 / 任务物件"
					entry["interact_label"] = "调查石碑"
					entry["inspect_text"] = "石碑上刻着古老的忍村铭文。"
					entry["require_quest_id"] = &""
					entry["required_item_id"] = &""
					entry["required_item_count"] = 1
					entry["consume_required_item"] = false
					entry["reward_item_id"] = &""
					entry["reward_item_count"] = 1
					entry["linked_obstacle_id"] = &""
					entry["repeatable"] = false
				&"checkpoint":
					entry["display_name"] = "地藏石龛"
					entry["refill_substitutes"] = 1
				&"puzzle_target":
					entry["display_name"] = "机关铜锣靶"
					entry["target_radius"] = 0.75
					entry["required_weapon"] = &""
					entry["require_bounced"] = false
					entry["linked_obstacle_id"] = &""
					entry["linked_var"] = ""
					entry["reset_ticks"] = 0
			map_def.rpg_entities.append(entry)
			return {"array": &"rpg_entities", "index": map_def.rpg_entities.size() - 1, "id": eid}
		&"rpg_regions":
			var reg_id := _unique_id(map_def.rpg_regions, "region")
			map_def.rpg_regions.append({
				"id": reg_id,
				"name": "未命名区域",
				"subtitle": "暗黑水墨秘境",
				"center": world_pos,
				"size": sz,
			})
			return {"array": &"rpg_regions", "index": map_def.rpg_regions.size() - 1, "id": reg_id}
		&"rpg_stamp":
			return place_village_stamp(map_def, prefab_id, world_pos, norm_yaw)
	return {}

## Places a multi-piece architectural RPG village stamp (building + invisible collider + lanterns / checkpoint).
static func place_village_stamp(map_def: MapDefinition, stamp_id: StringName, center: Vector2, yaw_deg: float = 0.0) -> Dictionary:
	if map_def == null:
		return {}
	var base_y: float = map_def.terrain.sample_height(center) if (map_def.terrain != null and map_def.terrain.is_valid()) else 0.0
	var rot_rad: float = deg_to_rad(yaw_deg)
	var first_ref: Dictionary = {}
	match stamp_id:
		&"stamp_machiya_yard":
			var hid := _unique_id(map_def.decor_props, "stamp_machiya")
			var cid := _unique_id(map_def.obstacles, "stamp_col")
			map_def.decor_props.append({"id": hid, "center": center, "radius": 2.8, "size": Vector2(5.2, 5.2), "shape": &"box", "kind": &"machiya_house", "yaw_deg": yaw_deg, "scale": 1.0, "scale_y": 1.0, "seed": 21, "base_y": base_y, "linked_collider_id": cid})
			first_ref = {"array": &"decor_props", "index": map_def.decor_props.size() - 1, "id": hid}
			map_def.obstacles.append({"id": cid, "center": center, "size": Vector2(4.6, 5.2), "height": 2.6, "reflective": false, "kind": &"invisible_collider", "yaw_deg": yaw_deg, "base_y": base_y})
			for off_v: Vector2 in [Vector2(-3.2, 2.8), Vector2(3.2, 2.8)]:
				var lp: Vector2 = center + off_v.rotated(rot_rad)
				var ly: float = map_def.terrain.sample_height(lp) if (map_def.terrain != null and map_def.terrain.is_valid()) else 0.0
				var lid := _unique_id(map_def.decor_props, "stamp_lantern")
				map_def.decor_props.append({"id": lid, "center": lp, "radius": 0.6, "size": Vector2(1.2, 1.2), "shape": &"circle", "kind": &"stone_lantern", "yaw_deg": yaw_deg, "scale": 1.0, "scale_y": 1.0, "seed": 22, "base_y": ly})
		&"stamp_shrine_checkpoint":
			var tid := _unique_id(map_def.decor_props, "stamp_torii")
			var tpos: Vector2 = center + Vector2(0.0, 2.2).rotated(rot_rad)
			map_def.decor_props.append({"id": tid, "center": tpos, "radius": 2.2, "size": Vector2(4.4, 1.4), "shape": &"box", "kind": &"torii_small", "yaw_deg": yaw_deg, "scale": 1.0, "scale_y": 1.0, "seed": 23, "base_y": base_y})
			var cpid := _unique_id(map_def.rpg_entities, "cp")
			map_def.rpg_entities.append({"id": cpid, "entity_type": &"checkpoint", "pos": center, "yaw_deg": yaw_deg, "display_name": "地藏石龛", "refill_substitutes": 1})
			first_ref = {"array": &"rpg_entities", "index": map_def.rpg_entities.size() - 1, "id": cpid}
			for off_s: Vector2 in [Vector2(-2.4, 0.8), Vector2(2.4, 0.8)]:
				var lp2: Vector2 = center + off_s.rotated(rot_rad)
				var ly2: float = map_def.terrain.sample_height(lp2) if (map_def.terrain != null and map_def.terrain.is_valid()) else 0.0
				var lid2 := _unique_id(map_def.decor_props, "stamp_lantern")
				map_def.decor_props.append({"id": lid2, "center": lp2, "radius": 0.6, "size": Vector2(1.2, 1.2), "shape": &"circle", "kind": &"stone_lantern", "yaw_deg": yaw_deg, "scale": 1.0, "scale_y": 1.0, "seed": 24, "base_y": ly2})
	return first_ref

## Exact-footprint-first object picker:
## 1) Prefers objects whose exact AABB or circle footprint contains world_pos (smallest footprint area wins,
##    so pillars on top of terraces or inside large trigger zones are cleanly selectable).
## 2) Falls back to nearest center within pick_radius when clicking slightly outside thin edges.
static func pick_object_at(map_def: MapDefinition, world_pos: Vector2, pick_radius: float = 1.6) -> Dictionary:
	if map_def == null:
		return {}
	var best_exact_area: float = INF
	var best_exact_dist: float = INF
	var best_exact_ref: Dictionary = {}

	var best_near_dist: float = pick_radius
	var best_near_ref: Dictionary = {}

	# Helper closure-like inline evaluation via candidate list
	var point_anchors: Array[Array] = [
		[&"spawn_a", 0, &"spawn_a", map_def.spawn_a, 0.85],
		[&"spawn_b", 0, &"spawn_b", map_def.spawn_b, 0.85],
		[&"altar_center", 0, &"altar_center", map_def.altar_center, maxf(1.2, map_def.altar_radius)],
	]
	for ii in range(map_def.item_spawn_points.size()):
		point_anchors.append([&"item_spawn_points", ii, StringName("item_%d" % (ii + 1)), map_def.item_spawn_points[ii].get("pos", Vector2.ZERO), 0.85])
	for fi in range(map_def.ffa_spawn_points.size()):
		point_anchors.append([&"ffa_spawn_points", fi, StringName("ffa_%d" % (fi + 1)), map_def.ffa_spawn_points[fi], 0.85])
	for pi in range(map_def.patrol_points.size()):
		point_anchors.append([&"patrol_points", pi, StringName("patrol_%d" % (pi + 1)), map_def.patrol_points[pi], 0.80])
	for ri in range(map_def.rpg_entities.size()):
		var rent: Dictionary = map_def.rpg_entities[ri]
		point_anchors.append([&"rpg_entities", ri, StringName(String(rent.get("id", "rpg_%d" % (ri + 1)))), rent.get("pos", Vector2.ZERO), 0.90])

	for anc: Array in point_anchors:
		var ap: Vector2 = anc[3]
		var ar: float = float(anc[4])
		var d: float = world_pos.distance_to(ap)
		var area: float = PI * ar * ar
		var ref: Dictionary = {"array": anc[0], "index": anc[1], "id": anc[2]}
		if d <= ar:
			if area < best_exact_area - 0.05 or (absf(area - best_exact_area) <= 0.05 and d < best_exact_dist):
				best_exact_area = area
				best_exact_dist = d
				best_exact_ref = ref
		elif d <= minf(pick_radius, ar + 0.55) and d < best_near_dist:
			best_near_dist = d
			best_near_ref = ref

	var array_specs: Array[Array] = [
		[&"obstacles", map_def.obstacles],
		[&"breakable_walls", map_def.breakable_walls],
		[&"decor_props", map_def.decor_props],
		[&"trigger_zones", map_def.trigger_zones],
		[&"ambient_triggers", map_def.ambient_triggers],
		[&"sight_occluders", map_def.sight_occluders],
		[&"ramps", map_def.ramps],
		[&"grip_zones", map_def.grip_zones],
		[&"elevated_zones", map_def.elevated_zones],
		[&"water_zones", map_def.water_zones],
		[&"rpg_regions", map_def.rpg_regions],
	]
	for spec: Array in array_specs:
		var aname: StringName = spec[0]
		var arr: Array[Dictionary] = spec[1]
		for i in range(arr.size()):
			var d_obj: Dictionary = arr[i]
			var c: Vector2 = d_obj.get("center", Vector2.ZERO)
			var is_circle: bool = (aname == &"grip_zones" or aname == &"ambient_triggers" or StringName(String(d_obj.get("shape", "box"))) == &"circle")
			var exact_hit: bool = false
			var area: float = 1.0
			var edge_dist: float = INF
			if is_circle:
				var rad: float = maxf(0.45, float(d_obj.get("radius", 1.5)))
				var dist_c: float = world_pos.distance_to(c)
				exact_hit = (dist_c <= rad + 0.12)
				area = PI * rad * rad
				edge_dist = maxf(0.0, dist_c - rad)
			else:
				var sz: Vector2 = d_obj.get("size", Vector2(1.5, 1.5))
				var hx: float = maxf(0.35, sz.x * 0.5)
				var hz: float = maxf(0.35, sz.y * 0.5)
				var rel: Vector2 = world_pos - c
				var ydeg: float = float(d_obj.get("yaw_deg", 0.0))
				if absf(ydeg) > 0.01:
					var yrad: float = deg_to_rad(ydeg)
					var cy: float = cos(yrad); var sy: float = sin(yrad)
					rel = Vector2(rel.x * cy + rel.y * sy, -rel.x * sy + rel.y * cy)
				var dx: float = absf(rel.x)
				var dz: float = absf(rel.y)
				exact_hit = (dx <= hx + 0.14 and dz <= hz + 0.14)
				area = maxf(0.25, sz.x * sz.y)
				edge_dist = Vector2(maxf(0.0, dx - hx), maxf(0.0, dz - hz)).length()
			var center_dist: float = world_pos.distance_to(c)
			var ref: Dictionary = {"array": aname, "index": i, "id": d_obj.get("id", &"")}
			if exact_hit:
				if area < best_exact_area - 0.10 or (absf(area - best_exact_area) <= 0.10 and center_dist < best_exact_dist):
					best_exact_area = area
					best_exact_dist = center_dist
					best_exact_ref = ref
			elif edge_dist < best_near_dist:
				best_near_dist = edge_dist
				best_near_ref = ref

	return best_exact_ref if not best_exact_ref.is_empty() else best_near_ref

## Returns normalized inspector descriptor for a selected object reference.
static func get_object_info(map_def: MapDefinition, obj_ref: Dictionary) -> Dictionary:
	if map_def == null or obj_ref.is_empty():
		return {}
	var aname: StringName = obj_ref.get("array", &"")
	var idx: int = int(obj_ref.get("index", -1))
	match aname:
		&"spawn_a":
			return {"array": aname, "index": 0, "id": &"spawn_a", "label": "出生点 A (北)", "pos": map_def.spawn_a, "size": Vector2(1.0, 1.0), "height": 1.8, "shape": &"circle", "radius": 0.55, "can_delete": false, "can_duplicate": false, "can_resize": false}
		&"spawn_b":
			return {"array": aname, "index": 0, "id": &"spawn_b", "label": "出生点 B (南)", "pos": map_def.spawn_b, "size": Vector2(1.0, 1.0), "height": 1.8, "shape": &"circle", "radius": 0.55, "can_delete": false, "can_duplicate": false, "can_resize": false}
		&"altar_center":
			return {"array": aname, "index": 0, "id": &"altar_center", "label": "中央祭坛", "pos": map_def.altar_center, "size": Vector2(map_def.altar_radius * 2.0, map_def.altar_radius * 2.0), "height": 0.4, "shape": &"circle", "radius": map_def.altar_radius, "can_delete": false, "can_duplicate": false, "can_resize": false, "has_radius": true}
		&"item_spawn_points":
			if idx < 0 or idx >= map_def.item_spawn_points.size():
				return {}
			var itd: Dictionary = map_def.item_spawn_points[idx]
			return {"array": aname, "index": idx, "id": StringName("item_%d" % (idx + 1)), "label": String(itd.get("label", "降符点")), "pos": itd.get("pos", Vector2.ZERO), "size": Vector2(1.0, 1.0), "height": 1.1, "shape": &"circle", "radius": 0.5, "can_delete": true, "can_duplicate": true, "can_resize": false}
		&"ffa_spawn_points":
			if idx < 0 or idx >= map_def.ffa_spawn_points.size():
				return {}
			return {"array": aname, "index": idx, "id": StringName("ffa_%d" % (idx + 1)), "label": "混战出生点 %d" % (idx + 1), "pos": map_def.ffa_spawn_points[idx], "size": Vector2(1.0, 1.0), "height": 1.5, "shape": &"circle", "radius": 0.5, "can_delete": true, "can_duplicate": true, "can_resize": false}
		&"patrol_points":
			if idx < 0 or idx >= map_def.patrol_points.size():
				return {}
			return {"array": aname, "index": idx, "id": StringName("patrol_%d" % (idx + 1)), "label": "AI 巡逻点 %d" % (idx + 1), "pos": map_def.patrol_points[idx], "size": Vector2(1.0, 1.0), "height": 1.2, "shape": &"circle", "radius": 0.45, "can_delete": true, "can_duplicate": true, "can_resize": false}
		&"rpg_entities":
			if idx < 0 or idx >= map_def.rpg_entities.size():
				return {}
			var rent: Dictionary = map_def.rpg_entities[idx]
			return {
				"array": aname,
				"index": idx,
				"id": StringName(String(rent.get("id", "rpg_%d" % (idx + 1)))),
				"label": String(rent.get("display_name", String(rent.get("id", "")))),
				"entity_type": StringName(String(rent.get("entity_type", "npc"))),
				"display_name": String(rent.get("display_name", "")),
				"skin_id": String(rent.get("skin_id", "")),
				"dialogue_id": String(rent.get("dialogue_id", "")),
				"active_dialogue_id": String(rent.get("active_dialogue_id", "")),
				"completed_dialogue_id": String(rent.get("completed_dialogue_id", "")),
				"quest_id": String(rent.get("quest_id", "")),
				"item_id": String(rent.get("item_id", "")),
				"item_count": int(rent.get("item_count", 1)),
				"visual_kind": String(rent.get("visual_kind", "herb")),
				"gather_ticks": int(rent.get("gather_ticks", 0)),
				"respawn_ticks": int(rent.get("respawn_ticks", 0)),
				"require_quest_id": String(rent.get("require_quest_id", "")),
				"unlock_weapon_id": String(rent.get("unlock_weapon_id", "")),
				"unlock_gear_id": String(rent.get("unlock_gear_id", "")),
				"interact_label": String(rent.get("interact_label", "")),
				"inspect_text": String(rent.get("inspect_text", "")),
				"required_item_id": String(rent.get("required_item_id", "")),
				"required_item_count": int(rent.get("required_item_count", 1)),
				"consume_required_item": bool(rent.get("consume_required_item", false)),
				"reward_item_id": String(rent.get("reward_item_id", "")),
				"reward_item_count": int(rent.get("reward_item_count", 1)),
				"repeatable": bool(rent.get("repeatable", false)),
				"enemy_tag": String(rent.get("enemy_tag", "")),
				"weapon_id": String(rent.get("weapon_id", "straight")),
				"ai_tier": String(rent.get("ai_tier", "genin")),
				"is_dummy": bool(rent.get("is_dummy", false)),
				"move_mode": String(rent.get("move_mode", "fixed")),
				"patrol_waypoints": (rent.get("patrol_waypoints", []) as Array).duplicate(),
				"patrol_wait_sec": float(rent.get("patrol_wait_sec", 1.5)),
				"schedule_enabled": bool(rent.get("schedule_enabled", false)),
				"schedule_start_hour": float(rent.get("schedule_start_hour", 6.0)),
				"schedule_end_hour": float(rent.get("schedule_end_hour", 20.0)),
				"drop_item_id": String(rent.get("drop_item_id", "")),
				"drop_item_count": int(rent.get("drop_item_count", 1)),
				"aggro_radius": float(rent.get("aggro_radius", 11.0)),
				"refill_substitutes": int(rent.get("refill_substitutes", 1)),
				"linked_obstacle_id": String(rent.get("linked_obstacle_id", "")),
				"linked_var": String(rent.get("linked_var", "")),
				"target_radius": float(rent.get("target_radius", 0.95)),
				"required_weapon": String(rent.get("required_weapon", "")),
				"require_bounced": bool(rent.get("require_bounced", false)),
				"reset_ticks": int(rent.get("reset_ticks", 0)),
				"pos": rent.get("pos", Vector2.ZERO),
				"yaw_deg": fposmod(float(rent.get("yaw_deg", 0.0)), 360.0),
				"size": Vector2(1.4, 1.4),
				"height": 1.7,
				"shape": &"circle",
				"radius": 0.70,
				"can_delete": true,
				"can_duplicate": true,
				"can_resize": false,
				"has_id": true,
				"has_yaw": true,
				"is_rpg_entity": true,
			}
	var arr: Array[Dictionary] = _get_array_by_name(map_def, aname)
	if idx < 0 or idx >= arr.size():
		return {}
	var d: Dictionary = arr[idx]
	var is_circle_only: bool = (aname == &"grip_zones" or aname == &"ambient_triggers" or aname == &"decor_props")
	var rad_val: float = float(d.get("radius", 1.7))
	var sz_val: Vector2 = Vector2(rad_val * 2.0, rad_val * 2.0) if is_circle_only else d.get("size", Vector2(2.0, 2.0))
	var shape_val: StringName = &"circle" if is_circle_only else StringName(String(d.get("shape", "box")))
	var yaw_val: float = float(d.get("yaw_deg", rad_to_deg(float(d.get("angle", 0.0))) if aname == &"sight_occluders" else 0.0))
	var sc_val: float = float(d.get("scale", 1.0))
	var scy_val: float = float(d.get("scale_y", sc_val))
	var out: Dictionary = {
		"array": aname,
		"index": idx,
		"id": StringName(String(d.get("id", ""))),
		"pos": d.get("center", Vector2.ZERO),
		"size": sz_val,
		"yaw_deg": fposmod(yaw_val, 360.0),
		"scale": sc_val,
		"scale_y": scy_val,
		"seed": int(d.get("seed", 0)),
		"height": float(d.get("height", d.get("high_height", 1.4 if aname == &"decor_props" else (0.6 if is_circle_only else 2.0)))),
		"low_height": float(d.get("low_height", 0.0)),
		"high_height": float(d.get("high_height", 2.0)),
		"radius": rad_val,
		"shape": shape_val,
		"kind": StringName(String(d.get("kind", ""))),
		"reflective": bool(d.get("reflective", false)),
		"active": bool(d.get("active", true)),
		"dir": d.get("dir", Vector2(0.0, -1.0)),
		"can_delete": true,
		"can_duplicate": true,
		"can_resize": (not is_circle_only),
		"has_id": true,
		"has_kind": (not get_kind_options_for_array(aname).is_empty()),
		"has_shape": (aname == &"trigger_zones" or aname == &"sight_occluders"),
		"has_yaw": (aname in [&"obstacles", &"breakable_walls", &"elevated_zones", &"ramps", &"water_zones", &"sight_occluders", &"trigger_zones", &"decor_props"]),
		"has_scale": (aname == &"sight_occluders" or aname == &"decor_props"),
		"has_seed": (aname == &"sight_occluders" or aname == &"decor_props" or aname == &"obstacles"),
		"can_snap_ground": (aname == &"obstacles" or aname == &"breakable_walls" or aname == &"decor_props"),
		"has_height": (aname == &"obstacles" or aname == &"elevated_zones"),
		"has_ramp_heights": (aname == &"ramps"),
		"has_reflective": (aname == &"obstacles" or aname == &"elevated_zones"),
		"has_active": (aname == &"obstacles"),
		"has_radius": (aname == &"trigger_zones" or aname == &"sight_occluders" or aname == &"grip_zones" or aname == &"ambient_triggers"),
		"is_rpg_region": (aname == &"rpg_regions"),
		"region_name": String(d.get("name", "")),
		"region_subtitle": String(d.get("subtitle", "")),
	}
	return out

static func move_object_ref(map_def: MapDefinition, obj_ref: Dictionary, new_pos: Vector2) -> bool:
	if map_def == null or obj_ref.is_empty():
		return false
	var aname: StringName = obj_ref.get("array", &"")
	var idx: int = int(obj_ref.get("index", -1))
	var hs: Vector2 = map_def.get_effective_half_size()
	var clamped := Vector2(clampf(new_pos.x, -hs.x + 0.5, hs.x - 0.5), clampf(new_pos.y, -hs.y + 0.5, hs.y - 0.5))
	var base_y: float = map_def.terrain.sample_height(clamped) if (map_def.terrain != null and map_def.terrain.is_valid()) else 0.0
	match aname:
		&"spawn_a":
			map_def.spawn_a = clamped
			return true
		&"spawn_b":
			map_def.spawn_b = clamped
			return true
		&"altar_center":
			map_def.altar_center = clamped
			return true
		&"item_spawn_points":
			if idx >= 0 and idx < map_def.item_spawn_points.size():
				map_def.item_spawn_points[idx]["pos"] = clamped
				return true
			return false
		&"ffa_spawn_points":
			if idx >= 0 and idx < map_def.ffa_spawn_points.size():
				map_def.ffa_spawn_points[idx] = clamped
				return true
			return false
		&"patrol_points":
			if idx >= 0 and idx < map_def.patrol_points.size():
				map_def.patrol_points[idx] = clamped
				return true
			return false
	var arr: Array[Dictionary] = _get_array_by_name(map_def, aname)
	if idx < 0 or idx >= arr.size():
		return false
	if aname == &"rpg_entities":
		arr[idx]["pos"] = clamped
		return true
	arr[idx]["center"] = clamped
	if aname == &"obstacles" or aname == &"breakable_walls" or aname == &"decor_props":
		arr[idx]["base_y"] = base_y
	if aname == &"decor_props":
		var lcid: StringName = StringName(String(arr[idx].get("linked_collider_id", "")))
		if lcid != &"":
			for obs: Dictionary in map_def.obstacles:
				if StringName(String(obs.get("id", ""))) == lcid:
					obs["center"] = clamped
					obs["base_y"] = base_y
					break
	return true

static func rotate_object_ref(map_def: MapDefinition, obj_ref: Dictionary, step_deg: float = 90.0) -> bool:
	if map_def == null or obj_ref.is_empty():
		return false
	var aname: StringName = obj_ref.get("array", &"")
	var idx: int = int(obj_ref.get("index", -1))
	var arr: Array[Dictionary] = _get_array_by_name(map_def, aname)
	if idx < 0 or idx >= arr.size():
		return false
	var d: Dictionary = arr[idx]
	var cur_yaw: float = float(d.get("yaw_deg", rad_to_deg(float(d.get("angle", 0.0))) if aname == &"sight_occluders" else 0.0))
	var new_yaw: float = fposmod(cur_yaw + step_deg, 360.0)
	d["yaw_deg"] = new_yaw
	if aname == &"ramps":
		d["dir"] = Vector2(0.0, -1.0).rotated(deg_to_rad(new_yaw))
	if aname == &"sight_occluders":
		d["angle"] = deg_to_rad(new_yaw)
	if aname == &"decor_props":
		var lcid: StringName = StringName(String(d.get("linked_collider_id", "")))
		if lcid != &"":
			for obs: Dictionary in map_def.obstacles:
				if StringName(String(obs.get("id", ""))) == lcid:
					obs["yaw_deg"] = new_yaw
					break
	return true

## Pairs or updates a matching invisible_collider obstacle for solid architectural decor_props.
static func ensure_building_collider(map_def: MapDefinition, decor_idx: int) -> StringName:
	if map_def == null or decor_idx < 0 or decor_idx >= map_def.decor_props.size():
		return &""
	var dp: Dictionary = map_def.decor_props[decor_idx]
	var kind: StringName = StringName(String(dp.get("kind", "")))
	var col_sizes: Dictionary = {
		&"machiya_house": Vector2(4.6, 5.2),
		&"tea_house": Vector2(3.8, 3.8),
		&"shrine_hall": Vector2(4.2, 3.6),
		&"watchtower": Vector2(3.2, 3.2),
		&"dobei_wall": Vector2(4.8, 0.75),
		&"dobei_corner": Vector2(2.6, 2.6),
		&"bamboo_fence": Vector2(3.8, 0.45),
	}
	if not col_sizes.has(kind):
		return &""
	var sc: float = maxf(0.25, float(dp.get("scale", 1.0)))
	var csz: Vector2 = (col_sizes[kind] as Vector2) * sc
	var cpos: Vector2 = dp.get("center", Vector2.ZERO) as Vector2
	var cyaw: float = float(dp.get("yaw_deg", 0.0))
	var by: float = float(dp.get("base_y", 0.0))
	var lcid: StringName = StringName(String(dp.get("linked_collider_id", "")))
	if lcid != &"":
		for obs: Dictionary in map_def.obstacles:
			if StringName(String(obs.get("id", ""))) == lcid:
				obs["center"] = cpos
				obs["size"] = csz
				obs["yaw_deg"] = cyaw
				obs["base_y"] = by
				return lcid
	var new_cid: StringName = _unique_id(map_def.obstacles, "bcol")
	map_def.obstacles.append({
		"id": new_cid, "center": cpos, "size": csz, "height": 2.6,
		"reflective": false, "kind": &"invisible_collider", "yaw_deg": cyaw, "base_y": by,
	})
	dp["linked_collider_id"] = new_cid
	return new_cid

static func duplicate_object_ref(map_def: MapDefinition, obj_ref: Dictionary, offset: Vector2 = Vector2(1.5, 1.5)) -> Dictionary:
	if map_def == null or obj_ref.is_empty():
		return {}
	var aname: StringName = obj_ref.get("array", &"")
	var idx: int = int(obj_ref.get("index", -1))
	var hs: Vector2 = map_def.get_effective_half_size()
	if aname == &"item_spawn_points":
		if idx < 0 or idx >= map_def.item_spawn_points.size():
			return {}
		var src_i: Dictionary = map_def.item_spawn_points[idx].duplicate(true)
		var np: Vector2 = src_i.get("pos", Vector2.ZERO) + offset
		src_i["pos"] = Vector2(clampf(np.x, -hs.x + 0.5, hs.x - 0.5), clampf(np.y, -hs.y + 0.5, hs.y - 0.5))
		var nidx: int = map_def.item_spawn_points.size()
		src_i["label"] = "降符点 %d" % (nidx + 1)
		map_def.item_spawn_points.append(src_i)
		return {"array": aname, "index": nidx, "id": StringName("item_%d" % (nidx + 1))}
	if aname == &"ffa_spawn_points":
		if idx < 0 or idx >= map_def.ffa_spawn_points.size():
			return {}
		var np_f: Vector2 = map_def.ffa_spawn_points[idx] + offset
		np_f = Vector2(clampf(np_f.x, -hs.x + 0.5, hs.x - 0.5), clampf(np_f.y, -hs.y + 0.5, hs.y - 0.5))
		map_def.ffa_spawn_points.append(np_f)
		var nf: int = map_def.ffa_spawn_points.size() - 1
		return {"array": aname, "index": nf, "id": StringName("ffa_%d" % (nf + 1))}
	if aname == &"patrol_points":
		if idx < 0 or idx >= map_def.patrol_points.size():
			return {}
		var np_p: Vector2 = map_def.patrol_points[idx] + offset
		np_p = Vector2(clampf(np_p.x, -hs.x + 0.5, hs.x - 0.5), clampf(np_p.y, -hs.y + 0.5, hs.y - 0.5))
		map_def.patrol_points.append(np_p)
		var np_i: int = map_def.patrol_points.size() - 1
		return {"array": aname, "index": np_i, "id": StringName("patrol_%d" % (np_i + 1))}
	var arr: Array[Dictionary] = _get_array_by_name(map_def, aname)
	if idx < 0 or idx >= arr.size():
		return {}
	var dup: Dictionary = arr[idx].duplicate(true)
	var base_prefix: String = String(dup.get("id", String(aname))).split("_")[0]
	var new_id: StringName = _unique_id(arr, base_prefix)
	dup["id"] = new_id
	if dup.has("center"):
		var nc: Vector2 = dup["center"] + offset
		dup["center"] = Vector2(clampf(nc.x, -hs.x + 0.5, hs.x - 0.5), clampf(nc.y, -hs.y + 0.5, hs.y - 0.5))
		if aname == &"obstacles" or aname == &"breakable_walls":
			dup["base_y"] = map_def.terrain.sample_height(dup["center"]) if (map_def.terrain != null and map_def.terrain.is_valid()) else 0.0
	elif dup.has("pos"):
		var np: Vector2 = (dup["pos"] as Vector2) + offset
		dup["pos"] = Vector2(clampf(np.x, -hs.x + 0.5, hs.x - 0.5), clampf(np.y, -hs.y + 0.5, hs.y - 0.5))
	arr.append(dup)
	return {"array": aname, "index": arr.size() - 1, "id": new_id}

static func update_object_fields(map_def: MapDefinition, obj_ref: Dictionary, patch: Dictionary) -> bool:
	if map_def == null or obj_ref.is_empty():
		return false
	var aname: StringName = obj_ref.get("array", &"")
	var idx: int = int(obj_ref.get("index", -1))
	if patch.has("pos"):
		move_object_ref(map_def, obj_ref, patch["pos"])
	if aname == &"altar_center" and patch.has("radius"):
		map_def.altar_radius = clampf(float(patch["radius"]), 0.6, 12.0)
		return true
	if aname == &"spawn_a" or aname == &"spawn_b" or aname == &"altar_center" or aname == &"item_spawn_points" or aname == &"ffa_spawn_points" or aname == &"patrol_points":
		return true
	var arr: Array[Dictionary] = _get_array_by_name(map_def, aname)
	if idx < 0 or idx >= arr.size():
		return false
	var d: Dictionary = arr[idx]
	if patch.has("id"):
		var clean_id: String = String(patch["id"]).strip_edges().to_lower().replace(" ", "_")
		if not clean_id.is_empty():
			var old_id: StringName = StringName(String(d.get("id", "")))
			var new_id: StringName = StringName(clean_id)
			d["id"] = new_id
			obj_ref["id"] = new_id
			if old_id != &"" and old_id != new_id:
				var synced_cnt: int = sync_trigger_references_on_rename(map_def, aname, old_id, new_id)
				obj_ref["_last_synced_triggers"] = synced_cnt
	if patch.has("kind"):
		var new_kind: StringName = StringName(String(patch["kind"]))
		if new_kind != &"":
			d["kind"] = new_kind
			if aname == &"sight_occluders":
				var is_curtain: bool = (new_kind in [&"curtain", &"shide_rope", &"maple_tree", &"bamboo_grove", &"weeping_willow"])
				d["mode"] = &"curtain" if is_curtain else &"brush"
	if patch.has("shape") and (aname == &"trigger_zones" or aname == &"sight_occluders"):
		var new_shape: StringName = &"circle" if StringName(String(patch["shape"])) == &"circle" else &"box"
		d["shape"] = new_shape
		if new_shape == &"circle":
			var r_cur: float = maxf(0.4, float(d.get("radius", maxf((d.get("size", Vector2(3.0, 3.0)) as Vector2).x, (d.get("size", Vector2(3.0, 3.0)) as Vector2).y) * 0.5)))
			d["radius"] = r_cur
			d["size"] = Vector2(r_cur * 2.0, r_cur * 2.0)
	if bool(patch.get("snap_to_ground", false)) and (aname == &"obstacles" or aname == &"breakable_walls" or aname == &"decor_props"):
		var c_pos: Vector2 = d.get("center", Vector2.ZERO)
		d["base_y"] = map_def.terrain.sample_height(c_pos) if (map_def.terrain != null and map_def.terrain.is_valid()) else 0.0
	if patch.has("yaw_deg"):
		var nyaw: float = fposmod(float(patch["yaw_deg"]), 360.0)
		d["yaw_deg"] = nyaw
		if aname == &"ramps":
			d["dir"] = Vector2(0.0, -1.0).rotated(deg_to_rad(nyaw))
		elif aname == &"sight_occluders":
			d["angle"] = deg_to_rad(nyaw)
	if aname == &"rpg_entities":
		if patch.has("display_name"):
			d["display_name"] = String(patch["display_name"]).strip_edges()
		if patch.has("skin_id"):
			d["skin_id"] = StringName(String(patch["skin_id"]).strip_edges())
		if patch.has("dialogue_id"):
			d["dialogue_id"] = StringName(String(patch["dialogue_id"]).strip_edges())
		if patch.has("active_dialogue_id"):
			d["active_dialogue_id"] = StringName(String(patch["active_dialogue_id"]).strip_edges())
		if patch.has("completed_dialogue_id"):
			d["completed_dialogue_id"] = StringName(String(patch["completed_dialogue_id"]).strip_edges())
		if patch.has("quest_id"):
			d["quest_id"] = StringName(String(patch["quest_id"]).strip_edges())
		if patch.has("item_id"):
			d["item_id"] = StringName(String(patch["item_id"]).strip_edges())
		if patch.has("item_count"):
			d["item_count"] = maxi(1, int(patch["item_count"]))
		if patch.has("visual_kind"):
			d["visual_kind"] = StringName(String(patch["visual_kind"]).strip_edges())
		if patch.has("gather_ticks"):
			d["gather_ticks"] = maxi(0, int(patch["gather_ticks"]))
		if patch.has("respawn_ticks"):
			d["respawn_ticks"] = maxi(0, int(patch["respawn_ticks"]))
		if patch.has("require_quest_id"):
			d["require_quest_id"] = StringName(String(patch["require_quest_id"]).strip_edges())
		if patch.has("unlock_weapon_id"):
			d["unlock_weapon_id"] = StringName(String(patch["unlock_weapon_id"]).strip_edges())
		if patch.has("unlock_gear_id"):
			d["unlock_gear_id"] = StringName(String(patch["unlock_gear_id"]).strip_edges())
		if patch.has("interact_label"):
			d["interact_label"] = String(patch["interact_label"]).strip_edges()
		if patch.has("inspect_text"):
			d["inspect_text"] = String(patch["inspect_text"]).strip_edges()
		if patch.has("required_item_id"):
			d["required_item_id"] = StringName(String(patch["required_item_id"]).strip_edges())
		if patch.has("required_item_count"):
			d["required_item_count"] = maxi(1, int(patch["required_item_count"]))
		if patch.has("consume_required_item"):
			d["consume_required_item"] = bool(patch["consume_required_item"])
		if patch.has("reward_item_id"):
			d["reward_item_id"] = StringName(String(patch["reward_item_id"]).strip_edges())
		if patch.has("reward_item_count"):
			d["reward_item_count"] = maxi(1, int(patch["reward_item_count"]))
		if patch.has("repeatable"):
			d["repeatable"] = bool(patch["repeatable"])
		if patch.has("enemy_tag"):
			d["enemy_tag"] = StringName(String(patch["enemy_tag"]).strip_edges())
		if patch.has("weapon_id"):
			d["weapon_id"] = StringName(String(patch["weapon_id"]).strip_edges())
		if patch.has("ai_tier"):
			d["ai_tier"] = StringName(String(patch["ai_tier"]).strip_edges())
		if patch.has("is_dummy"):
			d["is_dummy"] = bool(patch["is_dummy"])
		if patch.has("move_mode"):
			d["move_mode"] = StringName(String(patch["move_mode"]).strip_edges())
		if patch.has("patrol_waypoints") and patch["patrol_waypoints"] is Array:
			d["patrol_waypoints"] = (patch["patrol_waypoints"] as Array).duplicate()
		if patch.has("patrol_wait_sec"):
			d["patrol_wait_sec"] = clampf(float(patch["patrol_wait_sec"]), 0.0, 30.0)
		if patch.has("schedule_enabled"):
			d["schedule_enabled"] = bool(patch["schedule_enabled"])
		if patch.has("schedule_start_hour"):
			d["schedule_start_hour"] = clampf(float(patch["schedule_start_hour"]), 0.0, 24.0)
		if patch.has("schedule_end_hour"):
			d["schedule_end_hour"] = clampf(float(patch["schedule_end_hour"]), 0.0, 24.0)
		if patch.has("drop_item_id"):
			d["drop_item_id"] = StringName(String(patch["drop_item_id"]).strip_edges())
		if patch.has("drop_item_count"):
			d["drop_item_count"] = maxi(1, int(patch["drop_item_count"]))
		if patch.has("aggro_radius"):
			d["aggro_radius"] = clampf(float(patch["aggro_radius"]), 0.0, 48.0)
		if patch.has("refill_substitutes"):
			d["refill_substitutes"] = maxi(0, int(patch["refill_substitutes"]))
		if patch.has("linked_obstacle_id"):
			d["linked_obstacle_id"] = StringName(String(patch["linked_obstacle_id"]).strip_edges())
		if patch.has("linked_var"):
			d["linked_var"] = String(patch["linked_var"]).strip_edges()
		if patch.has("target_radius"):
			d["target_radius"] = clampf(float(patch["target_radius"]), 0.3, 4.0)
		if patch.has("required_weapon"):
			d["required_weapon"] = StringName(String(patch["required_weapon"]).strip_edges())
		if patch.has("require_bounced"):
			d["require_bounced"] = bool(patch["require_bounced"])
		if patch.has("reset_ticks"):
			d["reset_ticks"] = maxi(0, int(patch["reset_ticks"]))
	if aname == &"rpg_regions":
		if patch.has("region_name"):
			d["name"] = String(patch["region_name"]).strip_edges()
		if patch.has("region_subtitle"):
			d["subtitle"] = String(patch["region_subtitle"]).strip_edges()
	if patch.has("scale") and (aname == &"sight_occluders" or aname == &"decor_props"):
		var nsc: float = clampf(float(patch["scale"]), 0.25, 4.0)
		var old_sc: float = maxf(0.1, float(d.get("scale", 1.0)))
		d["scale"] = nsc
		if d.has("radius"):
			d["radius"] = clampf(float(d["radius"]) * (nsc / old_sc), 0.3, 20.0)
			if aname == &"decor_props" or StringName(String(d.get("shape", "circle"))) == &"circle":
				d["size"] = Vector2(float(d["radius"]) * 2.0, float(d["radius"]) * 2.0)
	if patch.has("scale_y") and (aname == &"sight_occluders" or aname == &"decor_props"):
		d["scale_y"] = clampf(float(patch["scale_y"]), 0.25, 4.0)
	if patch.has("seed") and (aname == &"sight_occluders" or aname == &"decor_props" or aname == &"obstacles"):
		d["seed"] = int(patch["seed"])
	if patch.has("size"):
		var sz: Vector2 = patch["size"]
		var max_sz: float = 1024.0 if aname == &"rpg_regions" else 40.0
		var min_sz: float = 1.0 if aname == &"rpg_regions" else 0.3
		d["size"] = Vector2(clampf(sz.x, min_sz, max_sz), clampf(sz.y, min_sz, max_sz))
	if patch.has("height") and (aname == &"obstacles" or aname == &"elevated_zones"):
		d["height"] = clampf(float(patch["height"]), 0.1, 10.0)
	if patch.has("low_height") and aname == &"ramps":
		d["low_height"] = clampf(float(patch["low_height"]), -4.0, 8.0)
	if patch.has("high_height") and aname == &"ramps":
		d["high_height"] = clampf(float(patch["high_height"]), -4.0, 8.0)
	if patch.has("radius") and (aname == &"trigger_zones" or aname == &"sight_occluders" or aname == &"grip_zones" or aname == &"ambient_triggers"):
		var r: float = clampf(float(patch["radius"]), 0.4, 20.0)
		d["radius"] = r
		if aname == &"grip_zones" or aname == &"ambient_triggers" or StringName(String(d.get("shape", "box"))) == &"circle":
			d["size"] = Vector2(r * 2.0, r * 2.0)
	if patch.has("reflective") and (aname == &"obstacles" or aname == &"elevated_zones"):
		d["reflective"] = bool(patch["reflective"])
	if patch.has("active") and aname == &"obstacles":
		d["active"] = bool(patch["active"])
	return true

## Returns selectable visual/functional 'kind' options for in-place switching in the Inspector.
static func get_kind_options_for_array(aname: StringName) -> Array[Dictionary]:
	match aname:
		&"obstacles":
			return [
				{"kind": &"pillar", "label": "石柱"},
				{"kind": &"wall", "label": "月石墙"},
				{"kind": &"ice_pillar", "label": "寒潭冰晶柱"},
				{"kind": &"snow_rock", "label": "雪岩巨石"},
				{"kind": &"canyon_rock", "label": "赤岩峭石"},
				{"kind": &"lacquer_post", "label": "朱漆廊柱"},
				{"kind": &"copper_mirror", "label": "青铜镜屏"},
				{"kind": &"bridge_gate", "label": "朱红桥门"},
				{"kind": &"invisible_collider", "label": "隐形碰撞盒"},
			]
		&"elevated_zones":
			return [
				{"kind": &"stone_terrace", "label": "天守石台"},
				{"kind": &"wood_bridge", "label": "跨水木栈桥"},
			]
		&"sight_occluders":
			return [
				{"kind": &"tall_grass", "label": "潜影高草丛"},
				{"kind": &"maple_tree", "label": "红枫树冠"},
				{"kind": &"curtain", "label": "玄墨暖帘"},
				{"kind": &"bamboo_grove", "label": "幽影竹林"},
				{"kind": &"weeping_willow", "label": "垂柳树冠"},
				{"kind": &"shide_rope", "label": "注连绳纸垂帘"},
				{"kind": &"flower_patch", "label": "彼岸花丛"},
				{"kind": &"reed_patch", "label": "芦苇荡"},
				{"kind": &"sakura_bush", "label": "樱花灌木"},
			]
		&"ambient_triggers":
			return [
				{"kind": &"wind_chime", "label": "风铃"},
				{"kind": &"shallow_puddle", "label": "浅水洼"},
				{"kind": &"dry_leaves", "label": "枯叶堆"},
				{"kind": &"firefly_swarm", "label": "萤火虫群"},
			]
		&"decor_props":
			return [
				{"kind": &"snow_pine", "label": "覆雪寒松"},
				{"kind": &"ancient_pine", "label": "苍劲古松"},
				{"kind": &"golden_ginkgo", "label": "金秋银杏"},
				{"kind": &"sakura_tree", "label": "落樱大树"},
				{"kind": &"dead_gnarled_tree", "label": "枯藤古木"},
				{"kind": &"bamboo_cluster_tall", "label": "翠竹高林"},
				{"kind": &"tea_bush", "label": "修剪茶灌木"},
				{"kind": &"fern_cluster", "label": "幽谷蕨丛"},
				{"kind": &"moss_tuft", "label": "青苔草甸"},
				{"kind": &"lotus_cluster", "label": "水面荷叶莲花"},
				{"kind": &"withered_reeds", "label": "残秋枯茅"},
				{"kind": &"garden_rock", "label": "枯山水庭石"},
				{"kind": &"moss_boulder", "label": "青苔巨岩"},
				{"kind": &"obsidian_spire", "label": "黑曜棱石"},
				{"kind": &"layered_crag", "label": "层叠岩壁"},
				{"kind": &"twin_peaks_rock", "label": "双峰假山"},
				{"kind": &"standing_stone", "label": "枯山水立石"},
				{"kind": &"flat_boulder", "label": "枯山水卧石"},
				{"kind": &"rock_cluster", "label": "乱石堆"},
				{"kind": &"gravel_pile", "label": "碎石砾群"},
				{"kind": &"stepping_stones", "label": "汀步踏脚石"},
				{"kind": &"stone_stele", "label": "风化石碑"},
				{"kind": &"stone_lantern", "label": "六角石灯笼"},
				{"kind": &"iron_brazier", "label": "铁制篝火盆"},
				{"kind": &"andon_lamp", "label": "和风木行灯"},
				{"kind": &"torii_grand", "label": "朱红大鸟居"},
				{"kind": &"torii_small", "label": "庭院小鸟居"},
				{"kind": &"pavilion_hex", "label": "和风凉亭/水榭"},
				{"kind": &"machiya_house", "label": "和风町屋"},
				{"kind": &"tea_house", "label": "幽雅茶室"},
				{"kind": &"watchtower", "label": "天守望楼/哨塔"},
				{"kind": &"shrine_hall", "label": "神社小祠堂"},
				{"kind": &"dobei_wall", "label": "土塀瓦顶围墙"},
				{"kind": &"dobei_corner", "label": "土塀转角墙"},
				{"kind": &"bamboo_fence", "label": "和风竹篱笆"},
				{"kind": &"chozuya", "label": "手水舍"},
				{"kind": &"ema_rack", "label": "神社绘马架"},
				{"kind": &"jizo_shrine", "label": "地藏石龛"},
				{"kind": &"war_banner", "label": "战国旗幡"},
				{"kind": &"crate_barrel_stack", "label": "酒桶货箱堆"},
				{"kind": &"wooden_boat", "label": "夜港小渔船"},
			]
	return []

## Syncs L1 map_triggers and RPG references whenever an obstacle, trigger_zone, rpg_entity or rpg_region ID is renamed.
static func sync_trigger_references_on_rename(map_def: MapDefinition, aname: StringName, old_id: StringName, new_id: StringName) -> int:
	if map_def == null or old_id == &"" or new_id == &"" or old_id == new_id:
		return 0
	var updated: int = 0
	for tr: Dictionary in map_def.map_triggers:
		var touched: bool = false
		var ev: Variant = tr.get("event", null)
		if ev is Dictionary:
			var ev_d: Dictionary = ev as Dictionary
			if aname == &"trigger_zones" and StringName(String(ev_d.get("zone_id", ""))) == old_id:
				ev_d["zone_id"] = new_id
				touched = true
			if (aname == &"obstacles" or aname == &"breakable_walls") and StringName(String(ev_d.get("obstacle_id", ""))) == old_id:
				ev_d["obstacle_id"] = new_id
				touched = true
			if aname == &"rpg_entities" and StringName(String(ev_d.get("target_id", ""))) == old_id:
				ev_d["target_id"] = new_id
				touched = true
		var acts: Variant = tr.get("actions", null)
		if acts is Array:
			for a_v: Variant in acts:
				if not (a_v is Dictionary):
					continue
				var act_d: Dictionary = a_v as Dictionary
				if (aname == &"obstacles" or aname == &"breakable_walls") and StringName(String(act_d.get("obstacle_id", ""))) == old_id:
					act_d["obstacle_id"] = new_id
					touched = true
				if aname == &"trigger_zones" and StringName(String(act_d.get("zone_id", ""))) == old_id:
					act_d["zone_id"] = new_id
					touched = true
		if touched:
			updated += 1

	# Sync RPG entity linked_obstacle_id
	if aname == &"obstacles" or aname == &"breakable_walls":
		for rent: Dictionary in map_def.rpg_entities:
			if StringName(String(rent.get("linked_obstacle_id", ""))) == old_id:
				rent["linked_obstacle_id"] = new_id
				updated += 1

	# Sync RPG quest turn_in_npc and objective target references
	if aname == &"rpg_entities" or aname == &"rpg_regions":
		for q: Dictionary in map_def.rpg_quests:
			if aname == &"rpg_entities" and StringName(String(q.get("turn_in_npc", ""))) == old_id:
				q["turn_in_npc"] = new_id
				updated += 1
			for ov: Variant in q.get("objectives", []):
				if not (ov is Dictionary):
					continue
				var o: Dictionary = ov as Dictionary
				var otype: StringName = StringName(String(o.get("type", "")))
				if StringName(String(o.get("target", ""))) == old_id:
					if (aname == &"rpg_entities" and otype in [&"interact", &"talk", &"trigger_target"]) or (aname == &"rpg_regions" and otype == &"reach_zone"):
						o["target"] = new_id
						updated += 1
	return updated

## Resolves the closest matching catalog prefab_id & rot_quarter for an existing scene object (Eyedropper tool).
static func resolve_prefab_for_object(map_def: MapDefinition, obj_ref: Dictionary) -> Dictionary:
	if map_def == null or obj_ref.is_empty():
		return {}
	var aname: StringName = obj_ref.get("array", &"")
	match aname:
		&"spawn_a": return {"prefab_id": &"spawn_a", "rot_quarter": 0}
		&"spawn_b": return {"prefab_id": &"spawn_b", "rot_quarter": 0}
		&"altar_center": return {"prefab_id": &"altar_anchor", "rot_quarter": 0}
		&"item_spawn_points": return {"prefab_id": &"item_anchor", "rot_quarter": 0}
		&"ffa_spawn_points": return {"prefab_id": &"ffa_spawn", "rot_quarter": 0}
		&"patrol_points": return {"prefab_id": &"patrol_anchor", "rot_quarter": 0}
	var info: Dictionary = get_object_info(map_def, obj_ref)
	if info.is_empty():
		return {}
	var obj_kind: StringName = StringName(String(info.get("kind", "")))
	var obj_shape: StringName = StringName(String(info.get("shape", "box")))
	var obj_etype: StringName = StringName(String(info.get("entity_type", "")))
	var obj_id_s: String = String(info.get("id", ""))
	var chosen_id: StringName = &""
	for p: Dictionary in get_prefabs():
		if p.get("target_array", &"") != aname:
			continue
		if aname == &"rpg_entities":
			if StringName(String(p.get("entity_type", ""))) == obj_etype:
				chosen_id = p["id"]
				break
			continue
		if aname == &"obstacles" and obj_id_s.begins_with("gate_") and p["id"] == &"gate_mechanism":
			chosen_id = &"gate_mechanism"
			break
		if aname == &"trigger_zones":
			if StringName(String(p.get("shape", "box"))) == obj_shape:
				chosen_id = p["id"]
				break
		elif obj_kind != &"" and StringName(String(p.get("kind", ""))) == obj_kind:
			if obj_kind == &"invisible_collider":
				if bool(p.get("reflective", false)) == bool(info.get("reflective", false)):
					chosen_id = p["id"]
					break
			else:
				chosen_id = p["id"]
				break
		if chosen_id == &"":
			chosen_id = p["id"]
	if chosen_id == &"":
		return {}
	var yaw_d: float = float(info.get("yaw_deg", 0.0))
	var rot_q: int = posmod(int(roundf(yaw_d / 90.0)), 4)
	if aname == &"ramps" and absf(yaw_d) < 0.01:
		var d2: Vector2 = info.get("dir", Vector2(0.0, -1.0))
		yaw_d = fposmod(rad_to_deg(atan2(d2.x, -d2.y)), 360.0)
		rot_q = posmod(int(roundf(yaw_d / 90.0)), 4)
	return {"prefab_id": chosen_id, "rot_quarter": rot_q, "yaw_deg": yaw_d, "scale": float(info.get("scale", 1.0)), "scale_y": float(info.get("scale_y", 1.0))}

static func _classify_decor_group(kind: StringName) -> String:
	if kind in [&"torii_grand", &"torii_small", &"pavilion_hex", &"machiya_house", &"tea_house", &"watchtower", &"shrine_hall", &"dobei_wall", &"dobei_corner", &"bamboo_fence"]:
		return "architecture"
	if kind in [&"snow_pine", &"ancient_pine", &"golden_ginkgo", &"sakura_tree", &"dead_gnarled_tree", &"bamboo_cluster_tall", &"tea_bush", &"fern_cluster", &"moss_tuft", &"lotus_cluster", &"withered_reeds"]:
		return "vegetation"
	if kind in [&"garden_rock", &"moss_boulder", &"obsidian_spire", &"layered_crag", &"twin_peaks_rock", &"standing_stone", &"flat_boulder", &"rock_cluster", &"gravel_pile", &"stepping_stones", &"stone_stele"]:
		return "rock"
	return "decor"

## Lists all selectable scene objects with category counts & tree groups for the Map Editor Outliner.
static func list_scene_objects(map_def: MapDefinition) -> Dictionary:
	var items: Array[Dictionary] = []
	var counts: Dictionary = {
		"obstacle": 0, "structure": 0, "stealth": 0, "architecture": 0, "vegetation": 0, "rock": 0, "decor": 0, "ambient": 0, "rpg": 0, "logic": 0, "anchor": 0
	}
	if map_def == null:
		return {"items": items, "counts": counts, "summary": "空场景"}
	# Core anchors
	items.append({"label": "[锚点] 出生点 A  (%.1f, %.1f)" % [map_def.spawn_a.x, map_def.spawn_a.y], "short_name": "出生点 A", "group": "anchor", "pos": map_def.spawn_a, "ref": {"array": &"spawn_a", "index": 0, "id": &"spawn_a"}})
	items.append({"label": "[锚点] 出生点 B  (%.1f, %.1f)" % [map_def.spawn_b.x, map_def.spawn_b.y], "short_name": "出生点 B", "group": "anchor", "pos": map_def.spawn_b, "ref": {"array": &"spawn_b", "index": 0, "id": &"spawn_b"}})
	items.append({"label": "[锚点] 中央祭坛  (%.1f, %.1f)" % [map_def.altar_center.x, map_def.altar_center.y], "short_name": "中央祭坛", "group": "anchor", "pos": map_def.altar_center, "ref": {"array": &"altar_center", "index": 0, "id": &"altar_center"}})
	counts["anchor"] = 3 + map_def.item_spawn_points.size() + map_def.ffa_spawn_points.size() + map_def.patrol_points.size()
	for i in range(map_def.item_spawn_points.size()):
		var ip: Vector2 = map_def.item_spawn_points[i].get("pos", Vector2.ZERO)
		items.append({"label": "[锚点] 降符点 %d  (%.1f, %.1f)" % [i + 1, ip.x, ip.y], "short_name": "降符点 %d" % (i + 1), "group": "anchor", "pos": ip, "ref": {"array": &"item_spawn_points", "index": i, "id": StringName("item_%d" % (i + 1))}})
	for i in range(map_def.ffa_spawn_points.size()):
		var fp: Vector2 = map_def.ffa_spawn_points[i]
		items.append({"label": "[锚点] 混战点 %d  (%.1f, %.1f)" % [i + 1, fp.x, fp.y], "short_name": "混战点 %d" % (i + 1), "group": "anchor", "pos": fp, "ref": {"array": &"ffa_spawn_points", "index": i, "id": StringName("ffa_%d" % (i + 1))}})
	for i in range(map_def.patrol_points.size()):
		var pp: Vector2 = map_def.patrol_points[i]
		items.append({"label": "[锚点] 巡逻点 %d  (%.1f, %.1f)" % [i + 1, pp.x, pp.y], "short_name": "巡逻点 %d" % (i + 1), "group": "anchor", "pos": pp, "ref": {"array": &"patrol_points", "index": i, "id": StringName("patrol_%d" % (i + 1))}})

	var specs: Array[Array] = [
		[&"obstacles", map_def.obstacles, "obstacle", "障碍"],
		[&"breakable_walls", map_def.breakable_walls, "obstacle", "障子"],
		[&"elevated_zones", map_def.elevated_zones, "structure", "高台"],
		[&"ramps", map_def.ramps, "structure", "斜坡"],
		[&"water_zones", map_def.water_zones, "structure", "深水"],
		[&"grip_zones", map_def.grip_zones, "structure", "防滑"],
		[&"sight_occluders", map_def.sight_occluders, "stealth", "潜行"],
		[&"ambient_triggers", map_def.ambient_triggers, "ambient", "氛围"],
		[&"decor_props", map_def.decor_props, "decor", "造景"],
		[&"trigger_zones", map_def.trigger_zones, "logic", "触发"],
		[&"rpg_entities", map_def.rpg_entities, "rpg", "RPG"],
		[&"rpg_regions", map_def.rpg_regions, "rpg", "区域"],
	]
	for sp: Array in specs:
		var aname: StringName = sp[0]
		var arr: Array[Dictionary] = sp[1]
		var cat_k: String = sp[2]
		var tag: String = sp[3]
		for i in range(arr.size()):
			var d: Dictionary = arr[i]
			var oid: StringName = StringName(String(d.get("id", "%s_%d" % [String(aname), i + 1])))
			var c: Vector2 = d.get("pos", Vector2.ZERO) if aname == &"rpg_entities" else d.get("center", Vector2.ZERO)
			var eff_group: String = _classify_decor_group(StringName(String(d.get("kind", "")))) if aname == &"decor_props" else cat_k
			counts[eff_group] = int(counts.get(eff_group, 0)) + 1
			items.append({
				"label": "[%s] %s  (%.1f, %.1f)" % [tag, String(oid), c.x, c.y],
				"short_name": String(oid),
				"group": eff_group,
				"pos": c,
				"ref": {"array": aname, "index": i, "id": oid},
			})
	var total_decor: int = int(counts["architecture"]) + int(counts["vegetation"]) + int(counts["rock"]) + int(counts["decor"])
	var summary: String = "障 %d · 构 %d · 建 %d · 植 %d · 石 %d · 景 %d · 逻 %d · 锚 %d" % [
		int(counts["obstacle"]), int(counts["structure"]), int(counts["architecture"]),
		int(counts["vegetation"]) + int(counts["stealth"]), int(counts["rock"]),
		total_decor, int(counts["logic"]), int(counts["anchor"])
	]
	return {"items": items, "counts": counts, "summary": summary}

static func _get_array_by_name(map_def: MapDefinition, aname: StringName) -> Array[Dictionary]:
	match aname:
		&"obstacles": return map_def.obstacles
		&"breakable_walls": return map_def.breakable_walls
		&"elevated_zones": return map_def.elevated_zones
		&"ramps": return map_def.ramps
		&"water_zones": return map_def.water_zones
		&"grip_zones": return map_def.grip_zones
		&"sight_occluders": return map_def.sight_occluders
		&"ambient_triggers": return map_def.ambient_triggers
		&"decor_props": return map_def.decor_props
		&"trigger_zones": return map_def.trigger_zones
		&"rpg_entities": return map_def.rpg_entities
		&"rpg_regions": return map_def.rpg_regions
	return []

static func remove_object_ref(map_def: MapDefinition, obj_ref: Dictionary) -> bool:
	if map_def == null or obj_ref.is_empty():
		return false
	var aname: StringName = obj_ref.get("array", &"")
	var idx: int = int(obj_ref.get("index", -1))
	if idx < 0:
		return false
	match aname:
		&"obstacles":
			if idx < map_def.obstacles.size(): map_def.obstacles.remove_at(idx); return true
		&"breakable_walls":
			if idx < map_def.breakable_walls.size(): map_def.breakable_walls.remove_at(idx); return true
		&"elevated_zones":
			if idx < map_def.elevated_zones.size(): map_def.elevated_zones.remove_at(idx); return true
		&"ramps":
			if idx < map_def.ramps.size(): map_def.ramps.remove_at(idx); return true
		&"water_zones":
			if idx < map_def.water_zones.size(): map_def.water_zones.remove_at(idx); return true
		&"grip_zones":
			if idx < map_def.grip_zones.size(): map_def.grip_zones.remove_at(idx); return true
		&"sight_occluders":
			if idx < map_def.sight_occluders.size(): map_def.sight_occluders.remove_at(idx); return true
		&"ambient_triggers":
			if idx < map_def.ambient_triggers.size(): map_def.ambient_triggers.remove_at(idx); return true
		&"decor_props":
			if idx < map_def.decor_props.size():
				var lcid_rm: StringName = StringName(String(map_def.decor_props[idx].get("linked_collider_id", "")))
				map_def.decor_props.remove_at(idx)
				if lcid_rm != &"":
					for oi in range(map_def.obstacles.size() - 1, -1, -1):
						if StringName(String(map_def.obstacles[oi].get("id", ""))) == lcid_rm:
							map_def.obstacles.remove_at(oi)
							break
				return true
		&"trigger_zones":
			if idx < map_def.trigger_zones.size(): map_def.trigger_zones.remove_at(idx); return true
		&"item_spawn_points":
			if idx < map_def.item_spawn_points.size(): map_def.item_spawn_points.remove_at(idx); return true
		&"ffa_spawn_points":
			if idx < map_def.ffa_spawn_points.size(): map_def.ffa_spawn_points.remove_at(idx); return true
		&"patrol_points":
			if idx < map_def.patrol_points.size(): map_def.patrol_points.remove_at(idx); return true
		&"rpg_entities":
			if idx < map_def.rpg_entities.size(): map_def.rpg_entities.remove_at(idx); return true
		&"rpg_regions":
			if idx < map_def.rpg_regions.size(): map_def.rpg_regions.remove_at(idx); return true
	return false

static func _unique_id(existing: Array[Dictionary], prefix: String) -> StringName:
	var used: Dictionary = {}
	for d: Dictionary in existing:
		used[String(d.get("id", ""))] = true
	for n in range(1, 999):
		var cand: String = "%s_%02d" % [prefix, n]
		if not used.has(cand):
			return StringName(cand)
	return StringName("%s_%d" % [prefix, existing.size() + 1])
