# 关卡设计清单：Level 0 · Threshold（阈值） (`backrooms_level_0`)

- **校验状态**：`PASS`（错误 0 条）
- **能力特例**：`allow_jump=true`, `allow_lamp=true`, `allow_stomp=true`, `allow_teammate_call=true`

## 1. 场景物体（统一家具库 `AcademyFurnitureCatalog`）
| ID | 资产类型 | 家具库 ID | 坐标 | 分区 |
|---|---|---|---|---|
| `l0_arch_shell` | architectural | `threshold_maze_shell` | `(0.00, 0.00, -5.00)` | 黄色大厅主体 |
| `l0_hall_bench` | recipe | `bench` | `(-1.80, 0.00, -0.80)` | 主大厅柱网区 |
| `l0_hall_crates` | recipe | `crates` | `(4.60, 0.00, 1.80)` | 主大厅东侧隔断 |
| `l0_corridor_desk` | recipe | `reception_desk` | `(-10.80, 0.00, -4.20)` | 西侧错位走廊 |
| `l0_corridor_papers` | recipe | `loose_papers` | `(-10.70, 1.06, -4.00)` | 西侧错位走廊 |
| `l0_stair_lamp` | recipe | `floor_lamp` | `(-3.60, 0.00, -9.80)` | 盲梯错层平台 |
| `l0_manila_desk` | recipe | `pedestal_desk` | `(8.20, 0.00, -16.80)` | 马尼拉房间 |
| `l0_manila_chair` | recipe | `high_back_chair` | `(8.20, 0.00, -15.60)` | 马尼拉房间 |
| `l0_manila_lamp` | recipe | `banker_lamp` | `(8.85, 0.78, -16.95)` | 马尼拉房间 |
| `l0_manila_papers` | recipe | `loose_papers` | `(7.85, 0.78, -16.75)` | 马尼拉房间 |
| `l0_manila_booklet` | recipe | `rules_booklet` | `(8.35, 0.78, -16.65)` | 马尼拉房间 |
| `l0_manila_shelf` | recipe | `bookshelf` | `(10.60, 0.00, -16.20)` | 马尼拉房间 |
| `l0_manila_board` | recipe | `chalkboard` | `(5.45, 0.00, -16.40)` | 马尼拉房间 |
| `l0_manila_crates` | recipe | `crates` | `(10.30, 0.00, -13.60)` | 马尼拉房间 |
| `l0_red_fringe_crates` | recipe | `crates` | `(-11.40, 0.00, -14.80)` | 红房边缘通道 |

## 2. 可交互点（双模三态 `DualModeInteractionHud`）
| 组 ID | 标题 | 局部热点 | 动作动词 | 触发动作 ID | 解锁条件 |
|---|---|---|---|---|---|
| `l0_damp_carpet` | 潮湿霉斑地毯 | 深色水渍区 | 俯身取样检测潮湿液体 | `sample_damp_carpet` | 默认开放 |
| `l0_ballast_panel` | 荧光灯配电箱 | 过热镇流器 | 检查高频嗡鸣电路 | `inspect_ballast` | 默认开放 |
| `l0_ballast_panel` | 荧光灯配电箱 | 老旧拉闸开关 | 尝试切断走廊荧光灯 | `toggle_ballast_breaker` | ballast_inspected |
| `l0_dead_radio` | 失真无线电与指南针 | 短波对讲机 | 调频监听杂音回声 | `listen_dead_radio` | 默认开放 |
| `l0_dead_radio` | 失真无线电与指南针 | 磁针指南针 | 核对磁场方位 | `check_dead_compass` | 默认开放 |
| `l0_manila_note` | 马尼拉房间留信与裂缝 | 幸存者手写留信 | 阅读关于马尼拉房间的记录 | `read_manila_note` | 默认开放 |
| `l0_manila_note` | 马尼拉房间留信与裂缝 | 壁纸剥落裂缝 | 贴近观察裸露灰墙缝隙 | `inspect_wall_crack` | manila_note_read |
| `l0_red_fringe_warn` | 红光通道边缘标记 | 猩红反光墙角 | 停步观察深处红光（勿贸然踏入） | `observe_red_fringe` | 默认开放 |

## 3. 触发方式总表
| 触发 ID | 触发方式 | 来源对象 | 条件 | 结果动作 / 台词 |
|---|---|---|---|---|
| `trg_l0_entry_hum` | 进入主大厅自动触发 | `l0_entry_threshold` | 首次进入黄色大厅 | 建立 60Hz 荧光灯嗡鸣压迫感与隔离效应基调 |
| `trg_l0_non_euclidean_loop` | 错位柱网折返触发 | `l0_center_pillars` | 沿直线穿过三道半隔墙并回头 | 提示空间非欧几里得错位：回头即迷失原路 |
| `trg_l0_isolation_radio` | 靠近西侧登记台触发 | `l0_corridor_desk` | 接近失真无线电 2.5m 内 | 短波对讲机回放延迟三秒的自身脚步回声 |
| `trg_l0_ballast_flicker` | 操作配电箱拉闸触发 | `l0_ballast_panel` | 尝试切断走廊荧光灯电源 | 闸刀弹回，整段走廊荧光灯高频频闪 4 秒 |
| `trg_l0_manila_sanctuary` | 跨入马尼拉房间门洞触发 | `l0_manila_doorway` | 进入东北侧马尼拉纸墙隔间 | 外界刺耳嗡鸣衰减，发现幸存者留下的记录桌面 |
| `trg_l0_red_rooms_edge` | 逼近西北红光走廊触发 | `l0_red_fringe_zone` | 跨过木箱阻隔逼近红光区 | 空气骤热且嗡鸣变调，警示不可深入 Red Rooms 边缘 |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_l0_entry_hum` |  | `resident` | 泛黄的暗纹壁纸一路延伸到视野尽头。头顶的荧光灯以最大功率持续嗡鸣，脚下地毯踩上去湿冷发黏。 |
| `dlg_l0_carpet_sample` |  | `resident` | 指尖按进深色水渍，渗出的液体冰凉浑浊，带着陈旧霉味——既不是纯水，也不像任何常见清洁剂，绝对不能饮用。 |
| `dlg_l0_ballast_hum` |  | `resident` | 铁皮配电箱烫得惊人，里面的镇流器正剧烈震颤，却找不到任何通往外部主干线的进线缆。 |
| `dlg_l0_ballast_fail` |  | `resident` | 拉下闸刀的瞬间，头顶灯管剧烈闪烁了两下，随即又自己亮回满功率——这里的照明压根不受开关控制。 |
| `dlg_l0_radio_echo` |  | `resident` | 无线电里只有刺耳的白噪，夹杂着三秒前我自己踩在湿毯上的脚步回声。隔离效应下，这里收不到任何他人的信号。 |
| `dlg_l0_compass_spin` |  | `resident` | 指南针磁针缓慢而无规律地打转，每跨过一道半隔墙，所谓的“北方”就会偏折九十度。 |
| `dlg_l0_loop_disorient` |  | `resident` | 明明一直沿直线往前走，回头看去，身后那道半隔墙与旧长椅的摆位却和五分钟前完全不同。 |
| `dlg_l0_manila_enter` |  | `resident` | 墙面忽然变成了干燥的牛皮纸色，刺耳的荧光灯嗡鸣退到门外。这大概就是传闻中偶发出现的马尼拉房间。 |
| `dlg_l0_manila_letter` | 前人留信 | `resident` | “如果你读到这页纸，先坐下来平复呼吸。不要相信直线，不要试图寻找同伴的呼喊，更不要走进西北角泛红的走廊。保持冷静，留意墙角剥落的缝隙。” |
| `dlg_l0_wall_crack` |  | `resident` | 马尼拉纸壁纸在墙角卷边剥落，露出后面毫无接缝的灰冷混凝土，缝隙里透出一丝干燥的微风，仿佛通往另一层空间。 |
| `dlg_l0_red_warning` |  | `resident` | 走廊尽头的黄壁纸被不自然的猩红光线浸染，荧光灯的嗡鸣变得低沉扭曲。直觉在疯狂拉响警报——绝对不能再往前踏出一步。 |
| `dlg_l0_red_mistake` | 失联勘测员残影 | `resident` | “那边好像有不一样的红光……是不是出口的应急指示灯？我过去看一眼……” |

## 5. AI 动作路线与规则前摇
### 角色：失联勘测员残影 (Echo) (`wanderer_echo`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(0.00, 0.00, 2.50)` | 在黄色主大厅起点停步张望并记录柱网方向 | `L0-ORIENT` | 0.0s | `dlg_l0_entry_hum` |
| 2 | `(-10.20, 0.00, -4.20)` | 在西侧走廊登记台反复拍打失真无线电 | `L0-ISOLATION` | 0.0s | `dlg_l0_radio_echo` |
| 3 | `(-11.20, 0.00, -14.20)` | 被西北角红光误导，准备越过阻隔箱步入红房边缘（需及时止步） | `L0-RED-EDGE` | 4.5s | `dlg_l0_red_mistake` |
| 4 | `(7.60, 0.00, -15.40)` | 折返并躲入东北侧马尼拉房间写下留信 | `L0-MANILA` | 0.0s | `dlg_l0_manila_letter` |
