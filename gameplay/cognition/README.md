# gameplay/cognition/ · 不可靠媒介规则（I-03）

- 放：常驻规则系统 `UnreliableMediaRule.gd`（I-03 · L5 信息认知 · 旧图折痕铅笔批注与蜡筒倒转）：只要场景存在 `annotated_map` / `wax_cylinder` / `misleading_sign` 任一标签节点即自动唤醒，`phase_priority() = PHASE_WORLD (50)`。
- 职责：响应旧图透光检视（`inspect_map:<id>`）、蜡筒 4 阶渐进重播（`play_wax:<id>`）与湿绒布净化（`clean_wax:<id>`），写入标准黑板事实（`old_map_diverges`、`map_truth_revealed_<id>`、`wax_replays_<id>`、`wax_polluted_<id>`、`media_pollution_level`），并在 `audit()` 中校验每个蜡筒均有消费者、路标表达式均通过 `FactExpression.check`。
- 不放：可放进场景的 3D 修饰器节点（`world/cognition/`）；宿主与注册机制（`framework/rules/WorldRuleHost.gd`）。
