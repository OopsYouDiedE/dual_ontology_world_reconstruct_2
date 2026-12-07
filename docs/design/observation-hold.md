# 观测锚定（Observation Hold）· 机制与两个白模

> 代码：`world/observation/`（场景构件）、`gameplay/observation/`（判定与闭眼）。白模：`levels/sandbox/observation_testbed.tscn`（机制试验屋）、`levels/sandbox/room302_opening.tscn`（302 开局剧情，开头的平面动画在 `Room302OpeningFilm.gd`）。

## 1. 一句话

房间里被标为「片区」（`ObservedSector3D`）的东西，只有在被某样东西稳住时才保持原样。没被稳住、也没人看着，它就慢慢松动，最后变成下一种形态，比如门变成墙、椅子挪了位置。首秀只做一处确定性变化：关灯、闭眼，门就没了。

## 2. 四种持有者（彼此正交）

| 持有者 | 节点 | 作用 | 黑暗中 | 隔墙 | 闭眼时 |
|---|---|---|---|---|---|
| 钉（铜元 / 木楔） | `PinSocket3D` | 接触级钉死，不稳度清零 | 有效 | 有效 | 有效 |
| 强光 | `SwitchLamp3D`（`hold_range` 内） | 光照到的东西被稳住，不稳度清零 | — | 被遮挡则无效 | 有效 |
| 视线 | 玩家相机（`view_half_angle` 36°） | 冻结：不稳度不涨也不降 | 无效（至少要 `glow_range` 的微光） | 无效 | 无效 |
| 镜子 | `RelayMirror3D` | 自己不稳住任何东西，只把一条视线或一束灯光折一次 | — | — | — |

镜子起雾（`fogged`）后什么也不中继。镜子可以按 15° 一档转动，转偏了折线就落空。

## 3. 真值表与三态

`HELD = 钉 ∨ 强光(直射) ∨ 强光(经镜)`
`WATCHED = ¬HELD ∧ (直视 ∨ 镜中视线) ∧ 光照 ≥ 微光 ∧ 眼睛睁开(<0.6)`
`DRIFT = 其余情况`

| 状态 | 不稳度 | 表现 |
|---|---|---|
| HELD | 归 0 | 纹丝不动 |
| WATCHED | 冻结 | 不动；视线移开后还有 0.4 s 宽限 |
| DRIFT | 睁眼时每秒 +1/`drift_seconds`，闭眼时每秒 +1/`closed_eyes_seconds` | 过 T1（0.34）开始轻微挪动和扭转，过 T2（0.67）挪得更多，到 1.0 换成下一形态 |

- **一看一变**：变过一次之后（`spent`），在有人再次看到它之前不会再变。
- **门口有人不变**：玩家站在 `clearance` 盒内时，不稳度停在 0.999，人离开后才变。
- **散件不被吞掉**：变形时落在 clearance 盒里、属于 `observation_loose_item` 组的物件，会被放到 `evict_marker` 的位置。

## 4. 闭眼

- **操作**：长按 B 或手柄 Y（`AcademyUnifiedInput.ACTION_CLOSE_EYES`），0.35 s 合眼。剧情可以用 `force_eyes(true/false/null)` 接管。
- **画面**（`EyelidVeil`）：杏仁形的眼睑合拢，合上后是暗暖色底，带缓慢的光斑和呼吸起伏，不是一片纯黑。
- **三段式空间音频**：`creak`（过 T1/T2，木头受力）→ `thud`（换形态落位；门变墙时还有 `chain_drop`）→ 所有待变片区落定后响一声 `latch`，同时发出 `settled` 信号，表示可以睁眼了。

## 5. 防软锁

| 不变量 | 做法 | 验证 |
|---|---|---|
| 钉不会用完 | 钉只会待在插槽里或玩家手里，取下即可再用 | 两个 e2e 测试 |
| 没有吸收态死局 | `ObservationStateGraph` 穷举「灯 × 钉 × 片区形态 × 口袋」的全部状态，用反向 BFS 确认每个状态都能到达目标、也能回到起点 | 试验屋 160 个状态，死局为 0 |
| 物体守恒 | evict 机制 | 试验屋：手提箱被放到门边 |
| 碰撞原子切换 | 同一时刻只有当前形态在场景树里（网格、碰撞体、交互物一起进出），并且门口有人时不切换 | 试验屋 |
| UI 打开即冻结 | `set_suspended(reason)`：F2 蓝图等界面都会冻结判定，冻结期间也不能操作 | 两个测试 |
| 可局部复位 | `capture()` / `restore()`；试验屋里有复位铃 | 试验屋 |

## 6. 工程约定

- **只在 CPU 上判定**：距离、光锥、一次折线的镜像点、物理射线（`ObservationOptics`），从不回读像素，所以无头模式下结果一致。
- **镜面画面**：离轴门户相机。相机放在眼睛关于镜面的镜像点上，垂直看向镜面，视锥正好裁到镜框，近裁面落在镜面上。分辨率是半屏高；只有观察者在镜前且 16 m 以内时才刷新，无头模式不建。
- **分层**：world 层的节点只暴露 `observation_kind()`，不引用 gameplay；gameplay 层用 preload 引用 world 层。
- **接入关卡**：在场景里放一个 `ObservationDirector` 节点 → `_on_level_ready` 中 `bind(content, player[, eye])` 与 `attach_veil(ui_layer)` → `_on_level_action` 先交给 `handle_action()`（动作 `obs_lamp:<id>` / `obs_socket:<id>` / `obs_mirror:<id>:left|right`）→ 覆写 `set_blueprint_inspector_visible`，打开蓝图时挂起判定。
- **规则引擎**：`facts()` 返回 `room_unanchored`，对应规则 S-02。

## 7. 机制试验屋 `observation_testbed.tscn`

| 位置 | 内容 | 用来试什么 |
|---|---|---|
| 北墙 x5 | 门 ↔ 墙（`testbed_door`），门后是一段带冷光的走廊 | 光、视线、漂移、一看一变 |
| 书桌 | 台灯（距门 2.8 m，能稳住门）、托盘里的铜元、桌角的木楔、复位铃 | 钉与复位 |
| 顶灯 | 只提供微光（5.5 m） | 只看得见，稳不住 |
| 东南暗角 | 椅子（`dark_chair`，6 s 漂移） | 没有光时，盯着看也照样会动 |
| 东墙镜子 + 射灯 | 站在 (5, 4) 面朝东，能在镜中看到身后的门；射灯的光经镜子折到门上 | 镜中视线 / 镜中灯光 / 转镜 / 起雾 |

按键：WASD、E、长按 B 闭眼、F3 读数、F2 蓝图。

## 8. 302 开局剧情白模 `room302_opening.tscn`

开局全程自动播放，玩家从醒来后才接手。从这一版起，房间的变形交给两条常驻规则（详见 `docs/design/world-rules-quantum-spin.md` §5）：房型是 S-02 的量子片区，入睡是它的坍缩仪式；早晨房间中央的柱子带一条 S-06 割线，通风口只在另一叶出现。闭眼与床头灯仍走 `ObservationDirector`，导演由 S-02 规则接管并逐帧驱动。

| 段 | 形式 | 内容 | 台词（英文为测试基准） |
|---|---|---|---|
| 1 平面动画 | 2D，代码绘制，约 22 s，Esc / Enter / 空格跳过 | 暴风雪里走到酒店门口进门 → 在前台登记 → 前台递来纸条 → 撕下一半，在烛火上点着，再用它点烟 | 无 |
| 2 进房 | 实时演算 | 走廊里看着 302 的门 → 门向里推开 → 走到床边躺下 → 关床头灯 → 闭眼 | 内心："Can't be bothered with the shoes." |
| 3 夜里 | 闭眼，黑屏 | 房外传来结构重构声（creak / thud / 门链落地，约 7.6 s，空间化）；进行到一半时房型片区坍缩（S-02 仪式 `collapse("room302_layout")`），最后一声 latch | 无 |
| 4 早晨 | 实时演算 → 玩家接手 | 睁眼，镜头从床上转向原来门的位置：房间变了形，门没了，中间多了一根柱子 | "...This isn't the room I fell asleep in." / "Where's the door?" |
| 5 通风口 | 玩家走动 | 绕房间（也就是绕柱）走一圈 → 越过割面换到叶 1：床头钟跳六小时，北墙顶上的抹灰在背后变成通风口，晨光从风道里斜照进来 → 侦探抬头，镜头推向它 | "A draught. From up there." / "The vent... it's big enough to crawl into." / "Let's have a look up there." |
| 6 又不见了 | 玩家走动 | 同向再绕一圈（720°）回到叶 0，通风口又成了墙，此时爬不上去；反向绕一圈它回来 | "...It was there a moment ago." |
| 7 爬进去 | 玩家走动 | 通风口在时按 E 爬上去 → 黑场，「未完待续」 | 无 |

**两套房型**（`Room302/Layout` 是 `ObservedSector3D`，形态 `Night` 与 `Morning`，修改器 `QuantumSubject`：`ONE_SHOT_LOCK`、`RITUAL`、`superposed` 关、不写档；床、床头柜、床头灯放在 `Room302/Shared`，两套共用）：

| | 夜里 | 早晨 |
|---|---|---|
| 平面 | 4.4 × 5.6 m 矩形，层高 2.7 m | 六边形：北墙内收到 z 1.0，西墙斜置，东南多出一个凹室，层高 3.4 m；中央偏南一根 0.5 m 方柱 |
| 门 | 北墙 x 0.9，门外一段走廊，尽头是楼梯（安全出口 `corridor_stairs`） | 无 |
| 窗 | 南墙 x 3.3，夜色与街灯冷光 | 无（密封）；晨光只从通风口后的风道照进来——灯与光柱放在 `VentSheet` 的 Vent 形态里，叶 0 封着就没有；室内反光叶 0 灰、叶 1 冷（`BounceTint`） |
| 规则节点 | 拓扑门 `room302_door`（302 → 走廊）、`corridor_stairs`（走廊 → 楼梯，安全） | 割线 `room302`（柱南到南墙，½ 自旋）；床头钟（叶 0 七点，叶 1 一点）；`VentSheet` 事实开关（`phase_room302 == 1`，只在看不见时换）：叶 0 是抹灰，叶 1 是通风口与安全出口 `vent_exit` |
| 其他 | 洗手台在南墙，木箱在床尾 | 洗手台在凹室，木箱在通风口下；通风口在北墙顶部 2.2–2.62 m，后接 2 m 风道 |

两套房型都有出路，S-02 的不困死体检通过；坍缩后夜里那套离开场景树，早晨那套显示，环境光同时调亮。

## 9. 运行

```
Godot --headless --path . -s levels/sandbox/build_observation_testbed.gd
Godot --headless --path . -s levels/sandbox/build_room302_opening.gd
Godot --headless --path . -s res://tests/e2e/observation_testbed_test.gd
Godot --headless --path . -s res://tests/e2e/room302_opening_test.gd
Godot --headless --path . -s res://tests/e2e/quantum_rule_testbed_test.gd
Godot --headless --path . -s res://tests/e2e/spin_rule_testbed_test.gd
Godot --path . -s res://tools/capture/capture_observation_hold.gd   # 真实窗口截图 → .runtime/observation_hold/
```
