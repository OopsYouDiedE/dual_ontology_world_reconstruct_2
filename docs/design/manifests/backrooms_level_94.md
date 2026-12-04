# 关卡设计清单：Level 94 · Motion（定格世界） (`backrooms_level_94`)

- **校验状态**：`PASS`（错误 0 条）
- **能力特例**：`allow_jump=true`, `allow_lamp=true`, `allow_stomp=true`, `allow_teammate_call=true`

## 1. 场景物体（统一家具库 `AcademyFurnitureCatalog`）
| ID | 资产类型 | 家具库 ID | 坐标 | 分区 |
|---|---|---|---|---|
| `l94_almond_fountain_arch` | architectural | `almond_water_fountain` | `(0.00, 0.00, 0.00)` | 定格小镇广场 |
| `l94_siren_pole_nw` | architectural | `broadcast_siren_pole` | `(-9.50, 0.00, -8.50)` | 定格小镇广场 |
| `l94_siren_pole_se` | architectural | `broadcast_siren_pole` | `(10.50, 0.00, 7.50)` | 定格小镇广场 |
| `l94_milk_van_arch` | architectural | `vintage_milk_van_1930s` | `(-7.20, 0.00, 6.40)` | 定格小镇街道 |
| `l94_town_bench_e` | recipe | `bench` | `(6.80, 0.00, 2.20)` | 定格小镇广场 |
| `l94_town_bench_w` | recipe | `bench` | `(-6.80, 0.00, -2.00)` | 定格小镇广场 |
| `l94_milk_crates` | recipe | `crates` | `(-5.00, 0.00, 7.80)` | 定格小镇街道 |
| `l94_hill_water_tower` | architectural | `almond_water_tower` | `(-22.00, 6.20, -48.00)` | 无尽绿草丘陵 |
| `l94_hill_single_wall` | architectural | `open_air_single_wall` | `(14.00, 4.20, -44.20)` | 无尽绿草丘陵·露天孤墙 |
| `l94_hill_dining_table` | recipe | `dining_table` | `(12.70, 4.20, -41.80)` | 无尽绿草丘陵·露天孤墙 |
| `l94_hill_bench` | recipe | `bench` | `(12.70, 4.20, -40.55)` | 无尽绿草丘陵·露天孤墙 |
| `l94_hill_bed` | recipe | `bed` | `(15.85, 4.20, -42.55)` | 无尽绿草丘陵·露天孤墙 |
| `l94_hill_bookshelf` | recipe | `bookshelf` | `(11.60, 4.20, -43.70)` | 无尽绿草丘陵·露天孤墙 |
| `l94_hill_floor_lamp` | recipe | `floor_lamp` | `(14.45, 4.20, -43.55)` | 无尽绿草丘陵·露天孤墙 |
| `l94_transparent_mountain_castle` | architectural | `castle_of_transparent_mountain` | `(0.00, 26.00, -78.00)` | 透明山浮空城·远景 |
| `l94_studio_counter` | recipe | `work_counter` | `(-4.20, 120.00, 1.20)` | 浮空城·动画工作室 |
| `l94_studio_bookshelf` | recipe | `bookshelf` | `(-4.80, 120.00, -2.80)` | 浮空城·动画工作室 |
| `l94_studio_chalkboard` | recipe | `chalkboard` | `(-4.70, 120.00, 4.00)` | 浮空城·动画工作室 |

## 2. 可交互点（双模三态 `DualModeInteractionHud`）
| 组 ID | 标题 | 局部热点 | 动作动词 | 触发动作 ID | 解锁条件 |
|---|---|---|---|---|---|
| `l94_almond_fountain` | 中央杏仁水喷泉 | 涌泉水池 | 接取并检视杏仁水 | `collect_almond_water` | 默认开放 |
| `l94_almond_fountain` | 中央杏仁水喷泉 | 石质池沿 | 轻触定格黏土质感 | `inspect_fountain_grain` | 默认开放 |
| `l94_siren_pole` | 广播警报塔（Siren Pole） | 高音号角喇叭 | 辨听卡通音乐节拍 | `check_siren_broadcast` | 默认开放 |
| `l94_siren_pole` | 广播警报塔（Siren Pole） | 昼夜时钟开关 | 切换昼夜光影（观测入夜警报） | `toggle_day_night` | 默认开放 |
| `l94_milk_van` | 1930s 杏仁奶送奶车 | 车厢奶瓶木箱 | 清点杏仁奶补给 | `inspect_milk_van` | 默认开放 |
| `l94_hill_floating_room` | 草丘露天孤墙与孤立家具 | 餐桌与孤立书架 | 翻查流浪者遗留手记 | `read_hill_notes` | 默认开放 |
| `l94_hill_floating_room` | 草丘露天孤墙与孤立家具 | 无顶窗框 | 透过单墙窗框仰望透明山 | `gaze_transparent_mountain` | 默认开放 |
| `l94_castle_studio_throne` | 浮空城·动画工作室与王座厅入口 | 小镇微缩模型台 | 检视定格小镇微缩沙盘 | `inspect_miniature_town` | 默认开放 |
| `l94_castle_studio_throne` | 浮空城·动画工作室与王座厅入口 | 动画之王王座厅大门 | 叩响试炼之门 | `approach_animated_king_gate` | miniature_inspected |

## 3. 触发方式总表
| 触发 ID | 触发方式 | 来源对象 | 条件 | 结果动作 / 台词 |
|---|---|---|---|---|
| `trg_enter_town` | 进入小镇广场自动触发 | `l94_almond_fountain_arch` | 首次抵达 Level 94 定格小镇 | 建立白天安全与欢快卡通广播基调 |
| `trg_nightfall_silence` | 广播音乐骤停触发 | `l94_siren_pole_nw` | 天色转暗且广播塔停止播放 | 4.5s 静默前摇后 Animations 定格实体自街角涌出，须立即躲入民居 |
| `trg_hill_sightline` | 登上绿草丘陵触发 | `l94_hill_single_wall` | 靠近草丘露天单面墙家具组 | 指引仰望悬浮于半透明玻璃山巅的浮空城 |
| `trg_castle_robomen` | 穿越浮空城走廊触发 | `l94_studio_counter` | 步入发条机器人巡逻区 | 3.5s 发条咔嗒声前摇：提示避开发条机器人正面视线 |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_town_arrival` |  | `resident` | 整座小镇像被老式胶片定格在 1930 年代——墙面带着手工黏土般的颗粒感，远处的警报塔正放着轻快的复古卡通曲。 |
| `dlg_fountain_almond` |  | `resident` | 喷泉源源不断涌出清冽微甜的杏仁水。白天在这里补给很安全，但务必留意头顶的天色。 |
| `dlg_fountain_grain` |  | `resident` | 连飞溅的水滴都略微卡顿，像每秒十二帧的手工定格动画，触感却冰凉真实。 |
| `dlg_siren_day` |  | `resident` | 广播塔的号角正循环播放着老式黑白卡通配乐。只要音乐还在响，街道上就见不到那些东西。 |
| `dlg_siren_night_warning` |  | `resident` | 音乐戛然而止了——铁塔顶端的警示灯开始交替闪烁。快找一栋空屋躲进去，千万别在夜里逗留街头！ |
| `dlg_milk_van_supply` |  | `resident` | 1930 年代涂装的送奶车驾驶室空无一人，后厢木箱里整齐码着数十瓶微凉的杏仁奶。 |
| `dlg_hill_anomaly` |  | `resident` | 无边无际的绿草丘陵上突兀立着一面室内壁纸墙，餐桌、床铺与立灯按客厅格局摆在草地上，没有任何屋顶。 |
| `dlg_castle_silhouette` |  | `resident` | 抬头望去，一座半透明玻璃般的孤峰悬停在高空云雾间，山巅矗立着奇异的浮空城堡。 |
| `dlg_studio_miniature` |  | `resident` | 城堡内部彻底失去了定格颗粒感，明亮得像一座诡异游乐屋。工作台上摆着整座小镇的微缩模型，连喷泉与送奶车都分毫不差。 |
| `dlg_throne_trial_gate` |  | `resident` | 巨大的王冠大门之后便是动画之王（Animated King）的王座厅。穿过这道门，就必须直面他的噩梦试炼。 |
| `dlg_night_mistake` |  | `resident` | 广播彻底静默——僵硬扭曲的定格实体（Animations）正沿着广场边缘抽搐逼近，任何未躲入室内的目标都会立刻遭袭！ |
| `dlg_robomen_warn` |  | `resident` | 走廊深处传来整齐的齿轮上弦声——1930 年代复古发条机器人（Robo-Men）正持械巡逻，趁它们转身时通过。 |

## 5. AI 动作路线与规则前摇
### 角色：定格实体群 (Animations) (`animations_patrol`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(-12.00, 0.00, -5.00)` | 入夜音乐骤停后自西侧民居暗巷现身 | `L94-Night-Silence` | 0.0s | `dlg_siren_night_warning` |
| 2 | `(-4.50, 0.00, -2.50)` | 抽搐步态逼近中央杏仁水喷泉（未躲避将触发袭击） | `L94-Night-Silence` | 4.5s | `dlg_night_mistake` |
| 3 | `(5.20, 0.00, 3.80)` | 沿广场东侧巡游搜寻非定格目标 | `L94-Night-Silence` | 0.0s | `` |
### 角色：发条机器人卫队 (Robo-Men) (`robomen_guard`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(-1.80, 120.00, -3.50)` | 在动画工作室与走廊交界处上弦巡视 | `L94-Castle-Clockwork` | 0.0s | `` |
| 2 | `(1.80, 120.00, -5.80)` | 在王座厅大门前交叉封锁走廊（强闯触发警报） | `L94-Castle-Clockwork` | 3.5s | `dlg_robomen_warn` |
