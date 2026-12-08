# 06 · Godot 工程架构

## 工程目录建议（允许按已有工程合理调整）

```text
project.godot
AGENTS.md
README.md
scenes/{main,arena,actors,ui,fx}/
scripts/{core,combat,actors,projectiles,ai,world,ui}/
data/{combat,weapons,maps,ai}/
assets/{models,materials,textures,animations,audio,fonts}/
shaders/
tests/
docs/
prompts/
```

主场景 Main.tscn 管理菜单、战前配置、战斗和结果。Arena.tscn 由战斗场景实例化，含神社、碰撞、导航和出生点。Ninja.tscn 两名角色共用结构（CharacterBody3D、视觉骨骼、表现控制器、受击形状）；玩家输入与 AI 输入是不同适配器。场景可实例化，禁止通过绝对节点路径强耦合所有模块。

## 核心组件职责

| 组件 | 职责 |
|---|---|
| MatchController | Ready/Active/RoundResult/MatchResult 状态、比分、回合、模拟 tick、随机种子、重置 |
| CombatCommand | 类型化输入（移动、瞄准、动作边沿/按住），统一输入接口 |
| NinjaController | 行动状态、体力、装备、移动，接收指令，不直接判死亡 |
| ProjectileSystem | 弹道运动、扫掠、墙体响应、拾取物生命周期 |
| HitResolver | 接触排序、防御预算、致命事件、批量提交 |
| TerrainSurface | 碰撞语义 reflective/absorbing、导航与可见性标签 |
| AIController | 有限感知、延迟反应、效用决策、导航，输出指令 |
| CombatPresentation | 消费事件播放动画、粒子、音效与相机效果；不修改规则 |
| MatchHUD / Menus | 显示状态，发出界面操作请求 |
| Settings | 仅持久保存设置，user://；P0 无养成存档 |

使用 60Hz 固定 `_physics_process`，由 MatchController 显式调度战斗逻辑顺序，避免多个节点各自判死亡。角色可用 CharacterBody3D.move_and_slide 或受控移动；高速弹道使用 PhysicsDirectSpaceState3D 的可用查询或针对 P0 平面几何的连续扫掠，验证法线及初始重叠，不能直接把 cast_motion 返回值当作碰撞法线。近战扇形检测含视线阻挡。摄像机用 Camera3D 投影射线与 y=0 平面相交。独立渲染帧平滑视觉状态，不修改实际碰撞。

碰撞层示例：1 静态实体，2 忍者移动体，3 受击体（或同一体的明确逻辑表示），4 拾取区域，5 非实体感知；飞镖查询只检测实体与受击体，不检测装饰、地面和拾取物。明确 layer/mask（不要把层号误当 bit mask）。投射物视觉不依赖 RigidBody3D 的自由物理来决定判定。可用 NavigationAgent3D 或显式路径图；实现应与实际引擎版本匹配。

## 数据与事件

使用自定义 Resource 配置 CombatTuning、WeaponDefinition、MapDefinition、AIProfile，必要时以类型化配置等价实现。字段覆盖 02/03 的全部参数：体力、速度、状态时间、角度、半径、库存、投掷间隔、曲率、反弹、拾取等。稳定 weapon_id: katana/straight/curve/ricochet。每角色 actor_id、每攻击 attack_id、round_id 与 tick；原发射者和当前归属分开记录。UI 和表现从状态与事件读取。P0 可保留最近 300–600 tick 的简要事件环形缓冲及当前回合统计，不开发完整视频回放。

暂停使用 SceneTree.paused 或等价集中机制；暂停菜单使用可暂停时仍处理的 process mode，确保物理、AI、弹道、回合计时全部冻结。恢复/重赛清理输入与残留信号。禁止用墙钟计时替代模拟 tick。所有运行资源均 `res://`，设置使用 `user://`；路径大小写一致。

预留网络：稳定实体 ID、显式指令、状态快照与权威结算接口；未来权威主机/服务器同步，不假定 Godot 物理跨平台确定性。P0 不创建实际网络连接、账号或匹配。

## 验证命令（按实际安装路径调整）

```sh
godot --version
godot --headless --path . --editor --import
godot --headless --path . --script res://tests/run_tests.gd
# GUI 环境中实际运行主场景：
godot --path .
```

`tests/run_tests.gd` 由 AI 实现为真实可执行测试入口（如继承 SceneTree），失败非零退出，成功零退出。若执行导入命令不能自动退出，使用当前稳定版支持的退出参数并记录实际命令。不要假设 godot 在 PATH；Windows 可能为 Godot 控制台 exe。测试文件不得引用缺失外部包。Godot 官方参考（使用与本机版本匹配的稳定文档）：
- https://docs.godotengine.org/en/stable/tutorials/scripting/idle_and_physics_processing.html
- https://docs.godotengine.org/en/stable/tutorials/scripting/pausing_games.html
- https://docs.godotengine.org/en/stable/classes/class_physicsdirectspacestate3d.html
- https://docs.godotengine.org/en/stable/classes/class_characterbody3d.html
- https://docs.godotengine.org/en/stable/classes/class_camera3d.html

性能目标：在实际测试设备 1080p 稳定接近 60FPS（记录 GPU/CPU、渲染器、测量方法与帧率，不保证所有设备）；限制实时阴影光源、粒子和后处理。渲染器降级不得改变战斗判定。
