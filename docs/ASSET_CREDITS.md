# 资产来源、许可与署名清单（ASSET_CREDITS）

本项目《影刃 · Shadow Blade》P0 版本**未导入任何来源不明或无授权证明的第三方商业/网络资产**。项目内所有图片纹理、着色器、3D 网格及音频文件均为本次开发原创程序化生成，版权与使用许可清晰无争议。

## 1. 原创程序化纹理（assets/textures/）

| 文件路径 | 用途 | 作者 / 来源 | 许可证 |
|---|---|---|---|
| `assets/textures/icon.png` | 工程图标（残月与朱砂手裏剑） | 本项目原创（Python PIL 程序化生成） | 项目内原创（与工程一致） |
| `assets/textures/stone_floor_albedo.png` | 残月神社庭院大青石板反照率贴图（P0.7 精修） | 本项目原创（Python NumPy/PIL 程序化生成） | 项目内原创 |
| `assets/textures/stone_floor_normal.png` | 庭院大青石板法线贴图（P0.7 精修） | 本项目原创（高度场梯度程序化生成） | 项目内原创 |
| `assets/textures/stone_floor_roughness.png` | 庭院石板粗糙度贴图（P0.7 精修） | 本项目原创 | 项目内原创 |
| `assets/textures/stone_path_albedo.png` | 神社南北参道雕边御影石板反照率贴图 | 本项目原创（Python NumPy/PIL 程序化生成） | 项目内原创 |
| `assets/textures/stone_path_normal.png` | 神社参道石板法线贴图 | 本项目原创（高度场梯度程序化生成） | 项目内原创 |
| `assets/textures/outer_gravel_albedo.png` | 场外枯山水玄武碎石波浪耙纹贴图 | 本项目原创（Python NumPy/PIL 程序化生成） | 项目内原创 |
| `assets/textures/reflective_stone_albedo.png` | 反射石柱/外墙浅色月石反照率贴图（P0.7 精修） | 本项目原创 | 项目内原创 |
| `assets/textures/reflective_stone_normal.png` | 反射月石雕纹法线贴图（P0.7 精修） | 本项目原创 | 项目内原创 |
| `assets/textures/absorbing_stone_albedo.png` | 吸收型深色凿石屏反照率贴图（P0.7 精修） | 本项目原创 | 项目内原创 |
| `assets/textures/absorbing_stone_normal.png` | 吸收型石屏法线贴图（P0.7 精修） | 本项目原创 | 项目内原创 |
| `assets/textures/altar_rune_albedo.png` | 中央残月祭坛星宿法阵 RGBA 贴图（P0.7 精修） | 本项目原创 | 项目内原创 |
| `assets/textures/roof_tile_albedo.png` | 日式神社本瓦反照率贴图（P0.7 精修） | 本项目原创 | 项目内原创 |
| `assets/textures/roof_tile_normal.png` | 日式本瓦筒瓦/板瓦凹凸法线贴图 | 本项目原创（高度场梯度程序化生成） | 项目内原创 |
| `assets/textures/maple_canopy_cluster.png` | 手绘水墨风五裂红枫树冠叶簇 RGBA 贴图 | 本项目原创（Python PIL 程序化绘制） | 项目内原创 |
| `assets/textures/maple_leaf_single.png` | 单枚五裂日式红枫叶 RGBA 贴图（粒子与落叶贴花） | 本项目原创（Python PIL 程序化绘制） | 项目内原创 |
| `assets/textures/ink_mist_cloud.png` | 流动水墨云雾 RGBA 无缝贴图 | 本项目原创（Python NumPy/PIL 程序化生成） | 项目内原创 |
| `assets/textures/ink_splatter.png` | 水墨飞溅击杀笔触 RGBA 贴图 | 本项目原创（Python PIL 程序化绘制） | 项目内原创 |
| `assets/textures/cloth_weave_albedo.png` | 忍者布料织纹贴图 | 本项目原创 | 项目内原创 |
| `assets/textures/ink_slash_tex.png` | 忍刀水墨笔触刀光 RGBA 贴图 | 本项目原创 | 项目内原创 |
| `assets/textures/bamboo_leaf_cluster.png` | 手绘水墨风竹林叶簇 RGBA 贴图（影流竹庭风摆树冠） | 本项目原创（Python PIL 程序化绘制） | 项目内原创 |
| `assets/textures/bamboo_leaf_single.png` | 单枚水墨竹叶 RGBA 贴图（竹庭落叶贴花） | 本项目原创（Python PIL 程序化绘制） | 项目内原创 |
| `assets/textures/char/*_{albedo,normal}.png` | 9 套角色 PBR 材质贴图（麻布/青海波锦缎/漆甲威丝/人字竹编/顺滑发丝/狼毛鸦羽/旧布绷带/锤纹锈铁/鎏金雕纹，共 18 张 512×512） | 本项目原创（Python NumPy/PIL 程序化生成） | 项目内原创 |
| `assets/textures/char/faces/*.png` | 全 20 角色专属面部 UV 彩绘贴图 + 3 张高精白狐/般若/天狗面具贴图（共 23 张 512×512） | 本项目原创（Python NumPy/PIL 程序化绘制） | 项目内原创 |
| `assets/textures/portraits/*.png` | 全 20 角色 256×256 暗黑水墨圆章半身头像 + 20 份精确 3D 轮廓暗影剪影（共 40 张） | 本项目原创（Godot 4.7.2 Vulkan 3D 肖像棚拍 + Python 水墨月晕后处理） | 项目内原创 |

## 2. 原创程序化着色器与 3D 几何

| 文件路径 | 用途 | 作者 / 来源 | 许可证 |
|---|---|---|---|
| `shaders/sumie_character.gdshader` | 暗黑水墨三阶赛璐璐明暗与月光边缘光着色器 | 本项目原创 GLSL/GDShader | 项目内原创 |
| `shaders/sumie_outline.gdshader` | Inverted-Hull 墨线外描边通道着色器 | 本项目原创 GLSL/GDShader | 项目内原创 |
| `shaders/sumie_floor.gdshader` | 世界坐标噪声青苔/雨湿高光/墙根 AO 地面着色器 | 本项目原创 GLSL/GDShader | 项目内原创 |
| `shaders/sumie_foliage.gdshader` | Alpha 镂空风摆红枫树冠着色器 | 本项目原创 GLSL/GDShader | 项目内原创 |
| `shaders/sumie_mist.gdshader` | 双层逆向流动水墨云雾着色器 | 本项目原创 GLSL/GDShader | 项目内原创 |
| `shaders/sumie_slash.gdshader` | 水墨笔触挥刀刀光着色器 | 本项目原创 GLSL/GDShader | 项目内原创 |
| `scripts/world/shrine_mesh_kit.gd` | 可复用程序化日式神社建筑/飞檐瓦顶/明神鸟居/石灯笼/山石/红枫网格库 | 本项目原创 Godot SurfaceTool | 项目内原创 |
| `scripts/actors/ninja_mesh_kit.gd` | 忍者精雕躯干/弧面胸铠/折扇羽织/竹编斗笠/白狐面具/鬼角/肩甲网格库 | 本项目原创 Godot SurfaceTool | 项目内原创 |
| `scripts/projectiles/shuriken_mesh_kit.gd` | 全 11 式飞镖、落地拾取物与背挂装备的双材质精雕 3D 武器网格库 | 本项目原创 Godot SurfaceTool | 项目内原创 |
| `scripts/actors/ninja_visual.gd` | 数据驱动多皮肤忍者渲染器、双股惯性丝带飘带与外部 `.glb` 挂载位 | 本项目原创 Godot ArrayMesh / ImmediateMesh | 项目内原创 |
| `scripts/world/arena_builder.gd` | 残月神社建筑、鸟居、六角灯笼、红枫、枯山水外景与 1:1 碰撞体 | 本项目原创 Godot 程序化场景构建 | 项目内原创 |

## 3. 原创合成音频（assets/audio/）

全部为 Python NumPy 波形合成的 44.1kHz 16-bit 单声道 WAV 文件，未使用任何商业采样库：

- `step.wav` / `sprint_step.wav`：普通/冲刺脚步声
- `melee.wav`：忍刀挥斩破空与刀鸣
- `throw.wav`：飞镖投掷破空
- `wall_hit.wav`：飞镖撞击吸收石墙
- `ricochet.wav`：折影镖石面反弹金属清脆回响
- `block.wav`：普通格挡金铁交击
- `parry.wav`：完美格挡金钟清鸣
- `dodge.wav`：影步闪避风声
- `stagger.wav`：近战被弹反失衡音效
- `death.wav`：致命一击刀斩与太鼓低鸣
- `pickup.wav`：回收忍具金属轻响
- `ui_click.wav`：界面木梆点击声
- `round_start.wav` / `round_end.wav`：回合开始太鼓/结束铜锣
- `low_stamina.wav`：低体力/空弹药木击轻提示
- `ambience_shrine.wav`：6 秒无缝循环残月神社夜风氛围音
- `ambience_dojo.wav`：12 秒无缝循环竹庭清风、鹿威竹响与尺八五声音阶氛围音
- `bgm_skirmish.wav`：10.67 秒无缝循环阴旋调三味线与克制太鼓实战音轨
- `bgm_boss.wav`：7.68 秒无缝循环 125 BPM 疾走太鼓与锐利三味线终战音轨
- `sfx_chapter_stamp.wav`：湿墨扫幕与朱印太鼓落章音效
- `sfx_dialogue_tick.wav`：对话逐字木梆拟声（按角色音高动态变调）
- `sfx_kill_slowmo.wav`：终结一击低频下潜与忍刀鸣响慢镜音效

### 3.1 角色专属配音、11 式忍具音效与角斗场男音连杀播报（P0.9.10 新增，共 171 份）

全部采用本机 Windows 原生人声语音合成（`Microsoft David / Mark / Zira`）经 Python NumPy 工作室级 DSP 后期塑形（WSOLA 变调塑形、次八度胸腔共鸣、角色声学质感滤波、多抽头残月古社混响、太鼓铜锣叠加与角色专属物理拟音）生成，未导入任何第三方受版权限制的商用配音或采样库：

- `assets/audio/announcer/ann_*.wav`（9 份，44.1kHz 16-bit 单声道）：低沉气势男声角斗场连杀播报（`ann_first_blood` / `ann_double_kill` / `ann_triple_kill` / `ann_quadra_kill` / `ann_penta_kill` / `ann_unstoppable` / `ann_godlike` / `ann_shut_down` / `ann_double_ko`），含次八度厚重男音共鸣、残月大殿混响与递增太鼓/铜锣冲击层。
- `assets/audio/weapons/{throw,charge}_*.wav`（22 份，44.1kHz 16-bit 单声道）：全部 11 式忍具各自专属的普通发镖与满蓄力技破空/机械/灵术音效（直线镖/弧月镖/折影镖/回旋月刃/三连散镖/钢丝镖/裂影十字镖/双弧夹影镖/风魔重手里剑/悬月延时镖/墨烟苦无）。
- `assets/audio/voices/<skin_id>/{move,throw,charge,guard,parry,death,select}.wav`（20 角色 × 7 动作 = 140 份，24kHz 16-bit 单声道）：覆盖全部 20 位角色（影流 5 / 武道 5 / 鬼神 5 / 奇门 5），每位角色拥有独立人声性别/音色塑形与标志性拟音母题（如绯樱油纸伞樱铃、孤笠酒葫芦、赤备重铠甲叶、盲剑居合刀鞘、赤牙修罗铁啸、雷鸣雷鼓电弧、虚无僧尺八禅音、白莲神乐铃、金刚禅珠梵钟、夜叉铁枷锁链等）。
- **替换接口说明**：`CombatVoiceDirector`（`scripts/world/combat_voice_director.gd`）严格按 `res://assets/audio/voices/<skin_id>/<action>.wav`、`res://assets/audio/weapons/{throw,charge}_<weapon_id>.wav` 与 `res://assets/audio/announcer/ann_<id>.wav` 路径懒加载，未来若接入真人中文/日语配音演员录音，直接替换同名 `.wav` 文件即可零代码生效。

## 4. 字体说明

- `scripts/ui/game_ui.gd` 优先加载 `res://assets/fonts/` 下的项目字体；未放入打包字体时，仅在运行期读取用户本机已安装的系统字体（Windows `msyh.ttc` / `simhei.ttf` 或 Linux `NotoSansCJK-Regular.ttc`），**未复制或再分发任何操作系统商业字体文件**。
- 如需打包独立跨平台发布版本，建议下载 SIL Open Font License 1.1 授权的 Google `NotoSansSC-Regular.ttf` 放入 `assets/fonts/` 并在本文件补充署名。

## 5. 实机截图证据（docs/screenshots/）

以下截图全部由 Godot 4.7.2 在真实 Forward+ Vulkan 图形环境中运行 `Main.tscn` 直接渲染保存（非概念图或外部拼图）：
- `docs/screenshots/01_main_menu.png`（1920×1080 主菜单与残月神社实景）
- `docs/screenshots/02_weapon_select.png`（1920×1080 战前选镖）
- `docs/screenshots/03_combat_arena.png`（1920×1080 实战画面与弹道/HUD）
- `docs/screenshots/04_perfect_parry.png`（1920×1080 完美格挡金白冲击环与反射）
- `docs/screenshots/05_round_result.png`（1920×1080 回合结算与死因提示）
- `docs/screenshots/06_hud_720p.png`（1280×720 分辨率适配验证）
