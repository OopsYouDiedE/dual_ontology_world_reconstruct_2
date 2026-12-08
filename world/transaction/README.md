# world/transaction/ · 退房事务构件（C-01）

- 放：常驻规则 C-01（L6 · 未闭环退房事务软锁）的场景修饰器节点，均为 `@tool` 且支持 `RuleGizmo` 与 `rule_warnings()`：
  - `CheckoutZone3D`：客栈/联营事务边界与状态机容器（`hotel_id`、`bounds_size`、`start_checked_in`）。
  - `CheckoutDesk3D`：前台铜盘，支持一键将所持房钥投入盘中。
  - `CheckoutBell3D`：退房铜铃，钥匙齐备时一键摇响闭环退房并解除联营反锁。
  - `RoomKey3D`：实体房钥，拾取后进入 `CHECKED_IN` 在住态。
  - `AffiliatedDoor3D`：继承 `PortalPort3D` 的联营门禁 / VIP 内部暗门 / 翻窗逃生口，带红/绿铜灯视觉指示。
  - `TelegraphReset3D`：街角破产销号电报亭，在 `BREACHED` 反锁时提供防死档兜底解封。
- 不放：每帧跟踪玩家与驱动四态机的规则系统本身（`gameplay/transaction/CheckoutRule.gd`）；关卡具体布景（`levels/`）。
- 本目录只引用 `framework/` 与 `world/`，不引用 `gameplay/`。
