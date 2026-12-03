# 动作手感四层架构与 Cinemachine 3D 相机系统工程规范

> **适用项目**：`The Sleeping Academy`（Godot 4.7.2 .NET / Forward+ / Jolt Physics）  
> **文档状态**：工程落地规范 v1.0（对应并行模块 1–5 交付）  
> **覆盖范围**：跨引擎源码调研基准、现有项目痛点与零破坏红线、四层动作手感架构、`framework/camera/` 原生 Cinemachine 3D 相机管线与接入指南。

---

## 1. 跨引擎源码调研总览与参考仓库清单

优秀的 3D 动作手感并非依赖单一动画插件，而是由**确定性物理碰撞底座**、**50–100 ms 生理感知窗口内的输入宽容**、**帧率无关的数学阻尼与骨骼修饰**，以及**解耦时钟的相机与打击反馈管线**共同构成。本架构综合了 Unreal Engine 5、Unity 与 Godot 4 生态中 13 个核心开源参考仓库的一手工程实践：

### 1.1 Unreal Engine 5 生态参考

| 仓库 | 地址 | 核心借鉴点与工程取舍 |
|---|---|---|
| **ALS-Refactored** | [Sixze/ALS-Refactored](https://github.com/Sixze/ALS-Refactored) | C++ 重构版 Advanced Locomotion System；模块化分层（核心运动 / 相机组件 / 扩展）、Control Rig 脚步锁定、上下台阶与斜坡骨盆偏移（Pelvis Offset）及方向相关移动速度，为本项目 `FootGrounding3D` + 程序化前倾/侧倾提供设计基准。 |
| **UE5-Soulslike-Combat** | [Kulahala/UE5-Soulslike-Combat](https://github.com/Kulahala/UE5-Soulslike-Combat) | 魂类近战时序战斗范式：基于动画通知窗口（AnimNotifyState）驱动判定帧与连段取消窗口、四向翻滚无敌帧（i-frames）与锁定目标系统，直接启发本项目 `ActionCombatState` 五阶段状态机与 `ActionInputBuffer` 显式窗口锁存机制。 |
| **ActionRoguelike** | [tomlooman/ActionRoguelike](https://github.com/tomlooman/ActionRoguelike) | Tom Looman 开源 UE5 C++ 动作架构范例：数据驱动的 Action/Tag 能力解耦、第三人称动作角色移动响应与事件化反馈管线，作为本项目 `framework ← gameplay` 单向依赖解耦的架构参照。 |

### 1.2 Unity 生态参考

| 仓库 | 地址 | 核心借鉴点与工程取舍 |
|---|---|---|
| **OpenKCC** | [nicholas-maltbie/OpenKCC](https://github.com/nicholas-maltbie/OpenKCC) | 开源纯运动学角色控制器（Kinematic Character Controller）：基于胶囊体投射（CapsuleCast / Sweep）的迭代 Collide-and-Slide、精确陡坡判定与退穿透策略，验证了运动学底座在 ACT/探索类游戏中的确定性优势。 |
| **stylised-character-controller** | [joebinns/stylised-character-controller](https://github.com/joebinns/stylised-character-controller) | 基于 Toyful Games 悬浮胶囊体与弹簧阻尼振荡器（Oscillator）的风格化手感实现：着陆压缩形变（Squash & Stretch）、遮挡抖动剪影（Dithered Silhouette）与微反馈协同，启发本项目 `MotionFeedbackController` 着陆压缩衰减设计。 |
| **Batman-Arkham-Combat** | [mixandjam/Batman-Arkham-Combat](https://github.com/mixandjam/Batman-Arkham-Combat) | Mix and Jam 自由流战斗复刻：攻击吸附位移（Attack Lunge / Snap）在安全停靠距离内平滑补齐出招间距、目标朝向对齐与打击停顿节奏，直接对应本项目 `ActionCombatState` 攻击吸附安全停靠距离计算。 |
| **open-project-1 (Chop Chop)** | [UnityTechnologies/open-project-1](https://github.com/UnityTechnologies/open-project-1) | Unity 官方开源动作冒险项目：ScriptableObject 状态机解耦、输入事件通道与 Cinemachine 多镜头平滑切换实战，验证了“单相机 Brain + 多虚拟相机配置”对探索/特写/战斗镜头切换的工程收益。 |
| **Cinemachine 3.x** | [Unity-Technologies/com.unity.cinemachine](https://github.com/Unity-Technologies/com.unity.cinemachine) | 工业级声明式相机管线标准：四阶段求值（Body → Aim → Noise → Finalize）、Brain 优先级仲裁与中途打断无缝混合、ThirdPersonFollow / OrbitalFollow / RotationComposer（DeadZone/SoftZone/Lookahead）/ Confiner / Impulse Bus，构成 `framework/camera/` 的直接架构蓝本。 |

### 1.3 Godot 4 生态参考

| 仓库 | 地址 | 核心借鉴点与工程取舍 |
|---|---|---|
| **tps-demo** | [godotengine/tps-demo](https://github.com/godotengine/tps-demo) | Godot 官方第三人称射击范例：`CharacterBody3D` 相机相对移动、`AnimationTree` 混合与 Root Motion 结合、防穿墙弹簧臂与瞄准镜头缩放，用于核对 Godot 4.7 原生节点最佳实践。 |
| **GodotStairs** | [mrezai/GodotStairs](https://github.com/mrezai/GodotStairs) | Godot 4 三段式 `test_move` 台阶攀爬参考实现：通过向上净空探测 → 水平步进 → 向下贴合踏面，彻底替代在 Jolt Physics 下不稳定的 `SeparationRayShape3D`。 |
| **stairs-character** | [Andicraft/stairs-character](https://github.com/Andicraft/stairs-character) | 专为 Godot 4 + Jolt Physics 实测调优的台阶控制器：补充斜率角校验、防边缘抖动与视觉网格 Y 轴平滑衰减（Visual Y Smoothing），构成 `StairStepper3D` 核心算法。 |
| **godot-4-3d-third-person-controller** | [gdquest-demos/godot-4-3d-third-person-controller](https://github.com/gdquest-demos/godot-4-3d-third-person-controller) | GDQuest 第三人称角色控制器范例：清晰的分层脚本组织、转向平滑阻尼与输入映射封装，参考其 GDScript 类型标注与场景解耦风格。 |
| **phantom-camera** | [ramokz/phantom-camera](https://github.com/ramokz/phantom-camera) | Godot 4 生态主流虚拟相机插件：验证了在 Godot `Camera3D` 上实现单主相机接管、优先级切换、缓动过渡与 LookAt 阻尼的可行性；本项目在其理念上进一步按 Cinemachine 3.x 四阶段管线做零第三方依赖的原生实现。 |

*(注：复杂状态机与 AI 扩展亦参考了 [derkork/godot-statecharts](https://github.com/derkork/godot-statecharts) 与 [limbonaut/limboai](https://github.com/limbonaut/limboai) 的分层事件设计。)*

---

## 2. `The Sleeping Academy` 现状痛点诊断与零破坏兼容性红线

### 2.1 现有实现痛点诊断

结合仓库现有源码（`framework/level/FeelProfile.gd`、`gameplay/player/ShoulderPlayer3D.gd`、`gameplay/player/RoguePlayer.gd`、`gameplay/crossing/CharacterAnimator.gd`、`framework/rendering/actors/FootGrounding3D.gd`），识别出 5 类核心架构与手感痛点：

1. **阻尼与输入数学能力不足**：`FeelProfile.gd` 仅有基础 `exp_damp` 与 `step_planar_velocity`，缺少基于半衰期（Half-Life）的严格帧率无关阻尼、临界阻尼无过冲平滑（`SmoothDamp`）、方形摇杆到单位圆的椭圆网格映射（防斜向超速），以及基于局部加速度/角速度的程序化倾身计算。
2. **输入宽容与动作时序缺失**：现有跳跃与交互直接响应瞬时按键，缺少 100 ms 级定时输入缓冲（Input Buffer）、动画显式取消/锁存窗口、离地边缘土狼时间（Coyote Time）及松键截断的可变跳高重力倍率；战斗/动作招式缺少标准的 `STARTUP → ACTIVE → RECOVERY → CANCELABLE → IDLE` 阶段机与无敌帧/吸附停靠约束。
3. **Jolt Physics 下的台阶与视觉平滑缺口**：Godot 4.6+ 默认启用 Jolt Physics，`CharacterBody3D.move_and_slide()` 不内置自动爬梯，且传统 `SeparationRayShape3D` 在 Jolt 下易抽搐卡死；同时角色爬升离散阶高时缺少视觉 Y 偏移的指数平滑衰减，易导致镜头与模型生硬跳变。
4. **顿帧与反馈时钟耦合风险**：若直接使用 `Engine.time_scale` 实现命中顿帧（Hitstop），会同时冻结相机平滑插值、Trauma 震动衰减与 UI 动效，造成操作卡顿与眩晕感；需要角色局部时钟与相机全局时钟严格分离。
5. **相机逻辑硬编码在玩家脚本内**：`ShoulderPlayer3D.gd` 将过肩镜头、窄廊收紧、1P 切换、桌面聚焦（`TABLE_FOCUS`）、物品检视（`EXAMINE`）和弹簧臂碰撞全部耦合于单一 615 行脚本中，难以复用到过场演出、群体构图（TargetGroup）、房间边界约束（Confiner）及多源脉冲震动（Impulse Bus）。

### 2.2 零破坏兼容性红线（Hard Invariants）

所有新增与增强模块必须严格遵守以下仓库契约，**严禁破坏既有测试与标定参数**：

| 红线项 | 约束内容与核验方式 |
|---|---|
| **目录与单向依赖 (`layout.toml`)** | 依赖方向严格向左：`framework ← world ← gameplay ⇄ levels ← app`。相机框架置于 `framework/camera/`，严禁引用 `gameplay/`、`levels/` 或 `tests/`；单目录直接文件数 `<= 25`（不含 `.uid`/`.import`）；跨目录一律使用 `res://` 绝对路径；所有测试脚本 `*_test.gd` 仅放 `tests/` 下。 |
| **`FeelProfile.gd` 100% 向后兼容** | 严禁修改或删除任何既有常量与签名：`ST_QUIET = 0`、`ST_WALK = 1`、`ST_RUN = 2`、`EXPEDITION_SPEEDS = [1.55, 3.8, 6.4]`、`STRIDE_LENGTHS = [0.68, 0.92, 1.24]`、`ACCEL_GROUND = 26.0`、`ACCEL_TURN = 52.0`、`ACCEL_STOP = 34.0`、`ACCEL_QUIET = 44.0`、`AIR_CONTROL = 0.20`、`AIM_SENS_SCALE = 0.45`、`AIM_BREATH_SCALE = 0.42`、`LAND_MIN_SPEED = 3.0`、`STEP_ABSORB_MIN = 0.04`、`STEP_ABSORB_MAX = 0.65` 以及 `step_planar_velocity` 默认参数行为。 |
| **`ShoulderPlayer3D.gd` 核心常量冻结** | 严禁改动既有写实 6.5 头身与过肩标定常量：`CAPSULE_RADIUS = 0.28`、`CAPSULE_HEIGHT = 1.76`、`WALK_SPEED = 1.85`、`SPRINT_SPEED = 3.4`、`START_STOP_TIME = 0.12`、`TURN_RATE = deg_to_rad(480.0)`、`PIVOT_HEIGHT = 1.54`、`SHOULDER_X = 0.32`、`ARM_LENGTH = 1.35`、`OTS_FOV = 66.0`、`TIGHT_SHOULDER_X = 0.26`、`TIGHT_ARM = 1.05`、`TIGHT_CLEARANCE = 1.8`、`LAMBDA_IN = 22.0`、`LAMBDA_OUT = 5.5`、`SHOULDER_SWAP_TIME = 0.25`、`EYE_HEIGHT = 1.62`、`FP_FOV = 68.0`、`TABLE_FOV = 50.0`、`EXAMINE_FOV = 52.0`。 |
| **既有回归测试全绿** | 以下既有测试套件在任何改动后必须保持 100% 通过：<br>• `tests/levels/expedition/FeelTest.gd`（三档速度 3.8 / 6.4 / 1.55 m/s、急停 `< 1.6 m` 且 `< 26` 帧、跳跃 `> 0.42 m`、着陆吸收 `land_dip < 0.012`、瞄准镜头包络）<br>• `WalkTest`（大厅/出征基础行走、转向与碰撞连续性）<br>• `foot_ik_grounding_test`（`FootGrounding3D` PLAN → `TwoBoneIK3D` → ALIGN 脚步贴地与骨盆偏移）<br>• `desk_calibration_test`（Wake Room 桌面 42° 俯角、vFOV 50°/52° 与 72% 屏高标定） |

---

## 3. 动作手感四层架构设计

系统按职责解耦为四个正交层次，每一层均可独立单元测试并通过组合方式挂载到 `ShoulderPlayer3D`、`RoguePlayer` 或未来的战斗/探索角色上：

```text
┌──────────────────────────────────────────────────────────────────────┐
│ Layer 4: 局部顿帧与微反馈层  MotionFeedbackController                │
│          局部时间缩放(不阻塞相机) · Trauma² 震动 · 着陆压缩衰减      │
├──────────────────────────────────────────────────────────────────────┤
│ Layer 3: 程序化骨骼表现层    CharacterAnimator / FootGrounding3D     │
│          TwoBoneIK3D 贴地 · 局部加减速前倾/后仰 · 转弯侧倾 · LookAt  │
├──────────────────────────────────────────────────────────────────────┤
│ Layer 2: 物理台阶与蹲伏层    StairStepper3D                          │
│          Jolt 三段式 test_move 扫掠 · 视觉 Y 偏移指数平滑 · 净空蹲伏 │
├──────────────────────────────────────────────────────────────────────┤
│ Layer 1: 数学、输入与状态层  FeelProfile / ActionInputBuffer /       │
│                              ActionCombatState                       │
│          半衰期阻尼 · SmoothDamp · 椭圆映射 · 缓冲/土狼 · 招式阶段机 │
└──────────────────────────────────────────────────────────────────────┘
```

### 3.1 Layer 1：数学、输入宽容与动作阶段机

#### 3.1.1 核心数学公式（`FeelProfile.gd` 扩展）

1. **半衰期帧率无关阻尼（`damper_exact_alpha`）**：
   $$\alpha(\Delta t, t_{1/2}) = 1 - 2^{-\Delta t / t_{1/2}}$$
   - 当 $\Delta t = t_{1/2}$ 时精确返回 $0.5$；当 $t_{1/2} \le 0$ 时返回 $1.0$（瞬时抵达）；当 $\Delta t \le 0$ 时返回 $0.0$。
   - **帧率无关性**：连续步进 $n$ 次 $\Delta t / n$ 的残差 $(2^{-(\Delta t/n)/t_{1/2}})^n = 2^{-\Delta t / t_{1/2}}$ 与单步 $\Delta t$ 严格等价（数值误差 $< 10^{-6}$），彻底消除 `lerp(a, b, k * dt)` 在 30/60/144 Hz 下手感漂移问题。

2. **临界阻尼平滑（`smooth_damp_float`）**：
   基于 Game Programming Gems 4 的临界阻尼弹簧解析近似：
   $$\omega = \frac{2}{T_{\text{smooth}}},\quad x = \omega \Delta t,\quad e^{-\omega \Delta t} \approx \frac{1}{1 + x + 0.48 x^2 + 0.235 x^3}$$
   保证向目标单调收敛、**无过冲（Zero Overshoot）**，并支持最大速度钳制 `max_speed`。

3. **椭圆网格摇杆映射（`elliptical_grid_map`）**：
   将原始二维正方形输入 $(u, v) \in [-1, 1]^2$ 保角映射到单位圆盘：
   $$x = u \sqrt{1 - \frac{v^2}{2}},\quad y = v \sqrt{1 - \frac{u^2}{2}}$$
   保证任意输入（包括 $(1, 1)$ 对角线满推）输出向量模长严格满足 $\|(x, y)\| \le 1.0$，杜绝 45° 斜向移动 $\sqrt{2}$ 倍超速。

4. **局部运动学倾身（`compute_local_lean`）**：
   基于角色局部空间平面加速度 $\mathbf{a}_{\text{local}}$ 与偏航角速度 $\omega_y$ 计算程序化姿态偏移（弧度）：
   - **加速前倾 / 急停后仰（Pitch）**：正向加速产生前倾符号，反向急停产生后仰符号，并在最大倾角内钳制。
   - **高速转弯侧倾（Roll / Banking）**：速度与角速度叉积驱动内侧倾斜，符号与转向方向严格一致，提升过弯重量感。

#### 3.1.2 输入宽容与跳跃控制（`ActionInputBuffer`）

- **定时输入缓冲（Timed Buffer）**：记录动作按键时间戳，在有效窗口（默认 `0.12 s`，即 60 FPS 下约 7 帧）内首次条件满足时消费并清除缓冲；超时自动失效，防止“过时吃指令”。
- **显式动画窗口锁存（Explicit Latch Window）**：配合动画事件开关 `open_window / close_window`，仅在允许预输入的招式后段锁存下一招指令，避免魂类/探索动作中误触连发。
- **土狼时间（Coyote Time）**：离地后保留 `0.10 s`（6 帧）可起跳宽容期；**一旦重新着地必须立即清零剩余土狼计时或重置起跳资格**，防止贴地连跳或二次触发。
- **可变跳高重力倍率（Variable Jump Gravity）**：下落阶段乘以 `fall_gravity_multiplier`（如 `1.8–2.2x`），上升阶段提前松开跳跃键乘以 `low_jump_gravity_multiplier`（如 `2.2–2.8x`），实现干脆利落的抛物线收尾。

#### 3.1.3 动作战斗阶段机（`ActionCombatState`）

- **标准五阶段流转**：`IDLE → STARTUP（前摇）→ ACTIVE（判定激活）→ RECOVERY（硬直后摇）→ CANCELABLE（可取消窗口）→ IDLE`。
- **翻滚无敌帧短路（Dodge i-Frame Short-Circuit）**：在闪避无敌窗口内调用受击判定直接返回免疫/短路结果，不扣血、不打断翻滚位移。
- **攻击吸附安全停靠距离（Attack Lunge Safe Stop）**：出招向目标微滑补齐距离时，严格保留 `safe_stop_distance`（如角色与目标半径之和 + 最小间距），保证只贴近不穿模重叠。

### 3.2 Layer 2：物理台阶与蹲伏层（`StairStepper3D`）

针对 Godot 4.7 + Jolt Physics 特性，弃用不稳定的 `SeparationRayShape3D`，采用**三段式 `test_move` 胶囊体扫掠**：

1. **Pass 1（垂直抬升净空）**：从当前位姿向上扫掠 `max_step_height`（默认 `0.32–0.38 m`），记录无阻挡的最大可抬升高度 $h_{\text{up}}$。
2. **Pass 2（抬升后水平步进）**：在抬升位置沿本帧水平期望位移扫掠，验证台阶上方是否存在可行走空间。
3. **Pass 3（向下贴合与坡度校验）**：从水平步进终点向下扫掠 $-h_{\text{up}}$，仅当命中表面法线与 `Vector3.UP` 夹角 `<= floor_max_angle` 时确认上梯。
4. **视觉 Y 偏移平滑（Visual Y Smoothing）**：物理胶囊体瞬间跃迁 $\Delta y$ 后，向视觉根节点注入 $-\Delta y$ 的瞬时视觉偏移，再以半衰期/指数阻尼平滑衰减回 `0.0`，避免镜头与角色模型出现锯齿跳帧。

### 3.3 Layer 3：程序化骨骼表现层

依托仓库现有 `CharacterAnimator.gd`、`CharacterRig.gd` 与 `FootGrounding3D.gd`：
- 保留 Godot 4.6+ 原生 `FootGrounding3D (PLAN) → TwoBoneIK3D → FootGrounding3D (ALIGN)` 骨骼修饰栈。
- 将 Layer 1 输出的 `compute_local_lean` 倾角以叠加姿态（Additive Pose）写入脊柱/骨盆节点，与脚步速度同步（`BlendSpace1D + TimeScale`）及世界空间颈/头 LookAt 协同工作，不干扰既有 `foot_ik_grounding_test` 的纯骨骼空间求解。

### 3.4 Layer 4：局部顿帧与微反馈层（`MotionFeedbackController`）

- **局部顿帧（Local Hitstop）**：维护独立的 `hitstop_remaining` 计时器与局部时间倍率 `actor_time_scale`（顿帧期为 `0.0` 或极低值 `0.05`，并设单次最大上限防止多人混战卡死）。**绝对不修改 `Engine.time_scale`**，确保 `CinemachineBrain3D`、相机阻尼与 UI 动画在真实 `dt` 下继续流畅运行。
- **Trauma² 震动模型**：采用 Squirrel Eiserloh GDC 经典平方响应：
  $$\text{shake} = \text{trauma}^2,\quad \text{trauma} \leftarrow \max(0, \text{trauma} - \text{decay} \cdot \Delta t)$$
  轻击微颤、重击剧震，收尾自然平滑。
- **着陆压缩衰减（Landing Compression）**：根据落地瞬时竖直速度注入压缩偏移（与 `FeelProfile.landing_dip` 对齐），按指数阻尼回弹至 `0.0`。

### 3.5 核心手感调参参考表

| 参数项 | 推荐默认区间 | 60 FPS 帧数 | 工程说明 |
|---|---|---|---|
| 端到端输入响应预算 | `50–83 ms` | `3–5f` | 人类单周期感知阈值，超过 `166 ms` 显现明显粘滞 |
| 定时输入缓冲窗口 | `100–150 ms` | `6–9f` | 通用探索/ACT 建议 `120 ms`；避免 `> 250 ms` 导致误操作 |
| 土狼时间（Coyote Time） | `80–120 ms` | `5–7f` | 推荐 `100 ms`，着地瞬间强制清零 |
| 轻 / 重命中局部顿帧 | `50–67 ms` / `100–133 ms` | `3–4f` / `6–8f` | 仅作用于受击/攻击者局部时钟，相机时钟保持 `1.0x` |
| 闪避无敌帧（i-Frames） | `180–250 ms` | `11–15f` | 前摇 0–2f 启动，覆盖翻滚核心位移段 |
| 台阶最大攀爬高度 `max_step_height` | `0.30–0.38 m` | — | 适配学院石阶与门槛，配合视觉 Y 平滑半衰期 `0.04–0.06 s` |
| 下落 / 短跳重力倍率 | `1.8–2.2x` / `2.4–2.8x` | — | 消除“月球飘浮感”，保证跳跃落点可控 |
| Trauma 震动衰减率 | `1.5–2.5 / s` | — | 结合 `trauma²` 曲线，0.4–0.6 s 内干净收束 |

---

## 4. Unity Cinemachine 3D（Godot 4.7 原生实现 `framework/camera/`）

为彻底解耦镜头演出与角色逻辑，在 `framework/camera/` 下以纯 GDScript 原生实现 Unity Cinemachine 3.x 核心架构，严格遵循 `framework` 层零向上依赖原则。

### 4.1 四阶段相机求值管线

每一帧由 `CinemachineBrain3D` 驱动激活中的 `VirtualCamera3D`（或混合中的双镜头）按固定四阶段顺序求值，最终写回场景中唯一的物理 `Camera3D`：

```text
  Follow / LookAt Targets (Node3D / TargetGroup3D)
                        │
                        ▼
 ┌──────────────────────────────────────────────────────────┐
 │ Stage 1 · BODY (位置解算)                                │
 │   ThirdPersonFollow3D  (过肩偏移 / 左右肩切换 / 三轴阻尼) │
 │   OrbitalFollow3D      (球面轨道旋转 / 静止自动回正)     │
 │   FollowTransposer3D   (World / LockToTarget / Simple)   │
 └──────────────────────┬───────────────────────────────────┘
                        │  CameraState3D.raw_position
                        ▼
 ┌──────────────────────────────────────────────────────────┐
 │ Stage 2 · AIM (朝向解算)                                 │
 │   RotationComposer3D   (屏幕 DeadZone / SoftZone / 前瞻) │
 │   HardLookAt3D         (精准锁向 / 共线保护防万向锁)     │
 └──────────────────────┬───────────────────────────────────┘
                        │  CameraState3D.raw_orientation
                        ▼
 ┌──────────────────────────────────────────────────────────┐
 │ Stage 3 · NOISE & IMPULSE (叠加微扰与脉冲震动)           │
 │   ImpulseListener3D  ◄── CameraImpulseBus ◄── ImpulseSource3D │
 │   (距离衰减 · Trauma² 能量衰减 · 局部空间位移/旋转叠加)  │
 └──────────────────────┬───────────────────────────────────┘
                        │  CameraState3D.position/orientation_correction
                        ▼
 ┌──────────────────────────────────────────────────────────┐
 │ Stage 4 · FINALIZE & BLEND (边界约束与主脑仲裁混合)      │
 │   CameraConfiner3D     (AABB 体积边界硬约束 / 阻尼回拉)  │
 │   CinemachineBrain3D   (优先级仲裁 · 6 种 BlendStyle ·   │
 │                         中途打断连续快照 · 回切按进度缩时)│
 └──────────────────────┬───────────────────────────────────┘
                        │
                        ▼
              Physical Camera3D (全局唯一输出)
```

### 4.2 核心模块说明

| 模块文件 (`framework/camera/`) | 职责与核心特性 |
|---|---|
| `CameraState3D.gd` | 相机状态值对象：封装 `raw_position`、`raw_orientation`、`position_correction`、`orientation_correction`、`fov`、`near`、`far`，提供 `lerp_state(a, b, t)` 球面插值（Quaternion `slerp` + 线性位置/FOV 混合）。 |
| `CameraDamper3D.gd` | 帧率无关指数阻尼工具与过渡曲线库：提供标量 / `Vector3` 帧率无关阻尼（单步 `0.1 s` 与 10 步 `0.01 s` 误差 `< 1e-4`），以及全部 6 种 `BlendStyle`（`CUT`、`LINEAR`、`EASE_IN_OUT`、`CUBIC_OUT`、`HARD_IN`、`HARD_OUT`）端点与单调性保证。 |
| `CinemachineBrain3D.gd` | 相机主脑：管理场景内所有已注册 `VirtualCamera3D`，执行**最高优先级仲裁**与**同优先级后激活胜出**规则；支持平滑过渡混合、**混合中途打断（A→B 进行至 50% 时切 C，以当前混合态作为新起点，位置严格连续无瞬跳）**，以及**反向回切（A→B 途中切回 A）按已推进比例自动缩短过渡时长**。 |
| `VirtualCamera3D.gd` | 虚拟相机节点：持有 `priority`、`follow_target`、`look_at_target`、`fov` 及四阶段子组件（Body / Aim / Extensions），按管线顺序计算并输出 `CameraState3D`。 |
| `ThirdPersonFollow3D.gd` | 第三人称过肩 Body：支持左/右肩平滑切换（`camera_side`）、肩部偏移与臂长配置、独立 X/Y/Z 三轴帧率无关阻尼，以及防穿墙障碍物探测（快进慢出非对称阻尼）。 |
| `OrbitalFollow3D.gd` | 轨道自由视角 Body：支持 Yaw/Pitch 球面环绕、俯仰角钳制，以及输入静止超过等待时间后的**自动回正（Auto-Recenter）**。 |
| `FollowTransposer3D.gd` | 跟随移位 Body：支持 3 种经典 `BindingMode`——世界空间偏移（`WORLD_SPACE`）、锁定目标偏航并保持世界上方向（`LOCK_TO_TARGET_WITH_WORLD_UP`）与完全锁定目标朝向（`LOCK_TO_TARGET`）。 |
| `RotationComposer3D.gd` | 构图 Aim：基于屏幕空间 DeadZone（死区内静止不抖）、SoftZone（软区平滑追随、越界硬夹紧）与目标速度前瞻（Lookahead）动态偏转相机朝向。 |
| `HardLookAt3D.gd` | 硬锁定 Aim：精准对准目标点，内置**共线保护**（当目标位于相机正上方/正下方或与相机重合时安全回退参考上向量，杜绝 `looking_at` 报错与 NaN）。 |
| `CameraImpulseBus.gd` / `ImpulseSource3D.gd` / `ImpulseListener3D.gd` | 全局/局部脉冲震动总线：源节点广播带世界坐标、半径与强度的冲量事件，监听节点按距离衰减并累加 Trauma，按 Trauma² 曲线驱动相机微扰。 |
| `TargetGroup3D.gd` | 多目标构图组：按成员权重与半径计算加权质心（Weighted Centroid）与包围球半径（Bounding Radius），供过场对话或 Boss 战双人同框使用。 |
| `CameraConfiner3D.gd` | 相机边界约束扩展：将最终相机位置钳制在指定 AABB 边界盒内，防止室内镜头穿出墙体进入虚空。 |

### 4.3 使用示例与接入指南

#### 示例 1：在关卡中装配 `CinemachineBrain3D` 与双虚拟相机（过肩探索 ↔ 桌面聚焦）

```gdscript
extends Node3D

var brain: CinemachineBrain3D
var vcam_explore: VirtualCamera3D
var vcam_desk: VirtualCamera3D

func setup_camera_rig(output_camera: Camera3D, player: Node3D, desk_anchor: Node3D) -> void:
	brain = CinemachineBrain3D.new()
	brain.output_camera = output_camera
	brain.default_blend_duration = 0.24
	brain.default_blend_style = CameraDamper3D.BlendStyle.EASE_IN_OUT
	add_child(brain)

	# 1. 过肩探索虚拟相机（默认优先级 10）
	vcam_explore = VirtualCamera3D.new()
	vcam_explore.priority = 10
	vcam_explore.follow_target = player
	vcam_explore.lens.fov = 66.0
	var body := ThirdPersonFollow3D.new()
	body.shoulder_offset = Vector3(0.32, 1.54, 0.0)
	body.camera_distance = 1.35
	body.damping = Vector3(0.10, 0.12, 0.10)
	vcam_explore.body = body
	add_child(vcam_explore)

	# 2. 桌面检视虚拟相机（激活时提升优先级至 20）
	vcam_desk = VirtualCamera3D.new()
	vcam_desk.priority = 5
	vcam_desk.global_transform = desk_anchor.global_transform
	vcam_desk.lens.fov = 50.0
	var aim := HardLookAt3D.new()
	vcam_desk.aim = aim
	vcam_desk.look_at_target = desk_anchor
	add_child(vcam_desk)

func enter_desk_focus() -> void:
	vcam_desk.priority = 20

func exit_desk_focus() -> void:
	vcam_desk.priority = 5
```

#### 示例 2：命中局部顿帧 + 脉冲震动协同

```gdscript
func on_heavy_impact(hit_pos: Vector3, feedback: MotionFeedbackController, source: ImpulseSource3D) -> void:
	# 1. 仅冻结角色与动画局部时钟 0.08 s，不影响 CinemachineBrain3D 实时阻尼
	feedback.trigger_local_hitstop(0.08, 0.05)
	# 2. 通过脉冲总线广播带距离衰减的 Trauma 冲量
	source.global_position = hit_pos
	source.generate_impulse(null, 1.0)
```

#### 渐进式接入现有项目的原则

1. **零破坏共存**：`ShoulderPlayer3D` 现有 `EXPLORE / TABLE_FOCUS / EXAMINE` 状态机与标定常量保持原样，确保 `desk_calibration_test` 与 `FeelTest` 零回退。
2. **新关卡优先启用**：所有继承 `AcademyLevelBase` 的新章节关卡可通过 `AcademyStage` 挂载单一 `CinemachineBrain3D`，以虚拟相机优先级切换替代手工插值代码。
3. **测试门禁**：每次修改 `framework/camera/` 或动作手感模块后，必须独立运行以下两套无头测试：
   - `godot --headless --script res://tests/framework/cinemachine_3d_test.gd`
   - `godot --headless --script res://tests/gameplay/action_feel_suite_test.gd`
