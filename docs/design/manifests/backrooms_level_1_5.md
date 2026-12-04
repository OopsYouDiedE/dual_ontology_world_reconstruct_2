# 关卡设计清单：Level 1.5 · Inverted（反转地） (`backrooms_level_1_5`)

- **校验状态**：`PASS`（错误 0 条）
- **能力特例**：`allow_jump=true`, `allow_lamp=true`, `allow_stomp=true`, `allow_teammate_call=true`

## 1. 场景物体（统一家具库 `AcademyFurnitureCatalog`）
| ID | 资产类型 | 家具库 ID | 坐标 | 分区 |
|---|---|---|---|---|
| `l15_arch_entry_corridor` | architectural | `inverted_entry_corridor` | `(0.00, 0.00, 0.00)` | 反转入口厅 |
| `l15_arch_living_hall` | architectural | `upside_down_house_hall` | `(0.00, 0.00, -13.00)` | 倒悬居家厅 |
| `l15_arch_monochrome_halls` | architectural | `monochrome_house_hallway` | `(0.00, 0.00, -26.00)` | 黑白镜像廊道 |
| `l15_arch_radio_logs` | architectural | `inverted_radio_station` | `(0.00, 0.00, -38.00)` | 失真电台日志室 |
| `l15_arch_core_door` | architectural | `inverted_core_door` | `(0.00, 0.00, -51.00)` | 深处核心门扉圣殿 |
| `l15_log1_papers` | recipe | `loose_papers` | `(-4.95, 0.56, 0.00)` | 反转入口厅 |
| `l15_log3_desk` | recipe | `pedestal_desk` | `(4.30, 0.00, -16.80)` | 倒悬居家厅（地面观察点） |
| `l15_log3_papers` | recipe | `loose_papers` | `(4.30, 0.78, -16.80)` | 倒悬居家厅（地面观察点） |
| `l15_log5_papers` | recipe | `loose_papers` | `(0.35, 0.90, -36.80)` | 失真电台日志室 |
| `l15_log7_bench` | recipe | `bench` | `(-2.60, 0.16, -54.95)` | 深处核心门扉圣殿 |
| `l15_log7_book` | recipe | `rules_booklet` | `(-2.60, 0.64, -54.95)` | 深处核心门扉圣殿 |

## 2. 可交互点（双模三态 `DualModeInteractionHud`）
| 组 ID | 标题 | 局部热点 | 动作动词 | 触发动作 ID | 解锁条件 |
|---|---|---|---|---|---|
| `l15_log1_lamp` | Log 1 · 散播黑暗的黑灯泡与便笺 | u/Chaosraider98 · Log 1 | 阅读残缺日志（Log 1） | `read_log_1` | 默认开放 |
| `l15_log3_living` | Log 3 · 倒悬起居室家具与失序笔记 | u/Chaosraider98 · Log 3 | 核对跳序日志（缺失 Log 2） | `read_log_3` | 默认开放 |
| `l15_log5_comm` | Log 5 · 语序失真通讯台 | 失真通讯终端 | 回放断续语音（Log 5） | `read_log_5` | 默认开放 |
| `l15_log7_core_door` | Log 7 · 深处核心门扉 | 门前遗留便笺（Log 7） | 阅读最后的柔和劝诱 | `read_log_7` | 默认开放 |
| `l15_log7_core_door` | Log 7 · 深处核心门扉 | 倒置黑门门把 | 克制推门冲动并后退 | `resist_core_door` | log_7_read |

## 3. 触发方式总表
| 触发 ID | 触发方式 | 来源对象 | 条件 | 结果动作 / 台词 |
|---|---|---|---|---|
| `trg_l15_entry` | 进入反转入口厅自动触发 | `l15_arch_entry_corridor` | 首次踏入黑白负片空间 | 提示头顶黑色灯泡正在向外散播黑暗而非光亮 |
| `trg_l15_gravity_vertigo` | 跨入倒悬居家厅视野触发 | `l15_arch_living_hall` | 抬头目视天花板倒置沙发、茶几与书架 | 强化上下颠倒的重力错位眩晕提示 |
| `trg_l15_mother_whisper` | 逼近深处核心门扉距离触发 | `l15_arch_core_door` | 距离核心黑门小于 4.5m | 触发门后柔和诱劝低语（4.5s 前摇，需保持清醒后撤） |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_entry_monochrome` |  | `resident` | 四周褪成了刺眼的黑白负片。头顶纯黑的灯泡没有发光，反而在朝走廊下方倾泻浓稠的暗影——墙面本身却惨白得像在自发光。 |
| `dlg_log_1` | u/Chaosraider98 · Log 1 | `resident` | 【Log 1】我掉进层级夹缝了。这里只有黑与白，灯泡是全黑的，站在灯下反而更暗。门框全倒着钉在天花板边缘——如果有人看到这条记录，别盯着黑灯看太久。 |
| `dlg_living_vertigo` |  | `resident` | 整间住宅起居室完好无损地倒悬在头顶天花板上：沙发、茶几、书架与落地灯全部脚朝上紧贴顶面，而吊灯竟倒立生长在脚下地板正中。 |
| `dlg_log_3` | u/Chaosraider98 · Log 3 | `resident` | 【Log 3】Log 2 去哪了？我明明写过。屋子开始像我家了，只是全翻了个个儿，全黑全白。天花板上的家具刚才是不是动了一下？走廊变长了，我记不清自己走了几个小时。 |
| `dlg_log_5` | u/Chaosraider98 · Log 5 | `resident` | 【Log 5】门在尽头……不对，尽头是门我一直在走回来。语序、我的、句子拼不齐了。黑暗很暖和？不，灯是黑的，她在门后叫我的名字，声音轻得像回到家里。 |
| `dlg_log_7` | u/Chaosraider98 · Log 7 | `resident` | 【Log 7】别害怕了，刚才那些慌张的记录都是我太累写错的。其实这里非常安静、非常安全。你走到走廊尽头了吗？推开那扇倒置的黑门进来吧——她就在核心后面等你，来见见 Mother 吧。 |
| `dlg_mother_lure` | 残影低语 | `resident` | “门把就在上方……伸手就能回家。不用再找出口了，她一直在门后等着拥抱你。” |
| `dlg_core_door_resist` |  | `resident` | Log 1 到 Log 7 缺失了所有偶数编号，最后一段温柔得绝不正常。你强行移开视线，从门缝渗出的冷白反光晕中一步步退回长廊。 |

## 5. AI 动作路线与规则前摇
### 角色：探索者残影 (u/Chaosraider98) (`chaosraider_echo`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(0.00, 0.00, 0.00)` | 在黑色灯泡暗影边缘急促记下 Log 1 | `Rule-Inverted-01` | 0.0s | `dlg_log_1` |
| 2 | `(3.20, 0.00, -15.50)` | 仰望倒悬沙发、茶几与书架，留下一份跳序的 Log 3 | `Rule-Inverted-03` | 0.0s | `dlg_log_3` |
| 3 | `(0.00, 0.00, -35.80)` | 在电台日志室通讯台前语序失真地录制 Log 5 | `Rule-Inverted-05` | 0.0s | `dlg_log_5` |
| 4 | `(0.00, 0.16, -54.80)` | 受柔和低语诱惑伸手去够倒置黑门门把（需保持清醒撤离） | `Rule-Inverted-07` | 4.5s | `dlg_mother_lure` |
