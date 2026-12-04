# 关卡设计清单：Level 1.1 · Corrupted Corridor（腐化回廊 · 500m） (`backrooms_level_1_1`)

- **校验状态**：`PASS`（错误 0 条）
- **能力特例**：`allow_jump=true`, `allow_lamp=true`, `allow_stomp=true`, `allow_teammate_call=true`

## 1. 场景物体（统一家具库 `AcademyFurnitureCatalog`）
| ID | 资产类型 | 家具库 ID | 坐标 | 分区 |
|---|---|---|---|---|
| `s1_outpost1_alcove` | architectural | `outpost_alcove` | `(3.20, 0.00, -35.00)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_desk` | recipe | `reception_desk` | `(3.10, 0.00, -35.00)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_board` | recipe | `chalkboard` | `(4.50, 0.00, -33.20)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_bench` | recipe | `bench` | `(-1.25, 0.00, -36.50)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_crates` | recipe | `crates` | `(3.50, 0.00, -38.50)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_lamp` | recipe | `caged_lamp` | `(3.10, 1.12, -34.20)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_mid_crates` | recipe | `crates` | `(-1.20, 0.00, -74.00)` | Sector 1 · 中段稳定廊 |
| `s1_outpost2_gate` | architectural | `white_tile_checkpoint` | `(0.00, 0.00, -105.00)` | Sector 1 · Outpost 2 全白瓷砖前哨 |
| `s1_outpost2_counter` | recipe | `work_counter` | `(1.15, 0.00, -105.00)` | Sector 1 · Outpost 2 全白瓷砖前哨 |
| `s1_outpost2_medcab` | recipe | `medicine_cabinet` | `(-1.35, 0.00, -106.20)` | Sector 1 · Outpost 2 全白瓷砖前哨 |
| `s2_glitch_pipes` | architectural | `pipe_obstruction` | `(0.00, 1.40, -158.00)` | Sector 2 · 管道阻挡段 |
| `s2_graffiti_wall` | architectural | `graffiti_panel` | `(-1.65, 1.48, -165.00)` | Sector 2 · 未知涂鸦墙 |
| `s2_noclip_rift` | architectural | `noclip_rift` | `(1.66, 1.35, -166.50)` | Sector 2 · 切出失真裂隙 |
| `s2_refuge_bench` | recipe | `bench` | `(-2.60, 0.00, -180.00)` | Sector 2 · 简易避难凹室 |
| `s2_refuge_lamp` | recipe | `caged_lamp` | `(-2.40, 0.52, -178.40)` | Sector 2 · 简易避难凹室 |
| `s3_isolated_crates` | recipe | `crates` | `(3.35, 0.00, -294.00)` | Sector 3 · 孤立前哨 |
| `s3_isolated_lamp` | recipe | `caged_lamp` | `(3.10, 0.92, -293.20)` | Sector 3 · 孤立前哨 |
| `s3_meg_barricade` | architectural | `meg_blockade` | `(-0.75, 0.00, -342.00)` | Sector 3 · M.E.G. 封锁路障 |
| `s4_void_chasm` | architectural | `undulating_void_gap` | `(-0.57, 0.64, -396.00)` | Sector 4 · 黑白波浪虚空断层 |
| `s5_uncompiled_arch` | architectural | `uncompiled_terminal_arch` | `(0.00, 0.00, -496.00)` | Sector 5 · 零点折缝终止门扉 |

## 2. 可交互点（双模三态 `DualModeInteractionHud`）
| 组 ID | 标题 | 局部热点 | 动作动词 | 触发动作 ID | 解锁条件 |
|---|---|---|---|---|---|
| `int_outpost1_ledger` | Outpost 1 · M.E.G. 物资登记台 | 交易与物资登记簿 | 核对 500m 分段里程与补给记录 | `read_outpost1_ledger` | 默认开放 |
| `int_outpost2_checkpoint` | Outpost 2 · 全白瓷砖边界牌 | 最后稳定点日志 | 查看前方故障段警告 | `read_outpost2_log` | 默认开放 |
| `int_sector2_graffiti` | Sector 2 · 无法破译的墙面涂鸦 | 未知符号涂鸦 | 拓印符号并观察旁侧裂隙 | `inspect_s2_graffiti` | 默认开放 |
| `int_sector3_blockade` | Sector 3 · M.E.G. 封锁警告牌 | 封锁通告牌 | 阅读第四区致命警告 | `read_s3_blockade` | 默认开放 |
| `int_sector4_void_edge` | Sector 4 · 黑白波浪虚空断层边沿 | 缺失地板边缘 | 探查下方无底虚空与悬浮碎片 | `probe_s4_void` | 默认开放 |
| `int_sector5_terminal_door` | Sector 5 · 未记录终止门扉 | 悬浮白砖拱门与空白门框 | 观测零点折缝与起点倒影 | `observe_s5_terminal` | 默认开放 |

## 3. 触发方式总表
| 触发 ID | 触发方式 | 来源对象 | 条件 | 结果动作 / 台词 |
|---|---|---|---|---|
| `trg_s1_enter` | 进入区域自动触发 | `s1_entry_zone` | z <= -2.0m | 建立 Sector 1 稳定区荧光照明与基准测距 |
| `trg_s2_glitch` | 跨过 Outpost 2 自动触发 | `s2_transition_zone` | z <= -120.0m | 切换至 Sector 2 倾斜地面与管道故障环境 |
| `trg_s3_darkness` | 进入高压暗廊自动触发 | `s3_transition_zone` | z <= -240.0m | 熄灭顶灯、展开冷灰绿黑雾，激活 1.8m/6.0m 交替压迫廊道与无光源孤立亮斑 |
| `trg_s4_monochrome` | 越过 M.E.G. 封锁线触发 | `s4_transition_zone` | z <= -350.0m | 抽干色彩进入纯黑白光学眩晕波浪区，暴露无底虚空断层与窄石板浮桥 |
| `trg_s5_seam` | 抵达未确认第五区触发 | `s5_transition_zone` | z <= -440.0m | 崩解黑白波浪为线框虚空，显现颠倒与侧翻的 Sector 1 残影及芝诺递缩白砖门框 |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_s1_entry` |  | `resident` | 白漆空心砖墙，蓝色方砖地面，头顶荧光灯发出均匀的嗡鸣。这里就是 Level 1.1 的起点，气压和步幅都还正常。 |
| `dlg_outpost1_ledger` | M.E.G. 留守员 | `resident` | Outpost 1 物资表只记到 120 米处的全白瓷砖前哨。再往前地面会开始倾斜，别碰墙上那些半透明的歪斜裂缝。 |
| `dlg_outpost2_log` |  | `resident` | 四面全是刺眼的纯白瓷砖。值班表最后一页写着：『Outpost 2 为最后稳定点，越过 120m 标线后切勿奔跑，谨防失稳切出。』 |
| `dlg_s2_enter` | 莱恩 | `hale` | 地砖开始歪了，头顶的风管也横着穿过了走廊。注意脚下台阶落差，别被金属管卡住退路。 |
| `dlg_s2_graffiti` |  | `resident` | 墙面用深色颜料涂满锯齿状的陌生字迹，既不像任何已知文字，边缘却像被某种扫描线反复错位打印过。 |
| `dlg_s2_rift_mistake` | 莱恩 | `hale` | 等等，右侧墙面那道发亮的半透明裂缝后面好像有另一条通道……我凑近伸手试一下边缘—— |
| `dlg_s3_enter` |  | `resident` | 顶灯彻底熄灭，通道在 1.8 米的窒息窄缝与 6 米挑高黑洞井之间反复骤变，墙顶彻底隐没在冷灰绿黑雾里。地面与墙面却凭空浮着几块边界锐利的苍白冷绿亮斑——抬头看去，上方根本没有任何灯具。 |
| `dlg_s3_blockade` |  | `resident` | 倾斜的黄黑路障与频闪微弱红灯封死了暗廊尽头，警示牌赫然写着：『DO NOT PASS — IMMINENT DEATH IN SECTOR 4』。透过歪斜的路障缝隙，已经能窥见前方纯黑白扭曲的深渊轮廓。 |
| `dlg_s4_enter` |  | `resident` | 世界在瞬间坍缩为极致的纯黑与纯白。错位条纹肋框随着横滚与纵倾的波浪翻涌，水平线参照被彻底剥夺，脚下只剩几块横跨无底深渊的错位窄石板浮桥。 |
| `dlg_s4_void` |  | `resident` | 反重力悬浮的黑白砖块、倒悬门框与细长的黑影石碑静立在虚空断层两侧，余光里仿佛有无数沉默轮廓正注视着窄桥上的每一步。 |
| `dlg_s5_enter` |  | `resident` | 越过 440 米，黑白波浪彻底崩解为半透明折缝与暴露线框网格。头顶与两侧赫然悬浮着上下颠倒、90° 侧翻的 Sector 1 蓝白瓷砖走廊残影——这条走廊从未抵达终点，而是折叠回了自己尚未编译完成的起点。 |
| `dlg_s5_terminal` |  | `resident` | 穿过最后三十米逐级递缩的悬浮白砖门框，尺度和间距像芝诺悖论般无限逼近却难以触及。尽头矗立着一座悬浮在无尽线框虚空中的纯白无背景门扉——门后没有任何房间，只有纯白奇点与凝固在半空解体的空心砖块。 |

## 5. AI 动作路线与规则前摇
### 角色：M.E.G. 勘测员 · 莱恩 (Wren) (`meg_scout_wren`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(0.40, 0.00, -35.00)` | 在 Outpost 1 核对物资并向探索者交代 500m 分段里程 | `L1_1-S1` | 0.0s | `dlg_outpost1_ledger` |
| 2 | `(-0.30, 0.10, -142.00)` | 穿过倾斜地砖与横置金属风管，提示减速通行 | `L1_1-S2` | 0.0s | `dlg_s2_enter` |
| 3 | `(1.10, 0.20, -166.50)` | 被半透明失真墙裂吸引并准备徒手触碰（需玩家在 4.5s 内喊停） | `L1_1-NOCLIP` | 4.5s | `dlg_s2_rift_mistake` |
| 4 | `(0.00, 0.00, -338.00)` | 在 Sector 3 M.E.G. 封锁路障前止步并警告切勿进入第四区 | `L1_1-S3` | 0.0s | `dlg_s3_blockade` |
