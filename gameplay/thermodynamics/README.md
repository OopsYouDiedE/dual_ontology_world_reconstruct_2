# gameplay/thermodynamics/ · 等体积补位规则（P-03）

- 放：常驻规则系统 `VolumeConservationRule.gd`（P-03 · L1 物理热力学后半段 · 异常区取物等体积补位）：只要场景存在 `volume_slot` / `volume_zone` / `volume_prop` 任一标签节点即自动唤醒，`phase_priority() = PHASE_WORLD (50)`（在 `B-01` 之前步进，坍缩时自动向黑板写入 `debt_p03`）。
- 职责：统计各 `VolumeSlot3D` 半径内的离散体积总和（1/2/3 档可组合补位），驱动 `balanced / overloaded / open / collapsed` 四态机与 6.0s 气蚀宽限窗，发布 `volume_req_<id>`、`volume_cur_<id>`、`volume_state_<id>`、`volume_balanced_<id>`、`volume_collapsed_<id>`、`volume_cavity_open`、`volume_any_collapsed`、`debt_p03`，并在 `audit()` 执行零需求检查、槽位重叠检查与外围道具子集和可满足度检查。
- 不放：可放进场景的 3D 修饰器节点（`world/thermodynamics/`）；宿主与注册机制（`framework/rules/WorldRuleHost.gd`）。
