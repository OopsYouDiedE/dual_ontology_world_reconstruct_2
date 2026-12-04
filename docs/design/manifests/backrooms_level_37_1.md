# 关卡设计清单：Level 37.1 · The Sanguine Reservoir（猩红蓄水池） (`backrooms_level_37_1`)

- **校验状态**：`PASS`（错误 0 条）
- **能力特例**：`allow_jump=true`, `allow_lamp=true`, `allow_stomp=true`, `allow_teammate_call=true`

## 1. 场景物体（统一家具库 `AcademyFurnitureCatalog`）
| ID | 资产类型 | 家具库 ID | 坐标 | 分区 |
|---|---|---|---|---|
| `l371_transition_hall_shell` | architectural | `sanguine_transition_hall` | `(0.00, 0.00, 0.00)` | 光源衰减过渡廊 |
| `l371_sanguine_channels_shell` | architectural | `sanguine_channels_junction` | `(0.00, 0.00, -14.00)` | 黏稠猩红水道 |
| `l371_chanting_atrium_shell` | architectural | `sanguine_chanting_atrium` | `(0.00, 0.00, -29.00)` | 核心蓄水池大厅 |
| `l371_procedural_sanguine_wing` | architectural | `sanguine_procedural_wing` | `(14.00, 0.00, -14.00)` | 东侧程序化猩红水道侧翼 |
| `l371_entry_bench` | recipe | `bench` | `(-5.60, 0.00, 4.60)` | 光源衰减过渡廊 |
| `l371_threshold_lamp` | recipe | `caged_lamp` | `(5.60, 2.45, 3.20)` | 光源衰减过渡廊 |
| `l371_entry_notes` | recipe | `loose_papers` | `(-5.55, 0.50, 4.55)` | 光源衰减过渡廊 |
| `l371_waterway_lamp` | recipe | `caged_lamp` | `(-5.80, 2.35, -14.00)` | 黏稠猩红水道 |
| `l371_waterway_crates` | recipe | `crates` | `(5.85, 0.46, -19.80)` | 黏稠猩红水道 |
| `l371_atrium_bench_w` | recipe | `bench` | `(-6.80, 0.00, -29.00)` | 核心蓄水池大厅 |
| `l371_rumor_booklet` | recipe | `rules_booklet` | `(-4.15, 0.88, -22.45)` | 禁忌池心石阶 |
| `l371_contradict_pages` | recipe | `loose_papers` | `(4.15, 0.88, -22.45)` | 禁忌池心石阶 |
| `l371_atrium_lamp_n` | recipe | `caged_lamp` | `(0.00, 4.40, -36.20)` | 核心蓄水池大厅 |

## 2. 可交互点（双模三态 `DualModeInteractionHud`）
| 组 ID | 标题 | 局部热点 | 动作动词 | 触发动作 ID | 解锁条件 |
|---|---|---|---|---|---|
| `l371_attenuation_threshold` | 光影衰减临界门槛 | 渐暗瓷砖拱门 | 举灯测量光衰 | `inspect_light_attenuation` | 默认开放 |
| `l371_viscous_basin_edge` | 黏稠猩红池沿 | 暗红黏稠水面 | 探手测试阻力 | `sample_viscous_water` | 默认开放 |
| `l371_crimson_sprout_seam` | 瓷砖缝发光猩红芽 | 猩红发光芽丝 | 俯身观察芽丝脉动 | `inspect_red_sprouts` | 默认开放 |
| `l371_sanguine_steps_notes` | 禁忌池心石阶与传闻笔记 | 矛盾传闻笔记 | 比对前人笔迹 | `read_contradictory_notes` | 默认开放 |
| `l371_sanguine_steps_notes` | 禁忌池心石阶与传闻笔记 | 浸水池心石阶 | 凝听远方吟唱（切勿踏下深水） | `resist_distant_chants` | rumor_notes_read |

## 3. 触发方式总表
| 触发 ID | 触发方式 | 来源对象 | 条件 | 结果动作 / 台词 |
|---|---|---|---|---|
| `trg_threshold_darkness` | 跨过入口衰减廊自动触发 | `l371_attenuation_threshold` | 行进至 z < -2.0 且回头望向入口 | 后方来路被浓黑吞没，提灯与环境照明同步衰减 |
| `trg_viscous_drag` | 涉入猩红浅水道触发 | `l371_viscous_basin_edge` | 双足浸入黏稠红水区 | 步速受黏稠拉拽感拖滞，水面泛起暗红迟缓涟漪 |
| `trg_sprout_glow_reveal` | 接近瓷砖缝发光红芽触发 | `l371_crimson_sprout_seam` | 进入水道深处无白光区 | 瓷砖缝与池底红芽成为唯一照明，照亮浸水拱门 |
| `trg_atrium_chant_lure` | 步入核心蓄水池大厅触发 | `l371_sanguine_steps_notes` | 同伴林澈靠近池心石阶且未及时喊停 | 4.0s 催眠吟唱前摇：同伴不由自主迈向猩红池心，需按 Q/E 唤回 |

## 4. 台词清单（已过认知防火墙校验）
| 台词 ID | 说话人 | 声线 | 台词内容（中文） |
|---|---|---|---|
| `dlg_entry_fade` |  | `resident` | 冷白瓷砖和泳池拱门明明与上层如出一辙，可每往前走三步，头顶的光就像被湿布拧干一样暗下去。回头看——来时的走廊已经沉进无边浓黑。 |
| `dlg_threshold_attenuation` |  | `resident` | 提灯光束在瓷砖墙面上只能照出两步远，再往外就像撞上一层看不见的黑纱。这里吞掉的不只是头顶的灯，连随身光源也在持续衰减。 |
| `dlg_viscous_water` |  | `resident` | 池水不再清澈泛蓝，而是暗沉发红、稠得像冷却的糖浆。指尖刚抽出水面，水面仍粘着细长水丝往回拉扯，仿佛舍不得放手。 |
| `dlg_red_sprouts` |  | `resident` | 白瓷砖缝隙与池底石砖间钻出成簇细长的红芽，散发着微弱却刺目的猩红荧光。越往深处，这些不祥的红芽成了唯一能看清轮廓的光源。 |
| `dlg_contradictory_notes` |  | `resident` | 册子前页写着“红水能抚平一切疲惫与耳鸣，只需踏下第三级石阶”，后页却被急促划烂：“别信红水奇效的传闻！那歌声不是在安抚你，它在把人往池底拽！” |
| `dlg_chant_pull_resist` |  | `resident` | 蓄水池尽头的红雾深处传来极轻的合唱吟唱，低缓而温柔。理智明知水下暗藏危险，双脚却莫名想顺着湿滑石阶再向下走一步——你用力攥紧栏杆才稳住呼吸。 |
| `dlg_lin_entry` | 林澈 | `hale` | 这片泳池廊道不太对劲……我刚回头看了一眼，入口那段白光全灭了，退路已经看不清。别离我太远。 |
| `dlg_lin_sprouts` | 林澈 | `hale` | 水变黏了，踩进去像有人扯着鞋底。墙缝里那些发红光的芽看着别碰——但没有它们，前面根本伸手不见五指。 |
| `dlg_lin_chant_pull` | 林澈 | `hale` | ……你听见没，池子正中好像有人在轻轻哼歌。声音好熟悉，我下去石阶看一眼红水是不是真像笔记里说的那样…… |
| `dlg_lin_snap_back` | 林澈 | `hale` | 呼……谢谢你拉住我！刚才脑子里一片发白，差点真顺着石阶走下去了。离池心远点，我们贴着外侧白瓷柱廊绕行。 |

## 5. AI 动作路线与规则前摇
### 角色：林澈 (Lin Che) (`scout_lin`)
| 序号 | 路径点坐标 | 动作 | 关联规则 | 前摇秒数 | 联动台词 |
|---|---|---|---|---|---|
| 1 | `(-0.80, 0.05, 1.50)` | 在光衰门槛驻足回望被黑暗吞噬的来路 | `Rule-37.1-Fade` | 0.0s | `dlg_lin_entry` |
| 2 | `(0.60, 0.05, -13.50)` | 在猩红水道边蹲身察看黏稠池水与瓷砖缝红芽 | `Rule-37.1-Sprout` | 0.0s | `dlg_lin_sprouts` |
| 3 | `(-0.40, 0.05, -23.60)` | 受远方吟唱催眠影响，神情恍惚地迈向禁忌池心石阶（需玩家喊停） | `Rule-37.1-Chant` | 4.0s | `dlg_lin_chant_pull` |
| 4 | `(-6.40, 0.05, -29.00)` | 被唤回清醒，退至西侧浸水白瓷柱廊边缘警戒 | `Rule-37.1-Safe` | 0.0s | `dlg_lin_snap_back` |
