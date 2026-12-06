# Opening 15m Citadel V2 (`levels/opening_15m_citadel_v2/`)

多分区、非正交、室内外彻底分离构景的 1900 百年大饭店与都市捷运城堡（Citadel V2）架构模块。

---

## 核心架构原则

1. **室内外彻底分开构景（Interior / Exterior Strict Separation）**
   - 室外宏大街区与各室内空间不再共用同一套封闭建筑盒体或嵌套网格，而是各自拥有独立的场景根节点、坐标域、灯光组与 `WorldEnvironment` 氛围配置。
   - 室外专注 1900 建筑外立面、悬崖斜坡、下沉铁轨沟壑、弯曲铸铁高架桥、屋顶动线与深靛蓝暮夜天幕（`#18263d` / `#111927`）；室内各分区采用独立封闭精装构景，彻底消除“室外墙体穿帮室内”与“室内顶面漏灰天空”问题。
2. **零假建筑壳子（Zero Fake Building Shells）**
   - 废除旧版“先生成 6 栋实心/半空装饰外壳再硬塞房间”的做法，场景中**不存在**无内部空间对应的实心占位盒或封闭假楼壳。
   - 室外建筑仅构建真实可通行/可仰望的立面拱廊、露台、曼萨德屋顶脊线及可进入的真实门洞（Portal Doorway）；玩家穿过任意可见门洞均进入真实可探索的独立流式室内分区。
3. **5 大独立流式分区（5 Independent Streaming Zones）**
   - 关卡划分为 5 个可按需加载/显隐切换的独立流式分区（Streaming Zone），运行时仅保持当前所在分区与相邻门洞目标分区处于激活状态，通过门洞触发器执行无黑屏瞬时坐标重映射（Transform Remap）与环境光切换。
4. **时空重叠非欧回廊（`zone_temporal_fold`）**
   - 依托室内外彻底分离与流式分区解耦，在同一组门洞/走廊拓扑上实现非欧几里得空间折叠与时空重叠：
     - **内部大于外观（Bigger-on-the-Inside）**：室内回廊纵深与挑高不受室外建筑包络限制，不发生体块穿模。
     - **相位重叠与错位折返**：同一物理门洞依据进入方向、触发相位或规则状态（`unlocked_flags`）映射至不同年代/极性的重叠走廊（如 1900 暖砖灯火相位 ↔ 青焰异常镜面回廊相位），原路退回可进入另一重叠时空层。

---

## 5 大独立流式分区总览

| 分区 ID | 分区类型 | 空间定位与核心场景 | 光照与极性 | 宏观参照 / 关键节点 |
| :--- | :---: | :--- | :--- | :--- |
| `zone_exterior_citadel` | 室外 | 120m 宏观室外城堡街区：南侧门楼广场、悬崖 25° 斜坡、下沉铁轨沟壑、弯曲铸铁弧形高架桥、2.0m 断裂跳台、曼萨德屋顶双线 | 深靛蓝夜空 + 暖黄街灯（`neutral` / `warm`） | `X, Z ∈ [-60, +60]`，`Y ∈ [-12, +22]`；覆盖门楼外廊、屋顶脊线与跨沟连桥 |
| `zone_hotel_wing` | 室内 | 百年大饭店旋转客房翼与露台餐厅：302 暖砖壁炉套房（出生点）、304 青焰煤气室（霍铎 4.0s 前摇事件）、二层挑廊与阶梯餐厅 | 室内暖金壁炉与青焰局部反差（`warm` / `cyan`） | 对应西侧/西北侧建筑入口；含《夜间住客须知》、煤气阀与挑廊视野 |
| `zone_rotunda_clocktower` | 室内 | 中央 12m 挑空奥赛穹顶中庭与东侧钟楼枢纽：11m 傅科摆（周期 `6.65s`）、奥赛金钟、东侧升降机安全枢纽、螺旋石梯塔楼与档案库 | 穹顶金琥珀主光 + 升降机暖灯（`warm` / `neutral`） | 全城核心垂直中枢，承接多条可解锁捷径回环 |
| `zone_underworks_pipes` | 室内（地下） | 地下 `-6.0m` / `-12.0m` 双层空心管网迷宫：Ø2.2m 内外双模态空心管道（管内匍匐 + 管外检修栈桥）、锅炉房与排水井道 | 青蓝冷光工业照明（`cyan`） | 连通铁轨沟壑下方、钟楼地下井与配重吊桥内侧绕行线 |
| `zone_temporal_fold` | 室内（非欧） | 时空重叠非欧回廊：错位长廊、双相位重叠门厅、折返异变通道与规则检定夹层 | 暖金 / 青蓝双相位动态切换（`warm` ↔ `cyan`） | 独立非欧偏移坐标域；在客房翼、穹顶中庭、室外门楼与地下管网间形成超空间折叠连通 |

---

## 跨分区门洞表（Doorway / Portal Table）

所有门洞均位于真实建筑开口处（零假墙贴图），穿过门洞触发流式分区切换与坐标锚点对齐：

| 门洞 ID | 源分区 | 目标分区 | 通行属性 | 关联机制 / 规则条件 | 说明 |
| :--- | :--- | :--- | :---: | :--- | :--- |
| `door_gatehouse_plaza` | `zone_exterior_citadel` | `zone_rotunda_clocktower` | 双向 | 常规主门洞 | 南侧门楼拱门，室外广场直入中央穹顶中庭大堂 |
| `door_cliff_hotel_302` | `zone_exterior_citadel` | `zone_hotel_wing` | 双向 | 常规门洞 | 西侧悬崖旋转廊桥入口，衔接二层挑廊与 302 / 304 客房翼 |
| `door_terrace_dining` | `zone_exterior_citadel` | `zone_hotel_wing` | 双向 | 常规门洞 | 西北阶梯露台餐厅外门，提供室外高地与餐厅室内的双向穿行 |
| `door_rooftop_hatch` | `zone_exterior_citadel` | `zone_rotunda_clocktower` | 单向解锁 → 双向 | `kick_down_ladder`（屋顶折叠铁梯） | 曼萨德屋顶天窗/折梯口，踹下铁梯后贯通屋顶双线与中庭高廊 |
| `door_east_iron_gate` | `zone_rotunda_clocktower` | `zone_exterior_citadel` | 单向解锁 → 双向 | `one_way_iron_gate`（东侧单向铸铁门） | 从内侧拔开铁栓后打通东侧升降机安全点至悬崖斜坡的近道 |
| `door_drawbridge_arch` | `zone_rotunda_clocktower` | `zone_exterior_citadel` | 单向解锁 → 双向 | `counterweight_drawbridge`（配重吊桥） | 释放内侧配重绞盘放下吊桥，横跨中庭外沟直连东侧枢纽 |
| `door_clocktower_well` | `zone_rotunda_clocktower` | `zone_underworks_pipes` | 双向 / 升降机 | `call_lift_lever`（呼叫升降机拉杆） | 东侧钟楼地下井道与螺旋梯底端，进入 `-6.0m / -12.0m` 空心管网 |
| `door_ravine_culvert` | `zone_exterior_citadel` | `zone_underworks_pipes` | 双向 | 常规涵洞门洞 | 下沉铁轨沟壑底部检修涵洞，连通室外沟壑与 Ø2.2m 空心管网 |
| `door_hotel_fold_304` | `zone_hotel_wing` | `zone_temporal_fold` | 条件非欧 | 304 青焰室事件 / 离房留微火状态 | 客房翼深处隐蔽门洞，进入时空重叠回廊（同门折返触发相位切换） |
| `door_rotunda_fold_mirror` | `zone_rotunda_clocktower` | `zone_temporal_fold` | 双向非欧 | 钟面相位 / 傅科摆节拍同步 | 穹顶中庭侧廊镜面拱门，按进入方向映射至不同重叠走廊段 |
| `door_fold_exit_underworks` | `zone_temporal_fold` | `zone_underworks_pipes` | 单向非欧折返 | 非欧回环出口 | 时空折叠回廊深处下行暗门，无视室外几何距离直接落入地下管网中枢 |
| `door_fold_exit_exterior` | `zone_temporal_fold` | `zone_exterior_citadel` | 条件非欧折返 | 规则检定通过 / 摇退房铃 | 非欧回廊高位露台门，推门直接回到室外暮夜悬崖或高架桥端头 |

---

## 拓扑原语与校验不变量

`CitadelV2Graph.gd`（`extends RefCounted`, `class_name CitadelV2Graph`）维护宏观拓扑图，覆盖四大通行原语：

1. **常规与非正交连桥**：`solid`（走廊/拱门/直梯）、`diagonal_ramp`（`18°–38°` 斜向悬崖坡道与断柱斜桥）、`curved_viaduct`（弯曲铁艺高架桥与螺旋塔梯）。
2. **断裂跳台 (`jump_gap`)**：规定跨度 `gap_len ∈ [1.4, 2.6]`、高差 `|dy| <= 0.7` 的可跳跃断口，在连通性校验中视作导通。
3. **安全单向下落 (`safe_drop`)**：高差 `dy ∈ [-6.0, -2.0]` 的单向下落点，形成高处俯瞰与风险捷径。
4. **长距离可解锁捷径 (`unlockable_shortcut`)**：覆盖 `one_way_iron_gate`、`counterweight_drawbridge`、`kick_down_ladder`、`call_lift_lever` 四类机制的跨区/跨层回环捷径。

调用 `CitadelV2Graph.generate(seed_val)` 与 `CitadelV2Graph.validate(graph)` 强制保证：
- 连通分量 `connected_components == 1`
- 环路复杂度 `cyclomatic_loops >= 16`
- 非正交边 `non_orthogonal_count >= 10`
- 跳台 `jump_gap_count >= 5`、单向下落 `safe_drop_count >= 5`、可解锁捷径 `shortcut_count >= 6`
- 单节点规则上限 `max_rules_per_room <= 3` 且零错误（`errors == []`）

---

## 12 视角视觉审计流水线

- **截图脚本**：`tools/capture/capture_citadel_v2_12views.gd`（调用 `CitadelV2Level.get_audit_viewpoints()` 输出 12 张 `960×540` PNG 至 `.runtime/citadel_v2_audit/v01_*.png .. v12_*.png`）。
- **审计与拼图脚本**：`tools/capture/audit_citadel_v2_12views.py`
  - 动态扫描 `.runtime/citadel_v2_audit/v01_*.png .. v12_*.png`（不硬编码旧视角文件名，任意新分区/新视角命名均可自动识别并格式化标签）。
  - 计算每视角亮度、对比度、细节度、边缘密度、色彩多样性及室内顶面漏灰检测，并输出 `3×4` 高分辨率接触表 `.runtime/citadel_v2_audit/contact_sheet_v2_12.png`。
