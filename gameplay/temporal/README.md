# gameplay/temporal/ · 傅科摆共振与双跳规则（T-01）

- 放：常驻规则系统 `PendulumRule.gd`（T-01 · L3 时间因果 · 12.24 米傅科摆偏心共振与双跳发车窗）：只要场景存在 `temporal_pendulum` / `temporal_sync_point` / `temporal_gate` 任一标签节点即自动唤醒，`phase_priority() = PHASE_WORLD (50)`。
- 职责：步进每个 `TemporalPendulum3D` 的 7.0s / 8.1s 半周期脉冲，判定双跳共振窗（2.0s），响应 `sync_watch`、`offset_watch`、`push_temporal_gate:<gate_id>` 交互动作，写入标准黑板事实（`pendulum_double_tick`、`pendulum_double_tick_<id>`、`pendulum_period_<id>`、`pendulum_drifting_<id>`、`watch_synced_<id>`、`watch_offset_<id>`、`temporal_gate_warped_<gate>`），并在 `audit()` 中执行摆-门绑定与 `wrong_warp_target` 有效性校验。
- 不放：可放进场景的 3D 修饰器节点（`world/temporal/`）；宿主与注册机制（`framework/rules/WorldRuleHost.gd`）。
