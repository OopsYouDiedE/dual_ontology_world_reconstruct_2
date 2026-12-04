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
| `l15_log1_lamp` | Log 1 · 入口故障中继终端与黑灯泡便笺 | u/Chaosraider98 · Log 1 终端 | 读取失真日志（Log 1 · 偶数缺失起点） | `read_log_1` | 默认开放 |
| `l15_false_window_trap` | 伪窗陷阱 · 反常负片窗格 | 反转伪窗（False Window） | 观察窗内异常反光与低语（远离勿触） | `inspect_false_window` | 默认开放 |
| `l15_log3_living` | Log 3 · 倒悬起居室家具与跳序终端 | u/Chaosraider98 · Log 3 终端 | 核对跳序日志（缺失 Log 2） | `read_log_3` | 默认开放 |
| `l15_log5_comm` | Log 5 · 失真无线电中继与 CRT 通讯台 | 故障 CRT 无线电中继台 | 调频回放断续语音（Log 5 · 缺失 Log 4） | `read_log_5` | 默认开放 |
| `l15_log7_core_door` | Log 7 · 核心圣所同化终端与倒置黑门 | 圣所祭坛终端与便笺（Log 7） | 读取最后的柔和劝诱（缺失 Log 6） | `read_log_7` | 默认开放 |
| `l15_log7_core_door` | Log 7 · 核心圣所同化终端与倒置黑门 | 倒置黑门门把 | 克制推门冲动并抵抗精神同化 | `resist_core_door` | log_7_read |

## 3. 触发方式总表
| 触发 ID | 触发方式 | 来源对象 | 条件 | 结果动作 / 台词 |
|---|---|---|---|---|
| `trg_l15_entry` | 进入反转入口厅自动触发 | `l15_arch_entry_corridor` | 首次踏入黑白负片空间 | 提示头顶黑色灯泡正在向外散播黑暗而非光亮，并启动阶段 1 信号干扰 |
| `trg_l15_false_window` | 靠近走廊或圣所伪窗距离触发 | `l15_arch_entry_corridor` | 距离伪窗（False Window）小于 4.0m | 触发射频干扰尖峰与反向衰减低语静音悖论提示 |
| `trg_l15_gravity_vertigo` | 跨入倒悬居家厅视野触发 | `l15_arch_living_hall` | 抬头目视天花板倒置沙发、茶几与书架 | 强化上下颠倒的重力错位眩晕提示 |
| `trg_l15_mother_whisper` | 逼近深处核心门扉距离触发 | `l15_arch_core_door` | 距离核心黑门小于 4.5m | 触发阶段 3 精神同化漂移与门后柔和诱劝低语（4.5s 前摇，需保持清醒后撤） |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_entry_monochrome` |  | `resident` | 四周褪成了刺眼的黑白负片。头顶纯黑的灯泡没有发光，反而在朝走廊下方倾泻浓稠的暗影——墙面本身却惨白得像在自发光，空气里弥漫着高频射频嘶鸣。 |
| `dlg_false_window_trap` |  | `resident` | 这扇嵌在实墙里的伪窗透出违背透视的负片反光。在远处时你分明听见窗框里传出“别走、留下来”的低语，可当你真正走近，声音却像被切断电源般骤然归零——绝不能伸手触碰。 |
| `dlg_log_1` | u/Chaosraider98 · Log 1 | `resident` | 【Log 1】我掉进层级夹缝了。这里只有黑与白，灯泡是全黑的，站在灯下反而更暗。墙上嵌着几扇根本不该通向户外的伪窗——如果有人看到这条记录，别盯着黑灯和伪窗看太久。 |
| `dlg_living_vertigo` |  | `resident` | 整间住宅起居室完好无损地倒悬在头顶天花板上：沙发、茶几、书架与落地灯全部脚朝上紧贴顶面，而吊灯竟倒立生长在脚下地板正中。 |
| `dlg_log_3` | u/Chaosraider98 · Log 3 | `resident` | 【Log 3】Log 2 去哪了？我明明写过。屋子开始像我家了，只是全翻了个个儿，全黑全白。远处的低语在叫我留下来，可我走过去找声源时，那里什么声音都没有。 |
| `dlg_log_5` | u/Chaosraider98 · Log 5 | `resident` | 【Log 5】门在尽头……不对，尽头是门我一直在走回来。Log 4 也被雪花噪点吞掉了。语序、我的、句子拼不齐了。黑暗很暖和？不，灯是黑的，她在门后叫我的名字，声音轻得像回到家里。 |
| `dlg_log_7` | u/Chaosraider98 · Log 7 | `resident` | 【Log 7】别害怕了，刚才那些慌张的记录都是我太累写错的。其实这里非常安静、非常安全。门后很温暖……进来吧……告诉其他人也进来，来见见 Mother 吧。 |
| `dlg_mother_lure` | 残影低语 | `resident` | “门后很温暖……进来吧……告诉其他人也进来。不用再找出口了，她一直在门后等着拥抱你。” |
| `dlg_core_door_resist` |  | `resident` | Log 1 到 Log 7 缺失了所有偶数编号，最后一段温柔得绝不正常。你强行压下脑海里翻涌的同化念头，从门缝渗出的冷白反光晕中一步步退回长廊。 |

## 5. AI 动作路线与规则前摇
### 角色：探索者残影 (u/Chaosraider98) (`chaosraider_echo`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(0.00, 0.00, 0.00)` | 在黑色灯泡暗影与伪窗边缘急促记下 Log 1 | `Rule-Inverted-01` | 0.0s | `dlg_log_1` |
| 2 | `(3.20, 0.00, -15.50)` | 仰望倒悬沙发、茶几与书架，留下一份跳序的 Log 3 | `Rule-Inverted-03` | 0.0s | `dlg_log_3` |
| 3 | `(0.00, 0.00, -35.80)` | 在电台日志室 CRT 通讯台前语序失真地录制 Log 5 | `Rule-Inverted-05` | 0.0s | `dlg_log_5` |
| 4 | `(0.00, 0.16, -54.80)` | 受柔和低语同化诱惑伸手去够倒置黑门门把（需保持清醒撤离） | `Rule-Inverted-07` | 4.5s | `dlg_mother_lure` |
