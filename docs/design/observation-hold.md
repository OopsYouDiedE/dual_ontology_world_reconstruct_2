# 观测锚定（Observation Hold）· 机制与两个白模

> 代码：`world/observation/`（场景构件）、`gameplay/observation/`（判定与闭眼）。白模：`levels/sandbox/observation_testbed.tscn`（机制试验屋）、`levels/sandbox/room302_opening.tscn`（302 开局剧情）。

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
| 没有吸收态死局 | `ObservationStateGraph` 穷举「灯 × 钉 × 片区形态 × 口袋」的全部状态，用反向 BFS 确认每个状态都能到达目标、也能回到起点 | 试验屋 160 个状态，302 房 40 个状态，死局都是 0 |
| 物体守恒 | evict 机制 | 试验屋：手提箱被放到门边 |
| 碰撞原子切换 | 同一时刻只有当前形态在场景树里（网格、碰撞体、交互物一起进出），并且门口有人时不切换 | 试验屋 |
| UI 打开即冻结 | `set_suspended(reason)`：F2 蓝图、读半张须知、剧情段都会冻结判定，冻结期间也不能操作 | 两个测试 |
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

| 幕 | 画面 | 台词（英文为测试基准） |
|---|---|---|
| 1 前台 | 第一人称看柜台：经理白模、钥匙格、三联蜡烛。须知被撕成两半，一半送到烛火上点了烟，烟头亮起 | 前台："Three-oh-two. Third floor, end of the hall." / "House rules. Read them before you turn in." / "...That was the last copy." — 内心："Half is plenty." |
| 2 302 | 跳过上楼。躺着的视角（14° 侧倾）→ 关掉床头灯 → 屋里一片昏暗，镜头 3 s 缓推到床头灯上 → 眼睑合上 | 内心："Can't be bothered with the shoes." |
| 2 闭眼 | 门没有任何东西稳住：creak → thud + 门链落地 → latch | — |
| 3 醒来 | 门的位置变成补过的墙，衣钩、门垫、门链留在墙脚 | "Something fell. Over by the door." / 看到墙时："I came in through there." / 门链、衣钩各有一句 |
| 4 破局 | 可以开灯（灯会把墙稳住）、照洗手台上方的镜子（看到身后）、从窗框拔出木楔或从烟灰缸拿铜元；关灯后闭眼，门回来；把钉压在门槛上，开门出去，进入 north_corridor | "Back. As if it never left." / 没钉就出门："Not yet. The slip said something about the threshold." / "Three-oh-two. Still a door." |

**半张须知**：右半张烧掉了，每条规则都缺了结尾。例如 "1. While you are awake, keep a lamp l"、"4. Before you go out, set a coin or a wedge under the thr"。剩下的半句正好是解谜线索。

**说话人标签**：只用了职务名「前台」，没有在人物报出姓名之前写名字。

## 9. 运行

```
Godot --headless --path . -s levels/sandbox/build_observation_testbed.gd
Godot --headless --path . -s levels/sandbox/build_room302_opening.gd
Godot --headless --path . -s res://tests/e2e/observation_testbed_test.gd
Godot --headless --path . -s res://tests/e2e/room302_opening_test.gd
Godot --path . -s res://tools/capture/capture_observation_hold.gd   # 真实窗口截图 → .runtime/observation_hold/
```
