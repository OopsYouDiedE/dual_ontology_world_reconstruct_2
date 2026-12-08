# gameplay/balance/ · 因果天平与傲慢清算规则（B-01）

- 放：常驻规则系统 `BalanceRule.gd`（B-01 · Meta-Balance · 因果平衡天平与傲慢清算）：只要场景存在 `balance_scale` / `balance_tray` 任一标签节点即自动唤醒，`phase_priority() = 85`（在 `S-02 / S-06 / C-01 / U-02 / T-01 / I-03` 及后续 `P-03 / M-01 / S-05` 之后同帧汇总所有上游 `debt_*` 事实）。
- 职责：汇总上游 `debt_*` 与显式赊账筹码，扣除 `LedgerTributeTray3D` 抵押平账值，驱动四段阶梯（`balanced / tilted / critical / liquidation`），发布 `balance_debt`、`balance_limit`、`balance_paid`、`balance_state`、`balance_warning`、`balance_liquidation`、`causal_deficit_high`，并在 `audit()` 执行红线合法性、防死档平账能力与清算反馈覆盖校验。
- 不放：可放进场景的 3D 修饰器节点（`world/balance/`）；宿主与注册机制（`framework/rules/WorldRuleHost.gd`）。
