# gameplay/transaction/ · 退房事务规则（C-01）

- 放：常驻规则系统 `CheckoutRule.gd`（C-01 · L6 状态机事务 · 未闭环退房联锁）：只要场景存在 `checkout_zone / checkout_desk / checkout_bell / checkout_key / checkout_door / checkout_telegraph` 任一标签节点即自动唤醒，`phase_priority() = PHASE_WORLD (50)`。
- 职责：维护按 `hotel_id` 隔离的四态机（`IDLE / CHECKED_IN / BREACHED / CLOSED`），检测越界离开事务区或翻越 `EMERGENCY_WINDOW` 触发联营落锁，响应 `chk_key:` / `chk_tray:` / `chk_bell:` / `chk_telegraph:` 交互动作，写入标准黑板事实（`checkout_state_<hotel>`、`checkout_open_<hotel>`、`affiliated_locked_<hotel>`、`keys_returned_<hotel>`、`checkout_pending`、`debt_c01`），并在 `audit()` 中执行必配前台/铜铃与防死档校验。
- 不放：可放进场景的 3D 修饰器节点（`world/transaction/`）；宿主与注册机制（`framework/rules/WorldRuleHost.gd`）。
