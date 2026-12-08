# 10 · 地图编辑器与自定义地图系统设计文档（已审核基线）

版本：v1.0 | 适用引擎：Godot `4.7.2-stable` | 关联模块：`MapDefinition`、`TerrainHeightfield`、`ArenaGeometry`、`ArenaNavGraph`、`ArenaBuilder`、`MapTriggerRuntime`、`MatchController`、`MapFileSerializer`

---

## 1. 设计目标与核心约束

本设计旨在为《影刃 · Shadow Blade》提供完整的地图创作、地形雕刻、机关触发器、受限脚本与文件存取体系，同时严守 `AGENTS.md` 核心约束：

1. **单一真相与 60Hz 权威模拟**：编辑器与正式战斗共用同一套 `MapDefinition` 数据、`TerrainHeightfield` 高度场与 `ArenaGeometry` 碰撞/坡度/弹道算法。
2. **玩家与 AI 绝对公平**：梯度不可通行区、高度差视野、动态开关机关、危险区预警对玩家与 AI 生效规则完全一致；AI 的 `ArenaNavGraph` 自动感知地形坡度与机关状态变化。
3. **统一死亡结算与确定性**：所有触发器与脚本动作均经由 `MatchController` 在 60Hz 固定 tick 管线内执行，严禁绕过统一结算流程；随机数严格绑定 `MatchController.rng`。
4. **文件安全沙盒**：外部 `.sbmap` 地图文件采用纯 JSON + GZIP/Base64 压缩字节块存储，**严禁反序列化任意 Godot Object 或动态加载外部 GDScript**，彻底杜绝分享地图带来的任意代码执行与压缩炸弹风险。
5. **向后兼容**：现有 9 张官方竞技场与演武道场（`.tres`）零改动保持 100% 兼容，未启用连续高度场的地图继续走原有零开销快路径。

---

## 2. 总体架构

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    MapEditorScene（后续独立编辑器场景）                   │
│  尺寸/主题配置 │ 高度场画刷(隆起/陷入/平滑/整平/斜坡) │ 预置物体 │ 触发器  │
└───────────────────────────────────┬─────────────────────────────────────┘
                                    ▼
┌─────────────────────────────────────────────────────────────────────────┐
│                     MapDefinition（单一地图数据资产）                     │
│  • 空间边界：arena_shape / half_size / circle_radius                     │
│  • 连续地形：TerrainHeightfield（heights / surfaces / max_slope / water） │
│  • 预置布局：obstacles / breakable_walls / elevated_zones / ramps /      │
│             water_zones / sight_occluders / ambient_triggers / spawns    │
│  • 机关逻辑：trigger_zones / map_triggers(ECA) / map_script / custom_vars│
└───────────────┬─────────────────────────────────────────┬───────────────┘
                ▼                                         ▼
┌───────────────────────────────┐         ┌───────────────────────────────┐
│   MapFileSerializer & 校验器   │         │       60Hz 战斗运行时底座      │
│  • user://maps/*.sbmap 读写    │         │  • ArenaGeometry（高度/坡度）  │
│  • GZIP+Base64 压缩与防炸弹校验 │         │  • ArenaNavGraph（坡度寻路）   │
│  • MapValidator 连通性/合法性  │         │  • ArenaBuilder（分块水墨地形） │
│  • 自动缩略图 .png + 大厅热加载 │         │  • MapTriggerRuntime（ECA机关）│
└───────────────────────────────┘         └───────────────────────────────┘
```

---

## 3. 核心数据模型

### 3.1 地图尺寸与基础配置
- 支持矩形（`&"box"`）与圆形（`&"circle"`）边界。
- 尺寸范围：`10m × 10m`（`half_size = (5, 5)`）至 `96m × 96m`（`half_size = (48, 48)`）。
- 支持调整尺寸时按中心锚点裁剪/扩展高度场，保留中心区域雕刻内容。

### 3.2 连续高度场资源 `TerrainHeightfield` (`scripts/core/terrain_heightfield.gd`)
| 字段 | 类型 | 说明 |
|---|---|---|
| `enabled` | `bool` | 是否启用连续高度场（默认 `false`，保持旧地图零开销） |
| `cell_size` | `float` | 网格采样间距，默认 `0.5m`（范围 `0.25m–2.0m`） |
| `grid_w`, `grid_h` | `int` | 网格顶点数，硬上限 `grid_w * grid_h <= 65536` |
| `origin` | `Vector2` | 高度场世界坐标左上角起点（默认 `-half_size`） |
| `min_height`, `max_height` | `float` | 高度钳制范围（默认 `-4.0m` 至 `+8.0m`） |
| `heights` | `PackedFloat32Array` | 行优先顶点高度数组（`y = 0` 为基准面） |
| `surfaces` | `PackedByteArray` | 顶点地表材质 ID（0=石板、1=草地、2=泥土、3=冰面、4=浅水、5=木栈） |
| `max_walkable_slope_deg` | `float` | 最大可行走坡度角（默认 `35.0°`，允许范围 `15°–60°`） |
| `water_level` | `float` | 水位高度（默认 `-0.6m`，低于此高度且无桥面覆盖的区域视为深水不可步行） |
| `cliff_reflective` | `bool` | 陡峭峭壁（超梯度面）是否支持飞镖反弹（默认 `true`） |

**内建画刷操作 API**（供编辑器实时调用与自动化测试复用）：
- `apply_brush_raise(center, radius, strength, falloff)` / `apply_brush_lower(...)`
- `apply_brush_flatten(center, radius, strength, target_height, falloff)`
- `apply_brush_smooth(center, radius, strength)`
- `apply_brush_ramp(start_pt, end_pt, width, clamp_to_max_slope)`
- `apply_brush_terrace(center, radius, strength, step_height)`
- `paint_surface(center, radius, surface_id)`
- 全部画刷支持返回**脏区矩形 `Rect2i`**（仅局部刷新受影响的地形渲染块与快照差分 Undo/Redo）。

### 3.3 触发区与 ECA 触发器结构
在 `MapDefinition` 新增：
- `trigger_zones: Array[Dictionary]`：
  - `{ "id": StringName, "center": Vector2, "size": Vector2, "radius": float, "shape": &"box"|&"circle" }`
- `map_triggers: Array[Dictionary]`（L1 可视化 ECA 触发器）：
  - `id`: 唯一标识
  - `enabled`: 初始启用状态
  - `once`: 是否仅触发一次
  - `cooldown_ticks`: 冷却 tick 数
  - `event`: `{ "type": &"on_round_start"|&"on_tick_interval"|&"on_actor_enter_zone"|&"on_actor_exit_zone"|&"on_projectile_hit_zone"|&"on_breakable_destroyed"|&"on_actor_killed"|&"on_var_changed", ...params }`
  - `conditions`: `Array[Dictionary]`（`var_compare` / `actor_team` / `alive_count` / `tick_range`）
  - `actions`: `Array[Dictionary]`（`set_obstacle_active` / `set_var` / `add_var` / `spawn_relic` / `teleport_actor` / `show_banner` / `hazard_strike` / `toggle_wind` / `play_sfx` / `award_round_win`）
- `map_script: String`：L2 受限沙盒脚本源码（Phase 4 落地执行器，本阶段先纳入数据结构与序列化保留）。
- `custom_vars: Dictionary`：地图初始全局变量。

---

## 4. 梯度（坡度）限制与全链路物理规范（工程审核修正版）

### 4.1 数学定义
- **高度采样**：双线性插值 `sample_height(pt: Vector2) -> float`。
- **梯度计算**：使用半格中心差分 $\Delta = \text{cell\_size} \times 0.5$：
  $$\frac{\partial h}{\partial x} = \frac{h(x+\Delta, z) - h(x-\Delta, z)}{2\Delta}, \quad \frac{\partial h}{\partial z} = \frac{h(x, z+\Delta) - h(x, z-\Delta)}{2\Delta}$$
- **坡度角**：$\theta = \arctan\left(\sqrt{\left(\frac{\partial h}{\partial x}\right)^2 + \left(\frac{\partial h}{\partial z}\right)^2}\right)$。
- **地形法线**：$\vec{n} = \text{normalize}\left(-\frac{\partial h}{\partial x}, 1.0, -\frac{\partial h}{\partial z}\right)$。

### 4.2 审核修正：桥面/高台优先覆写规则
- 当玩家或 AI 处于离散 `elevated_zones` 或 `ramps`（例如架在深潭或陷坑上的木栈桥/石阶）之上时：
  - `get_ground_height(pt)` 取 `max(heightfield_h, discrete_h)`；
  - 若离散桥面高于底层高度场，则**豁免底层高度场的坡度阻挡与 `water_level` 水体阻挡**，确保跨谷栈桥与天守石阶可正常通行。

### 4.3 审核修正：移动阻挡、沿坡切向滑动与脱困机制
在 `ArenaGeometry.move_circle_slide()` 中：
1. 合法步进判定：候选点及周向 4 点（`±r_e`）均须满足 `abs(ch - prev_h) <= MAX_STEP_HEIGHT`、`is_slope_walkable(p)` 且不落入深水（`ignore_water == false` 时）。
2. **切向滑动**：当直接前进受超梯度地形阻挡时，优先沿局部坡度等高线切向量 $\vec{t} = \text{normalize}(-\nabla h_z, \nabla h_x)$ 投影滑动，次选 X/Z 轴向滑动，保证角色贴着山坡移动时丝滑不卡顿。
3. **脱困兜底**：若角色因动态地形抬升等原因已处于非法陡坡，允许向**梯度下降（更平缓）方向**移动以脱离卡死，但严禁继续向更陡处攀爬。
4. **钢丝飞钩规则**：`ignore_cliffs = true` 允许凌空飞越陡坡与深潭，但目标落点必须处于可站立区域。

### 4.4 3D 弹道、射线拾取与 AI 导航联动
- **3D 射线拾取 (`raycast_ground`)**：对高度场执行固定步长粗扫 + 6 步二分精确求交，并与离散高台/斜坡取最近交点。
- **3D 弹道扫掠 (`sweep_circle_terrain_3d`)**：当飞镖高度 `ys <= get_ground_height(ps) + ground_margin` 时：
  - 若碰撞点坡度 `> max_walkable_slope_rad`（撞上陡峭山壁/悬崖）：标记 `is_cliff_hit = true`，按地形法线水平投影返回 `normal` 与 `reflective = terrain.cliff_reflective`，支持山壁折影弹射！
  - 若碰撞点为缓坡/平地：标记 `is_ground_hit = true`，触发扎地并生成可回收飞镖。
- **AI 寻路 (`ArenaNavGraph`)**：
  - 网格构建时，对 `not arena.is_point_walkable_terrain(wp)` 的格子直接置为不可走；
  - 高度图连边时同时检查两点高度差 `<= MAX_STEP_HEIGHT` 且中点坡度可行走，AI 自动沿缓坡与桥梁绕行。
- **地表冰面联动**：当高度场采样点 `surface_id == SURFACE_ICE` 时，`arena.is_point_on_ice(pt)` 自动返回 `true`（除非在 `grip_zones` 内），无缝复用冰面滑行物理。

---

## 5. 水墨分块地形渲染 (`ArenaBuilder`)

当 `map_def.terrain != null and map_def.terrain.enabled` 时：
1. 将地形按 `16×16` 格切分为多个 `TerrainChunk`（`MeshInstance3D`），每个 Chunk 维护独立 `ArrayMesh`；编辑器雕刻时可调用 `arena_builder.update_terrain_region(dirty_rect)` 仅重建受影响 Chunk，60 FPS 零卡顿。
2. 顶点属性编码：
   - `VERTEX`：世界坐标 `(x, height, z)`
   - `NORMAL`：由高度场中心差分计算的平滑法线
   - `COLOR`：`R = 地表类型归一化索引`, `G = 陡坡度因子 clamp((slope - 0.7*max_slope)/(0.35*max_slope), 0, 1)`, `B = 水下深度因子`, `A = 1.0`
3. 配套暗黑水墨地形着色器 `shaders/sumie_terrain.gdshader`：
   - 依据 `COLOR.g` 自动将超梯度峭壁渲染为**暗墨青岩 + 亮墨边缘等高线描边**，视觉清晰传达「可走/不可走」边界；
   - 支持编辑器开关 `u_slope_heatmap_alpha` 实时叠加绿/黄/红坡度热力图；
   - 低于 `water_level` 自动渲染水墨水面平面。

---

## 6. `.sbmap` 安全文件格式与合法性校验

### 6.1 文件结构
- 扩展名：`.sbmap`（UTF-8 JSON），存储于 `user://maps/<map_id>.sbmap`（可选同目录 `<map_id>.png` 缩略图）。
- `heights` 与 `surfaces` 经 `PackedByteArray.compress(FileAccess.COMPRESSION_GZIP)` 后 `Marshalls.raw_to_base64()` 编码，典型 `48m×48m` 地形压缩后仅约 `4–12 KB`。
- 反序列化严格校验：
  - `format == "shadowblade_map"` 且 `schema_version <= CURRENT_SCHEMA_VERSION`；
  - `grid_w`, `grid_h` 范围校验与解压后字节长度精确校验（防畸形包/压缩炸弹）；
  - 所有坐标/尺寸/枚举均经白名单与边界 clamp 清洗。

### 6.2 `MapValidator` 自动体检
保存或上线游玩前自动校验并返回 `{ "ok": bool, "errors": Array[String], "warnings": Array[String] }`：
- **致命错误（errors）**：`map_id` 为空、尺寸超限、出生点位于墙内/水中/超梯度陡坡、双方出生点经 `ArenaNavGraph.compute_reachable_mask` 不可连通、触发器引用不存在的 `zone_id` 或 `obstacle_id`。
- **警告（warnings）**：未满足 180° 对称、缺少残月降符锚点、可行走面积占比过低（`< 25%`）。

---

## 7. 分阶段交付计划

1. **阶段一（本轮落地 — 底层全链路支持）**：
   - `TerrainHeightfield` + 画刷 API + 脏区刷新；
   - `MapFileSerializer`（`.sbmap` 安全保存/加载）+ `MapValidator` 合法性体检；
   - `MapDefinition` 扩展与 `user://maps/*.sbmap` 目录扫描打通；
   - `ArenaGeometry` 坡度限制、切向滑动、3D 弹道峭壁反弹/扎地、高度场射线拾取、动态障碍开关；
   - `ArenaNavGraph` 坡度感知寻路；
   - `ArenaBuilder` 分块地形网格 + `sumie_terrain.gdshader` 水墨峭壁着色与坡度热力图参数；
   - `MapTriggerRuntime`（L1 ECA 触发器 60Hz 运行时）接入 `MatchController`；
   - 全量自动化验收测试套件（含既有 165 项零回归）。
2. **阶段二（后续独立开发 — 独立地图编辑器场景）**：
   - 独立 `scenes/editor/MapEditor.tscn` 与主菜单「造境 · 地图工坊」入口；
   - 3D 视口相机控制、画刷光标、预置物体拖拽吸附、Undo/Redo 命令栈、触发器可视化连线面板、一键试玩与自动缩略图。
3. **阶段三（后续扩展 — L2 受限沙盒脚本）**：
   - 轻量级沙盒脚本解释器（白名单 `MapScriptAPI` + 单 tick 指令预算保护）与编辑器内脚本控制台。
