# 关卡设计清单：Level 37 · Sublimity（崇高 / 泳池房） (`backrooms_level_37`)

- **校验状态**：`PASS`（错误 0 条）
- **能力特例**：`allow_jump=true`, `allow_lamp=true`, `allow_stomp=true`, `allow_teammate_call=true`

## 1. 场景物体（统一家具库 `AcademyFurnitureCatalog`）
| ID | 资产类型 | 家具库 ID | 坐标 | 分区 |
|---|---|---|---|---|
| `l37_main_pool_hall` | architectural | `poolrooms_arched_hall` | `(0.00, 0.00, -7.00)` | 主泳池拱廊大厅 |
| `l37_skylight_atrium` | architectural | `poolrooms_skylight_atrium` | `(0.00, 0.00, -25.00)` | 天窗中庭与深水井 |
| `l37_deep_plunge_basin` | architectural | `poolrooms_deep_plunge` | `(0.00, -2.60, -25.00)` | 天窗中庭与深水井 |
| `l37_maze_canals` | architectural | `poolrooms_nonsensical_canals` | `(16.00, 0.00, -12.00)` | 非欧几里得迷宫水道 |
| `l37_dead_end_stairs` | architectural | `poolrooms_dead_end_stairs` | `(16.40, 0.00, -8.50)` | 非欧几里得迷宫水道 |
| `l37_dark_corridor` | architectural | `poolrooms_dark_transition` | `(27.50, 0.00, -16.50)` | 远端暗廊过渡带 |
| `l37_bench_west` | recipe | `bench` | `(-8.40, 0.52, -3.60)` | 主泳池西侧干廊 |
| `l37_rules_booklet` | recipe | `rules_booklet` | `(-8.20, 0.98, -3.50)` | 主泳池西侧干廊 |
| `l37_loose_papers` | recipe | `loose_papers` | `(-8.35, 0.98, -4.00)` | 主泳池西侧干廊 |
| `l37_lamp_east_mouth` | recipe | `caged_lamp` | `(9.30, 2.85, -14.40)` | 迷宫水道入口 |

## 2. 可交互点（双模三态 `DualModeInteractionHud`）
| 组 ID | 标题 | 局部热点 | 动作动词 | 触发动作 ID | 解锁条件 |
|---|---|---|---|---|---|
| `l37_water_surface` | 微温青碧池水 | 浅水波纹 | 伸手探试水温与水流 | `probe_lukewarm_water` | 默认开放 |
| `l37_ceramic_tile` | 无瑕白瓷砖柱 | 方形白瓷与砖缝 | 近距离检查砖缝与釉面 | `inspect_ceramic_tiles` | 默认开放 |
| `l37_endless_stairs` | 深水区无尽白瓷阶梯 | 沉水阶梯 | 俯身探查水下阶梯深度 | `probe_submerged_stairs` | 默认开放 |
| `l37_endless_stairs` | 深水区无尽白瓷阶梯 | 池沿折返记号 | 在浅水边缘记下折返方位 | `mark_wading_turnback` | stairs_probed |
| `l37_dark_corridor_echo` | 远端暗廊水声回响点 | 幽暗水道口 | 驻足辨听暗廊深处回声 | `listen_dark_corridor` | 默认开放 |
| `l37_wanderer_notes` | 廊边干燥手记 | 手写泳池房备忘 | 翻阅前人留下的涉水备忘 | `read_poolrooms_notes` | 默认开放 |

## 3. 触发方式总表
| 触发 ID | 触发方式 | 来源对象 | 条件 | 结果动作 / 台词 |
|---|---|---|---|---|
| `trg_enter_sublimity` | 进入主拱廊大厅自动触发 | `l37_main_pool_hall` | 首次踏入齐膝浅水区 | 播放泳池房初见独白并开启静谧水声环境 |
| `trg_skylight_atrium` | 穿过北侧三联拱门触发 | `l37_skylight_atrium` | 进入天窗中庭视野范围 | 呈现中庭天光与深水井色彩梯度提示 |
| `trg_submerged_stairs_depth` | 靠近深水阶梯边缘触发 | `l37_deep_plunge_basin` | 步至深水井落差处 | 提示水深骤增，需确认折返方位 |
| `trg_dark_corridor_echo` | 同行者接近东端暗廊前摇 | `l37_dark_corridor` | 林澈走向无照明暗廊且未及时劝阻 | 4.5s 可视前摇：玩家按 Q/E 喊停，避免贸然涉入暗水区 |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_entry_sublimity` |  | `resident` | 四周全是洁净得近乎失真的白色方瓷，齐膝深的青碧池水微微荡漾。没有人的脚步声，只有柔和的水波回响。 |
| `dlg_water_lukewarm` |  | `resident` | 池水微温，清澈见底，几乎闻不到刺鼻的消毒水味。明明看不见进水口，水面却始终保持着缓慢而规律的微澜。 |
| `dlg_tile_pristine` |  | `resident` | 每一块白瓷砖都完好无损，连水线附近的砖缝也找不到一丝水垢、青苔或裂纹，像是刚刚铺设完毕却从未对外开放。 |
| `dlg_atrium_light` | 林澈 | `resident` | 抬头看中庭的天窗——光是从正上方漫射下来的，把深水池照成了另一层青绿色。这里安静得让人舍不得出声。 |
| `dlg_stairs_depth` |  | `resident` | 白瓷阶梯一级级沉入水底，越往下水流越显幽青。水下能看清至少八级台阶，再深处便只剩晃动的折射光网。 |
| `dlg_stairs_marked` |  | `resident` | 记住了北侧三联拱门和西廊长椅的相对位置——在这种对称的白瓷空间里，多看一眼方位总没错。 |
| `dlg_dark_echo` |  | `resident` | 东侧那条走廊没有天窗，光线在两道拱门后便骤然收暗。水滴落下的回声拖得很长，仿佛里面藏着更宽阔的暗水池。 |
| `dlg_wanderer_memo` |  | `resident` | 纸页写着简洁的字句：“留在有天光的浅水大厅里喘口气；遇到通向实墙的盲梯不必惊讶；绝不要在没有照明时走进全黑的暗廊。” |
| `dlg_lin_dark_mistake` | 林澈 | `resident` | 那条暗廊里的水声听着很规律，像是前面还有一处大池子……我顺着墙边探进去看一眼。 |

## 5. AI 动作路线与规则前摇
### 角色：林澈 (Lin) (`lin_observer`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(-2.20, 0.34, -4.50)` | 涉水穿行主拱廊大厅并观察白瓷柱列 | `L37-Shallow` | 0.0s | `dlg_entry_sublimity` |
| 2 | `(-1.50, 0.34, -17.50)` | 驻足天窗中庭入口仰望顶部漫射天光 | `L37-Atrium` | 0.0s | `dlg_atrium_light` |
| 3 | `(14.00, 0.34, -14.40)` | 沿迷宫水道查看死胡同白瓷盲梯 | `L37-Maze` | 0.0s | `dlg_tile_pristine` |
| 4 | `(22.40, 0.34, -16.50)` | 受异常回声吸引准备独自涉入无照明暗廊（需玩家劝阻） | `L37-DarkWater` | 4.5s | `dlg_lin_dark_mistake` |
