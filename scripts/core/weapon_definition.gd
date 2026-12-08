class_name WeaponDefinition
extends Resource

## Data-driven definition for all Shadow Blade shuriken & melee weapons.
## Ready for future per-weapon hold-charge mechanics (`hold_effect_id`).

@export var weapon_id: StringName = &"straight"
@export var display_name: String = "直线镖"
@export var short_description: String = "20m/s 高速直飞，6发备弹，遇墙即停"
@export var is_melee: bool = false
@export var speed: float = 20.0
@export var max_ammo: int = 6
@export var ammo_bonus_per_level: int = 0
@export var max_distance: float = 24.0
@export var projectile_radius: float = 0.08
@export var block_stamina_cost_override: float = -1.0
@export var can_be_parry_reflected: bool = true
@export var unblockable: bool = false

@export_group("Curve & Pincer")
@export var curve_duration_sec: float = 0.0
@export var curve_angular_speed_deg: float = 0.0
@export var is_pincer: bool = false

@export_group("Ricochet")
@export var max_wall_bounces: int = 0

@export_group("Multi-Dart Spread")
@export var volley_count: int = 1
@export var spread_angle_deg: float = 0.0

@export_group("Boomerang")
@export var is_boomerang: bool = false
@export var boomerang_hover_sec: float = 0.15
@export var boomerang_return_speed: float = 15.0

@export_group("Wire Tether")
@export var is_wire: bool = false
@export var wire_reel_speed: float = 23.0

@export_group("Split Shuriken")
@export var is_split: bool = false
@export var split_child_speed: float = 20.0
@export var split_child_distance: float = 6.5

@export_group("Delayed Dash")
@export var is_delayed: bool = false
@export var delay_deploy_speed: float = 24.0
@export var delay_deploy_max_dist: float = 8.0
@export var delay_hover_sec: float = 0.70
@export var delay_dash_speed: float = 27.0

@export_group("Heavy Fuma Sawblade")
@export var is_heavy_saw: bool = false
@export var heavy_max_speed: float = 16.5
@export var heavy_saw_linger_sec: float = 0.55

@export_group("Smoke Trail Mist")
@export var smoke_radius: float = 0.0
@export var smoke_start_radius: float = 0.55
@export var smoke_trail_spacing: float = 1.45
@export var smoke_duration_sec: float = 3.2
@export var smoke_speed_mult: float = 1.30
@export var smoke_parry_bonus_ticks: int = 12

@export_group("Lobbed AOE Impact")
@export var is_lob_aoe: bool = false
@export var lob_min_distance: float = 2.0
@export var lob_max_distance: float = 11.0
@export var lob_charged_max_distance: float = 13.5
@export var lob_arc_height: float = 2.6
@export var blast_radius: float = 0.0
@export var charged_blast_radius: float = 0.0
@export var charged_block_stamina_cost: float = 60.0
@export var charged_shrapnel_count: int = 4
@export var charged_shrapnel_speed: float = 18.0
@export var charged_shrapnel_distance: float = 3.8

@export_group("Visual & Charge Hold Effect")
@export var accent_color: Color = Color(0.88, 0.86, 0.80, 1.0)
@export var hold_effect_id: StringName = &""
@export var charge_time_sec: float = 0.45
## Max seconds a player/AI can hold a fully charged shot before it auto-fires (0.0 = instant auto-fire; <0 = unlimited).
@export var charge_max_hold_sec: float = 0.45
@export var charge_description: String = ""
## Automatic background recharge seconds per volley/charge (0.0 for self-reeling wire kunai).
@export var recharge_sec: float = 3.0

func get_effective_recharge_sec() -> float:
	if recharge_sec > 0.0 and recharge_sec != 3.0:
		return recharge_sec
	match weapon_id:
		&"straight": return 2.6
		&"spread": return 3.2
		&"pincer": return 3.0
		&"curve": return 3.4
		&"ricochet": return 3.6
		&"boomerang": return 3.5
		&"split": return 3.8
		&"delay": return 4.0
		&"smoke": return 4.2
		&"heavy": return 5.2
		&"meteor": return 5.5
		&"wire": return 0.0
		_: return 3.0

func get_recharge_ticks(speed_mult: float = 1.0) -> int:
	var sec: float = get_effective_recharge_sec()
	if sec <= 0.0:
		return 0
	return maxi(30, CombatTypes.sec_to_ticks(sec / maxf(0.25, speed_mult)))

func get_charge_ticks() -> int:
	return maxi(1, CombatTypes.sec_to_ticks(charge_time_sec))

func get_charge_max_hold_ticks() -> int:
	if charge_max_hold_sec < 0.0:
		return -1
	return CombatTypes.sec_to_ticks(charge_max_hold_sec)

func get_ammo_bonus_per_level() -> int:
	if ammo_bonus_per_level > 0:
		return ammo_bonus_per_level
	return maxi(1, volley_count)

const ALL_RANGED_IDS: Array[StringName] = [
	&"straight",
	&"curve",
	&"ricochet",
	&"boomerang",
	&"spread",
	&"wire",
	&"split",
	&"pincer",
	&"heavy",
	&"delay",
	&"smoke",
	&"meteor",
]

const WHEEL_TUNABLE_IDS: Array[StringName] = [
	&"meteor",
	&"curve",
	&"boomerang",
	&"pincer",
	&"spread",
	&"delay",
	&"split",
	&"smoke",
	&"heavy",
	&"wire",
]

static func has_wheel_param(wid: StringName) -> bool:
	return wid in WHEEL_TUNABLE_IDS

static func get_wheel_param_bounds(wid: StringName) -> Vector2i:
	match wid:
		&"meteor": return Vector2i(-4, 4)
		&"curve": return Vector2i(-3, 2)
		&"boomerang": return Vector2i(-3, 3)
		&"pincer": return Vector2i(-3, 3)
		&"spread": return Vector2i(-2, 3)
		&"delay": return Vector2i(-3, 3)
		&"split": return Vector2i(-1, 1)
		&"smoke": return Vector2i(-3, 3)
		&"heavy": return Vector2i(-3, 3)
		&"wire": return Vector2i(-3, 3)
		_: return Vector2i(0, 0)

static func get_wheel_param_value(wid: StringName, step: int, is_charged: bool = false) -> float:
	var b: Vector2i = get_wheel_param_bounds(wid)
	var s: int = clampi(step, b.x, b.y)
	match wid:
		&"meteor":
			var base_d: float = clampf(6.5 + float(s) * 1.0, 2.5, 11.0)
			return clampf(base_d + 2.5, 2.5, 13.5) if is_charged else base_d
		&"curve":
			# Negative = wraps left (CurveDirection.RIGHT), Positive = wraps right (CurveDirection.LEFT)
			match s:
				-3: return -165.0
				-2: return -130.0
				-1: return -95.0
				0: return 115.0
				1: return 145.0
				_: return 175.0
		&"boomerang":
			return float(s) * 15.0 # -45..+45 deg elliptical sweep curvature
		&"pincer":
			return clampf(8.5 + float(s) * 1.5, 4.0, 14.0)
		&"spread":
			return clampf(24.0 + float(s) * 6.0, 10.0, 42.0)
		&"delay":
			return clampf(5.5 + float(s) * 1.0, 3.0, 8.5)
		&"split":
			return 90.0 + float(s) * 30.0 # 60 / 90 / 120 deg
		&"smoke":
			return clampf(10.0 + float(s) * 2.0, 4.0, 16.0)
		&"heavy":
			return clampf(11.0 + float(s) * 2.0, 6.0, 17.0)
		&"wire":
			var base_w: float = clampf(8.5 + float(s) * 1.5, 4.5, 12.5)
			return clampf(base_w + 4.5, 4.5, 17.0) if is_charged else base_w
		_:
			return 0.0

static func format_wheel_param_label(wid: StringName, step: int, is_charged: bool = false) -> String:
	var val: float = get_wheel_param_value(wid, step, is_charged)
	match wid:
		&"meteor":
			return "落点 %.1fm" % val
		&"curve":
			return ("左弯 %d°" % int(round(absf(val)))) if val < 0.0 else ("右弯 %d°" % int(round(val)))
		&"boomerang":
			if absf(val) < 1.0:
				return "直返 0°"
			return ("左弧 %d°" % int(round(absf(val)))) if val < 0.0 else ("右弧 %d°" % int(round(val)))
		&"pincer":
			return "合击 %.1fm" % val
		&"spread":
			return "散角 %d°" % int(round(val))
		&"delay":
			return "悬距 %.1fm" % val
		&"split":
			if val < 75.0:
				return "前裂 60°"
			elif val > 105.0:
				return "回裂 120°"
			return "横裂 90°"
		&"smoke":
			return "墨距 %.1fm" % val
		&"heavy":
			return "锯距 %.1fm" % val
		&"wire":
			return "绳长 %.1fm" % val
		_:
			return ""

func get_curve_duration_ticks() -> int:
	return CombatTypes.sec_to_ticks(curve_duration_sec)

func get_boomerang_hover_ticks() -> int:
	return CombatTypes.sec_to_ticks(boomerang_hover_sec)

func get_delay_hover_ticks() -> int:
	return CombatTypes.sec_to_ticks(delay_hover_sec)

func get_smoke_duration_ticks() -> int:
	return CombatTypes.sec_to_ticks(smoke_duration_sec)

func get_heavy_saw_linger_ticks() -> int:
	return CombatTypes.sec_to_ticks(heavy_saw_linger_sec)

static func create_default(id: StringName) -> WeaponDefinition:
	var w := WeaponDefinition.new()
	w.weapon_id = id
	match id:
		&"katana":
			w.display_name = "忍刀"
			w.short_description = "近身致命一闪，扇形斩击"
			w.is_melee = true
			w.speed = 0.0
			w.max_ammo = 0
			w.max_distance = 1.8
			w.accent_color = Color(0.92, 0.90, 0.84, 1.0)
		&"straight":
			w.display_name = "直线镖"
			w.short_description = "20m/s 直飞(6发) | 长按【疾风贯针】：32m/s 红线狙击，普通格挡耗40体力"
			w.speed = 20.0
			w.max_ammo = 6
			w.max_distance = 24.0
			w.hold_effect_id = &"straight_snipe"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.35
			w.accent_color = Color(0.92, 0.90, 0.84, 1.0)
		&"curve":
			w.display_name = "弧月镖"
			w.short_description = "15m/s 绕掩体(4发,R/滚轮切向) | 长按【满月钩杀】：±185°/s 极限深弯绕大石屏"
			w.speed = 15.0
			w.max_ammo = 4
			w.max_distance = 22.0
			w.curve_duration_sec = 0.75
			w.curve_angular_speed_deg = 115.0
			w.hold_effect_id = &"curve_deep"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.65
			w.accent_color = Color(0.42, 0.86, 0.94, 1.0)
		&"ricochet":
			w.display_name = "折影镖"
			w.short_description = "18m/s 2次折射(4发) | 长按【五折镜影】：至多5次加速折射+预览首段折线"
			w.speed = 18.0
			w.max_ammo = 4
			w.max_distance = 32.0
			w.max_wall_bounces = 2
			w.hold_effect_id = &"ricochet_five"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.75
			w.accent_color = Color(0.92, 0.76, 0.36, 1.0)
		&"boomerang":
			w.display_name = "回旋月刃"
			w.short_description = "2发往返自动接回 | 长按【滞空旋斩】：飞至准星扩张滞空旋斩1.2s封路再返"
			w.speed = 16.0
			w.max_ammo = 2
			w.max_distance = 10.5
			w.is_boomerang = true
			w.boomerang_hover_sec = 0.15
			w.boomerang_return_speed = 15.5
			w.hold_effect_id = &"boomerang_saw"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.55
			w.accent_color = Color(0.62, 0.94, 0.76, 1.0)
		&"spread":
			w.display_name = "三连散镖"
			w.short_description = "9枚(3组)24°扇形 | 长按【聚束三连射】：扇形收拢4°，21m/s 直线三连点射破防"
			w.speed = 16.0
			w.max_ammo = 9
			w.max_distance = 12.0
			w.volley_count = 3
			w.spread_angle_deg = 24.0
			w.hold_effect_id = &"spread_focus"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.40
			w.accent_color = Color(0.96, 0.62, 0.38, 1.0)
		&"wire":
			w.display_name = "钢丝镖"
			w.short_description = "1发连丝(永不丢镖/无法易主)：E普镖到点或再按E均高速23m/s收回穿刺 | Q聚力【影索飞钩】：17m远射，到点或途中按E/Q直接22m/s飞跃(耗20体)"
			w.speed = 20.0
			w.max_ammo = 1
			w.max_distance = 12.5
			w.is_wire = true
			w.wire_reel_speed = 23.0
			w.can_be_parry_reflected = false
			w.hold_effect_id = &"wire_grapple"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.60
			w.accent_color = Color(0.84, 0.90, 0.98, 1.0)
		&"split":
			w.display_name = "裂影十字镖"
			w.short_description = "3发途中再点左键±90°裂刃 | 长按【六刃星爆】：耗至多2发绽裂6方向高速星爆"
			w.speed = 12.5
			w.max_ammo = 3
			w.max_distance = 12.0
			w.is_split = true
			w.split_child_speed = 20.0
			w.split_child_distance = 6.5
			w.hold_effect_id = &"split_starburst"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.50
			w.accent_color = Color(0.86, 0.56, 0.96, 1.0)
		&"pincer":
			w.display_name = "双弧夹影镖"
			w.short_description = "6枚(3组)绕柱剪杀 | 长按【八字锁剪】：交汇后二次内折形成8字纵深双剪杀"
			w.speed = 17.5
			w.max_ammo = 6
			w.max_distance = 22.0
			w.volley_count = 2
			w.is_pincer = true
			w.curve_duration_sec = 0.72
			w.curve_angular_speed_deg = 122.0
			w.hold_effect_id = &"pincer_figure8"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.60
			w.accent_color = Color(0.45, 0.78, 1.0, 1.0)
		&"heavy":
			w.display_name = "风魔重手里剑"
			w.short_description = "2发四刃碾轻镖/不可反弹打落(只能躲避) | Q聚力【破阵狂轮】：0.55s聚力，反光弹射1次+1s锯旋"
			w.speed = 11.5
			w.max_ammo = 2
			w.max_distance = 17.0
			w.projectile_radius = 0.16
			w.block_stamina_cost_override = 45.0
			w.can_be_parry_reflected = false
			w.unblockable = true
			w.is_heavy_saw = true
			w.heavy_max_speed = 16.5
			w.heavy_saw_linger_sec = 0.55
			w.hold_effect_id = &"heavy_siege"
			w.charge_time_sec = 0.55
			w.charge_max_hold_sec = 0.30
			w.accent_color = Color(0.95, 0.32, 0.24, 1.0)
		&"delay":
			w.display_name = "悬月延时镖"
			w.short_description = "3发悬停追踪鼠标再点突刺 | 长按【三星悬阵】：一次部署至多3枚三角阵，再点三向齐射汇聚！"
			w.speed = 28.0
			w.max_ammo = 3
			w.max_distance = 19.0
			w.is_delayed = true
			w.delay_deploy_speed = 24.0
			w.delay_deploy_max_dist = 8.5
			w.delay_hover_sec = 4.0
			w.delay_dash_speed = 28.0
			w.hold_effect_id = &"delay_triarray"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.55
			w.accent_color = Color(1.0, 0.86, 0.34, 1.0)
		&"smoke":
			w.display_name = "墨烟苦无"
			w.short_description = "4发路径扩张墨雾(移速+30%/弹反500ms) | 长按【泼墨影袭】：宽幅2.7m浓墨+脚下爆墨无耗体滑步"
			w.speed = 17.0
			w.max_ammo = 4
			w.max_distance = 20.0
			w.smoke_radius = 2.05
			w.smoke_start_radius = 0.55
			w.smoke_trail_spacing = 1.45
			w.smoke_duration_sec = 3.2
			w.smoke_speed_mult = 1.30
			w.smoke_parry_bonus_ticks = 12
			w.hold_effect_id = &"smoke_surge"
			w.charge_time_sec = 0.45
			w.charge_max_hold_sec = 0.35
			w.accent_color = Color(0.46, 0.78, 0.88, 1.0)
		&"meteor":
			w.display_name = "落星震刃"
			w.short_description = "3发高抛越障落点1.95m范围震杀(45体破防) | 长按【陨星天坠】：13.5m/2.55m大爆+60体破防+4向碎刃"
			w.speed = 14.5
			w.max_ammo = 3
			w.max_distance = 11.0
			w.projectile_radius = 0.11
			w.block_stamina_cost_override = 45.0
			w.is_lob_aoe = true
			w.lob_min_distance = 2.0
			w.lob_max_distance = 11.0
			w.lob_charged_max_distance = 13.5
			w.lob_arc_height = 2.6
			w.blast_radius = 1.95
			w.charged_blast_radius = 2.55
			w.charged_block_stamina_cost = 60.0
			w.charged_shrapnel_count = 4
			w.charged_shrapnel_speed = 18.0
			w.charged_shrapnel_distance = 3.8
			w.hold_effect_id = &"meteor_impact"
			w.charge_time_sec = 0.50
			w.charge_max_hold_sec = 0.45
			w.accent_color = Color(1.0, 0.50, 0.22, 1.0)
	return w
