# 关卡设计清单：Level 1.1 · Corrupted Corridor（腐化回廊 · 500m） (`backrooms_level_1_1`)

- **校验状态**：`PASS`（错误 0 条）
- **能力特例**：`allow_jump=true`, `allow_lamp=true`, `allow_stomp=true`, `allow_teammate_call=true`

## 1. 场景物体（统一家具库 `AcademyFurnitureCatalog`）
| ID | 资产类型 | 家具库 ID | 坐标 | 分区 |
|---|---|---|---|---|
| `s1_outpost1_alcove` | architectural | `outpost_alcove` | `(3.20, 0.00, -38.00)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_desk` | recipe | `reception_desk` | `(3.10, 0.00, -38.00)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_board` | recipe | `chalkboard` | `(4.50, 0.00, -35.20)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_bench` | recipe | `bench` | `(-1.25, 0.00, -39.50)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_crates` | recipe | `crates` | `(3.50, 0.00, -42.50)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_outpost1_lamp` | recipe | `caged_lamp` | `(3.10, 1.12, -37.20)` | Sector 1 · Outpost 1 交易大厅 |
| `s1_mid_crates` | recipe | `crates` | `(-1.20, 0.00, -74.00)` | Sector 1 · 中段稳定廊 |
| `s1_outpost2_gate` | architectural | `white_tile_checkpoint` | `(0.00, 0.00, -112.00)` | Sector 1 · Outpost 2 全白瓷砖前哨 |
| `s1_outpost2_counter` | recipe | `work_counter` | `(1.15, 0.00, -112.00)` | Sector 1 · Outpost 2 全白瓷砖前哨 |
| `s1_outpost2_medcab` | recipe | `medicine_cabinet` | `(-1.35, 0.00, -113.20)` | Sector 1 · Outpost 2 全白瓷砖前哨 |
| `s2_glitch_pipes` | architectural | `pipe_obstruction` | `(0.00, 1.40, -158.00)` | Sector 2 · 管道阻挡段 |
| `s2_graffiti_wall` | architectural | `graffiti_panel` | `(-1.68, 1.35, -176.00)` | Sector 2 · 未知涂鸦墙 |
| `s2_noclip_rift` | architectural | `noclip_rift` | `(1.72, 1.25, -184.00)` | Sector 2 · 切出失真裂隙 |
| `s2_refuge_bench` | recipe | `bench` | `(-2.60, 0.00, -201.00)` | Sector 2 · 简易避难凹室 |
| `s2_refuge_lamp` | recipe | `caged_lamp` | `(-2.40, 0.52, -199.40)` | Sector 2 · 简易避难凹室 |
| `s3_isolated_crates` | recipe | `crates` | `(-2.10, 0.00, -294.00)` | Sector 3 · 孤立前哨 |
| `s3_isolated_lamp` | recipe | `caged_lamp` | `(-1.80, 0.92, -293.80)` | Sector 3 · 孤立前哨 |
| `s3_meg_barricade` | architectural | `meg_blockade` | `(0.00, 0.00, -342.00)` | Sector 3 · M.E.G. 封锁路障 |
| `s4_void_chasm` | architectural | `undulating_void_gap` | `(0.00, -0.40, -396.00)` | Sector 4 · 黑白波浪虚空断层 |
| `s5_uncompiled_arch` | architectural | `uncompiled_terminal_arch` | `(0.00, 0.00, -494.00)` | Sector 5 · 零点折缝终止门扉 |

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
| `trg_s3_darkness` | 进入高压暗廊自动触发 | `s3_transition_zone` | z <= -240.0m | 熄灭常规照明、展开冷灰绿防腐剂微雾并点亮无源亮斑 |
| `trg_s4_monochrome` | 越过 M.E.G. 封锁线触发 | `s4_transition_zone` | z <= -350.0m | 切换黑白高对比视效并激活波浪断层眩晕感 |
| `trg_s5_seam` | 抵达未确认第五区触发 | `s5_transition_zone` | z <= -440.0m | 解构墙体为线框与镜面折射，显现 Sector 1 回溯倒影 |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_s1_entry` |  | `resident` | 白漆空心砖墙，蓝色方砖地面，头顶荧光灯发出均匀的嗡鸣。这里就是 Level 1.1 的起点，气压和步幅都还正常。 |
| `dlg_outpost1_ledger` | M.E.G. 留守员 | `resident` | Outpost 1 物资表只记到 120 米处的全白瓷砖前哨。再往前地面会开始倾斜，别碰墙上那些半透明的歪斜裂缝。 |
| `dlg_outpost2_log` |  | `resident` | 四面全是刺眼的纯白瓷砖。值班表最后一页写着：『Outpost 2 为最后稳定点，越过 120m 标线后切勿奔跑，谨防失稳切出。』 |
| `dlg_s2_enter` | 莱恩 | `hale` | 地砖开始歪了，头顶的风管也横着穿过了走廊。注意脚下台阶落差，别被金属管卡住退路。 |
| `dlg_s2_graffiti` |  | `resident` | 墙面用深色颜料涂满锯齿状的陌生字迹，既不像任何已知文字，边缘却像被某种扫描线反复错位打印过。 |
| `dlg_s2_rift_mistake` | 莱恩 | `hale` | 等等，右侧墙面那道发亮的半透明裂缝后面好像有另一条通道……我凑近伸手试一下边缘—— |
| `dlg_s3_enter` |  | `resident` | 天花板骤然拔高到六米，灯光几乎全部熄灭。空气里弥漫着刺鼻的冷灰绿防腐剂气味，远处地面却莫名亮着几块找不到光源的惨白光斑。 |
| `dlg_s3_blockade` |  | `resident` | 沉重的黄黑路障横亘在走廊尽头，金属警示牌用红白粗体写着：『Do not pass this point — imminent death in Sector 4（前方禁止通行，第四区即刻致死）』。 |
| `dlg_s4_enter` |  | `resident` | 所有色彩瞬间被抽干，只剩刺眼的黑与白。走廊像失控的波浪一样左右翻卷，前方几段地板干脆消失了，下面是一望无际的漆黑虚空。 |
| `dlg_s4_void` |  | `resident` | 几块失去重力的砖块和扭曲的灰黑剪影静静悬在深渊上方。低头看久了，连上下方向都在耳内打转。 |
| `dlg_s5_enter` |  | `resident` | 440 米之后，M.E.G. 档案里不再有任何生还记录。黑白波浪在这里碎成悬浮的线框断层与半透明镜面，镜影深处竟同时映出 Sector 1 的蓝色地砖与彻底白化的虚空。 |
| `dlg_s5_terminal` |  | `resident` | 五百米尽头，悬浮的白砖拼出一座没有门板的空白拱门。穿过门框望去，既像回廊最初的零点坐标，又像一段尚未编译完成的空白空间。 |

## 5. AI 动作路线与规则前摇
### 角色：M.E.G. 勘测员 · 莱恩 (Wren) (`meg_scout_wren`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(0.40, 0.00, -38.00)` | 在 Outpost 1 核对物资并向探索者交代 500m 分段里程 | `L1_1-S1` | 0.0s | `dlg_outpost1_ledger` |
| 2 | `(-0.30, 0.10, -142.00)` | 穿过倾斜地砖与横置金属风管，提示减速通行 | `L1_1-S2` | 0.0s | `dlg_s2_enter` |
| 3 | `(1.10, 0.20, -183.50)` | 被半透明失真墙裂吸引并准备徒手触碰（需玩家在 4.5s 内喊停） | `L1_1-NOCLIP` | 4.5s | `dlg_s2_rift_mistake` |
| 4 | `(0.00, 0.00, -338.00)` | 在 Sector 3 M.E.G. 封锁路障前止步并警告切勿进入第四区 | `L1_1-S3` | 0.0s | `dlg_s3_blockade` |
