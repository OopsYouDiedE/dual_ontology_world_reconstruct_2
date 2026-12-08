# gameplay/subconscious/ · 错位排异规则（U-02）

- 放：常驻规则系统 `ContaminationRule.gd`（U-02 · Meta-Subconscious · 错位即污秽排异律）：只要场景存在 `functional_zone` / `tagged_prop` / `containment_wrap` 任一标签节点即自动唤醒，`phase_priority() = PHASE_META (80)`（在 `S-02`/`S-06`/`C-01` 之后步进，天然感知换叶与坍缩后的动态功能区）。
- 职责：每帧检测在树 `FunctionalZone3D` 内是否存在裸露的禁忌 `TaggedProp3D`（含玩家手持），驱动 15 秒渐进排异倒计时与锁闭（`zone_exposed_<zone>`、`zone_grace_<zone>`、`zone_tainted_<zone>`、`carrying_exposed_<tag>`、`carrying_wrapped_<tag>`、`item_out_of_place`），响应 `cont_pick:` / `cont_drop` / `cont_acquire_wrap:` / `cont_wrap`，并在 `audit()` 中执行指示器覆盖与预置错位物 `> 2` 的“保洁疲劳”校验。
- 不放：可放进场景的 3D 修饰器节点（`world/subconscious/`）；宿主与注册机制（`framework/rules/WorldRuleHost.gd`）。
