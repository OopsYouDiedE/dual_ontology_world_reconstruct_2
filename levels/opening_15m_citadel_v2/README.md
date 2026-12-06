# Opening 15m Citadel V2 (`levels/opening_15m_citadel_v2/`)

多体块、非正交、内外织网的 1900 宏伟旅馆与都市捷运城堡（Citadel V2）宏观架构模块。

## 宏观尺度与 6 栋独立体块

场地宏观包络为 **`120m × 120m × 34m`**（`X, Z ∈ [-60, +60]`，`Y ∈ [-12.0, +22.0]`），由 **6 栋错位/带旋转偏角的 1900 建筑体块** 与其间刻意保留的室外庭院、下沉铁轨沟壑及悬崖间隙共同构成：

| 体块 ID | 中心坐标 `(X, Y, Z)` | 尺寸 `(W, H, D)` | 偏角 `yaw_deg` | 定位说明 |
| :--- | :--- | :--- | :---: | :--- |
| `bldg_a_gatehouse` | `(0, 0, 34)` | `(28, 9, 16)` | `0.0°` | 南侧门楼与大站厅、屋顶信号平台 |
| `bldg_b_cliff_wing` | `(-34, 2.5, 6)` | `(18, 12, 24)` | `+18.0°` | 西侧悬崖旋转客房翼与塔楼（含 302 / 304） |
| `bldg_c_rotunda` | `(0, 0, 0)` | `(22, 12, 22)` | `0.0°` | 中央 12m 挑空奥赛穹顶中庭、11m 傅科摆与大钟 |
| `bldg_d_dining_terrace` | `(-28, 1.5, -30)` | `(22, 9, 16)` | `-14.0°` | 西北阶梯旋转露台餐厅与孟莎屋顶 |
| `bldg_e_clocktower` | `(34, 0, -8)` | `(18, 18, 22)` | `0.0°` | 东侧升降机安全枢纽、档案库与钟楼高塔（含地下井） |
| `bldg_f_underworks` | `(6, -6.0, 4)` | `(56, 6, 48)` | `0.0°` | 地下 `-6.0m` 与 `-12.0m` 双层空心管道迷宫 |

## 内外织网与四大通行原语

`CitadelV2Graph.gd`（`extends RefCounted`, `class_name CitadelV2Graph`）定义 32 个室内/室外/屋顶/悬崖/铁轨沟壑/地下管网节点与 59 条拓扑边，完整覆盖以下通行原语：

1. **常规与非正交连桥**：`solid`（走廊/拱门/直梯）、`diagonal_ramp`（`18°–38°` 斜向悬崖坡道与断柱斜桥）、`curved_viaduct`（弯曲铁艺高架桥与螺旋塔梯）。
2. **断裂跳台 (`jump_gap`)**：6 处规定跨度 `gap_len ∈ [1.4, 2.6]`、高差 `|dy| <= 0.7` 的可跳跃断口，在连通性校验中视作导通。
3. **安全单向下落 (`safe_drop`)**：7 处高差 `dy ∈ [-6.0, -2.0]` 的单向下落点，形成高处俯瞰与风险捷径。
4. **长距离可解锁捷径 (`unlockable_shortcut`)**：8 处覆盖 `one_way_iron_gate`、`counterweight_drawbridge`、`kick_down_ladder`、`call_lift_lever` 四类机制的跨体块/跨层回环捷径。

## 拓扑与规则不变量

调用 `CitadelV2Graph.generate(seed_val)` 生成 `{buildings, nodes, edges, pipes, metrics}`，调用 `CitadelV2Graph.validate(graph)` 强校验：
- 连通分量 `connected_components == 1`
- 环路复杂度 `cyclomatic_loops >= 16`
- 非正交边 `non_orthogonal_count >= 10`
- 跳台 `jump_gap_count >= 5`、单向下落 `safe_drop_count >= 5`、可解锁捷径 `shortcut_count >= 6`
- 单节点规则上限 `max_rules_per_room <= 3` 且零错误 (`errors == []`)
