# world/temporal/ · 傅科摆与时间因果构件（T-01）

- 放：常驻规则 T-01（L3 · 12.24 米傅科摆偏心共振与双跳发车窗）的场景修饰器节点，均为 `@tool` 且支持 `RuleGizmo` 与 `rule_warnings()`：
  - `TemporalPendulum3D`：支持 7.0s 基准 / 8.1s 畸变半周期脉冲的傅科摆节点（可独立摆动并带底座翡翠绿/焦铜红环，或通过 `source_pendulum` 绑定已有 `FoucaultPendulum3D`）。
  - `PocketWatchSyncPoint3D`：大厅校表台，支持一键对齐怀表（`sync_watch`）与主动拨偏 1 格（`offset_watch`）以逆向利用双跳切入隐藏废翼。
  - `TemporalGate3D`：受 T-01 约束的共振铁门（`fact_reader`），门框铜灯在双跳窗内泛红示警；安全态通往 `normal_target`，双跳态传送至 `wrong_warp_target` 错位废翼。
- 不放：每帧步进摆相位与管理双跳窗口的规则系统本身（`gameplay/temporal/PendulumRule.gd`）；关卡具体布景（`levels/`）。
- 本目录只引用 `framework/` 与 `world/`，不引用 `gameplay/`。
