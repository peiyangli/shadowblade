# 影刃 · Shadow Blade

版本：P0.9.30 | 2026-12-02 | 状态：9 张非同质化暗黑水墨 3D 竞技场（含 3D 高低地《天守石阶台》与三张暗夜迷雾潜行大地图）+ 独立《自由演武场 · 演武道场》、极简 4 键零长按独立施放（`E` 普镖/触发与 `Q` 自动聚力分离，支持自定义改键与原生双摇杆手柄）与「影流四式」4 段忍刀连斩、12 式特色飞镖（含新版自动收回/自动飞钩钢丝镖）、本地「忍道生涯」战绩与 10 项篆印成就、2.5 秒绝杀慢镜复盘、古旧草纸动态水墨《影流秘卷》、可选双卷 7 幕剧情《影流试炼》、三档公平 AI（含高地抢点与突进续连）、全 20 角色 PBR 精雕模型与特色配音、A2 特效对象池化 / A3 MultiMesh 合批及模块化架构已全部通过 **160/160（100% 全绿）** 自动化与实机 GPU 验证

本项目为可重复游玩的单机 3D 暗黑水墨忍者动作对决游戏（Godot `4.7.2-stable`），完整实现 9 张非同质化 3D 竞技场（残月神社、鬼邸障子屋、无边断桥、镜冰寒潭、朔风裂谷、天守石阶台 3D 高低地、以及幽影竹林 / 绯影大殿 / 雾港夜街三张暗夜迷雾大地图）、极简 4 键零长按独立操作、一击毙命公平规则、「影流四式」4 段忍刀连斩、12 式特色飞镖与 `Q` 键独立聚力技、战前 8 项属性「忍道配点」、6 款「残月降符」随机灵符、多阵营大规模多人对战（最高 20 人 / 10 阵营）及 **160 项全量自动化测试（100% PASS）**。

## 已锁定方向

- Godot 4.x 稳定版（实测 `4.7.2-stable`）、强类型 GDScript、PC 键鼠、俯视角 3D、单机优先并预留联机。
- 一张地图「残月神社」，两名忍者（玩家「无名之影」与 AI「赤牙」），三种可选弹道（直线镖、弧月镖、折影镖），左键投掷、右键朝鼠标方向格挡（300ms 完美弹反）、闪避与体力规则；全回合落地飞镖可持久回收。
- 无生命值；所有有效致命命中直接死亡。侦察、试探、快速交锋、重整。
- 暗黑水墨风格化 3D。画面与操作体验是交付要求，不是后续可选项。
- P0 不实现养成、忍术技能栏、陷阱、混战、联网、战斗续档、复杂视野迷雾、跨层攻击或完整回放；这些保留为后续方向。

## 使用方式

1. 建立空项目文件夹，例如 `shadow_blade`，或使用现有 Godot 工程。
2. 解压本包，将文件复制到工程根目录（保持 docs/、prompts/ 目录结构）。
3. 安装一个 Godot 4.x 稳定版本；让编码 AI 识别本机实际版本并记录，不要求追逐最新版。准备可合法使用的美术/音频资产（若有）。
4. 用 Codex、Claude Code 等打开工程目录。复制 `PROMPT.md` 整份内容作为启动任务。
5. AI 应按 P0-A → P0-B → P0-C → P0-D 推进，每阶段运行验证并记录 `docs/IMPLEMENTATION_STATUS.md`。若需要单独迭代，可使用 `prompts/` 中相应提示词。
6. 用 Godot 编辑器打开 `project.godot`，运行主场景，在真实图形环境检查画面、声音和手感。以 `docs/07_ACCEPTANCE_TESTS.md` 为最终验收依据。

## 文件索引与优先级

| 文件 | 内容 |
|---|---|
| AGENTS.md | AI 执行约束、质量门槛、冲突处理 |
| PROMPT.md | 一次性启动提示词 |
| docs/01_P0_GAME_DESIGN.md | 产品范围、玩家流程、UI 与回合规则 |
| docs/02_COMBAT_SPEC.md | 状态、体力、输入、碰撞与命中结算 |
| docs/03_PROJECTILE_SPEC.md | 三类弹道、反弹与回收规则 |
| docs/04_ARENA_ART_GUIDE.md | 地图坐标、镜头、美术、动画、VFX、音频 |
| docs/05_AI_DESIGN.md | AI 感知、决策、反应与导航 |
| docs/06_TECH_ARCHITECTURE.md | Godot 工程、配置、运行与测试 |
| docs/07_ACCEPTANCE_TESTS.md | 自动化/人工验收用例及发布条件 |
| docs/08_DEVELOPMENT_PLAN.md | 分阶段交付、报告与风险 |
| docs/IMPLEMENTATION_STATUS.md | 当前工程实现进度、实测日志、调参与验收状态 |
| docs/ASSET_CREDITS.md | 原创程序化资产与字体/截图许可记录 |
| prompts/ | 四阶段独立开发提示词 |

规范冲突时：AGENTS 的工程约束优先；具体玩法以 02/03 为准，地图和表现以 04 为准，流程以 01 为准，验收以 07 为准。之前的完整游戏策划只作为远期方向，不覆盖本 P0 基线。所有数值都是初始测试参数，允许有依据地调优并记录变更；一击毙命、P0 范围和公平性不得自行改变。

## 运行与测试方式（已实现可运行工程）

- **引擎版本**：Godot `4.7.2-stable`（Forward+，强类型 GDScript，60Hz 固定物理模拟）。
- **直接游玩（推荐）**：
  1. 用 Godot 4.7.2 编辑器打开 `project.godot`，按 **F5** 启动完整流程（主菜单 → 战前选镖 → 残月神社 1v1 决斗 → 结算与再战）。
  2. 也可在编辑器中打开 `scenes/arena/Arena.tscn` 按 **F6** 单独查看和调试残月神社场景。
  3. 命令行直接启动游戏（Windows 示例，支持 `-- --unlock-weapons` 临时解锁全 12 式飞镖 / `-- --unlock-all` 临时解锁全飞镖与全 20 角色，不覆盖本地存档）：
     ```sh
     D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe --path D:\works\shadowblade -- --unlock-weapons
     ```
  4. **独立命令行启动《造境 · 地图工坊》**（不从正式游戏主菜单进入，带专属制图水墨启动页与分阶段后台加载，保留 `F5` 一键试玩）：
     ```sh
     # 开发环境（Godot 命令行）：
     D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe --path D:\works\shadowblade -- editor
     # 或导出后的独立 Release 程序：
     ShadowBlade.exe editor
     # 同样兼容 --editor / --map-editor
     ```
- **核心操作（极简 4 键零长按 · E/Q 独立施放 · 支持自定义改键与双摇杆手柄）**：`WASD` / 左摇杆移动、`鼠标` / 右摇杆 360° 瞄准、`左键` / `RB·X` 施展「影流四式」4 段忍刀连斩（出手自带斩反/劫镖）、`右键` / `LB·A` 朝移动/朝向方向突进（前 3 段连斩后突进 0.35s 内接左键无缝续连）、`E` / `RT·B` 独立投掷普通飞镖（瞬发带磕镖窗口）与空中提前触发（裂影/悬月空中按 `E` 引爆/齐射；钢丝镖 `E` 普镖到点或再按 `E` 自动高速收回）、`Q` / `LT·Y` 独立自动聚力释放专属聚力技（零长按，满蓄自动击发；聚力中按 `Q` / `右键` / `左键` / `E` 瞬时取消；钢丝镖 `Q` 聚力到点或途中按 `E`/`Q` 直接影索飞钩）、回合/整场结算按 `R` 键回看 2.5s 绝杀慢镜复盘、演武道场按 `R` 重置站位、`Esc` / `Start` 暂停与翻阅《影流秘卷》、`Tab` 展开完整比分板、`F3` 开关调试视图（默认关闭）。
- **编译打包 Windows 独立 `.exe`（单文件 Release）**：
  ```sh
  D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path D:\works\shadowblade --export-release "Windows Desktop" D:\works\shadowblade\builds\windows\ShadowBlade.exe
  ```
- **运行自动化验收测试（160 项全绿：核心战斗/12 式武器/E·Q 独立施放/新版钢丝镖/配点/降符/9 图/角色/剧情/手感/配音/多人大地图/暗夜迷雾/秘卷/高低地/对象池与合批/改键手柄/生涯成就/绝杀复盘）**：
  ```sh
  D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --headless --path D:\works\shadowblade --script res://tests/run_tests.gd
  ```
- **运行真实 GUI 截图、帧率与连续 10 场稳定性验证**：
  ```sh
  D:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe --path D:\works\shadowblade --script res://tests/run_gui_verify.gd
  ```
- 完整测试记录、实测性能数据与实机截图请查看 [docs/IMPLEMENTATION_STATUS.md](docs/IMPLEMENTATION_STATUS.md) 与 [docs/ASSET_CREDITS.md](docs/ASSET_CREDITS.md)。
