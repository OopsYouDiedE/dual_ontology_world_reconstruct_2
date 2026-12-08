# world/balance/ · 因果平衡天平与清算构件（B-01）

- 放：常驻规则 B-01（Meta-Balance · 因果平衡天平与傲慢清算）的场景修饰器节点，均为 `@tool` 且支持 `RuleGizmo` 与 `rule_warnings()`：
  - `BrassBalanceScale3D`：实体 3D 铜天平，带左右铜盘、倾斜铜梁与红线阈值（`debt_limit := 6`），实时反映净赤字倾斜度。
  - `LedgerTributeTray3D`：铜盘实物抵押平账台，支持一键投入抵押筹码（`pay_tribute:<id>`）削减赤字。
  - `LiquidationBeacon3D`：`fact_reader` 气压红线警报灯，读取 `balance_warning` / `balance_liquidation`，在走廊各处同步预警与清算态。
- 不放：汇总全黑板 `debt_*` 与发布四段状态机的规则系统本身（`gameplay/balance/BalanceRule.gd`）；关卡具体布景（`levels/`）。
- 本目录只引用 `framework/` 与 `world/`，不引用 `gameplay/`。
