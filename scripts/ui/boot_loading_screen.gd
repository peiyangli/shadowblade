class_name BootLoadingScreen
extends Control

## Dark Sumi-e startup loading screen for Shadow Blade.
## Appears immediately on launch (lightweight 2D scene), drives real threaded + staged
## initialization of MainScene with a custom katana-blade progress gauge and curated
## random gameplay/lore knowledge tips, then dissolves smoothly into the live 3D menu.

const MAIN_SCENE_PATH: String = "res://scenes/main/Main.tscn"
const MAP_EDITOR_SCENE_PATH: String = "res://scenes/editor/MapEditor.tscn"

# Curated knowledge tips strictly matching implemented Shadow Blade mechanics
const KNOWLEDGE_TIPS: Array[Dictionary] = [
	{
		"cat": "战斗法则",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"katana",
		"text": "《影刃》全无生命值设定——任何有效致命命中都会一击毙命。胜负不靠拼血换伤，全凭走位、预判与出手的毫厘之差。",
	},
	{
		"cat": "战斗法则",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"straight",
		"text": "突进（右键）消耗 35 点体力并按当前 WASD 方向产生高速位移（静止时按最后朝向），没有任何隐形无敌帧。切忌顶着飞镖直线硬冲，横向切角或借柱遮挡才是正道。",
	},
	{
		"cat": "战斗法则",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"ricochet",
		"text": "若双方在同一 60Hz 判定帧内彼此命中致命一击，将触发「同瞬互杀」平局结算，绝不因先手或计算顺序产生偏袒。",
	},
	{
		"cat": "战斗法则",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"straight",
		"text": "所有落地或被普通格挡弹落的飞镖都会在整回合持久留存，且空弹时战场会亮起金标指引——走近 0.9 米内无隔墙即可拾回继续战斗。",
	},
	{
		"cat": "战斗法则",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"katana",
		"text": "每回合最后 15 秒，中央残月祭坛会进入争夺状态。若超时未决生死，率先独占祭坛或占领时间更长的一方将赢下回合。",
	},
	{
		"cat": "格挡弹反",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"straight",
		"text": "按鼠标左键挥刀一闪的起手瞬间会绽开金白光弧，正面 100° 内可将迎面飞镖「完美斩反」并改变归属反杀原主；但挥刀后摇毫无防御，切忌盲目乱挥。",
	},
	{
		"cat": "格挡弹反",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"spread",
		"text": "近身双方同时按下左键挥刀迎击会触发清脆「拼刀」，将对方震入 0.25 秒失衡硬直——算准距离一闪斩反，胜负只在毫厘之间。",
	},
	{
		"cat": "格挡弹反",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"heavy",
		"text": "按 E 键掷出普通飞镖的出手瞬间自带「以镖磕镖」护身窗，消耗体力可将迎面来镖打落地面成拾取物（不反弹）；体力不足或面对重镖时仍会被直接破防致死。",
	},
	{
		"cat": "格挡弹反",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"katana",
		"text": "战前规则中可对称切换三档挥刀斩反窗口（严苛 150ms / 标准 220ms / 宽容 300ms），双方永远享有完全一致的判定尺度。",
	},
	{
		"cat": "格挡弹反",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"straight",
		"text": "点按 Q 键即可零长按自动聚力，期间随时按右键突进、左键挥刀、E 键或再按 Q 都能瞬时取消蓄力——善用「假蓄力」引诱对手提前出招，再抓其后摇空隙致命一击。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"curve",
		"text": "「弧月镖」会自动计算弧线精准穿过鼠标准星，每次发射后自动左右交替绕行，地面预瞄弧线会实时预告下一发方向，专门绕过掩体与正面劈镖角度。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"ricochet",
		"text": "「折影镖」撞击浅色金边反光月石会依入射角精准反弹（蓄力「五折镜影」可连续五折加速），但请小心——离体后反弹回来的折影镖也会误伤自己。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"wire",
		"text": "「连丝钢丝镖」永不丢镖：按 E 发射并在最远点（或途中再按 E）自动高速拉回穿刺；按 Q 自动聚力射出【影索飞钩】，抵达终点或途中按 E/Q 直接飞跃过去，轻松跨越大江！",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"smoke",
		"text": "「墨烟苦无」沿飞行路径铺开浓墨烟带：身处墨雾之中不仅能遮蔽敌方视线，移动速度还会提升 30%，且完美弹反窗口大幅延长至 500ms。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"heavy",
		"text": "「风魔重手里剑」飞出后会加速碾碎路径上的敌方轻型飞镖，并在终点停驻锯旋；重轮不可被反弹或打落，面对它唯有走位或右键突进躲避。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"delay",
		"text": "「悬月延时镖」按 E 脱手后会悬停空中并实时追踪你的鼠标准星，待对手露出身位再按 E 键，即刻以 28 m/s 疾雷般突刺封喉。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"split",
		"text": "「裂影十字镖」飞行途中再次按 E 键即可垂直绽裂出两枚侧翼快刃；按 Q 聚力释放「六刃星爆」途中按 E 更会向四周六方齐绽，令掩体后的敌人防不胜防。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"pincer",
		"text": "「双弧夹影镖」同时左右双弧包夹并于鼠标准星金色 X 处合击，单向格挡难以兼顾两侧；满蓄「八字锁剪」还会进行二次折返锁杀。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"boomerang",
		"text": "「回旋月刃」飞至尽头会自动折返并安全回到手中，返程同样具备致命判定；蓄力「滞空旋斩」可在目标点化作持续旋转的死亡锯盘。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"meteor",
		"text": "「落星震刃」能以高抛弧线直接越过实心高墙与障碍，落地引发大范围震杀冲击波；但爆心冲击波仍严格受实心墙体遮挡，面向爆心完美弹反可反震金光快镖。",
	},
	{
		"cat": "忍具秘传",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"straight",
		"text": "每式忍具的满蓄力持握都有时间上限（0.30–0.75 秒）——脚下聚力环转为金红急闪时即将过载自动击发，把握读秒节奏即可预判反杀。",
	},
	{
		"cat": "战场地形",
		"color": Color(0.95, 0.72, 0.36, 1.0),
		"weapon": &"ricochet",
		"text": "「残月神社」中，浅色金边石柱为反光月石可折射折影镖，深色粗糙石屏则会直接吸收飞镖——开局一眼辨清墙面材质是制胜关键。",
	},
	{
		"cat": "战场地形",
		"color": Color(0.95, 0.72, 0.36, 1.0),
		"weapon": &"heavy",
		"text": "「鬼邸障子屋」内设 8 扇和纸障子门：普通飞镖可一击破门开辟新射界，重镖与蓄力技更可穿透纸门直接斩杀门后之敌，每回合自动复原。",
	},
	{
		"cat": "战场地形",
		"color": Color(0.38, 0.80, 0.92, 1.0),
		"weapon": &"wire",
		"text": "「无边断桥」拆除了所有外墙，三座浮桥横跨暗江：大江阻人但可通镖，落水飞镖会自动漂回最近干岸，用钢丝飞钩更能凌空跨桥奇袭。",
	},
	{
		"cat": "战场地形",
		"color": Color(0.58, 0.90, 1.0, 1.0),
		"weapon": &"curve",
		"text": "「镜冰寒潭」为直径 24 米的真圆形冰湖：冰面自带惯性滑行，突进距离额外提升 20%，连完美斩反也会顺势后滑步，适合打出行云流水的滑步对决。",
	},
	{
		"cat": "战场地形",
		"color": Color(0.94, 0.48, 0.30, 1.0),
		"weapon": &"straight",
		"text": "「朔风裂谷」每隔 15 秒会刮起确定性横风：留意地面预瞄线的真实风偏弯折与场地战旗飘向，顺风奔袭更可获得 +15% 移速加持。",
	},
	{
		"cat": "残月降符",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"delay",
		"text": "开启「残月降符」后，战场中轴战略点每 12 秒将借 3 秒收缩法阵凝成灵符：疾风、明镜、满蓄印、破阵、回春泉与浓墨坛各具奇效，却仍严守一击毙命法则。",
	},
	{
		"cat": "忍道配点",
		"color": UISumieArt.GOLD,
		"weapon": &"spread",
		"text": "战前「忍道配点」提供 0 点纯净 / 10 点标准 / 18 点狂飙三档预算，8 项属性均由双方同池公平分配；巨刃铸会 1:1 放大飞镖模型与判定边界，绝无隐藏数值。",
	},
	{
		"cat": "公平之道",
		"color": UISumieArt.CYAN,
		"weapon": &"katana",
		"text": "下忍、中忍、上忍三档 AI 与玩家共用同一套 60Hz 指令接口与视觉遮挡规则：AI 不透视、无特权、拥有真实人类级反应延迟，每一场对决都堂堂正正。",
	},
	{
		"cat": "影流试炼",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"boomerang",
		"text": "初入江湖不妨先体验剧情模式《影流试炼 · 残月夜行百镖卷》：七幕试炼循序渐进传授全部忍具与 2v2 协同战法，通关即可逐一解锁 20 位影刃角色与秘传忍具。",
	},
	{
		"cat": "天守高台",
		"color": UISumieArt.CYAN,
		"weapon": &"ricochet",
		"text": "在《天守石阶台》中，2.0m 反光月石高台拥有暗夜迷雾单向视野与斜射优势；低地直投若被崖壁挡住，可沿 4 条石阶绕上高台，或借反光崖壁折射奇袭！",
	},
	{
		"cat": "凌空飞钩",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"wire",
		"text": "钢丝镖不仅能跨江突袭，在高低地竞技场按 Q 聚力向高台射出【影索飞钩】，到点或途中按 E/Q 即可无视崖壁凌空直上 2.0m 高台，瞬间扭转地形劣势。",
	},
	{
		"cat": "影流四式",
		"color": UISumieArt.VERMILION,
		"weapon": &"katana",
		"text": "左键连按施展 4 段忍刀连斩（1段斩反/2段广扫磕镖/3段0耗体刺反/4段360°破防旋斩）；打完前 3 段后右键突进，0.35 秒内再按左键可无缝续接下一段！",
	},
	{
		"cat": "忍装行囊",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"straight",
		"text": "主刃忍刀与主镖固有免费，3 个自由槽由【御镖护腕】【影步履】【蓄势印】与副镖共同竞争：既可稳健三全，也可舍弃护腕或影步履换取多式飞镖瞬切压制！",
	},
	{
		"cat": "险招格落",
		"color": UISumieArt.VERMILION,
		"weapon": &"katana",
		"text": "卸下【御镖护腕】仍保留近战拼刀，但失去飞镖反弹与 E 键磕镖，仅留正面 50° 极窄 5 帧窗口可将敌镖硬劈打落（险招格落）；观察对手腕甲与脚环可一眼读懂其流派！",
	},
]

const EDITOR_TIPS: Array[Dictionary] = [
	{
		"cat": "地形雕刻",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"straight",
		"text": "按 1–7 快速切换隆起 / 陷入 / 整平 / 平滑 / 两点斜坡 / 台地 / 地表涂绘；[ / ] 或 Ctrl+滚轮 实时调节画刷半径，Shift+滚轮 调节强度。",
	},
	{
		"cat": "对称造境",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"pincer",
		"text": "开启「180° 旋转对称」后，无论地形雕刻还是预置体摆放都会自动围绕中心生成镜像副本，一键保证双方出生点与地形博弈的绝对公平。",
	},
	{
		"cat": "高低斜坡",
		"color": UISumieArt.CYAN_BRIGHT,
		"weapon": &"wire",
		"text": "使用「两点拉斜坡」画刷从高台拖向低地即可拉出平滑石阶通道；按 G 键切换坡度热力图，直观检视可通行缓坡与反光陡壁边界。",
	},
	{
		"cat": "预置编排",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"ricochet",
		"text": "按 V 键进入点选模式：左键拖拽移动（0.5m 吸附 / 按住 Alt 自由微调），R 键 90° 旋转，Ctrl+D 原地复制，右侧检视器可实时精调尺寸、反光与出生点。",
	},
	{
		"cat": "机关触发",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"delay",
		"text": "放置触发区与机关石闸门后，在「触发器」页签即可零代码配置进区开关闸门、阵风覆写或预警危险区，3D 场景会自动绘出鎏金机关连线。",
	},
	{
		"cat": "一键试玩",
		"color": UISumieArt.VERMILION_BRIGHT,
		"weapon": &"katana",
		"text": "按 F5 或点击顶栏「试玩」即可在未保存状态下直接克隆当前地图进入 1v1 实战检验，退回后完整保留全部未保存编辑与 40 步撤销栈。",
	},
	{
		"cat": "连通体检",
		"color": Color(0.36, 0.88, 0.62, 1.0),
		"weapon": &"smoke",
		"text": "点击「体检」将自动校验出生点合法性、可通行比例与导航连通性；点击体检抽屉内的任意问题即可平滑飞镜定位，并在 3D 场景标红孤岛区域。",
	},
	{
		"cat": "秘境共享",
		"color": UISumieArt.GOLD_BRIGHT,
		"weapon": &"boomerang",
		"text": "保存后的地图以安全压缩格式存入 user://maps/*.sbmap 并自动生成预览缩略图；重启正式游戏后即可直接在战前选图页选用你的原创秘境。",
	},
]

const STAGE_LABELS: Array[String] = [
	"正在唤醒影刃主境核心场景…",
	"正在构筑暗黑水墨主菜单庭台…",
	"正在调校和风音轨与空间声场…",
	"正在雕琢忍者角色与水墨着色器…",
	"正在初始化 60Hz 权威战斗规则引擎…",
	"正在绘就水墨界面与二十忍图鉴…",
	"正在预热首帧光影与渲染管线…",
	"拔刀将启 · 踏入残月之庭",
]

const EDITOR_STAGE_LABELS: Array[String] = [
	"正在载入《造境 · 地图工坊》核心场景…",
	"正在初始化分块水墨地形与 3D 制图镜头…",
	"正在构筑雕刻画刷、虚影与机关连线叠层…",
	"正在装配暗黑水墨工作台与 17 类预置图鉴…",
	"正在扫描自定义秘境目录并生成初始沙盘…",
	"正在预热 3D 制图光影与渲染管线…",
	"造境已成 · 执笔入局",
]

# Standalone preview mode: when true (e.g. screenshot capture), stays visible without auto-loading target scene.
var preview_only: bool = false
# Explicit override for editor splash/boot mode (in addition to CLI `editor` / `--editor` / `--map-editor` flag).
var force_editor_mode: bool = false
var _editor_mode: bool = false

var _canvas_layer: CanvasLayer
var _root_ctrl: Control
var _ink_backdrop: ColorRect
var _art_layer: _BootSumieCanvas
var _progress_bar: UISumieWidgets.ShurikenProgressBar

var _stage_label: Label
var _pct_label: Label
var _tip_card: PanelContainer
var _tip_cat_badge: Label
var _tip_body_label: Label
var _tip_hint_label: Label
var _tip_glyph: _TipWeaponGlyph

var _rng := RandomNumberGenerator.new()
var _tip_idx: int = 0
var _tip_timer: float = 0.0
var _tip_fade_tween: Tween = null

var _boot_phase: int = 0
var _target_progress: float = 0.04
var _display_progress: float = 0.0
var _elapsed_sec: float = 0.0
var _warmup_frames_left: int = 0
var _stage_wait_frames: int = 0
var _main_packed: PackedScene = null
var _main_inst: Node = null
var _fading_out: bool = false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	AppSettings.apply_cmdline_flags()
	_editor_mode = force_editor_mode or AppSettings.cli_launch_map_editor
	_rng.randomize()
	var active_tips: Array[Dictionary] = _get_active_tips()
	_tip_idx = _rng.randi_range(0, active_tips.size() - 1)
	UISumieArt.ensure_fonts_loaded()
	_build_ui()
	_apply_tip(_tip_idx, false)

	if not preview_only:
		_set_stage(0, 0.06)
		_stage_wait_frames = 2 # Guarantee at least 2 painted frames before starting heavy I/O!

func is_editor_mode() -> bool:
	return _editor_mode

func _get_active_tips() -> Array[Dictionary]:
	return EDITOR_TIPS if _editor_mode else KNOWLEDGE_TIPS

func _get_active_stage_labels() -> Array[String]:
	return EDITOR_STAGE_LABELS if _editor_mode else STAGE_LABELS

func _build_ui() -> void:
	_canvas_layer = CanvasLayer.new()
	_canvas_layer.name = "BootLoadingLayer"
	_canvas_layer.layer = 100
	add_child(_canvas_layer)

	_root_ctrl = Control.new()
	_root_ctrl.name = "BootRoot"
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas_layer.add_child(_root_ctrl)

	# 1. Deep Sumi-e Washi Shader Backdrop (Editor uses a refined ink-teal drafting wash)
	_ink_backdrop = ColorRect.new()
	_ink_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ink_backdrop.color = Color(0.032, 0.048, 0.066, 1.0) if _editor_mode else Color(0.04, 0.046, 0.062, 1.0)
	var bg_mat := UISumieArt.make_ink_material(
		0,
		Color(0.042, 0.072, 0.098, 1.0) if _editor_mode else Color(0.055, 0.068, 0.095, 1.0),
		Color(0.018, 0.026, 0.040, 1.0) if _editor_mode else Color(0.025, 0.030, 0.044, 1.0),
		Color(0.46, 0.78, 0.86, 1.0) if _editor_mode else Color(0.82, 0.68, 0.42, 1.0),
		0.040 if _editor_mode else 0.036
	)
	if bg_mat != null:
		bg_mat.set_shader_parameter("mist_speed", 0.18 if _editor_mode else 0.22)
		_ink_backdrop.material = bg_mat
	_root_ctrl.add_child(_ink_backdrop)

	# 2. Custom Procedural Sumi-e Painting Layer (Main Game vs Map Studio Drafting Blueprint)
	_art_layer = _BootSumieCanvas.new(_editor_mode)
	_art_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(_art_layer)

	# 3. Main Vertical Layout (Responsive for 720p & 1080p!)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 72)
	margin.add_theme_constant_override("margin_right", 72)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 40)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.add_child(margin)

	var main_vb := VBoxContainer.new()
	main_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_vb.add_theme_constant_override("separation", 0)
	main_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(main_vb)

	# Top breathing space (gives clean separation below crescent moon artwork!)
	var sp_top := Control.new()
	sp_top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp_top.size_flags_stretch_ratio = 2.05
	sp_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(sp_top)

	# Centerpiece Title Block
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_box.add_theme_constant_override("separation", 8)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(title_box)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 18)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(title_row)

	var title_lbl := Label.new()
	title_lbl.text = "造  境" if _editor_mode else "影  刃"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_override("font", UISumieArt.get_display_font())
	title_lbl.add_theme_font_size_override("font_size", 76)
	title_lbl.add_theme_color_override("font_color", UISumieArt.PAPER_WHITE)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.01, 0.015, 0.025, 0.92))
	title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	title_lbl.add_theme_constant_override("shadow_offset_y", 5)
	title_lbl.add_theme_constant_override("shadow_outline_size", 10)
	title_row.add_child(title_lbl)

	var hanko := UISumieWidgets.HankoSeal.new()
	hanko.set_seal("境" if _editor_mode else "影", UISumieArt.CYAN_BRIGHT if _editor_mode else UISumieArt.VERMILION, 28, false)
	hanko.custom_minimum_size = Vector2(46, 46)
	hanko.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(hanko)

	var sub_lbl := Label.new()
	sub_lbl.text = "S H A D O W   B L A D E   ·   地 图 工 坊   M A P   S T U D I O" if _editor_mode else "S H A D O W   B L A D E   ·   残 月 影 流"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_override("font", UISumieArt.get_bold_font())
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", Color(0.56, 0.86, 0.94, 0.90) if _editor_mode else Color(0.84, 0.72, 0.46, 0.88))
	sub_lbl.add_theme_color_override("font_shadow_color", Color(0.01, 0.015, 0.025, 0.85))
	sub_lbl.add_theme_constant_override("shadow_offset_y", 2)
	title_box.add_child(sub_lbl)

	var divider := UISumieWidgets.InkDivider.new()
	divider.accent_color = UISumieArt.CYAN_BRIGHT if _editor_mode else UISumieArt.GOLD
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	title_box.add_child(divider)
	divider.custom_minimum_size = Vector2(400 if _editor_mode else 360, 12)

	# Mid spacer between title and lower progress/tip dock
	var sp_mid := Control.new()
	sp_mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp_mid.size_flags_stretch_ratio = 1.15
	sp_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(sp_mid)

	# Lower Dock: Progress Bar + Knowledge Tip Card (max width 860px, centered cleanly)
	var dock_vb := VBoxContainer.new()
	dock_vb.custom_minimum_size = Vector2(860, 0)
	dock_vb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dock_vb.add_theme_constant_override("separation", 14)
	dock_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(dock_vb)

	# Stage status text + percentage row
	var status_row := HBoxContainer.new()
	status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.add_theme_constant_override("separation", 12)
	status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_vb.add_child(status_row)

	_stage_label = Label.new()
	_stage_label.text = _get_active_stage_labels()[0]
	_stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_label.add_theme_font_override("font", UISumieArt.get_body_font())
	_stage_label.add_theme_font_size_override("font_size", 16)
	_stage_label.add_theme_color_override("font_color", UISumieArt.PAPER_WARM)
	_stage_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	_stage_label.add_theme_constant_override("shadow_offset_y", 1)
	status_row.add_child(_stage_label)

	_pct_label = Label.new()
	_pct_label.text = "0%"
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct_label.custom_minimum_size = Vector2(72, 0)
	_pct_label.add_theme_font_override("font", UISumieArt.get_bold_font())
	_pct_label.add_theme_font_size_override("font_size", 19)
	_pct_label.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
	_pct_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_pct_label.add_theme_constant_override("shadow_offset_y", 2)
	status_row.add_child(_pct_label)

	# Custom Shuriken-Riding Katana-Blade Progress Gauge
	_progress_bar = UISumieWidgets.ShurikenProgressBar.new()
	_progress_bar.auto_animate = false
	_progress_bar.custom_minimum_size = Vector2(860, 34)
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_vb.add_child(_progress_bar)

	# Curated Knowledge Tip Card
	_tip_card = PanelContainer.new()
	_tip_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_card.custom_minimum_size = Vector2(860, 108)
	_tip_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_tip_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.042, 0.062, 0.086, 0.86) if _editor_mode else Color(0.055, 0.066, 0.090, 0.84)
	card_sb.border_color = Color(0.36, 0.78, 0.88, 0.48) if _editor_mode else Color(0.78, 0.65, 0.38, 0.42)
	card_sb.border_width_top = 2
	card_sb.border_width_bottom = 1
	card_sb.border_width_left = 1
	card_sb.border_width_right = 1
	card_sb.corner_radius_top_left = 3
	card_sb.corner_radius_top_right = 3
	card_sb.corner_radius_bottom_left = 3
	card_sb.corner_radius_bottom_right = 3
	card_sb.content_margin_left = 22
	card_sb.content_margin_right = 22
	card_sb.content_margin_top = 15
	card_sb.content_margin_bottom = 14
	_tip_card.add_theme_stylebox_override("panel", card_sb)
	_tip_card.gui_input.connect(_on_tip_card_input)
	dock_vb.add_child(_tip_card)

	var tip_hb := HBoxContainer.new()
	tip_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_hb.add_theme_constant_override("separation", 18)
	tip_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_card.add_child(tip_hb)

	# Left decorative weapon/rule emblem inside tip card
	_tip_glyph = _TipWeaponGlyph.new()
	_tip_glyph.custom_minimum_size = Vector2(54, 54)
	_tip_glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tip_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_hb.add_child(_tip_glyph)

	var tip_text_vb := VBoxContainer.new()
	tip_text_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_text_vb.add_theme_constant_override("separation", 6)
	tip_text_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_hb.add_child(tip_text_vb)

	var tip_header := HBoxContainer.new()
	tip_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip_header.add_theme_constant_override("separation", 10)
	tip_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_text_vb.add_child(tip_header)

	_tip_cat_badge = Label.new()
	_tip_cat_badge.add_theme_font_override("font", UISumieArt.get_bold_font())
	_tip_cat_badge.add_theme_font_size_override("font_size", 13)
	_tip_cat_badge.add_theme_color_override("font_color", UISumieArt.GOLD_BRIGHT)
	tip_header.add_child(_tip_cat_badge)

	var title_sep := Label.new()
	title_sep.text = "·  造境秘录" if _editor_mode else "·  影流秘录"
	title_sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_sep.add_theme_font_override("font", UISumieArt.get_body_font())
	title_sep.add_theme_font_size_override("font_size", 13)
	title_sep.add_theme_color_override("font_color", UISumieArt.MIST_GRAY)
	tip_header.add_child(title_sep)

	_tip_hint_label = Label.new()
	_tip_hint_label.text = "点击换一条"
	_tip_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tip_hint_label.add_theme_font_override("font", UISumieArt.get_body_font())
	_tip_hint_label.add_theme_font_size_override("font_size", 12)
	_tip_hint_label.add_theme_color_override("font_color", Color(0.62, 0.66, 0.72, 0.72))
	tip_header.add_child(_tip_hint_label)

	_tip_body_label = Label.new()
	_tip_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tip_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_body_label.add_theme_font_override("font", UISumieArt.get_body_font())
	_tip_body_label.add_theme_font_size_override("font_size", 17)
	_tip_body_label.add_theme_color_override("font_color", UISumieArt.PAPER_WHITE)
	_tip_body_label.add_theme_constant_override("line_spacing", 5)
	tip_text_vb.add_child(_tip_body_label)

	var sp_bot := Control.new()
	sp_bot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sp_bot.size_flags_stretch_ratio = 0.25
	sp_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vb.add_child(sp_bot)

func _on_tip_card_input(event: InputEvent) -> void:
	if _fading_out:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_cycle_next_tip()

func _cycle_next_tip() -> void:
	var active_tips: Array[Dictionary] = _get_active_tips()
	if active_tips.size() <= 1:
		return
	var next_idx: int = _tip_idx
	for _attempt in range(6):
		next_idx = _rng.randi_range(0, active_tips.size() - 1)
		if next_idx != _tip_idx:
			break
	_tip_idx = next_idx
	_tip_timer = 0.0
	_apply_tip(_tip_idx, true)

func _apply_tip(idx: int, animate: bool) -> void:
	var active_tips: Array[Dictionary] = _get_active_tips()
	var tip: Dictionary = active_tips[clampi(idx, 0, active_tips.size() - 1)]
	var cat_name: String = String(tip.get("cat", "战斗法则"))
	var cat_col: Color = tip.get("color", UISumieArt.GOLD_BRIGHT)
	var wid: StringName = tip.get("weapon", &"straight")
	var body_txt: String = String(tip.get("text", ""))

	var apply_fn := func() -> void:
		_tip_cat_badge.text = "【%s】" % cat_name
		_tip_cat_badge.add_theme_color_override("font_color", cat_col)
		_tip_body_label.text = body_txt
		_tip_glyph.set_glyph(wid, cat_col)

	if not animate:
		apply_fn.call()
		return
	if _tip_fade_tween != null and _tip_fade_tween.is_valid():
		_tip_fade_tween.kill()
	_tip_fade_tween = create_tween()
	_tip_fade_tween.tween_property(_tip_body_label, "modulate:a", 0.0, 0.14)
	_tip_fade_tween.tween_callback(apply_fn)
	_tip_fade_tween.tween_property(_tip_body_label, "modulate:a", 1.0, 0.22)

func _set_stage(stage_label_idx: int, progress_val: float) -> void:
	_target_progress = clampf(progress_val, 0.0, 1.0)
	var labels: Array[String] = _get_active_stage_labels()
	if _stage_label != null and stage_label_idx >= 0 and stage_label_idx < labels.size():
		_stage_label.text = labels[stage_label_idx]

func set_preview_state(progress_val: float, stage_label_idx: int = 3, tip_index: int = -1) -> void:
	preview_only = true
	_target_progress = clampf(progress_val, 0.0, 1.0)
	_display_progress = _target_progress
	var labels: Array[String] = _get_active_stage_labels()
	if stage_label_idx >= 0 and stage_label_idx < labels.size():
		_stage_label.text = labels[stage_label_idx]
	var active_tips: Array[Dictionary] = _get_active_tips()
	if tip_index >= 0 and tip_index < active_tips.size():
		_tip_idx = tip_index
		_apply_tip(_tip_idx, false)
	_sync_progress_visuals()

func _sync_progress_visuals() -> void:
	if _progress_bar != null:
		_progress_bar.progress = _display_progress
		_progress_bar.queue_redraw()
	if _pct_label != null:
		_pct_label.text = "%d%%" % int(roundf(_display_progress * 100.0))

func _process(delta: float) -> void:
	_elapsed_sec += delta
	_tip_timer += delta
	if _art_layer != null:
		_art_layer.step_visual(delta)
	if _progress_bar != null:
		_progress_bar.step_visual(delta)

	if not _fading_out and _tip_timer >= 4.2:
		_cycle_next_tip()

	# Smooth eased progress bar movement (always chases real target promptly, never stalls artificially)
	var chase_speed: float = 3.2 if _boot_phase >= 8 else 2.2
	_display_progress = move_toward(_display_progress, _target_progress, maxf(0.18, (_target_progress - _display_progress) * chase_speed) * delta)
	_sync_progress_visuals()

	if preview_only or _fading_out:
		return

	if _stage_wait_frames > 0:
		_stage_wait_frames -= 1
		return

	_advance_boot_pipeline()

func _advance_boot_pipeline() -> void:
	if _editor_mode:
		_advance_editor_boot_pipeline()
		return
	match _boot_phase:
		0:
			# Stage 0: Load Main.tscn PackedScene cleanly on main thread (avoids Godot 4.7 threaded preload RefCounted leak)
			_main_packed = load(MAIN_SCENE_PATH) as PackedScene
			_boot_phase = 1
			_set_stage(1, 0.18)
			_stage_wait_frames = 1
		1:
			# Stage 1: Instantiate MainScene (deferred) + Build 3D Arena & Camera
			if _main_packed == null:
				_main_packed = load(MAIN_SCENE_PATH) as PackedScene
			_main_inst = _main_packed.instantiate()
			_main_packed = null
			_main_inst.set("defer_boot_init", true)
			get_tree().root.add_child(_main_inst)
			_main_inst.call("run_boot_stage", 0)
			_boot_phase = 2
			_set_stage(2, 0.36)
			_stage_wait_frames = 1
		2:
			# Stage 2: Build CombatPresentation & load core audio assets
			_main_inst.call("run_boot_stage", 1)
			_boot_phase = 3
			_set_stage(3, 0.52)
			_stage_wait_frames = 1
		3:
			# Stage 3: Build sculpted Player & AI Ninja rigs + character shaders
			_main_inst.call("run_boot_stage", 2)
			_boot_phase = 4
			_set_stage(4, 0.68)
			_stage_wait_frames = 1
		4:
			# Stage 4: Setup 60Hz MatchController, weapons, nav graph, AI & QuestDirector
			_main_inst.call("run_boot_stage", 3)
			_boot_phase = 5
			_set_stage(5, 0.82)
			_stage_wait_frames = 1
		5:
			# Stage 5: Build GameUI, QuestUI & position Main Menu 3D diorama
			_main_inst.call("run_boot_stage", 4)
			_boot_phase = 6
			_set_stage(6, 0.94)
			_warmup_frames_left = 3 # Let Vulkan render & warm initial 3D pipelines behind curtain!
		6:
			# Stage 6: GPU pipeline warm-up behind loading overlay
			_warmup_frames_left -= 1
			if _warmup_frames_left <= 0:
				_boot_phase = 7
				_set_stage(7, 1.0)
		7:
			# Wait briefly until visual bar glides cleanly to 100% (and min 0.95s so screen isn't a jarring flash)
			if _display_progress >= 0.995 and _elapsed_sec >= 0.95:
				_boot_phase = 8
				_begin_reveal_handoff()

func _advance_editor_boot_pipeline() -> void:
	match _boot_phase:
		0:
			# Stage 0: Load MapEditor.tscn cleanly on main thread
			_main_packed = load(MAP_EDITOR_SCENE_PATH) as PackedScene
			_boot_phase = 1
			_set_stage(1, 0.18)
			_stage_wait_frames = 1
		1:
			# Stage 1: Instantiate MapEditorScene (deferred & standalone) + Build ArenaBuilder & EditorCamera
			if _main_packed == null:
				_main_packed = load(MAP_EDITOR_SCENE_PATH) as PackedScene
			_main_inst = _main_packed.instantiate()
			_main_packed = null
			_main_inst.set("defer_boot_init", true)
			_main_inst.set("standalone_mode", true)
			get_tree().root.add_child(_main_inst)
			_main_inst.call("run_boot_stage", 0)
			_boot_phase = 2
			_set_stage(2, 0.36)
			_stage_wait_frames = 1
		2:
			# Stage 2: Build 3D sculpt brush rings, placement ghosts, symmetry axis & overlays
			_main_inst.call("run_boot_stage", 1)
			_boot_phase = 3
			_set_stage(3, 0.54)
			_stage_wait_frames = 1
		3:
			# Stage 3: Build dark sumi-e MapEditorUI workbench & 17 prefab catalog
			_main_inst.call("run_boot_stage", 2)
			_boot_phase = 4
			_set_stage(4, 0.74)
			_stage_wait_frames = 1
		4:
			# Stage 4: Reload custom map catalog & generate initial sandbox terrain
			_main_inst.call("run_boot_stage", 3)
			_boot_phase = 5
			_set_stage(5, 0.92)
			_warmup_frames_left = 3
		5:
			# Stage 5: GPU 3D pipeline warm-up behind editor loading curtain
			_warmup_frames_left -= 1
			if _warmup_frames_left <= 0:
				_boot_phase = 6
				_set_stage(6, 1.0)
		6:
			if _display_progress >= 0.995 and _elapsed_sec >= 0.95:
				_boot_phase = 8
				_begin_reveal_handoff()

func _begin_reveal_handoff() -> void:
	_fading_out = true
	if _main_inst != null and is_instance_valid(_main_inst):
		get_tree().current_scene = _main_inst
	_main_inst = null
	_main_packed = null
	# Immediately allow interaction with Main Menu during fade
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(_root_ctrl, "modulate:a", 0.0, 0.44)
	tw.tween_callback(queue_free)


## Procedural Sumi-e Scenic Artwork: Glowing Crescent Moon, Ink Clouds, Distant Mountains,
## Subtle Torii Silhouette, Drifting Vermilion Maple Petals & Gold Corner Brackets.
class _BootSumieCanvas extends Control:
	var _t: float = 0.0
	var _petals: Array[Dictionary] = []
	var _editor_mode: bool = false

	func _init(p_editor_mode: bool = false) -> void:
		_editor_mode = p_editor_mode
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261203 if _editor_mode else 20261127
		for i in range(26):
			_petals.append({
				"x": rng.randf(),
				"y": rng.randf(),
				"vx": rng.randf_range(0.012, 0.032),
				"vy": rng.randf_range(0.016, 0.040),
				"sz": rng.randf_range(3.2, 7.5),
				"rot": rng.randf_range(0.0, TAU),
				"vrot": rng.randf_range(-1.8, 1.8),
				"phase": rng.randf_range(0.0, TAU),
				"is_gold": (i % 3 == 0),
			})

	func step_visual(dt: float) -> void:
		_t += dt
		for p: Dictionary in _petals:
			p["x"] = fposmod(float(p["x"]) + float(p["vx"]) * dt + sin(_t * 0.9 + float(p["phase"])) * 0.004 * dt, 1.08) - 0.04
			p["y"] = fposmod(float(p["y"]) + float(p["vy"]) * dt, 1.08) - 0.04
			p["rot"] = float(p["rot"]) + float(p["vrot"]) * dt
		queue_redraw()

	func _draw() -> void:
		var sz: Vector2 = size
		if sz.x < 64.0 or sz.y < 64.0:
			return
		if _editor_mode:
			_draw_editor_artwork(sz.x, sz.y)
			return
		var w: float = sz.x
		var h: float = sz.y
		var pad: float = 24.0

		# 1. Silky-Smooth Atmospheric Moonlight Glow & True Geometric Crescent Moon (no dark cutout artifact!)
		var moon_c := Vector2(w * 0.5, h * 0.215)
		var moon_r: float = clampf(h * 0.088, 48.0, 92.0)
		var pulse: float = 1.0 + 0.03 * sin(_t * 1.4)
		for ring_i in range(20):
			var frac: float = float(ring_i) / 19.0
			var rr: float = moon_r * (1.05 + frac * 2.55) * pulse
			var alpha: float = pow(1.0 - frac, 2.2) * 0.032
			draw_circle(moon_c, rr, Color(0.86, 0.78, 0.58, alpha))

		# True geometric crescent moon polygon (exact intersection of two circles, zero occluder disc!)
		var inner_shift := Vector2(moon_r * 0.42, -moon_r * 0.22)
		var inner_c: Vector2 = moon_c + inner_shift
		var inner_r: float = moon_r * 0.88
		var d_len: float = inner_shift.length()
		var base_ang: float = atan2(inner_shift.y, inner_shift.x)
		var cos_a: float = clampf((moon_r * moon_r + d_len * d_len - inner_r * inner_r) / (2.0 * moon_r * d_len), -1.0, 1.0)
		var half_a: float = acos(cos_a)
		var outer_start: float = base_ang + half_a
		var outer_end: float = base_ang + TAU - half_a
		var crescent_pts := PackedVector2Array()
		var segs: int = 44
		for si in range(segs + 1):
			var a: float = lerpf(outer_start, outer_end, float(si) / float(segs))
			crescent_pts.append(moon_c + Vector2(cos(a), sin(a)) * moon_r)
		# Inner concave arc from p_end back to p_start passing through the side facing moon_c!
		var p_end: Vector2 = crescent_pts[crescent_pts.size() - 1]
		var back_ang: float = base_ang + PI
		var in_cos: float = clampf((inner_r * inner_r + d_len * d_len - moon_r * moon_r) / (2.0 * inner_r * d_len), -1.0, 1.0)
		var in_half: float = acos(in_cos)
		var in_a_start: float = back_ang + in_half
		var in_a_end: float = back_ang - in_half
		# Ensure start connects to p_end and end connects to p_start
		if (inner_c + Vector2(cos(in_a_start), sin(in_a_start)) * inner_r).distance_to(p_end) > (inner_c + Vector2(cos(in_a_end), sin(in_a_end)) * inner_r).distance_to(p_end):
			var tmp_a: float = in_a_start
			in_a_start = in_a_end
			in_a_end = tmp_a
		for si in range(1, segs):
			var a: float = lerpf(in_a_start, in_a_end, float(si) / float(segs))
			crescent_pts.append(inner_c + Vector2(cos(a), sin(a)) * inner_r)
		draw_colored_polygon(crescent_pts, Color(0.96, 0.92, 0.80, 0.94))
		# Soft luminous gold rim along outer lunar curve
		var rim_pts := PackedVector2Array()
		for si in range(segs + 1):
			var a: float = lerpf(outer_start, outer_end, float(si) / float(segs))
			rim_pts.append(moon_c + Vector2(cos(a), sin(a)) * (moon_r + 1.0))
		draw_polyline(rim_pts, Color(1.0, 0.92, 0.68, 0.55), 1.8, true)

		# 2. Soft Organic Layered Sumi-e Ink Mist Wisps (smooth feathered ellipses, no boxy rects)
		for ci in range(5):
			var cy: float = h * (0.16 + float(ci) * 0.085)
			var drift: float = sin(_t * (0.20 + float(ci) * 0.05) + float(ci) * 1.9) * w * 0.035
			var cx: float = w * (0.18 + float(ci) * 0.16) + drift
			var rx: float = w * (0.14 + float(ci % 2) * 0.06)
			var ry: float = h * (0.014 + float(ci % 3) * 0.005)
			for layer_i in range(3):
				var sc: float = 1.0 + float(layer_i) * 0.45
				var oval := PackedVector2Array()
				for oi in range(24):
					var oa: float = float(oi) * TAU / 24.0
					oval.append(Vector2(cx + cos(oa) * rx * sc, cy + sin(oa) * ry * sc))
				draw_colored_polygon(oval, Color(0.16, 0.20, 0.27, 0.065 / float(layer_i + 1)))

		# 2b. Delicate Silhouette of Autumn Maple Branch framing top-left corner
		var br_col := Color(0.035, 0.040, 0.055, 0.92)
		var b_p0 := Vector2(pad, h * 0.14)
		var b_p1 := Vector2(w * 0.11, h * 0.19)
		var b_p2 := Vector2(w * 0.21, h * 0.15)
		var b_p3 := Vector2(w * 0.15, h * 0.25)
		draw_line(b_p0, b_p1, br_col, 4.5, true)
		draw_line(b_p1, b_p2, br_col, 2.8, true)
		draw_line(b_p1, b_p3, br_col, 2.2, true)
		var maple_clusters: Array[Vector2] = [
			Vector2(w * 0.07, h * 0.155),
			Vector2(w * 0.125, h * 0.175),
			Vector2(w * 0.175, h * 0.158),
			Vector2(w * 0.21, h * 0.148),
			Vector2(w * 0.145, h * 0.245),
			Vector2(w * 0.095, h * 0.215),
		]
		for mi in range(maple_clusters.size()):
			var mc_pt: Vector2 = maple_clusters[mi]
			var sway: float = sin(_t * 1.1 + float(mi) * 0.9) * 3.0
			for li in range(5):
				var la: float = float(li) * 1.25 + float(mi) * 0.5
				var lpt := mc_pt + Vector2(cos(la) * 14.0 + sway, sin(la) * 9.0)
				var ldir := Vector2(cos(la), sin(la))
				var lperp := Vector2(-ldir.y, ldir.x)
				var lsz: float = 8.5 if (li % 2 == 0) else 6.5
				var mleaf := PackedVector2Array([
					lpt + ldir * lsz,
					lpt + lperp * lsz * 0.5,
					lpt - ldir * lsz * 0.7,
					lpt - lperp * lsz * 0.5,
				])
				draw_colored_polygon(mleaf, Color(0.72, 0.19, 0.16, 0.55 if li % 2 == 0 else 0.36))

		# 3. Layered Sumi-e Distant Mountain Silhouettes along bottom 42%
		var far_pts := PackedVector2Array([
			Vector2(0.0, h),
			Vector2(0.0, h * 0.72),
			Vector2(w * 0.12, h * 0.63),
			Vector2(w * 0.24, h * 0.69),
			Vector2(w * 0.38, h * 0.59),
			Vector2(w * 0.50, h * 0.66),
			Vector2(w * 0.64, h * 0.57),
			Vector2(w * 0.79, h * 0.67),
			Vector2(w * 0.91, h * 0.60),
			Vector2(w, h * 0.66),
			Vector2(w, h),
		])
		draw_colored_polygon(far_pts, Color(0.062, 0.078, 0.108, 0.62))

		var near_pts := PackedVector2Array([
			Vector2(0.0, h),
			Vector2(0.0, h * 0.80),
			Vector2(w * 0.16, h * 0.74),
			Vector2(w * 0.31, h * 0.81),
			Vector2(w * 0.48, h * 0.76),
			Vector2(w * 0.68, h * 0.82),
			Vector2(w * 0.84, h * 0.73),
			Vector2(w, h * 0.78),
			Vector2(w, h),
		])
		draw_colored_polygon(near_pts, Color(0.032, 0.038, 0.054, 0.88))

		# 4. Subtle Distant Myojin Shrine Torii Silhouette with upturned curved kasagi beam on right ridge
		var tx: float = w * 0.845
		var ty: float = h * 0.738
		var ts: float = clampf(h * 0.082, 46.0, 82.0)
		var torii_col := Color(0.28, 0.095, 0.085, 0.65)
		draw_line(Vector2(tx - ts * 0.44, ty), Vector2(tx - ts * 0.38, ty - ts * 0.86), torii_col, 4.8, true)
		draw_line(Vector2(tx + ts * 0.44, ty), Vector2(tx + ts * 0.38, ty - ts * 0.86), torii_col, 4.8, true)
		var kasagi := PackedVector2Array([
			Vector2(tx - ts * 0.78, ty - ts * 0.96),
			Vector2(tx - ts * 0.42, ty - ts * 0.88),
			Vector2(tx, ty - ts * 0.86),
			Vector2(tx + ts * 0.42, ty - ts * 0.88),
			Vector2(tx + ts * 0.78, ty - ts * 0.96),
		])
		draw_polyline(kasagi, torii_col, 5.8, true)
		draw_line(Vector2(tx - ts * 0.58, ty - ts * 0.66), Vector2(tx + ts * 0.58, ty - ts * 0.66), torii_col, 3.6, true)
		draw_line(Vector2(tx, ty - ts * 0.86), Vector2(tx, ty - ts * 0.66), torii_col, 4.0, true)

		# 5. Subtle Sumi-e Katana Diagonal Hairline Sheen behind title
		var slash_a := Vector2(w * 0.24, h * 0.46)
		var slash_b := Vector2(w * 0.76, h * 0.24)
		draw_line(slash_a, slash_b, Color(0.84, 0.70, 0.42, 0.075), 1.5, true)

		# 6. Drifting Vermilion Maple Petals & Pale Gold Moon-Motes
		for p: Dictionary in _petals:
			var px: float = float(p["x"]) * w
			var py: float = float(p["y"]) * h
			var ps: float = float(p["sz"])
			if bool(p["is_gold"]):
				var ga: float = 0.22 + 0.18 * sin(_t * 2.2 + float(p["phase"]))
				draw_circle(Vector2(px, py), ps * 0.42, Color(0.98, 0.86, 0.56, ga))
			else:
				var rot: float = float(p["rot"])
				var dir := Vector2(cos(rot), sin(rot))
				var perp := Vector2(-dir.y, dir.x)
				var leaf := PackedVector2Array([
					Vector2(px, py) + dir * ps,
					Vector2(px, py) + perp * ps * 0.46,
					Vector2(px, py) - dir * ps * 0.85,
					Vector2(px, py) - perp * ps * 0.46,
				])
				draw_colored_polygon(leaf, Color(0.84, 0.24, 0.19, 0.48))

		# 7. Crisp Gold Corner Frame Brackets (matches SumieCornerOrnament)
		var arm: float = 26.0
		var bc := Color(0.84, 0.70, 0.42, 0.52)
		var bc_inner := Color(0.84, 0.70, 0.42, 0.18)
		# Top-Left
		draw_line(Vector2(pad, pad), Vector2(pad + arm, pad), bc, 2.0, true)
		draw_line(Vector2(pad, pad), Vector2(pad, pad + arm), bc, 2.0, true)
		# Top-Right
		draw_line(Vector2(w - pad, pad), Vector2(w - pad - arm, pad), bc, 2.0, true)
		draw_line(Vector2(w - pad, pad), Vector2(w - pad, pad + arm), bc, 2.0, true)
		# Bottom-Left
		draw_line(Vector2(pad, h - pad), Vector2(pad + arm, h - pad), bc, 2.0, true)
		draw_line(Vector2(pad, h - pad), Vector2(pad, h - pad - arm), bc, 2.0, true)
		# Bottom-Right
		draw_line(Vector2(w - pad, h - pad), Vector2(w - pad - arm, h - pad), bc, 2.0, true)
		draw_line(Vector2(w - pad, h - pad), Vector2(w - pad, h - pad - arm), bc, 2.0, true)
		# Subtle outer hairline border
		draw_rect(Rect2(pad + 6.0, pad + 6.0, w - (pad + 6.0) * 2.0, h - (pad + 6.0) * 2.0), bc_inner, false, 1.0)

	## Bespoke Map Studio Drafting Splash:
	## Celestial Topographic Contour Rings, Rotating Drafting Compass, Perspective Sandtable Grid,
	## 180-deg Symmetry Axes, Tenshu Terrace & Gate/Trigger-Link Architectural Silhouettes, and Ruler Corner Brackets.
	func _draw_editor_artwork(w: float, h: float) -> void:
		var pad: float = 24.0
		var cyan_dim := Color(0.32, 0.74, 0.86, 0.14)
		var cyan_mid := Color(0.42, 0.84, 0.96, 0.34)
		var gold_dim := Color(0.88, 0.74, 0.44, 0.22)
		var gold_mid := Color(0.96, 0.82, 0.48, 0.56)

		# 1. Perspective Topographic Sandtable Blueprint Grid (lower 54%)
		var horizon_y: float = h * 0.48
		var vanish_x: float = w * 0.5
		for gi in range(1, 10):
			var frac: float = pow(float(gi) / 9.0, 1.65)
			var gy: float = lerpf(horizon_y, h - pad, frac)
			var ga: float = lerpf(0.03, 0.15, frac)
			draw_line(Vector2(pad, gy), Vector2(w - pad, gy), Color(0.32, 0.76, 0.88, ga), 1.0, true)
		for vi in range(-7, 8):
			var bx: float = vanish_x + float(vi) * (w * 0.125)
			var tx: float = vanish_x + float(vi) * (w * 0.032)
			var is_axis: bool = (vi == 0)
			var col: Color = Color(0.92, 0.78, 0.44, 0.24) if is_axis else Color(0.32, 0.76, 0.88, 0.095)
			draw_line(Vector2(tx, horizon_y), Vector2(bx, h - pad), col, 1.5 if is_axis else 1.0, true)
		# Horizontal 180-deg symmetry axis line
		draw_line(Vector2(w * 0.14, h * 0.69), Vector2(w * 0.86, h * 0.69), Color(0.92, 0.78, 0.44, 0.18), 1.3, true)

		# 2. Top-Center Celestial Drafting Compass & Undulating Topographic Contour Rings
		var comp_c := Vector2(w * 0.5, h * 0.215)
		var comp_r: float = clampf(h * 0.115, 64.0, 124.0)
		var pulse: float = 1.0 + 0.025 * sin(_t * 1.3)
		for ring_i in range(14):
			var frac: float = float(ring_i) / 13.0
			var rr: float = comp_r * (0.85 + frac * 2.15) * pulse
			var alpha: float = pow(1.0 - frac, 2.1) * 0.030
			draw_circle(comp_c, rr, Color(0.36, 0.78, 0.90, alpha))

		# Undulating topographic contour loops (等高线)
		for ci in range(5):
			var base_rx: float = comp_r * (1.28 + float(ci) * 0.44)
			var base_ry: float = comp_r * (0.72 + float(ci) * 0.24)
			var pts := PackedVector2Array()
			var segs: int = 56
			for si in range(segs + 1):
				var a: float = float(si) * TAU / float(segs)
				var wobble: float = 1.0 + 0.065 * sin(a * 3.0 + float(ci) * 1.1 + _t * 0.15) + 0.035 * cos(a * 5.0 - float(ci) * 0.7)
				pts.append(comp_c + Vector2(cos(a) * base_rx * wobble, sin(a) * base_ry * wobble))
			var ca: float = 0.24 - float(ci) * 0.036
			draw_polyline(pts, Color(0.38, 0.82, 0.92, maxf(0.05, ca)), 1.25 if ci % 2 == 0 else 0.9, true)

		# Outer compass rings & degree ticks
		draw_arc(comp_c, comp_r, 0.0, TAU, 64, cyan_mid, 1.6, true)
		draw_arc(comp_c, comp_r * 0.84, 0.0, TAU, 56, gold_dim, 1.1, true)
		for ti in range(36):
			var ang: float = float(ti) * TAU / 36.0
			var is_cardinal: bool = (ti % 9 == 0)
			var is_major: bool = (ti % 3 == 0)
			var r0: float = comp_r * (0.82 if is_cardinal else (0.90 if is_major else 0.94))
			var r1: float = comp_r * (1.06 if is_cardinal else 1.0)
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(comp_c + dir * r0, comp_c + dir * r1, gold_mid if is_cardinal else cyan_mid, 1.8 if is_cardinal else 1.0, true)

		# Slowly rotating 8-point drafting compass star needle
		var rot_a: float = _t * 0.14
		for ki in range(4):
			var ang: float = rot_a + float(ki) * (PI * 0.5)
			var d := Vector2(cos(ang), sin(ang))
			var p_n := Vector2(-d.y, d.x)
			var tip_r: float = comp_r * (0.78 if ki % 2 == 0 else 0.58)
			var base_w: float = comp_r * 0.09
			var poly := PackedVector2Array([
				comp_c + d * tip_r,
				comp_c + p_n * base_w,
				comp_c - d * (tip_r * 0.22),
				comp_c - p_n * base_w,
			])
			draw_colored_polygon(poly, Color(0.95, 0.82, 0.48, 0.26 if ki % 2 == 0 else 0.14))
			draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), gold_mid if ki % 2 == 0 else cyan_dim, 1.1, true)
		draw_circle(comp_c, comp_r * 0.12, Color(0.04, 0.06, 0.09, 0.95))
		draw_arc(comp_c, comp_r * 0.12, 0.0, TAU, 24, gold_mid, 1.6, true)

		# 3. Layered Ink Ridges & Architectural Blueprint Silhouettes
		var far_ridge := PackedVector2Array([
			Vector2(0.0, h),
			Vector2(0.0, h * 0.71),
			Vector2(w * 0.14, h * 0.62),
			Vector2(w * 0.28, h * 0.68),
			Vector2(w * 0.44, h * 0.60),
			Vector2(w * 0.58, h * 0.66),
			Vector2(w * 0.75, h * 0.58),
			Vector2(w * 0.90, h * 0.64),
			Vector2(w, h * 0.69),
			Vector2(w, h),
		])
		draw_colored_polygon(far_ridge, Color(0.045, 0.072, 0.098, 0.58))

		# Left Architectural Blueprint: Stepped Tenshu Terrace + Stone Ramp + Elevation Callouts
		var lx: float = w * 0.165
		var ly: float = h * 0.72
		var ls: float = clampf(h * 0.11, 56.0, 112.0)
		var terrace_fill := Color(0.028, 0.046, 0.066, 0.86)
		var terrace_pts := PackedVector2Array([
			Vector2(lx - ls * 1.15, ly),
			Vector2(lx - ls * 0.75, ly - ls * 0.42),
			Vector2(lx - ls * 0.35, ly - ls * 0.42),
			Vector2(lx - ls * 0.15, ly - ls * 0.78),
			Vector2(lx + ls * 0.58, ly - ls * 0.78),
			Vector2(lx + ls * 0.76, ly - ls * 0.42),
			Vector2(lx + ls * 1.25, ly),
		])
		draw_colored_polygon(terrace_pts, terrace_fill)
		draw_polyline(terrace_pts, cyan_mid, 1.8, true)
		# Elevation callout vertical tick on terrace
		var el_x: float = lx - ls * 0.48
		draw_line(Vector2(el_x, ly), Vector2(el_x, ly - ls * 0.78), gold_dim, 1.1, true)
		draw_line(Vector2(el_x - 6.0, ly - ls * 0.78), Vector2(el_x + 6.0, ly - ls * 0.78), gold_mid, 1.4, true)
		# Spawn A glowing diamond marker on terrace top
		var sp_a := Vector2(lx + ls * 0.22, ly - ls * 0.92)
		_draw_diamond(sp_a, 8.5, Color(0.32, 0.88, 0.98, 0.82), Color(0.32, 0.88, 0.98, 0.24))

		# Right Architectural Blueprint: Myojin Torii + Mechanism Stone Gate + Golden Trigger-Link Arc
		var rx: float = w * 0.825
		var ry: float = h * 0.72
		var rs: float = clampf(h * 0.095, 50.0, 96.0)
		var gate_col := Color(0.86, 0.72, 0.42, 0.44)
		# Mechanism gate silhouette
		draw_rect(Rect2(rx - rs * 0.45, ry - rs * 0.84, rs * 0.16, rs * 0.84), Color(0.032, 0.048, 0.068, 0.88), true)
		draw_rect(Rect2(rx + rs * 0.29, ry - rs * 0.84, rs * 0.16, rs * 0.84), Color(0.032, 0.048, 0.068, 0.88), true)
		draw_rect(Rect2(rx - rs * 0.62, ry - rs * 0.96, rs * 1.24, rs * 0.14), Color(0.036, 0.054, 0.076, 0.90), true)
		draw_rect(Rect2(rx - rs * 0.45, ry - rs * 0.84, rs * 0.16, rs * 0.84), gate_col, false, 1.4)
		draw_rect(Rect2(rx + rs * 0.29, ry - rs * 0.84, rs * 0.16, rs * 0.84), gate_col, false, 1.4)
		draw_rect(Rect2(rx - rs * 0.62, ry - rs * 0.96, rs * 1.24, rs * 0.14), gate_col, false, 1.5)
		# Trigger zone diamond & glowing Bezier link arc to gate
		var trig_p := Vector2(rx - rs * 1.38, ry - rs * 0.12)
		var gate_p := Vector2(rx, ry - rs * 0.68)
		_draw_diamond(trig_p, 8.5, Color(0.96, 0.34, 0.28, 0.85), Color(0.96, 0.34, 0.28, 0.24))
		var arc_pts := PackedVector2Array()
		var ctrl_p := (trig_p + gate_p) * 0.5 + Vector2(0.0, -rs * 0.58)
		for ai in range(25):
			var u: float = float(ai) / 24.0
			var inv: float = 1.0 - u
			arc_pts.append(inv * inv * trig_p + 2.0 * inv * u * ctrl_p + u * u * gate_p)
		draw_polyline(arc_pts, Color(0.96, 0.80, 0.36, 0.62), 2.0, true)

		# 4. Drifting Cyan-Jade & Pale Gold Blueprint Motes
		for p: Dictionary in _petals:
			var px: float = float(p["x"]) * w
			var py: float = float(p["y"]) * h
			var ps: float = float(p["sz"])
			var ga: float = 0.20 + 0.18 * sin(_t * 2.0 + float(p["phase"]))
			if bool(p["is_gold"]):
				_draw_diamond(Vector2(px, py), ps * 0.55, Color(0.98, 0.86, 0.52, ga), Color(0.98, 0.86, 0.52, ga * 0.35))
			else:
				draw_circle(Vector2(px, py), ps * 0.36, Color(0.42, 0.88, 0.98, ga))

		# 5. Drafting Ruler Corner Frame Brackets
		var arm: float = 34.0
		var bc := Color(0.46, 0.84, 0.94, 0.58)
		var bc_gold := Color(0.88, 0.74, 0.44, 0.34)
		# Top-Left
		draw_line(Vector2(pad, pad), Vector2(pad + arm, pad), bc, 2.0, true)
		draw_line(Vector2(pad, pad), Vector2(pad, pad + arm), bc, 2.0, true)
		# Top-Right
		draw_line(Vector2(w - pad, pad), Vector2(w - pad - arm, pad), bc, 2.0, true)
		draw_line(Vector2(w - pad, pad), Vector2(w - pad, pad + arm), bc, 2.0, true)
		# Bottom-Left
		draw_line(Vector2(pad, h - pad), Vector2(pad + arm, h - pad), bc, 2.0, true)
		draw_line(Vector2(pad, h - pad), Vector2(pad, h - pad - arm), bc, 2.0, true)
		# Bottom-Right
		draw_line(Vector2(w - pad, h - pad), Vector2(w - pad - arm, h - pad), bc, 2.0, true)
		draw_line(Vector2(w - pad, h - pad), Vector2(w - pad, h - pad - arm), bc, 2.0, true)
		# Fine drafting ruler ticks along top & bottom border
		draw_rect(Rect2(pad + 6.0, pad + 6.0, w - (pad + 6.0) * 2.0, h - (pad + 6.0) * 2.0), bc_gold, false, 1.0)
		var tick_step: float = 48.0
		var tx_cur: float = pad + arm + 24.0
		while tx_cur < w - pad - arm - 24.0:
			draw_line(Vector2(tx_cur, pad + 6.0), Vector2(tx_cur, pad + 11.0), bc_gold, 1.0, true)
			draw_line(Vector2(tx_cur, h - pad - 6.0), Vector2(tx_cur, h - pad - 11.0), bc_gold, 1.0, true)
			tx_cur += tick_step

	func _draw_diamond(c: Vector2, r: float, stroke: Color, fill: Color) -> void:
		var pts := PackedVector2Array([
			c + Vector2(0.0, -r),
			c + Vector2(r, 0.0),
			c + Vector2(0.0, r),
			c + Vector2(-r, 0.0),
		])
		draw_colored_polygon(pts, fill)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), stroke, 1.4, true)


## Small circular ink-gold medallion showing the vector glyph for the current tip's topic.
class _TipWeaponGlyph extends Control:
	var _wid: StringName = &"straight"
	var _col: Color = UISumieArt.GOLD_BRIGHT

	func set_glyph(wid: StringName, col: Color) -> void:
		_wid = wid
		_col = col
		queue_redraw()

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.46
		draw_circle(c, r, Color(0.075, 0.088, 0.118, 0.94))
		draw_arc(c, r, 0.0, TAU, 36, Color(_col.r, _col.g, _col.b, 0.65), 1.6, true)
		draw_arc(c, r - 4.0, 0.0, TAU, 32, Color(_col.r, _col.g, _col.b, 0.22), 1.0, true)
		if _wid == &"katana":
			# Curved sumi-e katana silhouette
			var blade := PackedVector2Array([
				c + Vector2(-r * 0.52, r * 0.45),
				c + Vector2(-r * 0.15, r * 0.02),
				c + Vector2(r * 0.52, -r * 0.48),
				c + Vector2(r * 0.28, -r * 0.12),
				c + Vector2(-r * 0.36, r * 0.52),
			])
			draw_colored_polygon(blade, _col)
			draw_line(c + Vector2(-r * 0.44, r * 0.22), c + Vector2(-r * 0.18, r * 0.46), UISumieArt.GOLD_BRIGHT, 2.2, true)
		else:
			UISumieArt.draw_weapon_glyph(self, _wid, c, r * 0.64, _col)
