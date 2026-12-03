# 《沉睡学院》03:38 · 值夜休息室

开场把玩家的目标逐步放远：先看清勉强照亮一角的房间，再按信上的指示找到值夜廊，最后跟随霍铎一起去看大厅里的摆。桌面是室内的第一个目标，霍铎是离室后的第一个人，摆动声把本段接回学院主线。

台词、提示及状态的真源为 [`AcademyStoryScript.gd`](../../gameplay/screenplay/AcademyStoryScript.gd) 的 `IN wake_room`。下文用于场景接入与排演。

## 排演与动线

| 拍点 | 玩家在做什么 | 场景如何引导 |
| --- | --- | --- |
| 1 · 睁眼 | 从床边起身，第一次取得移动与视角控制。 | 起身朝向桌边的通路。提灯暖光照出桌面摊开的手写信纸和会反光的怀表；房门在桌边通路之后。短提示 `Press W to move forward`。 |
| 2 · 桌边 | 移动鼠标对准桌上三件各自独立的热点，按 E 依任意顺序收下。 | 桌边留一段必经的通过宽度，让玩家经过桌面交互距离。信给出明确路线：黄铜条 → 值夜廊 → 大厅；表的走秒与暖的灯罩让人察觉这里不久前有人来过。 |
| 3 · 房门 | 提前推门时听见一句心声；收齐后推门并跨出去。 | 少一件时点名缺的物品；少两件以上时指回桌子。锁舌声从身后传来，门扇合拢、上锁后才出现 `A click behind me. The door's locked.` 玩家仍可回头查看门。 |
| 4 · 文具过道 | 沿地面黄铜条走过叠放的值夜用品，再转过一处折角。 | 较低的顶棚先收窄视野，墙边书架给转角做路标。黄铜条贯穿转角；这一拍留空字幕与操作提示。 |
| 5 · 值夜廊 | 折角后看见更深的连续拱段，以及廊端拱门旁的霍铎。 | 一窄一宽的明暗变化把视线送到人影。霍铎朝来者转身示意，隔着几米说 `Over here. Follow the brass strip.` 等玩家自己靠近；保留地面引导的可读性。 |
| 6 · 会合 | 走近并按 E，听他报上名字，提议一起去大厅查看摆动声。 | 霍铎说到大厅时看向前方入口。场景可在交谈后开放跟随或引导，但玩家继续掌握移动。初见台词保留尚未查证的声响线索。 |

过道、折角、拱段和连接门洞交给项目原有 ArchBuilder；家具和小型陈设走统一目录与加载管线。声音方向、暖光下的可交互轮廓以及黄铜条比箭头更重要。三件物品的 E 热点分开，门合拢后过道侧仍须有安全站位。

## 宿主接口

新游戏创建 `AcademyStoryScript.engine()`，调用 `load_scene("wake_room", true)`。宿主负责物理交互、门窗碰撞和动作表现；剧情只依据已发生的动作改写逻辑状态。每帧 `story.tick(delta, caption_busy)` 推进时钟和提醒冷却。`fire()` 返回本次要呈现的 posts；在同一宿主选择这一返回通道或订阅 `posted`，只呈现一次。

| 传给 `story.fire(kind, id)` | 调用时机 | 接口结果 |
| --- | --- | --- |
| `event`, `opening_wake` | 起身完成，控制交还的第一帧 | `opening_hint_move` |
| `event`, `opening_look_hint` | W 提示消失后；观察到玩家已经主动转视角时可省略 | `opening_hint_look` · `Move the mouse to look around` |
| `event`, `opening_interact_hint` | 桌上仍有物品，且至少一个物品首次进入 E 的实际交互范围 | `opening_hint_interact` · `Press E to interact` |
| `interact`, `opening_letter` / `opening_watch` / `opening_lamp` | 相应物品成功拿起后；每件各发自己的 ID | `opening.letter_held` / `watch.held` / `lamp.held`。最后一件把 `opening.exit_ready` 置真。 |
| `interact`, `opening_exit` | 玩家尝试推门或从室内越过关闭门的近侧阈值 | `opening.exit_ready` 为假时保持门关闭，本次可能返回缺件心声；为真时由宿主开门。本调用无开门 hook。 |
| `event`, `opening_room_locked` | 玩家通过出口，人体离开门扇扫掠区，宿主确实合门并上锁后 | `opening.room_locked = true`；一次锁闭心声。 |
| `event`, `opening_stationery_passage` | 门锁后进入第一段 | `opening.route_stage = 1`，无字幕。 |
| `event`, `opening_service_gallery` | 门锁后抵达第二段 | `opening.route_stage = 2`，无字幕；优先就近判定，跳过第一个区时仍能记第二段。 |
| `event`, `opening_hale_visible` | 门锁后，霍铎在前方无遮挡，玩家能看清他 | `opening_hale_signal`；以该 post 为抬手示意的时点。 |
| `interact`, `opening_hale` | 门锁后，玩家进入他的 E 热点并主动搭话 | `opening_hale_meet`，设置 `hale.met`、`hale.named`；近处交谈后远招呼自动跳过。 |

- 三条操作提示是 `by == "opening_hint"` 的一次性 post。复用统一 HUD 已有提示位置，静音、细字、一次一条，不中断控制。输入已经完成就收提示；快速抵桌时优先 E。统一字幕保留给 `thought` / `hale`，信件 `by == "opening_letter"` 进阅读层或静音文字，不给纸张配人声。
- 缺件心声只有再次尝试离室才检查，同一缺件提示间隔至少四秒。物品收取和锁闭通过独立的静默 cue 记账，字幕被新动作覆盖时，物品和门的状态保持稳定。
- 过门的物理判定由宿主完成。玩家只探身到门口时保持开门；玩家在廊内站稳且门扇范围空出后，再播放合门、锁舌声并锁住碰撞。锁闭后从廊侧检查门时，只需保留锁住的反馈。
- `wake_room` 从 03:38 起按大厅的速率走时。进入 `public_hall` 时，由 `FirstWatch` 将装备、霍铎已自我介绍的状态与当前时间传给大厅剧情。原 `public_hall` 独立入口仍可从初始状态开始。

## 提测走法

1. 醒来直奔出口，依次验证零件、少两件、少一件；最后一件换成信、表、灯各走一次。开门之前仍可走回桌边。
2. 连按 E 和快速移动鼠标，检查提示逐条退场，信可读，且桌上物品只收一次。站在门框附近确认不会夹人或提前上锁。
3. 锁后回头确认无法折返；沿黄铜条过折角，确认首次招呼来自画面前方的霍铎。在较近处直接尝试 E 时也能听到自我介绍。重复经过走廊和重复 E 均不会重播初见。
