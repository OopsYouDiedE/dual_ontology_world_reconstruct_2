# 常驻世界规则：量子态（S-02）与绕柱换叶（S-06）

规则书第一批落地的规则里，这两条最先做成**常驻规则**：像操作系统的常驻服务一样装在每个关卡里，场景中出现带语义标签的节点就自动醒来，没有就休眠。关卡作者只往场景里放**节点或修改器**，不写规则代码，也不新增任何界面——玩家看到的一切（门换了、钟针跳了、灯变冷了）都在世界里，规则的绘制只在编辑器和 F2 蓝图里出现。

| 规则 | 一句话 | 场景里放什么 | 测试场景 |
|---|---|---|---|
| S-02 量子态 · 观测锚定 | 没人看着的房间片区会变；主路径上的变化走过即永久定形，次要的变化严格按序轮换；锚点能替你“看着” | `ObservedSector3D` + 修改器 `QuantumSubject`、`QuantumAnchor3D`、`PortalPort3D` | `levels/sandbox/quantum_rule_testbed.tscn` |
| S-06 绕柱换叶 · 自旋割线 | 绕柱子走一圈，房间到了“另一叶”；½ 自旋要 720° 才回原样，⅓ 要 1080°；绕数与转向序列能开锁；接缝让环廊三个拐角就闭合 | `BranchCutPlane3D`、`FactSwitch3D`、`PortalPort3D`、`PhaseIndicator3D` | `levels/sandbox/spin_rule_testbed.tscn` |

两条规则都已接进开局剧情 302（§5）。

## 1. 常驻规则宿主

| 部件 | 位置 | 职责 |
|---|---|---|
| `WorldRuleHost` | `framework/rules/` | `AcademyLevelBase` 自动装上（场景里可预置一个 `WorldRuleHost` 节点改参数）。`attach` 时按注册表逐条规则查标签：有标签节点 → 实例化该规则；没有 → 记入 `dormant`。每个物理步依次 `step` 醒着的规则，合并它们的事实到共享事实表 `facts`，再让所有“事实读者”（组 `fact_reader`）按表达式更新 |
| `WorldRuleSystem` | `framework/rules/` | 规则基类：`RULE_ID / TITLE_ZH / TITLE_EN / TAGS`，`attach(nodes)`、`step`、`facts`、`handle_action`、`capture / restore`、`save_state / load_state`、`audit`、`describe` |
| 注册表 | `project.godot` → `academy/world_rules/systems` | 目前 `gameplay/observation/QuantumRule.gd`（标签 `quantum`、`quantum_anchor`）、`gameplay/topology/SpinRule.gd`（标签 `branch_cut`、`portal_seam`）。framework 不引用 gameplay，靠这张表接线 |
| `FactExpression` | `framework/rules/` | 读者用的表达式：`phase_atrium == 1`、`winding_a == 3 and winding_b == -2`、`tail_a.ends_with("LLLRR")`、`phase_x == 1 and not anchored_x`。`check()` 列出表达式里没人发布的事实名 |
| `ActiveRulesProbe3D` | `framework/rules/` | 房间角标节点（不是界面）：列出它所在房间会唤醒的规则；超过 `max_rules` 或规则体检有问题时变成警告。编辑器里常显，游戏里只在 F2 显示 |
| `RuleGizmo` | `framework/rules/` | 规则节点的绘制（割面、接缝框、home 盒、锚线）；编辑器常显，游戏里只在 F2 显示 |

**关卡接口**（`AcademyLevelBase`）：

| 接口 | 说明 |
|---|---|
| `world_rules` | 本关的宿主 |
| `get_level_player()` | 关卡覆写，返回玩家节点（规则跟随它的身体）；默认找组 `player` |
| `_on_world_rules_attached()` | 规则醒来后的钩子：取 `world_rules.system("S-02")` 等，接信号 |
| 交互路由 | 关卡动作先交给醒着的规则（`obs_lamp:` `obs_anchor:` `obs_collapse:` `obs_mirror:` `obs_socket:`），规则处理过则 `ctx.handled_by_rules = true` 再交给 `_on_level_action` |
| F2 蓝图 | 冻结全部规则（`set_suspended("blueprint")`），显示规则绘制与角标；检查器增加“6. 常驻规则”一节（醒着的规则、休眠的规则、体检结果、事实表） |
| 存档 | `user://world_rules/<level_id>.json`，只存必须跨访问保留的东西（一次性坍缩）；`forget_saved()` 清档 |

**树外形态也算数**：`ObservedSector3D` 和 `FactSwitch3D` 只把当前形态留在树里。宿主扫描标签与读者时会穿过它们暂存在树外的形态（`shapes_out_of_tree`），所以“还没出现的那套房型”里的割线照样唤醒 S-06，读者的快照键也按它将来的路径命名（`Room302/Layout/Morning/VentSheet`），进出树前后一致。

## 2. 量子态 S-02

节点：`ObservedSector3D`（片区，形态是子节点）+ 子节点修改器 `QuantumSubject`。判定循环沿用观测锚定（`docs/design/observation-hold.md`）：钉、光、视线、镜像任一“握住”就不变，没人握住超过漂移时间就换下一形态，一次注视最多换一次。

| 生命周期 | 用途 | 行为 |
|---|---|---|
| `ONE_SHOT_LOCK` 一次性锁定 | 主路径状态：门、通道、捷径 | 坍缩前是叠加态（`superposed` 开：正常漂移；关：保持作者形态直到仪式）。确认方式 `PASS_THROUGH`：在它显示 `collapse_variant` 时走过去即坍缩；`RITUAL`：由剧情的仪式（入睡、点灯……）调用 `collapse`。坍缩后由自身锁定，永不再变，`persist` 开时写入存档。坍缩前可以用锚点一直“看着”它预览——走过去才是确认 |
| `CYCLIC_ORDER` 循环有序 | 次要状态：线索、踏板、侧门 | 每次无人看着 `cycle_seconds` 秒，严格按 `index → (index + 1) % N` 走一步，从不随机；两三次回头必能等到想要的形态。安全出口不得包含在它的任何形态里 |

**锚点** `QuantumAnchor3D`（替玩家“看着”目标；目标可以是片区，也可以是割线）：

| 模式 | 何时握住 | 测试场景里的样子 |
|---|---|---|
| `LIGHT_CIRCUIT` 光路 | 绑定的灯亮着，不论玩家看向哪里 | 电闸灯握住暗处的金库门；⅓ 自旋厅的柱灯握住割线相位 |
| `MIRROR_FRUSTUM` 镜像视锥 | 玩家正看着镜子、镜中照见目标（闭眼不算） | 西墙镜子握住身后的侧门 |
| `STATIC_SNAPSHOT` 快照 | `engaged` 时（可设为能交互地钉上 / 取下） | 钉在黑板旁的照片握住黑板 |

**不困死校验**（`QuantumConnectivity`，设计期体检：节点警告、角标、宿主 `audit()`、测试）：每个 `PortalPort3D` 是区域图的一条边（`zone → leads_to`），片区形态里的门只在该形态存在，事实开关里的门视为可通行（相位、绕数走路就能得到）。

| 检查 | 内容 |
|---|---|
| safe | 安全出口（`safe_exit`）永不属于循环片区，也不属于把它列为安全出口的片区 |
| every | 一次性片区的每个形态 × 循环片区的所有状态组合下，每个可能所在的区域都还能走到安全区域 |
| once | 一次性坍缩后，它所在的房间仍能走到安全出口，且不会把原本连通的两处撕开 |

**事实**：`variant_<id>`、`collapsed_<id>`、`anchored_<id>`（片区或割线被锚点握住）、`room_unanchored`。

**测试场景** `quantum_rule_testbed.tscn`（场景里没有预置导演，规则自己建）：

| 位置 | 内容 | 验证点 |
|---|---|---|
| 北墙 VAULT | 一次性墙 / 门，暗处；电闸灯 = 光路锚点 | 无人握住时变门；灯亮时任何朝向都保持；门形态时走过 → 永久定形并写档；下次进入从存档恢复；复位铃清档 |
| 东墙侧门 | 循环 墙 → 门 → 铁栅 | 每次移开视线严格走一步；站在门洞里不会关；镜子握住背后的它 |
| 西墙黑板 | 循环 空白 → 半截 → 密码；照片 = 快照锚点 | 读到完整密码后钉上照片，背对它 12 s 不变，开保险箱 |
| 出口 | STAIRS、SERVICE STAIRS（安全出口） | 去掉 STAIRS 的安全标记 → 体检报告前厅被困、角标变警告 |

## 3. 绕柱换叶 S-06

| 节点 | 作用 |
|---|---|
| `BranchCutPlane3D` | 从柱子（或任一奇点）到墙的隐形割面，局部 XY 矩形，箭头 +Z。顺箭头越过 `phase + 1`，逆箭头 `− 1`（模 `modulus`），`winding` 记带号圈数，`tail` 记最近的转向记号（`plus_token` / `minus_token`，默认 L / R）。`home_size` 非零时离开这个盒子即复位（除非被锚点握住）。被锚点握住时越过不计 |
| `FactSwitch3D` | 按事实表达式显示一个子形态（布尔取 0/1，数字取下标）；`swap_unseen` 只在玩家看不见（视锥外或被挡住）时换；`latch` 离开形态 0 后不再回去 |
| `PhaseIndicator3D` | 相位表：`ROTATE` 指针（½ 自旋一叶 180° = 钟针跳六小时）、`LAMPS` 灯板（左圈白、右圈青）、`SELECT` 只亮第 N 盏（白、红、蓝三色球）、`TINT` 灯光染色（换叶后灯光变冷）。体检要求每条割线至少有一个读它的相位表——玩家必须看得见自己换了叶 |

| `modulus` | 含义 | 回原叶 |
|---|---|---|
| 2 | ½ 自旋 | 两圈（720°） |
| 3 | ⅓ 自旋 | 三圈（1080°） |
| 1 | 不换叶，只计圈数 | — |

**事实**：`phase_<轴>`、`winding_<轴>`、`tail_<轴>`、`anchored_<轴>`、`spin_tail`、`pillar_orbit_complete`。

**与量子锚的联动**：锚点以割线为目标时，`anchored_<轴>` 为真，越过割面不换叶、离开 home 也不复位；门的表达式可以同时要求“相位 + 没被握住”（`phase_atrium3 == 1 and not anchored_atrium3`）。

**测试场景** `spin_rule_testbed.tscn`（中央大厅连四个区）：

| 区 | 机关 | 验证点 |
|---|---|---|
| 北 · ½ 自旋厅 | 柱北割面；两只钟 + 大厅外一只、两盏染色灯、转向墙的肖像、西墙 RELIC 门（叶 0 铁门，叶 1 木门敞开） | 一圈换叶、两圈回家、反向一圈退回；被看着时门等着换，移开视线才换 |
| 东 · ⅓ 自旋厅 | 柱东割面，home = 整个大厅；三色球；三脚架柱灯 = 光路锚点；北走廊拐角后的门要蓝叶（2），南墙小门要红叶（1）且柱灯关 | 三叶轮换、1080° 回家；不开灯离厅即复位，拐角后的门在墙挡住时关上；开灯后带着蓝叶穿过走廊进终点房；关灯后终点房有自己的 ROOF STAIRS 出口；小门开了不再关 |
| 南 · 双柱绕数室 | A 柱割面向西、B 柱割面向东（两柱之间走不算对方的圈）；两块灯板 | 左绕 A 三圈 + 右绕 B 两圈开南墙金库（保持）；A 的转向序列 L L L R R 开西墙砖龛；同时绕两柱两边都计 |
| 西 · 角亏环廊 | 方形回廊绕一个实心块；西段接缝 ↔ 南段接缝 | 左转、右转各走一圈都只拐三个弯回到原处；朝向随接缝转 90°；靠内侧走出来仍在内侧 |

## 4. 拓扑门与接缝 `PortalPort3D`

`PortalPort3D` 继承 `FactSwitch3D`，一个节点三种用途：

| 用途 | 设置 | 说明 |
|---|---|---|
| 图 | `zone`、`leads_to`、`one_way`、`safe_exit` | 量子规则不困死校验的边；`safe_exit` 标记规则永远不许碰的出路（带表达式的安全出口会被警告） |
| 门 | `expression` + 形态子节点 | 形态 0 = 关，其余 = 开 |
| 接缝 | `link` 指向另一个 `PortalPort3D`（成对） | 从正面（+Z 一侧）逆箭头穿过 → 从对方正面顺箭头出来，位置、朝向一起搬（`ShoulderPlayer3D.teleport_by`）。四个直角的回廊用一道接缝跳过一个拐角，三个拐角（270°）就闭合——“角亏”。接缝后面那段回廊要与对方前面那段全等（同样的拐角灯、壁灯），透过开口看到的就是走过去会到的 |

## 5. 开局剧情 302

开局（`levels/sandbox/room302_opening.tscn`，剧情见 `docs/design/observation-hold.md` §8）原来就用量子态讲“睡一觉，房间变了形”。现在这件事交给常驻规则：

| 段 | 规则 | 做法 |
|---|---|---|
| 进房、入睡 | S-02 | 房型是一个量子片区 `Room302/Layout`（形态 Night / Morning），修改器 `QuantumSubject`：`ONE_SHOT_LOCK`、`RITUAL`、`superposed` 关、不写档。夜里它保持作者形态（锁住），闭眼入睡就是仪式：重构声进行到一半时 `collapse("room302_layout")`，房型坍缩成早晨的形状并永久定形；夜里那套离开场景树 |
| 不困死 | S-02 体检 | 夜里：302 的门 → 走廊 → 走廊尽头的楼梯（安全出口）；早晨：北墙顶上的通风口（安全出口，`vent_exit`）。两种房型都有出路，体检通过 |
| 醒来 | S-06 | 早晨的房间中央多了一根柱子，割面从柱南到南墙（½ 自旋）。醒来时在叶 0：北墙一片平整 |
| 绕房间一圈 | S-06 | 绕房间走一圈就是绕柱一圈：越过割面换到叶 1——床头钟跳六小时，北墙顶上的抹灰（`VentSheet` 形态 Plaster）在他背过身时成了通风口（形态 Vent）；早晨的房间没有窗，晨光只从通风口后的风道照进来（灯与光柱都在 Vent 形态里），室内反光由灰转冷（`BounceTint`）。通风口第一次出现即触发“注意到通风口”的镜头与三句台词 |
| 再绕一圈 | S-06 | 720° 回到叶 0：通风口又成了墙，台词 "...It was there a moment ago."；此时爬不上去。反方向再绕一圈，它回来 |
| 爬进通风口 | — | 开局结束 |

规则节点全部写在场景里（生成脚本 `levels/sandbox/build_room302_opening.gd`），关卡脚本只接剧情：取 S-02 的导演做闭眼与床头灯，听 `VentSheet.switched` 推进“注意到 / 又不见了”。

## 6. 运行与测试

```
Godot --headless --path . -s levels/sandbox/build_quantum_rule_testbed.gd
Godot --headless --path . -s levels/sandbox/build_spin_rule_testbed.gd
Godot --headless --path . -s levels/sandbox/build_room302_opening.gd
Godot --headless --path . -s res://tests/framework/world_rule_host_test.gd
Godot --headless --path . -s res://tests/e2e/quantum_rule_testbed_test.gd
Godot --headless --path . -s res://tests/e2e/spin_rule_testbed_test.gd
Godot --headless --path . -s res://tests/e2e/room302_opening_test.gd
Godot --path . -s res://tools/capture/capture_world_rules.gd   # 真实窗口截图 → .runtime/world_rules/
```

两个测试场景的按键：WASD、鼠标、E 交互、F3 规则读数、F2 蓝图（冻结规则、显示割面 / 接缝 / 角标），量子场景长按 B 闭眼；桌上的铃复位全部。
