# 编辑器场结构设计计划：环境场、规则 AST、角色演出与统一队友交互

> **状态**：2026-11-29 已按本计划实现（见文末「实现状态与偏差」）。  
> **输入**：[1900 阈限世界规则怪谈设计总纲](1900-rule-horror-design-bible.md) 全栈 38 条世界底层规则与环境场、`RuleAstEngine` 裁决、F1–F8 审计约束。
> **底座**：ArchBuilder 插件（`addons/archbuilder/`）、`StructurePiece3D` 共用基类（同一份节点数据，3D 手柄与 2D 平面图两种视图）、`AcademyLevelBase` 声明式管线、`AcademyInteractionSchema` 交互契约。

## 0. 设计铁律

| # | 铁律 | 来源 |
| :--- | :--- | :--- |
| 1 | 场源、传感器、角色路线、规则锚点**全部是场景节点**，在编辑器里摆放、拖手柄、看效果；不做运行时往空壳里填 | 关卡内容写进场景 |
| 2 | 所有可摆放的场节点继承 `StructurePiece3D`，2D 平面图与 3D 视口编辑同一份数据 | 编辑器共用基类 |
| 3 | 器物脚本不写怪谈开关：只读所在坐标的 `EnvSample` 并忠实反馈 | 公理 I |
| 4 | 编辑器里看到的场 = 运行时的场：同一个采样函数，编辑器只是多画一层可视化 | 所见即所得 |
| 5 | 队友与物体共用一套交互契约：队友就是一个 `AcademyInteractable` 组，指令是它的热点 | 本次用户要求 |

## 1. 文档路径与真实仓库的对照

终稿第九节写的是 `scenes/components/...` 路径，仓库实际分层是 `framework ← world ← gameplay ⇄ levels ← app`。实现按下表落位（文档第九节随实现一起改正）：

| 终稿写法 | 实际落位 | 理由 |
| :--- | :--- | :--- |
| `scenes/components/shared/AcademyEnvironmentSystem.gd` | `framework/environment/AcademyEnvironmentSystem.gd` | 被 world 器物读取，必须在最底层 |
| `scenes/components/shared/RuleAstEngine.gd` | `framework/rules/RuleAstEngine.gd`（引擎）+ `gameplay/rulebook/*.tres`（14 条规则内容） | 引擎通用，规则内容属于玩法 |
| `scenes/components/shared/AcademyLevelBase.gd` | `framework/level/AcademyLevelBase.gd` | 已存在 |
| `scenes/levels/Chapter1R01Level.gd` | `levels/chapter1/Chapter1R01Level.gd` | 已存在 |
| `scenes/components/hall/FoucaultPendulum3D.gd` | `world/hall/props/FoucaultPendulum3D.gd` | 已存在 |
| `scenes/rogue_crossing/HallOpeningSequence.gd` | `gameplay/crossing/HallOpeningSequence.gd` | 已存在 |
| `scenes/expedition_01/...` | `levels/expedition_01/...` | 已存在 |
| `RuleEnvTestbed.tscn` | `levels/sandbox/rule_env_testbed.tscn` + `RuleEnvTestbedLevel.gd` | 内容场景 snake_case |

## 2. 环境场（`framework/environment/`）

### 2.1 数据结构

| 文件 | 内容 |
| :--- | :--- |
| `EnvSample.gd` | 值对象，字段即终稿公理 I 的全部通道：`phi`、`grad_phi`、`wind`、`humidity`、`temperature`、`tide_height`、`sea_fog`、`g_eff`（Vector3）、`time_rate`、`glass_lag`、`metric_doppler`、`boundary_pressure`、`exterior_sound`、`presence`、`wake`；外加 `room_id`、`anchored`（是否在锚定骨架上） |
| `EnvRoomGraph.gd` | 从 `LevelStructure3D` 推出房间图：房间 = `SmartFloorZone3D`；边 = 墙洞 / `LevelMover3D` 闸门；`conductance` 随门开合实时变（关门、落闸 = 0） |
| `AcademyEnvironmentSystem.gd` | 采样器：`sample(world_pos) -> EnvSample`；房内解析场叠加 + 房间图扩散 + 门洞 0.5 m 插值；3 Hz 向注册的传感器与角色推送；持有全局状态：游戏时钟（P1：1 游戏分钟 = 10 秒）、昼夜相位、危险阶段（序章昏迷 / 正篇致死）、整点钟声事件 |

### 2.2 场源节点（全部继承 `StructurePiece3D`，可在 2D/3D 拖拽）

| 节点 | 写入通道 | 编辑器手柄 | 对应公理 / 规则 |
| :--- | :--- | :--- | :--- |
| `EnvGaussPocket3D` | `phi`（三维高斯包：中心、半径、峰值、漂移速度） | 中心点、半径环、高度柄 | II / III · 04 |
| `EnvLeakSource3D` | `phi`（软化阻尼点源：门缝、漂流物）、可选海盐标记 | 位置、影响半径 | II · 开局北翼渗漏、H5 |
| `EnvFloorTide3D` | `tide_height`（按房间：起始高度、上涨速度、上限）、`humidity` / `temperature` | 房间多边形顶点、潮位高度柄 | III · 01 |
| `EnvMetricZone3D` | `g_eff`（大小 + 水平曲率）、`time_rate`、`glass_lag`、`metric_doppler`；带衰减边 | 区域多边形、衰减宽度 | IV · H1 / 06 / 08 |
| `EnvBoundaryEmitter3D` | `boundary_pressure`、`exterior_sound`（脉冲 / 潮汐 / 常驻）、挂到具体窗户 | 位置、作用半径 | V · H2 |
| `EnvClimate3D` | 全局昼夜曲线：室外光照、温湿度基准、白雾析出阈值 | 无（场景根唯一一个） | VIII |
| `EnvAnchorZone3D` | 未锚定子图标记：哪些房牌槽位、隔断、家具在整点重排；体积守恒账本 | 区域多边形 | VII · 03 / H4 / H6 |
| `CustodianPresence3D` | `presence`（`SHADOWS_ONLY` 遮光体）、经过门洞时写 `wake`（随时间消散） | 路径点、速度 | VI · 05 / 07 |

`LevelStructure3D` 增加 `env_nodes()` 查询；`AcademyLevelBase.define_level_manifest()` 新增 `env_profile`（引用场景里的 `EnvClimate3D` 与默认阶段），审计检查其存在。

### 2.3 传感器（器物只读场）

| 器物 | 读取 | 表现 | 改动 |
| :--- | :--- | :--- | :--- |
| `FoucaultPendulum3D` | `g_eff` | 周期 = 2π√(L/\|g\|)，偏心 = 水平分量；可选边缘色偏 | 删 `drifting` 开关，改读场 |
| 煤油提灯（玩家 / 霍铎 / 展台） | `phi`、`grad_phi`、`wind` | 焰色阈值、倒向 = `wind + k·(−∇φ)` | 新组件 `LanternFlame3D` |
| 走廊挂钟 `CorridorClock3D` | `time_rate` | 与母钟不同步或停摆；停摆房背景滴答静音 | 新器物，走家具库 |
| 玻璃 / 窗 `GlassPane3D` | `glass_lag`、`presence` | 延迟镜像替身 + 专用剔除层平面反射 | 新组件 |
| 铜门闩 | `wake` | 尾迹压开弹簧 → 门自开 | `LevelMover3D` 门加 `EnvLatch` 行为 |
| 随身怀表 | 不受 `time_rate` 影响 | 个人时间基准 | 只读游戏时钟 |

统一接口 `EnvSensor`（鸭子类型：`env_sample_point() -> Vector3`、`apply_env(sample)`），编辑器里同样每 0.3 秒刷新，所以摆一个高斯包靠近提灯，编辑器里火焰立刻发白倒向。

### 2.4 编辑器可视化（ArchBuilder 插件扩展）

| 功能 | 3D 视口 | 2D 平面图 |
| :--- | :--- | :--- |
| 通道热图 | 可调高度的水平切片平面，按所选通道上色 | 网格热图（复用 `plan_view.gd` 绘制） |
| 流向 | 箭头场：`wind + k·(−∇φ)` | 同左，平面箭头 |
| 潮位 | 半透明潮位面 | 房间内数字标注 |
| 探针 | 点击任意点，dock 里列出完整 `EnvSample` 表与命中的规则 | 同左 |
| 时间轴 | dock 时间滑条：游戏时钟、昼夜、潮位上涨、整点钟声预演（异常区隔断在编辑器里预览重排后位置，松手复位、不保存） | 同左 |
| 阶段开关 | 序章 / 正篇（只影响后果预览文字） | — |

新增插件文件：`addons/archbuilder/env_overlay.gd`（两种视图的叠层）、`addons/archbuilder/env_dock.gd`（通道选择、探针、时间轴）。新增构件进 dock 的“环境场”分类，复用 `piece_help.gd` 说明卡。

## 3. 规则 AST（`framework/rules/` + `gameplay/rulebook/`）

| 部分 | 内容 |
| :--- | :--- |
| `RuleAstNode.gd` 系列 Resource | `RuleDef`（id、中英文条文、作用对象：主角 / 在册同伴 / 全体）→ `Trigger`（谓词：场通道阈值、观测事件如“连续两房同停”“亲手关的门敞开”“影子数不符”）→ `Prohibition[]`（不回头、不看玻璃、不对表、不分析、不俯身……）+ `Action[]`（带第五节优先级）+ `Consequence`（序章 / 正篇两槽） |
| `RuleAstEngine.gd` | 每 3 Hz 用 `EnvSample` + 观测事件求值；禁止项全部并行、瞬时动作先执行、移动 / 姿态动作按 01 > 04 > H6 > 06 > 05 > 07 > 03 > 08 取最高；输出每个角色的“当前义务” |
| `RuleDslCompiler.gd` | 类型化槽位语法 → `RuleDef`，1:1 无歧义；本计划只实现编译器与测试，玩家端《守则抄本》改写 UI 不在本计划内 |
| `gameplay/rulebook/*.tres` | 8 条主角规则 + H1–H6，各一份资源 |
| 角色知识 | 角色节点上 `known_rules`：主角全部 8 条；霍铎 H1–H6，缺 04 / 05 / 07 / 08，由此产生盲区踩雷 |

编辑器：插件 dock 增“规则”页，列出 14 条规则，探针点上显示哪些规则成立、谁的义务是什么；Inspector 可直接编辑 `.tres`。

## 4. 角色演出与 AI 路线进场景

| 节点 | 作用 | 替代 |
| :--- | :--- | :--- |
| `ActorSpawn3D` | 角色出生点：`actor_id`、`known_rules`、语音配置 | 代码里 `Teammate.new()` 再摆位置 |
| `ActorRoute3D` + 路点子节点 | 路线（继承 `StructurePiece3D`，2D/3D 拖路点）；每个路点：动作、`rule_tag`、`foreshadow_sec`、台词 id、是否盲区踩雷 | 清单里的 `ai_routes` 字典（照 `LevelTrigger3D` 的做法自动并入清单与 F2 蓝图） |
| `ActorStagingSpec` | 踩雷四拍：察觉 → 前摇（≥ 3.0 s，含自言自语）→ 可干预窗口 → 后果 | — |

审计：路点 `foreshadow_sec < 3.0` 且为踩雷节点即报错（沿用现有硬校验）。

## 5. 队友交互改用物体交互的同一套逻辑

**现状**：物体走 `AcademyInteractable` → `AcademyInteractionDirector` → `DualModeInteractionHud`（三态 + E 键 + 滚轮 / 1–3 选动词）；队友走另一套 Q 键径向轮盘 `UnifiedTeammateWheel`，选项由关卡 `get_teammate_wheel_options()` 手写。

**改为**：

| 项目 | 新做法 |
| :--- | :--- |
| 队友是什么 | 队友节点挂一个 `AcademyInteractable`（新子类 `TeammateInteractable`），在 HUD 里就是一个普通交互组：标题“霍铎”、锚点在头顶 |
| 指令是什么 | 组里的热点。C+ 模式：滚轮 / 1–3 选“跟随我 / 原地等 / 过来 / 听建议”；Detroit 模式：热点分布在身体部位（手：拦下 / 停手；肩：拉回来；头：问他） |
| 指令从哪来 | 由队友当前状态与规则引擎输出生成，不再由关卡手写：在前摇期间自动生成“停下！”热点并 `force_selected` |
| 距离三态 | 同一套三态；队友组用更大的距离（喊话不必贴身）：选中 6 m、可激活 9 m、可见 14 m，并按需放宽瞄准锥 |
| Q 键 | 保留为“呼叫队友”快捷键：不再弹轮盘，而是把最近的队友组强制设为选中，弹出同一个 HUD 提示，再用 E / 1–3 确认 |
| “去那里” | 改为两步：选中“去那里”后进入指点状态，HUD 在准星落点画目标菱形，E 确认（同一个 HUD 的另一种热点） |
| 删除 | `UnifiedTeammateWheel.gd`、`AcademyCommandWheel.gd`、`get_teammate_wheel_options()`、`set_wheel_options_provider` |
| 同步修改 | 架构审计 `ui.wheel_instance` / `ui.raw_components` 规则改为“队友交互只能经 `TeammateInteractable`”；`AGENTS.md`、`unified-level-ui-and-render-contract.md` 的 Q 轮盘条款；大厅 `FirstWatch.gd`、远征 `Expedition.gd`、展厅 `GalleryLevel.gd` 三处调用方；相关测试 |

## 6. 组合测试场景：规则环境测试屋

`levels/sandbox/rule_env_testbed.tscn`，`RuleEnvTestbedLevel extends AcademyLevelBase`，全部用 ArchBuilder 构件与家具库搭建，场源、器物、路线都是场景节点。

```
            [值班室 · 锚定]──── 编号通道 C1 ────[挂钟房 A · 停]──[挂钟房 B · 停]
                 │                                                     │
 [大厅片段 · 锚定松动]                                           [异常区 · 未锚定]
  傅科摆 g_eff=7.37                                         三档补位物 / 承重墙
                 │                                                     │
 编号通道 C2 ──[潮湿走廊 · 地潮]──[重复走廊 3 段循环]──[玻璃廊 · glass_lag + 临海窗]
                       │
              [干燥档案室 · 高斯气囊 + 自开门]
```

| 区域 | 摆的节点 | 验证 |
| :--- | :--- | :--- |
| 大厅片段 | `EnvMetricZone3D`（g_eff 7.37、水平曲率）、傅科摆、`EnvLeakSource3D`（门缝渗雾 + 海盐） | H1：周期 8.1 s 且偏心；拖动滑条恢复 9.81 → 7.0 s |
| 潮湿走廊 | `EnvFloorTide3D`、常明壁灯（间距受 F3 约束）、`CustodianPresence3D` | 01 涨潮；05 斜前方无主影 |
| 干燥档案室 | `EnvGaussPocket3D`、展示提灯、自开门（`wake`） | 04 焰色 / 倒向分开；07 |
| 玻璃廊 | `EnvMetricZone3D`（glass_lag）、`GlassPane3D`、`EnvBoundaryEmitter3D` 挂临海窗 | 06、H2 视锥判定 |
| 挂钟房 A / B + 值班室 | `CorridorClock3D` ×N、`EnvMetricZone3D`（time_rate = 0）、母钟 | 08 与霍铎掏表盲区 |
| 重复走廊 | `EnvAnchorZone3D` 拓扑循环、编号通道 C2 | 03，退 1 段脱困；F1 / F2 |
| 异常区 | `EnvAnchorZone3D`、小 / 中 / 大补位物、承重墙 | H4 空腔坍缩、H6 整点贴墙 |
| 全局 | `EnvClimate3D`、霍铎 `ActorSpawn3D` + `ActorRoute3D`（4 个盲区踩雷节拍）、测试屋调试面板（拖源点、通道滑条、昼夜开关、序章 / 正篇切换、跳到整点） | 四拍演出、统一队友交互 |

## 7. 实现顺序（一次做完，按依赖排列）

| 步 | 内容 | 主要文件 |
| :--- | :--- | :--- |
| 1 | `EnvSample`、房间图、采样器、游戏时钟 / 昼夜 / 阶段 | `framework/environment/*` |
| 2 | 8 种场源节点 + `LevelStructure3D.env_nodes()` | `world/environment/*`（继承 `StructurePiece3D`） |
| 3 | 传感器：提灯焰、傅科摆改造、挂钟、玻璃、门闩、怀表 | `world/hall/`、`world/props/` |
| 4 | 规则 AST、裁决器、DSL 编译器、14 条规则资源 | `framework/rules/*`、`gameplay/rulebook/*` |
| 5 | 角色出生 / 路线 / 踩雷四拍节点，清单自动并入 | `world/structure/Actor*.gd`、`AcademyLevelBase.gd` |
| 6 | 统一队友交互，删除 Q 轮盘，改三处调用方与审计 | `framework/interaction/TeammateInteractable.gd` 等 |
| 7 | 编辑器：场叠层、探针、时间轴、规则页、新构件分类 | `addons/archbuilder/env_overlay.gd`、`env_dock.gd` |
| 8 | 审计 F1–F8 + `env_profile` 校验 | `AcademyLevelAudit.gd` |
| 9 | 组合测试屋场景与关卡类 | `levels/sandbox/*` |
| 10 | 文档：终稿第九节路径改正、工具指南新增“环境场”章节、契约文档 Q 键条款 | `docs/` |

## 8. 验收

| 检查 | 方式 |
| :--- | :--- |
| 场采样数值 | `tests/world/env_field_test.gd`：g_eff 7.37 → 周期 8.1 s；关门 conductance = 0；门洞插值连续；潮位上涨速度 |
| 规则裁决 | `tests/framework/rule_ast_test.gd`：14 条规则触发、禁止项并行、优先级、霍铎盲区、DSL 编译往返 |
| 队友交互 | `tests/framework/teammate_interaction_test.gd`：队友组通过 `validate_groups`；前摇期 “停下！” 强制选中；Q 呼叫；“去那里”两步确认 |
| 编辑器 | 扩展 `tests/addons/structure_editor_test.gd`：场源手柄、2D 拖拽、探针、时间轴复位不落盘 |
| 测试屋 | `tests/e2e/rule_env_testbed_test.gd` 逐区触发；`tests/architecture/validate_level_pipeline.gd`；`tests/architecture/architecture_unity_test.gd` |
| 真实画面 | `--archbuilder-editor-capture` 截编辑器 3D / 2D 场叠层；游戏 MCP 截测试屋实机画面 |

## 9. 不在本计划内

- 玩家端《守则抄本》规则改写 UI（只做 DSL 编译器与测试）。
- 大厅、R01、远征三处的正式剧情重写（只改队友交互调用方和傅科摆读场，开场台词清理按终稿第九节另做）。

## 10. 实现状态与偏差

| 计划项 | 落地 | 与计划的差别 |
| :--- | :--- | :--- |
| 环境场核心 | `framework/environment/`：`EnvSample`、`EnvRoomGraph`、`AcademyEnvironmentSystem` | 系统是场景根的内部子节点（不保存），由 `AcademyEnvironmentSystem.of(node)` 按需创建，编辑器与运行时同一个 |
| 场源节点 | `world/environment/`：气囊、渗漏、地潮、度量区、边界声源、气候、锚定区、代管者 | 另加 `EnvLoopCorridor3D`（规则 03 的拓扑循环）和 `EnvVolumeItem3D`（H4 体积档位标签），原计划把它们并在锚定区里 |
| 器物 | `world/instruments/`：提灯焰、走廊挂钟、玻璃、门闩；`world/hall/props/FoucaultPendulum3D` 改为读 `g_eff` | 怀表不单独做节点：个人时间就是游戏时钟，不受 `time_rate` 影响 |
| 规则 AST | `framework/rules/`：词表、谓词 / 规则资源、DSL 编译器、裁决引擎、`EnvFacts` | 14 条规则写成 DSL 文本放在 `gameplay/rulebook/AcademyRuleBook.gd`，启动时编译，没有存成 `.tres`；H6 拆成「整点前撤离」「钟声中贴墙」两条，共 15 条 |
| 角色路线 | `world/actors/ActorRoute3D` + `ActorBeat3D`，并入清单、F2、审计 | 没有单独的 `ActorSpawn3D`：队友本身就是场景节点（`gameplay/crew/StagedTeammate3D`），出生点即其位置 |
| 统一队友交互 | `framework/interaction/TeammateInteractable.gd`；大厅、远征、展厅三处迁移完毕 | — |
| 编辑器 | `addons/archbuilder/env_dock.gd`（「环境场」面板）+ 平面图支持新构件 | 命令行 `--archbuilder-env=<通道>[,<高度>]` 可直接打开热图，用于截图 |
| 审计 | `framework/level/AcademyEnvironmentAudit.gd`（F1–F8、P5、env.climate），清单审计检查 `env_profile` | F8 是结构性保证（角色不读 `time_rate`），只登记不检测 |
| 测试屋 | `levels/sandbox/rule_env_testbed.tscn`（由 `build_rule_env_testbed.gd` 生成，之后是普通场景）+ `RuleEnvTestbedLevel.gd` | 测试面板用按钮和 F3–F11 / G 键 |

